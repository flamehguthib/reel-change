extends AnimatedSprite2D

var previous_weather: String = ""

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	previous_weather = ""
	SoundManager.enable_weather_sounds()
	update_weather_sounds()
	
	$Rain_Dim.hide()
	$Storm_Dim.hide()
	$LightningFlash.hide()
	$LightningFlash.set_process(false)
	update_weather_visuals()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if GameState.TIME_PERIOD.Morning == GameState.current_time_index:
		play("morning")
		$Dim_Effect.visible = false
	elif GameState.TIME_PERIOD.Afternoon == GameState.current_time_index:
		play("afternoon")
		$Dim_Effect.visible = false
	elif GameState.TIME_PERIOD.Night == GameState.current_time_index:
		play("night")
		$Dim_Effect.visible = true 
	update_weather_visuals()
	update_weather_sounds()
		
		
func update_weather_visuals(): 
		if GameState.weather == "Rain":
			$Rain_Dim.visible = true
			$Storm_Dim.visible = false
			$LightningFlash.visible = false
			$LightningFlash.set_process(false)
		elif GameState.weather == "Storm":
			$Storm_Dim.visible = true
			$Rain_Dim.visible = false
			$LightningFlash.visible = (GameState.weather == "Storm")
			$LightningFlash.set_process(GameState.weather == "Storm")
		elif GameState.weather == "Cloudy" or GameState.weather == "Sunny":	
			$Rain_Dim.visible = false
			$Storm_Dim.visible = false
			$LightningFlash.visible = false
			$LightningFlash.set_process(false)
			


func update_weather_sounds() -> void:
	if not SoundManager.weather_sounds_enabled:
		return
	
	# Don't restart the sound if the weather hasn't changed
	if previous_weather == GameState.weather:
		return

	previous_weather = GameState.weather

	# Stop previous weather sounds
	SoundManager.stop_sfx("rain")
	SoundManager.stop_sfx("storm")

	# Play the appropriate sound
	if GameState.weather == "Rain":
		SoundManager.play_sfx("rain")

	elif GameState.weather == "Storm":
		SoundManager.play_sfx("storm")
