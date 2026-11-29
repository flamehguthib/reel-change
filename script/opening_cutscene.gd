extends ColorRect

@onready var dialogue_text: RichTextLabel = $DialogueText
@onready var continue_prompt: Label = $ContinuePrompt
@onready var fade_overlay: ColorRect = get_parent().get_node("FadeOverlay") as ColorRect
@onready var dialogue_voice: AudioStreamPlayer = $DialogueVoice

const MAIN_SCENE_PATH = "res://scenes/location/main_scene.tscn"

var main_scene: PackedScene
var scene_loading := false

var ending := false

var dialogue_lines = [
	"Panibagong araw, panibagong pagkakataong kumita.",
	"Naku! Muntik ko nang makalimutan!",
	"[color=red]Pitong araw[/color] na lang bago ang [color=red]graduation[/color] ng anak ko!",
	"Sa pagkakataong ito, kailangan kong bilhan siya ng regalo. Nangako naman ako...",
	"Kailangan kong magmadali at makaipon ng [color=red]dalawang libo't limang daang piso[/color] para makabili ng magugustuhan niya.",
    "Pwede kong [color=yellow]ibenta ang mga huli ko[/color] sa [color=yellow]talipapa[/color] sa kaliwa ko."
]

var current_line := 0
var typing := false

@export var typing_speed := 20.0

var character_timer := 0.0


func _ready() -> void:
	preload_main_scene()
	dialogue_voice.finished.connect(_on_dialogue_voice_finished)
	
	# Start with a completely black screen
	fade_overlay.modulate.a = 1.0

	# Fade into the opening cutscene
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
				show_dialogue()
			else:
				finish_cutscene()


func show_dialogue() -> void:
	dialogue_text.text = dialogue_lines[current_line]
	dialogue_text.visible_characters = 0

	# Keep the narration left-aligned
	dialogue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	character_timer = 0.0
	typing = true

	dialogue_voice.play()

	continue_prompt.show()
	continue_prompt.hide()


func finish_cutscene() -> void:
	if ending:
		return

	ending = true
	continue_prompt.hide()

	# Fade to black
	var tween = create_tween()
	tween.tween_property(fade_overlay, "modulate:a", 1.0, 2.0)
	await tween.finished

	# Wait until the main scene finishes loading
	if scene_loading:
		var progress = []

		while true:
			var status = ResourceLoader.load_threaded_get_status(
				MAIN_SCENE_PATH,
				progress
			)

			if status == ResourceLoader.THREAD_LOAD_LOADED:
				break

			if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				print("Failed to preload main scene.")
				get_tree().change_scene_to_file(MAIN_SCENE_PATH)
				return

			await get_tree().process_frame

		# Retrieve the already-loaded scene
		main_scene = ResourceLoader.load_threaded_get(MAIN_SCENE_PATH)

		if main_scene != null:
			get_tree().change_scene_to_packed(main_scene)
		else:
			print("Could not retrieve preloaded main scene.")
			get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	else:
		# Fallback if preloading failed to start
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _on_dialogue_voice_finished() -> void:
	if typing:
		dialogue_voice.play()


func preload_main_scene() -> void:
	scene_loading = true

	var error = ResourceLoader.load_threaded_request(MAIN_SCENE_PATH)

	if error != OK:
		print("Failed to start loading main scene: ", error)
		scene_loading = false
