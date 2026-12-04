extends CharacterBody2D

@export var move_speed := 380
@export var dismount_offset := Vector2(100, -100)
@export var rider_offset_right := Vector2(0, 0)
@export var rider_offset_left := Vector2(0, 0)

@onready var interact_area: Area2D = get_node_or_null("Area2D") as Area2D
@onready var mount_point: Marker2D = $MountPoint
@onready var boat_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var tow_prompt: Label = $TowPrompt

@onready var cam = get_node("%Camera2D")
var rider: CharacterBody2D = null
@onready var nearest_port = Vector2.ZERO
var gas_drain_timer := 0.0
const GAS_DRAIN_INTERVAL := 45.0  # 1 gas unit per 45 seconds of continuous driving
const GAS_DRAIN_AMOUNT := 1

var row_energy_drain_timer := 0.0
const ROW_ENERGY_DRAIN_INTERVAL := 2.5 # 1 energy point per 2.5s of rowing

#boat break variables
@export var engine_puzzle: PackedScene
var is_broken: bool = false 
var active_puzzle: CanvasLayer = null
@export_range(0.0, 1.0, 0.01) var breakdown_chance: float = 0.05
@export var check_interval: float = 1.0 # Seconds between each chance roll
@export var only_roll_while_moving: bool = true
var check_timer: float = 0.0
var puzzle_layer: CanvasLayer = null

func _ready() -> void:
	add_to_group("boats")
	if interact_area == null:
		interact_area = get_node_or_null("InteractionArea") as Area2D
	if interact_area != null:
		interact_area.body_entered.connect(_on_interact_area_body_entered)
		interact_area.body_exited.connect(_on_interact_area_body_exited)
	if boat_sprite != null:
		boat_sprite.stop()
		boat_sprite.play("idle")
		

func _physics_process(_delta: float) -> void:
	if rider == null:
		velocity = Vector2.ZERO
		return
	if Input.is_action_just_pressed("interact") and is_broken == true:
		if active_puzzle.visible == false:
			active_puzzle.visible = true
		else: 
			active_puzzle.visible = false 
			
	if is_broken:
		return
	
	var rider_is_fishing := false
	if rider.has_method("is_fishing_mode_active"):
		rider_is_fishing = rider.call("is_fishing_mode_active")

	if rider_is_fishing:
		$AnimatedSprite2D.play("idle")
		velocity = Vector2.ZERO
		move_and_slide()
		if rider != null:
			rider.global_position = get_mount_position()
			rider.velocity = Vector2.ZERO
		return
	
	var is_out_of_gas := GameState.current_gas <= 0
	var is_exhausted := GameState.current_energy <= 0
	var dir := Input.get_action_strength("right") - Input.get_action_strength("left")

	# Show tow prompt when stranded (out of gas + exhausted)
	if tow_prompt != null:
		tow_prompt.visible = is_out_of_gas and is_exhausted

	# Tow rescue shortcut (Press T when stranded — out of gas)
	if is_out_of_gas and Input.is_key_pressed(KEY_C) and not Input.is_action_pressed("ui_up") and not Input.is_action_pressed("ui_down"):
		attempt_tow_rescue()
		return

	# Calculate dynamic speed based on boat level (Emergency Rowing mode if out of gas)
	var base_speed := move_speed + ((GameState.boat_level - 1) * 90)
	var current_speed: float = base_speed * 0.22 if is_out_of_gas else float(base_speed)
	# If out of gas and exhausted, cannot row!
	if is_out_of_gas and is_exhausted:
		current_speed = 0.0

	velocity.x = dir * current_speed
	velocity.y = 0.0

	if boat_sprite != null:
		# 1. Flip sprite based on input direction
		if dir < 0.0:
			boat_sprite.flip_h = true
		elif dir > 0.0:
			boat_sprite.flip_h = false
		# 2. Check if boat is fully stopped vs moving
		if dir == 0:
			# --- IDLE STATE ---
			gas_drain_timer = 0.0
			row_energy_drain_timer = 0.0
			
			if boat_sprite.animation != "idle":
				boat_sprite.play("idle")
				SoundManager.stop_sfx("boat_move")
				SoundManager.play_sfx("boat_idle")

		else:
			# --- MOVING / COASTING STATE ---
			# Guard: Only trigger animation & sound ONCE when entering movement
			if boat_sprite.animation != "default":
				boat_sprite.play("default")
				SoundManager.play_sfx("boat_move")
				SoundManager.stop_sfx("boat_idle")
	
			if is_out_of_gas:
				# Sagwan (rowing) consumes stamina/energy continuously when out of gas
				row_energy_drain_timer += _delta
				if row_energy_drain_timer >= ROW_ENERGY_DRAIN_INTERVAL:
					row_energy_drain_timer = 0.0
					GameState.spend_energy(1)
			else:
				row_energy_drain_timer = 0.0
				if boat_sprite.is_playing():
					SoundManager.stop_sfx("boat_move")
					SoundManager.play_sfx("boat_idle")
					

	move_and_slide()
	if not nearest_port:
		_roll_breakdown_chance(_delta)

	if rider != null:
		rider.global_position = get_mount_position()
		rider.velocity = Vector2.ZERO

func attempt_tow_rescue() -> void:
	# Friendly fisherman towing service
	var cost := 30
	if GameState.current_money >= cost:
		GameState.spend_money(cost)
		GameState.refuel_gas(GameState.max_gas)
		if rider != null and rider.has_method("show_message"):
			rider.call("show_message", "Coast Guard Tow: Returned to port (-₱30, Full Gas Tank)! 🚤", Color(0.4, 0.9, 0.4))
	else:
		GameState.spend_money(GameState.current_money)
		GameState.refuel_gas(1)
		if rider != null and rider.has_method("show_message"):
			rider.call("show_message", "Friendly Tow: Returned to port (Emergency +1 Gas)! 🚤", Color(0.4, 0.9, 0.4))

	# Return to the actual nearest port instead of hardcoded position
	if nearest_port != Vector2.ZERO:
		global_position = nearest_port
	else:
		global_position.x = 200.0  # Fallback: near shore
	global_position.y = nearest_port.y if nearest_port != Vector2.ZERO else global_position.y
	if rider != null:
		rider.global_position = get_mount_position()

func get_mount_position() -> Vector2:
	var offset := rider_offset_right
	if boat_sprite != null and boat_sprite.flip_h:
		offset = rider_offset_left
	return mount_point.global_position + offset

func mount_player(player: CharacterBody2D) -> void:
	SoundManager.play_sfx("boat_idle")
	SoundManager.stop_sfx("walk")
	SoundManager.stop_sfx("walk_on_port")
	if rider != null or player == null:
		return

	rider = player
	if rider.has_method("set_mounted_boat"):
		rider.call("set_mounted_boat", self)
	rider.global_position = get_mount_position()
	cam.enabled = true 
	cam.make_current()

func unmount_player(player: CharacterBody2D) -> void:
	SoundManager.stop_sfx("boat_idle")
	SoundManager.stop_sfx("boat_move")
	if rider == null or player != rider:
		return

	var mounted_player := rider
	rider = null

	if mounted_player.has_method("set_mounted_boat"):
		mounted_player.call("set_mounted_boat", null)
		mounted_player.global_position = nearest_port
		
	cam.enabled = false
		

func find_nearest_port():
	var ports = get_tree().get_nodes_in_group("Port")
	if ports.size() > 0:
		var target_port = ports[0]
		nearest_port = target_port.global_position

func _on_interact_area_body_entered(body: Node2D) -> void:
	if body.has_method("set_nearby_boat"):
		body.call("set_nearby_boat", self)
	
	if body.is_in_group("Player"):
		$E.visible = true
		
	if body.is_in_group("Port"):
		find_nearest_port()
		

func _on_interact_area_body_exited(body: Node2D) -> void:
	if body.has_method("clear_nearby_boat"):
		body.call("clear_nearby_boat", self)
	$E.visible = false
	
func setup_boat_camera(camera_zoom: Vector2, limit: Rect2):
	# Adaptive zoom: scale base zoom to fit viewport height
	var base_zoom := camera_zoom
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.y > 0:
		var target_zoom_y := base_zoom.y * (vp_size.y / 1080.0)  # 1080 is design height
		cam.zoom = Vector2(target_zoom_y, target_zoom_y)
	else:
		cam.zoom = base_zoom

	cam.limit_left = limit.position.x
	cam.limit_top = limit.position.y
	cam.limit_bottom = limit.size.y
	cam.limit_right = limit.size.x
	
func break_engine() -> void:
	if is_broken or engine_puzzle == null:
		return
	
	$AnimatedSprite2D.play("idle")
	$E2.visible = true
	is_broken = true
	velocity = Vector2.ZERO # Stops boat drift while repairing (remove if using RigidBody2D)
	SoundManager.play_sfx("engine_break")
	SoundManager.stop_sfx("boat_move")
	SoundManager.stop_sfx("boat_idle")
	active_puzzle = engine_puzzle.instantiate() as CanvasLayer
	get_tree().current_scene.add_child(active_puzzle)
	active_puzzle.puzzle_solved.connect(_on_engine_repaired, CONNECT_ONE_SHOT)
	active_puzzle.visible = false 

	
func _on_engine_repaired() -> void:
	# Short pause so the player sees the solved green grid before the UI closes
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(active_puzzle):
		active_puzzle.queue_free()
	active_puzzle = null
	is_broken = false
	$E2.visible = false

func _roll_breakdown_chance(delta: float) -> void:
	if only_roll_while_moving and velocity.length() < 10.0:
		return

	check_timer += delta
	if check_timer >= check_interval:
		check_timer = 0.0
		if randf() < breakdown_chance:
			break_engine()
