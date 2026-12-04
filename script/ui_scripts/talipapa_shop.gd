extends CanvasLayer

signal fish_sold(count: int, earned: int)
signal fuel_purchased(new_fuel: int)
signal bait_purchased(bait_type: String, new_count: int)
signal rod_upgraded(new_level: int, new_energy_cost: int)
signal shop_toggled(is_open: bool)

const FUEL_COST := 45
const HIPON_COST := 20
const HIPON_PACK := 5
const TAHONG_COST := 35
const TAHONG_PACK := 3
const ROD_UPGRADE_COST := 400
const MAX_ROD_LEVEL := 3

@onready var shop_panel: PanelContainer = %ShopPanel
@onready var stock_label: Label = %StockLabel
@onready var sell_all_button: Button = %SellAllButton
@onready var buy_fuel_button: Button = %BuyFuelButton
@onready var buy_hipon_button: Button = %BuyHiponButton
@onready var upgrade_rod_button: Button = %UpgradeRodButton
@onready var buy_tahong_button: Button = %BuyTahongButton
@onready var close_button: Button = %CloseButton
@onready var message_label: Label = %MessageLabel
@onready var money_label: Label = %MoneyLabel
@onready var fix_boat_button: Button = %FixBoatButton

var _msg_timer: SceneTreeTimer


func _ready() -> void:
	add_to_group("shop_open")
	hide()
	sell_all_button.pressed.connect(_on_sell_all_pressed)
	buy_fuel_button.pressed.connect(_on_buy_fuel_pressed)
	buy_hipon_button.pressed.connect(_on_buy_hipon_pressed)
	upgrade_rod_button.pressed.connect(_on_upgrade_rod_pressed)
	buy_tahong_button.pressed.connect(_on_buy_tahong_pressed)
	close_button.pressed.connect(close_shop)
	_wire_paper_line_effects()
	refresh_ui()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if visible:
		match event.keycode:
			KEY_ESCAPE:
				close_shop()
				get_viewport().set_input_as_handled()
			KEY_Q:
				_on_sell_all_pressed()
				get_viewport().set_input_as_handled()
			KEY_R:
				if not buy_fuel_button.disabled:
					_on_buy_fuel_pressed()
					get_viewport().set_input_as_handled()


func open_shop() -> void:
	refresh_ui()
	show()
	get_tree().paused = true
	shop_toggled.emit(true)

	# Subtle paper unfold pop-in
	shop_panel.scale = Vector2(0.95, 0.95)
	shop_panel.modulate.a = 0.0
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tween.tween_property(shop_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(shop_panel, "modulate:a", 1.0, 0.12)


func close_shop() -> void:
	hide()
	get_tree().paused = false
	shop_toggled.emit(false)


func is_open() -> bool:
	return visible


func get_cast_energy_cost() -> int:
	return max(1, 10 - (GameState.rod_level - 1) * 3)


func refresh_ui() -> void:
	stock_label.text = "Stock: %d fish (worth ₱%d)" % [
		GameState.get_fish_inventory_count(),
		GameState.get_fish_inventory_value()
	]
	money_label.text = "Money: ₱%d / ₱%d (Goal: Daughter's Graduation Gift 🎓)" % [
		GameState.current_money, GameState.money_goal
	]

	# 1. Sell All Fish
	if GameState.get_fish_inventory_count() > 0:
		sell_all_button.text = "Sell All Fish (Q)  [+₱%d]" % GameState.get_fish_inventory_value()
	else:
		sell_all_button.text = "Sell All Fish (Q)"

	# 2. Buy Fuel
	buy_fuel_button.text = "Buy Fuel (R): ₱%d for +1 gas [%d/%d]" % [
		GameState.gas_refuel_cost, GameState.current_gas, GameState.max_gas
	]
	buy_fuel_button.disabled = GameState.current_gas >= GameState.max_gas or not GameState.can_afford_refuel()

	# 3. Buy Paon Hipon
	buy_hipon_button.text = "Buy Paon Hipon (₱%d for %dx) - Increases catch chance by 20%%!" % [
		GameState.HIPON_BAIT_COST, HIPON_PACK
	]
	buy_hipon_button.disabled = not GameState.can_afford_paon_hipon()

	# 4. Upgrade Rod
	if GameState.rod_level >= MAX_ROD_LEVEL:
		upgrade_rod_button.text = "Upgrade Rod: MAXED [Lv %d/%d]" % [
			GameState.rod_level, MAX_ROD_LEVEL
		]
		upgrade_rod_button.disabled = true
	else:
		upgrade_rod_button.text = "Upgrade Rod: ₱%d - Reduces fishing energy cost by 2 per level [Lv %d/%d]" % [
			ROD_UPGRADE_COST, GameState.rod_level, MAX_ROD_LEVEL
		]
		upgrade_rod_button.disabled = GameState.rod_level >= MAX_ROD_LEVEL or GameState.current_money < ROD_UPGRADE_COST

	# 5. Buy Paon Tahong
	buy_tahong_button.text = "Buy Paon Tahong (₱%d for %dx) - Increases catch chance by 4a0%%!" % [
		TAHONG_COST, TAHONG_PACK
	]
	buy_tahong_button.disabled = not GameState.can_afford_paon_tahong()
	
	# 6. Upgrade Boat
	fix_boat_button.text = "Fix Boat: ₱300 - Reduces the breakdown chance by 50%"
	fix_boat_button.disabled = GameState.boat_upgrade_bought == true
	

func _on_sell_all_pressed() -> void:
	var sold_count: int = GameState.get_fish_inventory_count()
	if sold_count > 0:
		fish_sold.emit(sold_count, GameState.get_fish_inventory_value())
		GameState.sell_all_fish()
		_show_message("Sold %d fish!" % sold_count)
	else:
		_show_message("No fish in stock.")
	refresh_ui()


func _on_buy_fuel_pressed() -> void:
	if GameState.buy_gas():
		fuel_purchased.emit(GameState.current_gas)
		_show_message("Bought +1 gas! Fuel: [%d/%d]" % [GameState.current_gas, GameState.max_gas])
	else:
		_show_message("Not enough money or tank is full!")
	refresh_ui()


func _on_buy_hipon_pressed() -> void:
	if GameState.buy_paon_hipon():
		bait_purchased.emit("Paon Hipon", GameState.hipon_bait_count)
		_show_message("Bought %dx Paon Hipon (₱%d)!" % [HIPON_PACK, GameState.HIPON_BAIT_COST])
	else:
		_show_message("Not enough money for Paon Hipon (₱%d)!" % GameState.HIPON_BAIT_COST)
	refresh_ui()


func _on_upgrade_rod_pressed() -> void:
	if GameState.upgrade_rod():
		rod_upgraded.emit(GameState.rod_level, GameState.get_rod_energy_cost())
		_show_message("Rod upgraded to Lv %d! Cast energy: %d" % [GameState.rod_level, GameState.get_rod_energy_cost()])
	else:
		_show_message("Can't upgrade rod (max level or not enough money)!")
	refresh_ui()


func _on_buy_tahong_pressed() -> void:
	if GameState.buy_paon_tahong():
		bait_purchased.emit("Paon Tahong", GameState.tahong_bait_count)
		_show_message("Bought %dx Paon Tahong (₱%d)!" % [TAHONG_PACK, GameState.TAHONG_BAIT_COST])
	else:
		_show_message("Not enough money for Paon Tahong (₱%d)!" % GameState.TAHONG_BAIT_COST)
	refresh_ui()


func _show_message(text: String) -> void:
	message_label.text = text
	var timer := get_tree().create_timer(2.0, true)
	_msg_timer = timer
	await timer.timeout
	if _msg_timer == timer:
		message_label.text = ""


func _wire_paper_line_effects() -> void:
	for btn: Button in [sell_all_button, buy_fuel_button, buy_hipon_button, upgrade_rod_button, buy_tahong_button]:
		btn.mouse_entered.connect(func() -> void:
			if not btn.disabled and not btn.text.begins_with("→ "):
				btn.text = "→ " + btn.text
		)
		btn.mouse_exited.connect(func() -> void:
			if btn.text.begins_with("→ "):
				btn.text = btn.text.substr(2)
		)


func _on_fix_boat_button_pressed() -> void:
	if GameState.fix_boat():
		_show_message("Fixed boat for ₱300!")
	else:
		_show_message("Not enough money to fix boat (₱300)!")
	refresh_ui()
