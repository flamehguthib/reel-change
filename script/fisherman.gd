extends CharacterBody2D

#if opensea
var is_in_open_sea = false

#if walking on the port
var walk_on_port: bool = false

#bobber position
var bobber_global_pos : Vector2 = Vector2.ZERO

#player stats
var movement_speed = 500
const GRAVITY = 980
var state = "idle"

#cast states
const CAST_IDLE = 0
const CAST_THROWING = 1
const CAST_WAITING = 2
const CAST_RETRACTING = 3

#casting logic
var cast_visual_state = CAST_IDLE
var cast_distance = 0.0
var cast_direction = 1
var cast_target_distance = 130.0
var min_cast_distance = 45.0
var max_cast_distance = 190.0
var cast_speed = 280.0
var reel_speed = 420.0
var cast_origin_offset = Vector2(8, -8)
var cast_water_y_offset = 92.0
var arc_peak_height = 46.0
var min_arc_peak_height = 28.0
var max_arc_peak_height = 62.0
var current_fish_species: Dictionary = {}
var is_charging_cast = false
var charge_time = 0.0
var max_charge_time = 0.9
var power_bar_offset = Vector2(-26, -48)
var power_bar_size = Vector2(52, 6)
var actual_cast_distance = 0.0  # Distance where the line actually hits something
var nearby_boat: CharacterBody2D = null
var mounted_boat: CharacterBody2D = null
var board_interact_distance = 120.0
const FISH_BAR_OFFSET_RIGHT = Vector2(112.0, 18.0)
const FISH_BAR_OFFSET_LEFT := Vector2(-176.0, 18.0)
var energy_bar: Control = null
var energy_fill_rect: ColorRect = null
var energy_bar_timer: Timer = null

@onready var body_collision_shape: CollisionShape2D = $CollisionShape2D
var can_play_footsteps = false
@onready var base_ripple_x: float = abs(%Ripple.position.x)
func _ready() -> void:
	reset_spawn_audio()
	$Player.connect("animation_finished", Callable(self, "on_casting_finished"))
	
	# Create Energy Bar
	_create_energy_bar()
	
	# Connect to GameState signals
	GameState.casting_started.connect(_on_casting_started)
	GameState.casting_ended.connect(_on_casting_ended)
	GameState.energy_changed.connect(_on_energy_changed)
	
	# Auto-mount on boat when in OpenSea scene
	if get_tree().current_scene.name == "OpenSea":
		await get_tree().process_frame  # Wait one frame for boat to initialize
		var boats = get_tree().get_nodes_in_group("boats")
		if boats.size() > 0:
			mount_boat(boats[0])
	
	if has_node("warneng"):
		$warneng.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			if GameState.switch_bait("kawil"):
				show_message("Active Bait: Kawil (Standard Hook)", Color(0.9, 0.9, 0.9))
		elif event.keycode == KEY_2:
			if GameState.switch_bait("hipon"):
				show_message("Active Bait: Paong Hipon (%d left)" % GameState.hipon_bait_count, Color(1.0, 0.8, 0.4))
			else:
				show_message("No Paong Hipon left! Buy at Talipapa", Color(0.95, 0.3, 0.3))
		elif event.keycode == KEY_3:
			if GameState.switch_bait("tahong"):
				show_message("Active Bait: Paong Tahong (%d left)" % GameState.tahong_bait_count, Color(0.4, 0.8, 1.0))
			else:
				show_message("No Paong Tahong left! Buy at Talipapa", Color(0.95, 0.3, 0.3))
	
func _physics_process(delta):
	if Input.is_action_just_pressed("interact"):
		if mounted_boat != null and get_tree().get_nodes_in_group("Port").size() > 0:
			$AnimationPlayer.play("RESET")
			unmount_boat()
		else:
			var boat_to_mount: CharacterBody2D = nearby_boat
			if boat_to_mount == null:
				boat_to_mount = get_nearest_boat_in_range()
			if boat_to_mount != null:
				mount_boat(boat_to_mount)

	if mounted_boat != null:
		velocity = Vector2.ZERO
		if mounted_boat.velocity.x < 0:
			$Player.flip_h = true
			$FishingRod.flip_h = true
			if $FishingRod.flip_h == true:
				%Ripple.position.x = -base_ripple_x + 19
			$AnimationPlayer.play("invert_cast_pos")
		elif mounted_boat.velocity.x > 0:
			$Player.flip_h = false
			$FishingRod.flip_h = false
			$AnimationPlayer.play("cast_pos")
			$FishingRod.flip_h == false
			%Ripple.position.x = base_ripple_x
		if state != "cast" and state != "fish" and state != "hook" and state != "charge":
			if state != "boat_cast_ready":
				$Player.play("fish")
				if $Player.flip_h == false:
					$AnimationPlayer.play("cast_pos")
				elif $Player.flip_h == true:
					$AnimationPlayer.play("invert_cast_pos")
				$Player.stop()
				state = "boat_cast_ready"
				
				
				

	#gravity typa shi
	if mounted_boat == null and not is_on_floor():
		velocity.y += GRAVITY * delta
		move_and_slide()
	
	if state == "hook":
		kill_fishing_bob()
		update_fish_bar_position()
	
	#invert
	if velocity.x < 0:
		$Player.flip_h = true
	elif velocity.x > 0: 
		$Player.flip_h = false 
	
	#animation
	if state == "fish" and fish_bar_instance == null and Input.is_action_just_pressed("fish_button"):
		$Player.play("hook")
		$FishingRod.play("hook")
		if $Player.flip_h == false:
			$AnimationPlayer.play("cast_pos")
		elif $Player.flip_h == true:
			$AnimationPlayer.play("invert_cast_pos")
		state = "hook"
		start_reel()
	
	# Retract cast when moving
	elif state == "fish" and velocity.x != 0:
		$Player.play("hook")
		state = "hook"
		start_reel()
		
	elif can_start_charge() and Input.is_action_just_pressed("fish_button") and is_in_open_sea	:
		begin_charge_cast()
		
	elif mounted_boat != null and is_in_open_sea and not GameState.can_fish() and Input.is_action_just_pressed("fish_button") and (state == "idle" or state == "boat_cast_ready"):
		show_message("Too tired to fish! Sleep to recover energy.", Color(0.95, 0.3, 0.3))
	
	elif state == "charge":
		if Input.is_action_pressed("fish_button"):
			update_charge(delta)
		elif Input.is_action_just_released("fish_button"):
			release_charge_cast()
	
	elif state != "cast" and state != "fish" and state != "hook" and state != "charge" and mounted_boat == null:
		var has_move_input := Input.get_axis("left", "right") != 0.0
		if abs(velocity.x) >= 10 and has_move_input:
			if state != "walk":
				$Player.play("walk")
				state = "walk"
			if not walk_on_port:
				if not SoundManager.is_sfx_playing("walk"):
					SoundManager.stop_sfx("walk_on_port")
					SoundManager.play_sfx("walk")
			else:
				if not SoundManager.is_sfx_playing("walk_on_port"):
					SoundManager.stop_sfx("walk")
					SoundManager.play_sfx("walk_on_port")
		elif velocity.x == 0:
			if state != "idle":
				SoundManager.stop_sfx("walk")
				SoundManager.stop_sfx("walk_on_port")
				$Player.play("idle")
				$FishingRod.visible = false
				state = "idle"

	if fish_bar_instance != null:
		update_fish_bar_position()
				
	update_cast_visual(delta)
	movement()
	
func movement():
	if mounted_boat != null:
		velocity = Vector2.ZERO
		return

	velocity.x = Input.get_action_strength("right") - Input.get_action_strength("left")
	velocity.x *= movement_speed
	
	move_and_slide()

func can_start_charge():
	if mounted_boat == null:
		return false

	# Check if valid state and if player has enough energy
	if state != "cast" and state != "fish" and state != "hook":
		return GameState.can_fish()
	return false

func set_nearby_boat(boat: CharacterBody2D):
	if mounted_boat != null:
		return
	nearby_boat = boat

func clear_nearby_boat(boat: CharacterBody2D):
	if nearby_boat == boat:
		nearby_boat = null

func mount_boat(boat: CharacterBody2D):
	if boat == null:
		return
	if boat.has_method("mount_player"):
		boat.mount_player(self)
	if boat.velocity.x > 0:
		$AnimationPlayer.play("cast_pos")
	elif boat.velocity.x < 0:
		$AnimationPlayer.play("invert_cast_pos")

func unmount_boat():
	if mounted_boat == null:
		return
	var boat = mounted_boat
	if boat.has_method("unmount_player"):
		boat.unmount_player(self)
	else:
		set_mounted_boat(null)

func set_mounted_boat(boat: CharacterBody2D):
	mounted_boat = boat
	velocity = Vector2.ZERO

	if mounted_boat == null:
		cancel_fishing_state()

	cast_visual_state = CAST_IDLE
	cast_distance = 0.0
	actual_cast_distance = 0.0
	is_charging_cast = false
	charge_time = 0.0
	queue_redraw()

	if body_collision_shape != null:
		body_collision_shape.disabled = mounted_boat != null

func cancel_fishing_state() -> void:
	if state == "cast" or state == "fish" or state == "hook" or state == "charge":
		state = "idle"
		$Player.play("idle")
		$FishingRod.visible = false

	kill_fishing_bob()
	kill_fish_bar()

	cast_visual_state = CAST_IDLE
	cast_distance = 0.0
	actual_cast_distance = 0.0
	is_charging_cast = false
	charge_time = 0.0
	queue_redraw()

func get_nearest_boat_in_range() -> CharacterBody2D:
	var nearest: CharacterBody2D = null
	var nearest_distance: float = board_interact_distance

	for node in get_tree().get_nodes_in_group("boats"):
		if node is CharacterBody2D:
			var candidate := node as CharacterBody2D
			var d := global_position.distance_to(candidate.global_position)
			if d <= nearest_distance:
				nearest_distance = d
				nearest = candidate

	return nearest

func calculate_cast_collision() -> float:
	var start = get_cast_start_offset()
	# Cast downward and outward based on cast direction
	var target_horizontal = start + Vector2(cast_direction * max_cast_distance, 0)
	var end_position = target_horizontal + Vector2(0, cast_water_y_offset)
	
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(start, end_position)
	query.exclude = [self]
	
	var result = space_state.intersect_ray(query)
	if result:
		# Calculate distance to hit point
		var hit_pos = result.position
		# Calculate the horizontal distance traveled before hitting
		var horizontal_distance = abs(hit_pos.x - start.x)
		return clamp(horizontal_distance, min_cast_distance, max_cast_distance)
	else:
		# No collision found, use the charged cast distance
		return cast_target_distance

func begin_charge_cast():
	is_charging_cast = true
	charge_time = 0.0
	state = "charge"

func update_charge(delta):
	charge_time = min(charge_time + delta, max_charge_time)

func release_charge_cast():
	is_charging_cast = false
	$Player.play("cast")
	$FishingRod.visible = true
	SoundManager.play_sfx("cast")
	$FishingRod.play("cast")
	if $Player.flip_h == false:
		$AnimationPlayer.play("cast_pos")
	elif $Player.flip_h == true:
		$AnimationPlayer.play("invert_cast_pos")
	state = "cast"
	start_cast()
	# Spend energy on cast
	GameState.spend_energy(GameState.fishing_energy_cost)

func get_charge_ratio():
	if max_charge_time <= 0.0:
		return 1.0
	return clamp(charge_time / max_charge_time, 0.0, 1.0)
	
func start_cast():
	GameState.start_casting()
	cast_visual_state = CAST_THROWING
	cast_distance = 0.0
	cast_direction = -1 if $Player.flip_h else 1
	actual_cast_distance = calculate_cast_collision()



func start_reel():
	GameState.end_casting()
	if cast_visual_state != CAST_IDLE:
		cast_visual_state = CAST_RETRACTING

func update_cast_visual(delta):
	if cast_visual_state == CAST_IDLE:
		return

	if cast_visual_state == CAST_THROWING:
		cast_distance = move_toward(cast_distance, actual_cast_distance, cast_speed * delta)
		if is_equal_approx(cast_distance, actual_cast_distance):
			cast_visual_state = CAST_WAITING
	elif cast_visual_state == CAST_RETRACTING:
		cast_distance = move_toward(cast_distance, 0.0, reel_speed * delta)
		if is_zero_approx(cast_distance):
			cast_visual_state = CAST_IDLE

func get_cast_end_offset():
	var target_distance = max(cast_target_distance, 1.0)
	var t = clamp(cast_distance / target_distance, 0.0, 1.0)
	var arc_y = -4.0 * arc_peak_height * t * (1.0 - t)
	return Vector2(cast_distance * cast_direction, cast_water_y_offset + arc_y)

func get_cast_start_offset():
	if not has_node("Player"):
		return cast_origin_offset

	var sprite = $Player
	var facing = -1.0 if sprite.flip_h else 1.0
	var sx = abs(sprite.scale.x)
	var sy = abs(sprite.scale.y)

	var hand_offset = Vector2(10.0 * sx * facing, -3.0 * sy)
	var anim_name = String(sprite.animation)

	if anim_name == "cast":
		hand_offset += Vector2(3.0 * sx * facing, -2.0 * sy)
	elif anim_name == "hook":
		hand_offset += Vector2(2.0 * sx * facing, -1.0 * sy)
	elif anim_name == "fish":
		hand_offset += Vector2(1.5 * sx * facing, -0.5 * sy)

	
	hand_offset.y += (float(sprite.frame) - 2.0) * 0.4

	return sprite.position + hand_offset

func get_line_curve_points(start: Vector2, end: Vector2):
	var segments = 16
	var amplitude = 0.0
	if cast_visual_state == CAST_THROWING:
		
		amplitude = -(14.0 + arc_peak_height * 0.3)
	elif cast_visual_state == CAST_WAITING:
		
		amplitude = 18.0
	elif cast_visual_state == CAST_RETRACTING:
		amplitude = 10.0

	var points = PackedVector2Array()
	for i in range(segments + 1):
		var t = float(i) / float(segments)
		var point = start.lerp(end, t)
		point.y += sin(PI * t) * amplitude
		points.append(point)

	return points

func _draw():
	if is_charging_cast:
		var ratio = get_charge_ratio()
		draw_rect(Rect2(power_bar_offset, power_bar_size), Color(0.08, 0.08, 0.08, 0.9), true)
		draw_rect(Rect2(power_bar_offset + Vector2(1, 1), Vector2((power_bar_size.x - 2) * ratio, power_bar_size.y - 2)), Color(0.95, 0.8, 0.2), true)

	if cast_visual_state == CAST_IDLE:
		return

	var start = get_cast_start_offset()
	var end_offset = get_cast_end_offset()
	if cast_visual_state == CAST_WAITING:
		end_offset.y += sin(Time.get_ticks_msec() * 0.01) * 2.0
	var end = start + end_offset
	var line_points = get_line_curve_points(start, end)
	draw_polyline(line_points, Color(0.92, 0.92, 0.95), 2.0, true)
	draw_circle(end, 4.0, Color(0.95, 0.2, 0.2))
	bobber_global_pos = end
	
	
	

func on_casting_finished():
	if $Player.animation == "cast":
		$Player.play("fish")
		$FishingRod.play("fish")
		state = "fish"
		spawn_fishing_bob()
		is_charging_cast = false
	
	if $Player.animation == "fish":
		%Ripple.play("default")
		%Ripple.visible = true

	if $Player.animation == "hook":
		%Ripple.visible = false
		$Player.play("fish")
		$FishingRod.visible = false
		state = "idle"
		kill_fish_bar()
		cast_visual_state = CAST_IDLE
		cast_distance = 0.0
		is_charging_cast = false
		charge_time = 0.0
		queue_redraw()

#fishing bob func
var fishing_bob_scene = preload("res://scenes/Fisherman/fishingbob.tscn")
var fishing_bob = null
var fish_bar_scene = preload("res://scenes/Fisherman/fishing_mechanic.tscn")
var fish_bar_instance = null

func spawn_fishing_bob(): 
	if fishing_bob == null:
		fishing_bob = fishing_bob_scene.instantiate()
		add_child(fishing_bob)
		
		# Place the bobber where the cast line actually lands
		if bobber_global_pos != Vector2.ZERO:
			fishing_bob.global_position = bobber_global_pos
		else:
			fishing_bob.position.y = $FishingRod/FishingRodTip.position.y + 35
			fishing_bob.position.x = $FishingRod/FishingRodTip.position.x + 70
		
		fishing_bob.fish_bite.connect(_on_fish_bite)
		fishing_bob.fish_missed.connect(_on_fish_missed)

func spawn_fish_bar():
	if fish_bar_instance == null:
		fish_bar_instance = fish_bar_scene.instantiate()
		add_child(fish_bar_instance)
		var camera := get_viewport().get_camera_2d()
		if camera:
		# Centers directly on what the camera sees in the world
			fish_bar_instance.global_position = camera.get_screen_center_position()
		else:
			fish_bar_instance.global_position = get_viewport_rect().size / 2.0
		fish_bar_instance.z_as_relative = false
		fish_bar_instance.z_index = 300
		update_fish_bar_position()
		var fish_ui = fish_bar_instance.get_node_or_null("Control")
		if fish_ui != null and fish_ui.has_signal("finished"):
			fish_ui.finished.connect(_on_fish_bar_finished)
		# Apply species-based difficulty
		if not current_fish_species.is_empty() and fish_ui != null and fish_ui.has_method("set_difficulty"):
			fish_ui.set_difficulty(
				current_fish_species.get("speed", 1.0),
				current_fish_species.get("grace", 0.35)
			)
		if fish_ui.has_method("set_fish_icon") and current_fish_species.has("texture"):
			fish_ui.set_fish_icon(current_fish_species["texture"])

func update_fish_bar_position() -> void:
	if fish_bar_instance == null or not is_instance_valid(fish_bar_instance):
		return
	# Left and right use slightly different offsets so they visually match.
	if $Player.flip_h:
		fish_bar_instance.position = FISH_BAR_OFFSET_RIGHT
		fish_bar_instance.get_node("Control/BubbleTailLeft").visible = true
		fish_bar_instance.get_node("Control/BubbleTailRight").visible = false
	else:
		fish_bar_instance.position = FISH_BAR_OFFSET_LEFT
		fish_bar_instance.get_node("Control/BubbleTailRight").visible = true
		fish_bar_instance.get_node("Control/BubbleTailLeft").visible = false

func kill_fish_bar():
	if fish_bar_instance != null and is_instance_valid(fish_bar_instance):
		fish_bar_instance.queue_free()
		fish_bar_instance = null

func _on_fish_bar_finished(caught: bool) -> void:
	fish_bar_instance = null
	if caught and not current_fish_species.is_empty():
		var fish_id: String = current_fish_species.get("id", "")
		if not fish_id.is_empty():
			GameState.add_fish_to_inventory(fish_id)
		var species_name: String = current_fish_species.get("name", "Fish")
		var species_weight: String = str(current_fish_species.get("weight", 0))
		show_message("Caught %s (%skg)!" % [species_name, species_weight], Color(0.4, 1.0, 0.5), 36)
	current_fish_species = {}
	if state == "fish":
		SoundManager.play_sfx("cast")
		$Player.play("hook")
		$FishingRod.play("hook")
		if $Player.flip_h == false:
			$AnimationPlayer.play("cast_pos")
		elif $Player.flip_h == true:
			$AnimationPlayer.play("invert_cast_pos")
		state = "hook"
		start_reel()

func _on_fish_bite() -> void:
	current_fish_species = GameState.roll_species_for_zone(global_position.x)
	%Ripple.play("splash")
	if has_node("warneng"):
		$warneng.visible = true
	SoundManager.play_sfx("alert")
	var timer = get_tree().create_timer(0.5)
	if timer != null:
		await timer.timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if has_node("warneng"):
		$warneng.visible = false 
	
	spawn_fish_bar()

func _on_fish_missed() -> void:
	print("Fish escaped before minigame")
	show_message("Fish escaped!", Color(1.0, 0.0, 0.0), 36)
	current_fish_species = {}
	if state == "fish" and fish_bar_instance == null:
		SoundManager.play_sfx("cast")
		$Player.play("hook")
		$FishingRod.play("hook")
		if $Player.flip_h == false:
			$AnimationPlayer.play("cast_pos")
		elif $Player.flip_h == true:
			$AnimationPlayer.play("invert_cast_pos")
		state = "hook"
		start_reel()

func kill_fishing_bob():
	if fishing_bob != null:
		fishing_bob.queue_free()
		fishing_bob = null


func is_fishing_mode_active() -> bool:
	return state == "charge" or state == "cast" or state == "fish" or state == "hook"

var message_scene = preload("res://scenes/ui/DisplayMessage.tscn")
var message_instance = null
var font = preload("res://fishing_game_assets/ari-w9500-condensed-bold.ttf")

func show_message(text: String, color: Color = Color(1, 1, 1), font_size: int = 28) -> void:
	if message_instance == null or not is_instance_valid(message_instance):
		message_instance = message_scene.instantiate()
		add_child(message_instance)
		message_instance.z_as_relative = false
		message_instance.z_index = 200
		message_instance.position = Vector2(-100, -100)
	var label = message_instance.get_node_or_null("Label")
	if label == null:
		return
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_font_override("font", font)
	label.modulate = Color(1, 1, 1, 0)
	var tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.15)
	tween.tween_interval(1.4)
	tween.tween_property(label, "modulate:a", 0.0, 0.4)




func _on_area_2d_body_exited(body: Node2D) -> void:
	if body.is_in_group("Port"):
		walk_on_port = false


func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("Port"):
		walk_on_port = true


func _on_open_sea_tree_entered() -> void:
	is_in_open_sea = true

func reset_spawn_audio() -> void:
	SoundManager.stop_sfx("walk")
	SoundManager.stop_sfx("walk_on_port")
	can_play_footsteps = false
	await get_tree().create_timer(0.15).timeout
	can_play_footsteps = true

# ============================================================
# ENERGY BAR
# ============================================================

func _create_energy_bar() -> void:
	# Create a hidden 2s timer for the "disappear after cast" delay
	energy_bar_timer = Timer.new()
	energy_bar_timer.wait_time = 2.0
	energy_bar_timer.one_shot = true
	energy_bar_timer.timeout.connect(_on_energy_bar_timer_timeout)
	add_child(energy_bar_timer)

	# Container for the bar
	energy_bar = Control.new()
	energy_bar.size = Vector2(18, 80)
	energy_bar.position = Vector2(45, -50)
	energy_bar.visible = false
	energy_bar.z_index = 100  # Draw above sprites
	energy_bar.modulate.a = 0.0

	# Rounded corners via StyleBoxFlat
	var style_box := StyleBoxFlat.new()
	style_box.bg_color = Color(0.1, 0.1, 0.15, 0.9)
	style_box.set_corner_radius_all(4.0)
	style_box.content_margin_left = 2.0
	style_box.content_margin_right = 2.0
	style_box.content_margin_top = 2.0
	style_box.content_margin_bottom = 2.0
	energy_bar.add_theme_stylebox_override("background", style_box)

	# Grey track — shows the full bar length so you can see consumption clearly
	var track_rect := ColorRect.new()
	track_rect.name = "Track"
	track_rect.position = Vector2(2, 2)
	track_rect.size = Vector2(14, 76)
	track_rect.color = Color(0.3, 0.3, 0.35, 0.8)  # Medium grey
	energy_bar.add_child(track_rect)

	# Fill rect — colored portion on top of the track (added last = front)
	energy_fill_rect = ColorRect.new()
	energy_fill_rect.name = "Fill"
	energy_fill_rect.position = Vector2(2, 2)
	energy_fill_rect.size = Vector2(14, 76)
	energy_fill_rect.color = Color(0.95, 0.7, 0.2, 1.0)
	energy_bar.add_child(energy_fill_rect)

	add_child(energy_bar)
	_update_energy_bar_visual(GameState.current_energy)

func _on_casting_started() -> void:
	if energy_bar:
		energy_bar.visible = true
		_update_energy_bar_visual(GameState.current_energy)
		# Fade in animation
		var tween = create_tween()
		tween.tween_property(energy_bar, "modulate:a", 1.0, 0.3)
		energy_bar.modulate.a = 0.0
		energy_bar_timer.start()  # Hide after 2s from start
		# Pulse effect while active
		_start_pulse()

func _start_pulse() -> void:
	if not is_instance_valid(energy_bar):
		return
	var tween = create_tween()
	tween.set_loops()
	tween.tween_property(energy_bar, "modulate:a", 0.7, 0.4)
	tween.tween_property(energy_bar, "modulate:a", 1.0, 0.4)

func _on_casting_ended() -> void:
	pass  # Timer handles hiding on its own

func _on_energy_bar_timer_timeout() -> void:
	if energy_bar:
		# Fade out animation
		var tween = create_tween()
		tween.tween_property(energy_bar, "modulate:a", 0.0, 0.3)
		await tween.finished
		if is_instance_valid(energy_bar):
			energy_bar.visible = false

func _update_energy_bar_visual(current: int) -> void:
	if not energy_fill_rect:
		return
	var percent := float(current) / float(GameState.max_energy)
	percent = clamp(percent, 0.0, 1.0)
	# Use explicit positioning for top-down drain
	var bar_height := 76.0
	var bar_width := 14.0
	energy_fill_rect.size.y = bar_height * percent
	energy_fill_rect.position.y = bar_height - (bar_height * percent) + 2.0  # +2 for margin
	energy_fill_rect.size.x = bar_width
	# Color based on level
	var new_color: Color
	if percent > 0.6:
		new_color = Color(0.2, 0.9, 0.45, 1.0)
	elif percent > 0.3:
		new_color = Color(0.95, 0.7, 0.2, 1.0)
	else:
		new_color = Color(0.95, 0.2, 0.2, 1.0)
	energy_fill_rect.color = new_color

func _on_energy_changed(current: int) -> void:
	_update_energy_bar_visual(current)
