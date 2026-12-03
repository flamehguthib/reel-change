extends ColorRect


@onready var dialogue_text: RichTextLabel = $DialogueText
@onready var continue_prompt: Label = $ContinuePrompt
@onready var fade_overlay: ColorRect = get_parent().get_node("FadeOverlay") as ColorRect
@onready var dialogue_voice: AudioStreamPlayer = $DialogueVoice

const MAIN_SCENE_PATH = "res://scenes/location/main_scene.tscn"

var main_scene: PackedScene
var scene_loading := false

var ending := false

var daily_dialogues: Dictionary = {
	1: [
		"Panibagong araw, panibagong pagkakataong kumita.",
		"Naku! Muntik ko nang makalimutan!",
		"[color=red]Pitong araw[/color] na lang bago ang [color=red]graduation[/color] ng anak ko!",
		"Sa pagkakataong ito, kailangan kong bilhan siya ng regalo. Nangako naman ako...",
		"Kailangan kong magmadali at makaipon ng [color=red]dalawang libo't limang daang piso[/color] para makabili ng magugustuhan niya.",
        "Pwede kong [color=yellow]ibenta ang mga huli ko[/color] sa [color=yellow]talipapa[/color] sa kaliwa ko."
	],

	2: [
		"Panibagong araw na naman. Kailangan kong magpatuloy sa paghahanapbuhay para sa [color=red]regalo[/color] ni Angela.",
		"Ay oo nga pala! Binigyan ako ng talipapa ng [color=yellow]listahan[/color] ng mga isdang kailangan kong ihatid.",
		"Kung matutupad ko ang mga kahilingan nila, maaari rin akong [color=yellow]kumita[/color] ng dagdag na pera.",
		"Kailangan ko lang siguraduhing maibibigay ko ang mga isdang kailangan nila.",
    	"Sige, kailangan ko nang magsimula. Marami pa akong kailangang gawin."
	],

	3: [
		"Ikatlong araw na. Kailangan kong mas pagbutihin ang pangingisda.",
		"Sabi ni Aling Nena, may iba't ibang uri ng isda akong mahuhuli [color=red]depende sa oras[/color]!",
		"Kung tama ang pagkakaalala ko, may pagkakataon akong makahuli ng [color=red]Alimango[/color] tuwing gabi, pero bihira lang ito.",
        "Sana ay sapat ang maging huli ko ngayong araw."
	],

	4: [
		"[color=red]Apat na araw na lang[/color] bago ang graduation ni Angela.",
		"Kailangan kong sulitin ang bawat pagkakataong kumita.",
		"Kung may matira akong pera, baka may [color=yellow]mabili ako sa talipapa na makakatulong sa pangingisda[/color].",
        "Hindi pa ako pwedeng sumuko."
	],

	5: [
		"[color=red]Ikalimang araw na[/color]. Unti-unti nang nauubos ang oras ko.",
		"Kung may mga [color=yellow]natitira pang kahilingan[/color] sa listahan, makakatulong kung matatapos ko ang mga iyon.",
        "Bawat pisong maiipon ko ay mahalaga para sa regalo ni Angela."
	],

	6: [
		"[color=red]Dalawang araw na lang[/color] bago ang graduation ni Angela.",
		"Malapit na akong matapos, pero hindi pa ako pwedeng magpahinga.",
        "Kailangan kong gawin ang lahat ng makakaya ko habang may oras pa."
	],

	7: [
		"Ito na ang [color=red]huling araw[/color] bago ang graduation ni Angela.",
		"Ito na ang huling pagkakataon kong makaipon para sa regalo niya.",
		"Kailangan kong ibigay ang lahat ng makakaya ko ngayon.",
        "[color=red]Para sa anak ko, kakayanin ko ito[/color]."
	]
}

var dialogue_lines: Array = []
var current_line := 0
var typing := false

@export var typing_speed := 20.0

var character_timer := 0.0


func _ready() -> void:
	SoundManager.disable_weather_sounds()
	preload_main_scene()
	
	# Select dialogue based on the current day
	load_daily_dialogue()
	
	if GameState.current_day >= 8:
		finish_cutscene()
		return
	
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

func load_daily_dialogue() -> void:
	var day: int = GameState.current_day

	# Only play the opening cutscene during playable days
	if day >= 8:
		print("Final day reached. Skipping opening cutscene.")
		return

	if daily_dialogues.has(day):
		dialogue_lines = daily_dialogues[day]
	else:
		dialogue_lines = daily_dialogues[7]

	print("Opening cutscene: Day ", day)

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
	if current_line >= dialogue_lines.size():
		finish_cutscene()
	else:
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
