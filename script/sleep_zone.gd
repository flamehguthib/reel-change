extends CanvasLayer

func _ready() -> void:
	pass
	
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ESC"):
		get_viewport().set_input_as_handled()
		exit()
		
func _perform_sleep() -> void:
	# Get ledger from GameState (returns dictionary for new DaySummaryUI)
	var ledger: Dictionary = GameState.sleep_until_morning()
	print("Slept until morning.")

	# Show new receipt-style Day Summary
	var summary_scene = load("res://scenes/ui/DaySummaryUI.tscn")
	if summary_scene and GameState.current_day < GameState.max_days:
		get_tree().paused = false
		var summary_instance = summary_scene.instantiate()
		get_tree().root.add_child(summary_instance)
		summary_instance.show_summary(ledger)
		# Wait for the user to click "NEXT DAY >>"
		await summary_instance.next_day_pressed
		exit()
		
	else:
		GameState.advance_day()
		exit()

func _on_btn_one_cycle_pressed() -> void:
	if not GameState.get_time_of_day().to_lower() == "night":
		GameState.current_energy = mini(GameState.max_energy, GameState.current_energy + 35)
		Transition_Manager.transition_to_cutscene()
		GameState.update_time()
		exit()
func exit():
	queue_free()

func _on_btn_next_day_pressed() -> void:
	_perform_sleep()
	exit()
	
func _on_exit_pressed() -> void:
	exit()
	
