extends Control

@onready var energy_fill: ProgressBar = $EnergyFill

signal energy_depleted
signal energy_restored

var depletion_rate: float = 2.0  # Energy points per second during casting
var is_casting := false
var fade_timer: float = 0.0
var is_fading := false

func _ready():
	# Initialize the energy bar
	update_energy_display(GameState.current_energy)
	
	# Connect to GameState signals
	GameState.energy_changed.connect(_on_energy_changed)
	GameState.casting_started.connect(_on_casting_started)
	GameState.casting_ended.connect(_on_casting_ended)
	
	print("[EnergyBar] Initialized and connected to GameState")
	print("[EnergyBar] Position: %s, Size: %s" % [position, size])
	print("[EnergyBar] Visible: %s" % visible)
	print("[EnergyBar] Z-index: %s" % z_index)
	
	# Ensure we're visible
	visible = true
	modulate.a = 1.0

func _process(delta):
	# Handle fading effect after casting
	if is_fading:
		fade_timer += delta
		var alpha = 1.0 - (fade_timer / 1.5)  # Fade out over 1.5 seconds
		if alpha <= 0:
			alpha = 0
			is_fading = false
		energy_fill.modulate.a = alpha

func _on_energy_changed(new_energy: int):
	update_energy_display(new_energy)
	
	# Add visual feedback for energy changes
	if new_energy < 20:
		energy_fill.add_theme_color_override("fill", Color(0.95, 0.2, 0.2, 1))
	elif new_energy < 50:
		energy_fill.add_theme_color_override("fill", Color(0.95, 0.7, 0.2, 1))
	else:
		energy_fill.add_theme_color_override("fill", Color(0.2, 0.88, 0.45, 1))

func update_energy_display(energy: int):
	energy_fill.max_value = float(GameState.max_energy)
	energy_fill.value = float(energy)
	
	# Stop fading when energy updates
	if is_fading:
		is_fading = false
		energy_fill.modulate.a = 1.0
		fade_timer = 0.0

func _on_casting_started():
	print("[EnergyBar] Casting started")
	is_casting = true
	
	# Start depletion animation with tween
	var tween = create_tween()
	tween.tween_method(_update_casting_visual, 0.0, 1.0, 0.3)
	
	# Add glow effect
	var glow_tween = create_tween()
	glow_tween.tween_property(self, "modulate:a", 1.0, 0.1)
	glow_tween.tween_property(self, "modulate:a", 0.7, 0.1)

func _on_casting_ended():
	print("[EnergyBar] Casting ended")
	is_casting = false
	
	# Start fade effect after a short delay
	var tween = create_tween()
	tween.tween_interval(0.3)
	tween.tween_callback(_start_fade)

func _update_casting_visual(t: float):
	# Smoothly decrease the bar visual during casting
	var current_val = energy_fill.value
	var target_val = max(0.0, current_val - depletion_rate * t * 10)
	energy_fill.value = target_val

func _start_fade():
	print("[EnergyBar] Starting fade effect")
	is_fading = true
	fade_timer = 0.0