extends ColorRect

@onready var dialogue_text: RichTextLabel = $DialogueText
@onready var continue_prompt: Label = $ContinuePrompt
@onready var fade_overlay: ColorRect = get_parent().get_node("FadeOverlay") as ColorRect
@onready var dialogue_voice: AudioStreamPlayer = $DialogueVoice
@onready var daughter: Sprite2D = get_parent().get_node("daughter")
@onready var camera: Camera2D = get_parent().get_node("Camera2D")
@onready var fisherman: AnimatedSprite2D = get_parent().get_node("fisherman")

var ending := false

var dialogue_lines = [
	{"speaker": "fisherman", "text": "Angela... Nandito na ako."},
	{"speaker": "daughter", "text": "'Pa! Nakauwi ka na! Kumusta po ang pangingisda?"},
	{"speaker": "fisherman", "text": "Anak... Pasensya ka na."},
	{"speaker": "fisherman", "text": "Hindi ko naabot ang perang kailangan para sa regalo mo."},
	{"speaker": "daughter", "text": "Ah... ganoon po ba?"},
	{"speaker": "fisherman", "text": "Pasensya ka na talaga, anak. Nangako pa naman ako sa'yo..."},
	{"speaker": "daughter", "text": "..."},
	{"speaker": "daughter", "text": "Ayos lang po, 'Pa."},
	{"speaker": "daughter", "text": "Naiintindihan ko naman po."},
	{"speaker": "daughter", "text": "Ang importante, nakauwi kayo nang ligtas."},
	{"speaker": "fisherman", "text": "Salamat, anak..."},
	{"speaker": "thought", "text": "[i](Patawad, Angela. Sinubukan ko talaga...)[/i]"},
	{"speaker": "thought", "text": "[i](Sana makabawi ako sa'yo sa susunod.)[/i]"}
]

var current_line := 0
var typing := false

@export var typing_speed := 20.0

var character_timer := 0.0

func _ready() -> void:
	SoundManager.disable_weather_sounds()
	dialogue_voice.finished.connect(_on_dialogue_voice_finished)
	
	# Start with a completely black screen
	fade_overlay.modulate.a = 1.0

	# Fade from black to the victory cutscene
	var tween = create_tween()
	tween.tween_property(
		fade_overlay,
		"modulate:a",
		0.0,
		2.0
	)

	await tween.finished

	continue_prompt.hide()
	show_dialogue()

func show_dialogue() -> void:
	var line = dialogue_lines[current_line]

	dialogue_text.text = line["text"]
	dialogue_text.visible_characters = 0

	# Position dialogue according to the speaker
	if line["speaker"] == "fisherman":
		dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	elif line["speaker"] == "daughter":
		dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	
	elif line["speaker"] == "thought":
		dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	character_timer = 0.0
	typing = true
	
	dialogue_voice.play()

	continue_prompt.show()
	continue_prompt.hide()

func _on_dialogue_voice_finished() -> void:
	if typing:
		dialogue_voice.play()

func _process(delta: float) -> void:
	if typing:
		character_timer += delta

		var characters_to_show := int(character_timer * typing_speed)
		dialogue_text.visible_characters = characters_to_show

		if dialogue_text.visible_characters >= dialogue_text.get_total_character_count():
			typing = false
			dialogue_voice.stop()
			continue_prompt.show()


func _input(event: InputEvent) -> void:
	if ending:
		return

	if event.is_action_pressed("ui_accept") and not event.is_echo():
		if typing:
			# Immediately reveal the entire current line
			dialogue_text.visible_characters = -1
			typing = false
			dialogue_voice.stop()
			continue_prompt.show()

		else:
			# Move to the next dialogue line
			current_line += 1

			if current_line < dialogue_lines.size():

				if current_line == 11:
					await start_thought_scene()
				
				show_dialogue()

			else:
				finish_dialogue()

func finish_dialogue() -> void:
	if ending:
		return

	ending = true
	continue_prompt.hide()

	# Fade the entire screen to black
	var tween = create_tween()
	tween.tween_property(
		fade_overlay,
		"modulate:a",
		1.0,
		2.0
	)

	await tween.finished

	var error = get_tree().change_scene_to_file(
		"res://scenes/ui/credits.tscn"
	)

	if error != OK:
		print("Failed to load credits scene: ", error)

func start_thought_scene() -> void:
	# Fade out Angela
	var daughter_tween = create_tween()
	daughter_tween.tween_property(
		daughter,
		"modulate:a",
		0.0,
		1.5
	)
	await daughter_tween.finished

	# Darken ONLY the background and zoom in.
	var thought_tween = create_tween()
	thought_tween.set_parallel(true)

	thought_tween.tween_property(
		get_parent().get_node("Background"),
		"modulate",
		Color(0.0, 0.0, 0.0, 1.0),
		1.5
	)

	thought_tween.tween_property(
		camera,
		"zoom",
		Vector2(1.4, 1.4),
		1.5
	)
	
	await thought_tween.finished
