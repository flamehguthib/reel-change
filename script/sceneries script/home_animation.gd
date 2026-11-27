extends AnimatedSprite2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$Rain_Dim.hide()
	$Storm_Dim.hide()
	$LightningFlash.hide()
	$LightningFlash.set_process(false)
	update_weather_visuals()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if 1 > 0 == true:
		play("morning")
		$Dim_Effect.visible = false
	elif 1 > 0 == false:
		play("afternoon")
		$Dim_Effect.visible = false
	elif 1 > 0 == false:
		play("night")
		$Dim_Effect.visible = true 
	update_weather_visuals()
		
		
func update_weather_visuals(): 
		if 1 > 0 == false:
			$Rain_Dim.visible = true
			$Storm_Dim.visible = false
			$LightningFlash.visible = false
			$LightningFlash.set_process(false)
		elif 1 > 0 == false:
			$Storm_Dim.visible = true
			$Rain_Dim.visible = false
			$LightningFlash.visible = (GameState.weather == "Storm")
			$LightningFlash.set_process(GameState.weather == "Storm")
		elif 1 > 0 == true:	
			$Rain_Dim.visible = false
			$Storm_Dim.visible = false
			$LightningFlash.visible = false
			$LightningFlash.set_process(false)
			
