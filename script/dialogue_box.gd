extends ColorRect

@onready var dialogue_text: RichTextLabel = $DialogueText
@onready var continue_prompt: Label = $ContinuePrompt
@onready var fade_overlay: ColorRect = get_parent().get_node("FadeOverlay") as ColorRect
@onready var gift_image: TextureRect = get_parent().get_node("GiftImage") as TextureRect
@onready var dialogue_voice: AudioStreamPlayer = $DialogueVoice
@onready var daughter: Sprite2D = get_parent().get_node("daughter")
@onready var camera: Camera2D = get_parent().get_node("Camera2D")
@onready var fisherman: AnimatedSprite2D = get_parent().get_node("fisherman")


var ending := false
var showing_gift := false

var dialogue_lines = [
	{
		"speaker": "fisherman",
		"text": "Angela! Nandito na ako!"

	},
	{
		"speaker": "daughter",
		"text": "'Pa! Nakauwi ka na!"
	},
	{
		"speaker": "fisherman",
		"text": "Siyempre naman! Hindi ko makakalimutan ang espesyal na araw mo!"
	},
	{
		"speaker": "daughter",
		"text": "May dala po ba kayo para sa akin?"
	},
	{
		"speaker": "fisherman",
		"text": "Meron, anak. Para sa'yo ito. Congratulations!"
	},
	{
		"speaker": "daughter",
		"text": "Salamat, 'Pa! Gustong-gusto ko po! Love you!"
	},
	{
		"speaker": "thought", 
		"text": "[i](Buti na lang, nagsikap ako para mabili ang regalong ito para sa kanya.)[/i]"
	}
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
	gift_image.hide()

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
	if ending or showing_gift:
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
	

			if current_line < dialogue_lines.size():
				current_line += 1
				if current_line == 5:
					await show_gift()

				if current_line == 6:
					await start_thought_scene()

				show_dialogue()

			else:
				finish_dialogue()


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


func show_gift() -> void:
	await darken_for_gift()
	showing_gift = true
	typing = false
	continue_prompt.hide()

	# Hide the dialogue box during the gift reveal
	hide()

	# Reset both effects before starting
	gift_image.modulate.a = 0.0

	# Show the overlay and gift image
	gift_image.show()

	# Fade in the dark background and gift together
	var fade_in = create_tween()
	fade_in.set_parallel(true)

	fade_in.tween_property(
		gift_image,
		"modulate:a",
		1.0,
		0.5
	)

	await fade_in.finished

	# Keep the gift visible for a few seconds
	await get_tree().create_timer(1.5).timeout

	# Fade out the gift and dark overlay together
	var fade_out = create_tween()
	fade_out.set_parallel(true)

	fade_out.tween_property(
		gift_image,
		"modulate:a",
		0.0,
		0.5
	)

	await fade_out.finished

	# Hide the image and overlay
	gift_image.hide()

	await restore_gift_brightness()

	# Restore their original alpha values
	gift_image.modulate.a = 1.0

	# Resume the conversation
	showing_gift = false
	show()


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

func _on_dialogue_voice_finished() -> void:
	if typing:
		dialogue_voice.play()

func start_thought_scene() -> void:
	# Fade Angela out.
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
		Color(0.176, 0.176, 0.176, 1.0),
		1.5
	)

	thought_tween.tween_property(
		camera,
		"zoom",
		Vector2(1.4, 1.4),
		1.5
	)

	await thought_tween.finished

func darken_for_gift() -> void:
	var tween = create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		get_parent().get_node("Background"),
		"modulate",
		Color(0.25, 0.25, 0.25, 1.0),
		0.5
	)

	tween.tween_property(
		get_parent().get_node("fisherman"),
		"modulate",
		Color(0.25, 0.25, 0.25, 1.0),
		0.5
	)

	tween.tween_property(
		get_parent().get_node("daughter"),
		"modulate",
		Color(0.25, 0.25, 0.25, 1.0),
		0.5
	)

	await tween.finished

func restore_gift_brightness() -> void:
	var tween = create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		get_parent().get_node("Background"),
		"modulate",
		Color(0.634, 0.634, 0.634, 1.0),
		0.5
	)

	tween.tween_property(
		get_parent().get_node("fisherman"),
		"modulate",
		Color.WHITE,
		0.5
	)

	tween.tween_property(
		get_parent().get_node("daughter"),
		"modulate",
		Color(0.776, 0.776, 0.776, 1.0),
		0.5
	)

	await tween.finished
