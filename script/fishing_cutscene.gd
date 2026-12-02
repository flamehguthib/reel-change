extends Node2D

@onready var anim_player = $AnimationPlayer
@onready var fisherman = %Fisherman

func _ready() -> void:
	# Start the sequence
	anim_player.play("cutscene_sequence")
	anim_player.animation_finished.connect(_on_cutscene_finished)

func _on_cutscene_finished(anim_name: String) -> void:
	if anim_name == "cutscene_sequence":
		# Trigger the fishing minigame
		get_tree().change_scene_to_file("res://scenes/minigames/boat_minigame.tscn")
