extends Control

## Vertical Casting Energy Bar for Fishing Game
## Shows energy drain during casting with color transitions

# ============================================================
# EXPORTED CONFIGURATION
# ============================================================
@export_group("Energy Settings")
@export var max_energy: float = 100.0
@export var drain_rate: float = 20.0  # Energy lost per second while casting
@export var regen_rate: float = 15.0  # Energy regained per second when not casting
@export var flicker_duration: float = 0.8  # Duration of depletion warning flash

@export_group("Visual Settings")
@export var bar_position_offset: Vector2 = Vector2(45, -50)  # Position relative to player
@export var bar_width: float = 24.0
@export var bar_height: float = 80.0

# Color transition points
@export var green_threshold: float = 0.7   # Above 70% = green
@export var yellow_threshold: float = 0.4  # Between 40-70% = yellow
# Below 40% = orange/red

# ============================================================
# SIGNALS
# ============================================================
signal energy_depleted  # Emitted when energy reaches 0
signal casting_started   # Emitted when casting begins
signal casting_ended     # Emitted when casting ends

# ============================================================
# STATE
# ============================================================
var current_energy: float = 100.0
var is_casting: bool = false
var is_flickering: bool = false
var flicker_timer: float = 0.0
var _base_color: Color
var _progress_bar: ProgressBar
var _background_rect: ColorRect
var _tween: Tween

func _ready() -> void:
	_setup_visuals()
	current_energy = max_energy
	_update_visual()
	
	# Connect to GameState (autoloaded global singleton)
	GameState.casting_started.connect(_on_game_state_casting_started)
	GameState.casting_ended.connect(_on_game_state_casting_ended)
	GameState.energy_changed.connect(_on_energy_changed)
	print("[EnergyBarV2] Connected to GameState signals")

func _process(delta: float) -> void:
	if is_casting and !is_flickering:
		# Drain energy while casting
		current_energy -= drain_rate * delta
		if current_energy <= 0:
			current_energy = 0
			_on_energy_depleted()
		_update_visual()
	elif !is_casting and current_energy < max_energy and !is_flickering:
		# Regenerate energy when not casting
		current_energy += regen_rate * delta
		if current_energy >= max_energy:
			current_energy = max_energy
		_update_visual()
	
	# Handle flicker effect
	if is_flickering:
		flicker_timer += delta
		var flicker_phase = sin(flicker_timer * 20.0)  # Rapid on/off
		modulate.a = 0.5 + flicker_phase * 0.5
		if flicker_timer >= flicker_duration:
			_stop_flickering()

# ============================================================
# PUBLIC METHODS
# ============================================================
func start_casting() -> void:
	if is_casting or is_flickering:
		return
	
	is_casting = true
	visible = true
	position = bar_position_offset
	emit_signal("casting_started")
	_update_visual()

func stop_casting() -> void:
	if !is_casting:
		return
	
	is_casting = false
	# Start fade out after brief delay
	_start_stop_casting_sequence()

func reset_energy() -> void:
	current_energy = max_energy
	_update_visual()

func _start_stop_casting_sequence() -> void:
	# Fade out and hide after casting stops
	if _tween:
		_tween.kill()
	
	_tween = create_tween()
	_tween.tween_interval(0.3)  # Brief pause before fade
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_tween.tween_callback(func() -> void: visible = false)

func _stop_flickering() -> void:
	is_flickering = false
	flicker_timer = 0.0
	modulate = Color.WHITE
	stop_casting()

# ============================================================
# INTERNAL: Visual Setup & Updates
# ============================================================
func _setup_visuals() -> void:
	size = Vector2(bar_width, bar_height)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = bar_width
	offset_bottom = bar_height
	
	# Create background rectangle (dark placeholder)
	_background_rect = ColorRect.new()
	_background_rect.name = "Background"
	_background_rect.anchor_left = 0.0
	_background_rect.anchor_top = 0.0
	_background_rect.anchor_right = 1.0
	_background_rect.anchor_bottom = 1.0
	_background_rect.position = Vector2(2, 2)
	_background_rect.size = Vector2(bar_width - 4, bar_height - 4)
	_background_rect.color = Color(0.15, 0.15, 0.2, 0.9)  # Dark background
	add_child(_background_rect)
	
	# Create progress bar
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "EnergyFill"
	_progress_bar.anchor_left = 0.0
	_progress_bar.anchor_top = 0.0
	_progress_bar.anchor_right = 1.0
	_progress_bar.anchor_bottom = 1.0
	_progress_bar.position = Vector2(3, 3)
	_progress_bar.size = Vector2(bar_width - 6, bar_height - 6)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = max_energy
	_progress_bar.value = max_energy
	_progress_bar.show_percentage = false
	# Note: Vertical fill direction is handled by layout - no explicit mode needed in Godot 4
	_progress_bar.flip_h = false
	_progress_bar.flip_v = false
	add_child(_progress_bar)
	
	# Style the progress bar for pixel-art look
	_setup_pixel_art_style()
	
	# Store base color for later use
	_base_color = Color(0.2, 0.9, 0.45, 1.0)  # Green start
	
	# Initial state
	visible = false
	modulate.a = 1.0

func _setup_pixel_art_style() -> void:
	# Create sharp, non-anti-aliased style boxes
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.05, 0.05, 0.1, 0.95)
	bg_style.border_width_left = 2
	bg_style.border_width_top = 2
	bg_style.border_width_right = 2
	bg_style.border_width_bottom = 2
	bg_style.border_color = Color(0.75, 0.58, 0.28, 1.0)  # Gold border
	bg_style.corner_radius_top_left = 2
	bg_style.corner_radius_top_right = 2
	bg_style.corner_radius_bottom_right = 2
	bg_style.corner_radius_bottom_left = 2
	
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = _base_color
	fill_style.border_width_left = 1
	fill_style.border_width_top = 1
	fill_style.border_width_right = 1
	fill_style.border_width_bottom = 1
	fill_style.border_color = Color(1.0, 1.0, 1.0, 0.3)
	fill_style.corner_radius_top_left = 1
	fill_style.corner_radius_top_right = 1
	fill_style.corner_radius_bottom_right = 1
	fill_style.corner_radius_bottom_left = 1
	
	_progress_bar.add_theme_stylebox_override("bg", bg_style)
	_progress_bar.add_theme_stylebox_override("fill", fill_style)

func _update_visual() -> void:
	if _progress_bar == null:
		return
	
	# Update progress value
	_progress_bar.value = current_energy
	
	# Update fill color based on energy level (color transition feature)
	_update_fill_color()

func _update_fill_color() -> void:
	var energy_percent: float = current_energy / max_energy
	var new_color: Color
	
	if energy_percent > green_threshold:
		# High energy: Green
		new_color = Color(0.2, 0.9, 0.45, 1.0)
	elif energy_percent > yellow_threshold:
		# Medium energy: Yellow/Orange
		var t: float = (energy_percent - yellow_threshold) / (green_threshold - yellow_threshold)
		var start_col := Color(0.95, 0.7, 0.2, 1.0)
		var end_col := Color(0.2, 0.9, 0.45, 1.0)
		new_color = start_col.lerp(end_col, t)
	else:
		# Low energy: Red
		var t: float = energy_percent / yellow_threshold
		var start_col := Color(0.95, 0.2, 0.2, 1.0)
		var end_col := Color(0.95, 0.7, 0.2, 1.0)
		new_color = start_col.lerp(end_col, t)
	
	if _progress_bar != null:
		var fill_style := _progress_bar.get_theme_stylebox("fill")
		if fill_style is StyleBoxFlat:
			fill_style.bg_color = new_color

# ============================================================
# INTERNAL: Event Handlers
# ============================================================
func _on_energy_depleted() -> void:
	is_casting = false
	is_flickering = true
	flicker_timer = 0.0
	emit_signal("energy_depleted")
	
	# Flash red during flicker
	var flicker_style := _progress_bar.get_theme_stylebox("fill")
	if flicker_style is StyleBoxFlat:
		_base_color = Color(0.95, 0.2, 0.2, 1.0)  # Red for depletion

func _on_game_state_casting_started() -> void:
	start_casting()

func _on_game_state_casting_ended() -> void:
	stop_casting()

func _on_energy_changed(new_energy: int) -> void:
	# This handles external energy changes
	pass
