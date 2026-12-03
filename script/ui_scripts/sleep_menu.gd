extends Node2D

var player_in_range: CharacterBody2D = null
var is_sleeping := false

@onready var interaction_area: Area2D = get_node_or_null("InteractionArea")
@onready var sleep_label = get_node_or_null("InteractionArea/CollisionShape2D/SleepLabel")

const SLEEP_MENU_SCENE = preload("res://scenes/ui/sleep_menu.tscn")
var sleep_menu: CanvasLayer = null

func _ready() -> void:
	if interaction_area == null:
		push_warning("SleepZone is missing child Area2D named 'InteractionArea'.")
		return

	interaction_area.body_entered.connect(_on_interaction_area_body_entered)
	interaction_area.body_exited.connect(_on_interaction_area_body_exited)

func _open_sleep_menu() -> void:
	if sleep_menu == null:
		sleep_menu = SLEEP_MENU_SCENE.instantiate()
		add_child(sleep_menu)
	
func _process(delta: float):
	if Input.is_action_just_pressed("interact") and player_in_range != null:
		_open_sleep_menu()

func _on_interaction_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player") or body.name.to_lower() == "fisherman":
		player_in_range = body as CharacterBody2D
		if sleep_label and not is_sleeping:
			sleep_label.visible = true
		print("Press E to sleep")

func _on_interaction_area_body_exited(body: Node2D) -> void:
	if body == player_in_range:
		player_in_range = null
		if sleep_label:
			sleep_label.visible = false
