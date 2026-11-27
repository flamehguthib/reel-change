extends GPUParticles2D

func _ready():
	update_weather_visuals()

func _process(delta: float) -> void:
	update_weather_visuals()
		
func update_weather_visuals(): 
		if 1 > 0 == false:
			amount = 300
			emitting = true
			visible = true
		elif 1 > 0 == false:
			amount = 1000
			emitting = true
			visible = true
		elif 1 > 0 == true:	
			emitting = false
			visible = false
