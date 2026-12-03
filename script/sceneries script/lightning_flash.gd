extends ColorRect

@export_group("Timing Settings")
@export var min_wait_time: float = 2.0        ## Minimum seconds between strikes
@export var max_wait_time: float = 7.0        ## Maximum seconds between strikes
@export var flash_fade_duration: float = 0.2  ## Seconds it takes for a flash to fade out

@export_group("Double Flash (Flicker)")
@export var double_strike_chance: float = 0.45 ## 45% chance to hit a second quick flicker

var _wait_timer: float = 0.0
var _flash_timer: float = 0.0
var _peak_opacity: float = 0.0
var _pending_double_flash: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	color.a = 0.0
	_wait_timer = randf_range(min_wait_time, max_wait_time)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		# Clear any active flash and cancel pending double flashes the instant pause opens
		color.a = 0.0
		_flash_timer = 0.0
		_pending_double_flash = false
		_wait_timer = randf_range(min_wait_time, max_wait_time)

func _process(delta: float) -> void:
	# Quadratic ease-out fade (stops automatically when paused)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		var progress: float = 1.0 - (_flash_timer / flash_fade_duration)
		color.a = _peak_opacity * pow(1.0 - progress, 2.0)

	# Countdown to next strike (stops automatically when paused)
	_wait_timer -= delta
	if _wait_timer <= 0.0:
		if _pending_double_flash:
			_trigger_flash(randf_range(0.3, 0.6))
			_pending_double_flash = false
			_wait_timer = randf_range(min_wait_time, max_wait_time)
		else:
			_trigger_flash(randf_range(0.7, 1.0))
			play_thunder_delayed()
			if randf() < double_strike_chance:
				_pending_double_flash = true
				_wait_timer = randf_range(0.05, 0.12)
			else:
				_wait_timer = randf_range(min_wait_time, max_wait_time)

func _trigger_flash(peak_opacity: float) -> void:
	_peak_opacity = peak_opacity
	_flash_timer = flash_fade_duration
	color.a = peak_opacity

func play_thunder_delayed() -> void:
	await get_tree().create_timer(3.0, false).timeout

	# Only play thunder if the weather is still stormy
	if is_inside_tree() and GameState.weather == "Storm":
		SoundManager.play_sfx("thunder")
