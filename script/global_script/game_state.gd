extends Node

var boat_upgrade_bought = false
#signals
signal weather_change (new_weather: String)
#scene load
var next_scene_path: String = ""
# Game progression tracking
var current_day: int = 1
var max_energy: int = 100
var current_energy: int = 100
var max_gas: int = 3
var current_gas: int = 3
var current_money: int = 0
var money_goal: int = 2500 # Daughter's Graduation Gift & Family Debt Goal
var fish_inventory: Array = []  # Array of species ids
var debug_start_with_talipapa_test_state: bool = false

# Daily tracking for summary
var daily_earnings: int = 0
var daily_expenses: int = 0
var daily_family_expenses: int = 0
var daily_fishing_expenses: int = 0
var last_day_summary: Dictionary = {}

# New receipt-style ledger tracking
var daily_catches: Dictionary = {}          # {fish_name: {count: int, total: int}}
var daily_expense_breakdown: Dictionary = {} # {bait: int, refuel: int, dock_fee: int, family: int}

var daily_weather: String = "Sunny"

#Day Tracking System
enum TIME_PERIOD {Morning, Afternoon, Night}
var current_time_index: int = 0

const TIME_SEQUENCE: Array[TIME_PERIOD] = [
	TIME_PERIOD.Morning,
	TIME_PERIOD.Afternoon,
	TIME_PERIOD.Night
]

func get_current_period() -> TIME_PERIOD:
	return TIME_SEQUENCE[current_time_index]
	
# Daily family living expenses (food, rice, utilities)
var DAILY_FAMILY_EXPENSE: int = 20 + (10 * current_day)

# Filipino Paon (Bait) System
var active_bait: String = "kawil" # "kawil", "hipon", "tahong"
var hipon_bait_count: int = 0
var tahong_bait_count: int = 0
const HIPON_BAIT_COST: int = 20 # Pack of 5
const TAHONG_BAIT_COST: int = 35 # Pack of 3

# Carinderia Daily Contracts (Aling Nena's Order)
var active_contract: Dictionary = {}

# Energy system
var fishing_energy_cost: int = 10

# Gas system
var gas_cost_to_opensea: int = 1
var gas_refuel_cost: int = 45  # Coins per refuel purchase
var gas_refuel_amount: int = 1  # Gas units per refuel

# Game length
var max_days: int = 8

# Result tracking (survives reset so end screens can display it)
var final_money: int = 0
var total_caught: int = 0

# Shop / upgrades
var has_bait: bool = false
var rod_level: int = 1
var boat_level: int = 1
const BAIT_COST: int = 30
var ROD_UPGRADE_COST: int = 400
const BOAT_UPGRADE_COST: int = 600
const MAX_ROD_LEVEL: int = 3
const MAX_BOAT_LEVEL: int = 3
const FIX_BOAT_COST: int = 300

# Weather system
const WEATHER_CLEAR: String = "Clear"
const WEATHER_CLOUDY: String = "Cloudy"
const WEATHER_RAIN: String = "Rain"
const WEATHER_STORM: String = "Storm"
var weather: String = WEATHER_CLEAR
var weather_rolls: Array[String] = [
	WEATHER_CLOUDY, WEATHER_CLEAR, WEATHER_RAIN, WEATHER_CLEAR,
	WEATHER_CLOUDY, WEATHER_STORM, WEATHER_RAIN, WEATHER_CLEAR, 
	WEATHER_CLEAR, WEATHER_CLOUDY, WEATHER_CLEAR, WEATHER_CLOUDY
]
var break_chance = 0.10

# Filipino fish species
# Each species: name, min value, max value, rarity weight (higher = more common),
# and minigame difficulty tuning (bobber speed multiplier, target size, grace time)
const SPECIES: Array[Dictionary] = [
	{
		"id": "tilapia",
		"name": "Tilapia",
		"min_value": 25, "max_value": 70,
		"weight": 35,
		"speed": 0.9, "grace": 1.0,
		"texture": preload("res://assets/fish/tilapia.png"),
		"active_times": ["morning", "afternoon"],
		"min_kg": 0.25,
		"max_kg": 0.60,
	},
	{
		"id": "galunggong",
		"name": "Galunggong",
		"min_value": 70, "max_value": 110,
		"weight": 30,
		"speed": 0.95, "grace": 1,
		"texture": preload("res://assets/fish/galunggong.png"),
		"active_times": [],
		"min_kg": 0.15,
		"max_kg": 0.30,
	},
	{
		"id": "bangus",
		"name": "Bangus",
		"min_value": 48, "max_value": 65,
		"weight": 18,
		"speed": 0.8, "grace": 0.8,
		"texture": preload("res://assets/fish/bangus.png"),
		"active_times": ["morning", "afternoon"],
		"min_kg": 0.60,
		"max_kg": 1.20,
	},
	{
		"id": "alimango",
		"name": "Alimango",
		"min_value": 105, "max_value": 140,
		"weight": 5,
		"speed": 1.75, "grace": 0.30,
		"texture": preload("res://assets/fish/alimango.png"),
		"active_times": ["afternoon", "night"],
		"min_kg": 0.45,
		"max_kg": 1.10,
	},
	{
		"id": "lapulapu",
		"name": "Lapu-Lapu",
		"min_value": 145, "max_value": 185,
		"weight": 2,
		"speed": 2.0, "grace": 0.55,
		"texture": preload("res://assets/fish/lapulapu.png"),
		"active_times": ["night"],
		"min_kg": 2.00,
		"max_kg": 5.00,
	},
	{
		"id": "turingan",
		"name": "Turingan",
		"min_value": 70, "max_value": 90,
		"weight": 10,
		"speed": 1.3, "grace": 1,
		"texture": preload("res://assets/fish/turingan.png"),
		"active_times": ["morning", "afternoon"],
		"min_kg": 1.20,
		"max_kg": 2.80,
	}
]

# Weather affects both bite chance and the value of rarer catches
const WEATHER_BITE_MULTIPLIER: Dictionary = {
	WEATHER_CLEAR: 1.0,
	WEATHER_CLOUDY: 1.1,
	WEATHER_RAIN: 1.25,
	WEATHER_STORM: 1.5,
}

func _ready() -> void:
	# Initialize game state
	current_day = 1
	current_time_index = 0
	current_energy = max_energy
	current_gas = max_gas
	current_money = 0
	fish_inventory = [] # Start empty
	active_bait = "kawil"
	hipon_bait_count = 0
	tahong_bait_count = 0
	weather = WEATHER_CLEAR
	generate_daily_contract()
	_reset_daily_ledger()
	_init_task_sheet_state()
	# Check if debug mode enabled
	if debug_start_with_talipapa_test_state:
		fish_inventory = ["tilapia", "galunggong", "bangus"]
		print("Talipapa test state enabled: 3 fish on hand")

func update_time() -> void:
	if current_time_index == 2:
		current_time_index = 2
	else: 
		current_time_index += 1
	
func advance_day() -> void:
	"""Move to next day. If max days reached, trigger end condition."""
	if current_day < max_days:
		current_time_index = 0
		current_day += 1
		weather = roll_weather()
		weather_change.emit(weather)
		generate_daily_contract()
		print("Day %d started (weather: %s)" % [current_day, weather])
	else:
		# Game over - check win/lose condition
		check_game_end()

func generate_daily_contract() -> void:
	"""Generate a realistic daily Carinderia / Market order contract for the day."""
	match current_day:
		1, 2:
			active_contract = {
				"target_id": "tilapia",
				"target_name": "Tilapia",
				"count": 2,
				"reward": 150,
				"bonus": 40,
				"title": "Aling Nena's Carinderia: 2x Tilapia",
				"completed": false
			}
		3, 4:
			active_contract = {
				"target_id": "bangus",
				"target_name": "Bangus",
				"count": 2,
				"reward": 260,
				"bonus": 60,
				"title": "Fiesta Order: 2x Bangus",
				"completed": false
			}
		5, 6:
			active_contract = {
				"target_id": "alimango",
				"target_name": "Alimango",
				"count": 2,
				"reward": 450,
				"bonus": 90,
				"title": "Seafood Dampa Order: 2x Alimango",
				"completed": false
			}
		_:
			active_contract = {
				"target_id": "lapulapu",
				"target_name": "Lapu-Lapu",
				"count": 1,
				"reward": 500,
				"bonus": 120,
				"title": "Graduation Party Special: 1x Lapu-Lapu",
				"completed": false
			}

func claim_contract() -> bool:
	"""Fulfill active contract if required fish exist in inventory."""
	if active_contract.is_empty() or active_contract.get("completed", false):
		return false
	var target_id: String = active_contract.get("target_id", "")
	var req_count: int = active_contract.get("count", 1)

	var match_indices: Array[int] = []
	for i in range(fish_inventory.size()):
		if fish_inventory[i] == target_id:
			match_indices.append(i)
			if match_indices.size() >= req_count:
				break

	if match_indices.size() >= req_count:
		match_indices.reverse()
		for idx in match_indices:
			fish_inventory.remove_at(idx)
			# Record this fish as caught for ledger
			_record_caught(target_id)

		var total_reward: int = active_contract.get("reward", 0) + active_contract.get("bonus", 0)
		add_money(total_reward)
		active_contract["completed"] = true
		print("Contract fulfilled! Earned P%d" % total_reward)
		return true
	return false

func get_contract_progress() -> Dictionary:
	if active_contract.is_empty():
		return {"in_bag": 0, "required": 0, "ready": false, "completed": false}
	var target_id: String = active_contract.get("target_id", "")
	var req_count: int = active_contract.get("count", 1)
	var in_bag: int = 0
	for f in fish_inventory:
		if f == target_id:
			in_bag += 1
	var is_completed: bool = active_contract.get("completed", false)
	return {
		"target_name": active_contract.get("target_name", ""),
		"in_bag": in_bag,
		"required": req_count,
		"ready": (in_bag >= req_count and not is_completed),
		"completed": is_completed
	}

func switch_bait(bait_type: String) -> bool:
	if bait_type == "kawil":
		active_bait = "kawil"
		return true
	elif bait_type == "hipon" and hipon_bait_count > 0:
		active_bait = "hipon"
		return true
	elif bait_type == "tahong" and tahong_bait_count > 0:
		active_bait = "tahong"
		return true
	return false

func sleep_until_morning() -> Dictionary:
	"""Sleep to next day, deduct daily family expense, and fully recover energy.
	Returns a ledger dictionary for the new receipt-style DaySummaryUI."""
	current_energy = 100

	# Deduct family daily expenses (rice, food, electricity)
	var expense := DAILY_FAMILY_EXPENSE
	if current_money >= expense:
		spend_money(expense, "family")
		print("Deducted P%d for family daily expenses" % expense)
	else:
		spend_money(current_money, "family") # Spend everything
		print("Money ran out paying family expenses!")

	# Build ledger for new DaySummaryUI
	var ledger: Dictionary = {
		"day": current_day,
		"weather": daily_weather,
		"catches": daily_catches,
		"expenses": _build_expenses_array()
	}

	# Store old summary for backwards compat
	last_day_summary = {
		"day": current_day,
		"earnings": daily_earnings,
		"expenses": daily_expenses,
		"family_expenses": daily_family_expenses,
		"fishing_expenses": daily_fishing_expenses,
		"net": daily_earnings - daily_expenses
	}

	# Reset for next day
	daily_earnings = 0
	daily_expenses = 0
	daily_family_expenses = 0
	daily_fishing_expenses = 0

	advance_day()
	_reset_daily_ledger()
	print("Slept - Day %d, Energy restored" % current_day)

	return ledger

func spend_gas(amount: int) -> bool:
	"""Attempt to spend gas. Returns true if successful."""
	if current_gas >= amount:
		current_gas -= amount
		return true
	return false

func refuel_gas(amount: int) -> void:
	"""Restore gas (up to max)."""
	current_gas = min(current_gas + amount, max_gas)

func can_afford_refuel() -> bool:
	"""Check if player has enough money to refuel."""
	return current_money >= gas_refuel_cost

func buy_gas() -> bool:
	"""Attempt to refuel gas. Returns true if successful."""
	if can_afford_refuel():
		spend_money(gas_refuel_cost, "fishing")
		_record_expense("refuel", gas_refuel_cost)
		refuel_gas(gas_refuel_amount)
		return true
	return false

func can_travel_to_opensea() -> bool:
	"""Check if player has enough gas to travel to OpenSea."""
	return current_gas >= gas_cost_to_opensea

func travel_to_opensea() -> bool:
	"""Spend gas to travel to OpenSea. Returns true if successful."""
	if can_travel_to_opensea():
		current_gas -= gas_cost_to_opensea
		return true
	return false

func recover_gas(amount: int) -> void:
	"""Restore gas (up to max)."""
	current_gas = min(current_gas + amount, max_gas)

func can_drive_boat() -> bool:
	"""Check if boat can keep moving."""
	return current_gas > 0

func get_gas_percent() -> float:
	"""Get gas as percentage (0.0 to 1.0)."""
	if max_gas <= 0:
		return 0.0
	return float(current_gas) / float(max_gas)

func can_fish() -> bool:
	"""Check if player has enough energy to attempt fishing."""
	return current_energy >= get_rod_energy_cost()

func spend_energy(amount: int) -> bool:
	"""Attempt to spend energy. Returns true if successful."""
	if current_energy >= amount:
		current_energy -= amount
		return true
	return false

func get_energy_percent() -> float:
	"""Get energy as percentage (0.0 to 1.0)."""
	return float(current_energy) / float(max_energy)

func get_time_of_day() -> String:
	var current_time = TIME_SEQUENCE[current_time_index]
	return TIME_PERIOD.keys()[current_time]
	
func get_day() -> String:
	return str(current_day)

func add_money(amount: int) -> void:
	"""Add money and track daily earnings."""
	current_money += amount
	daily_earnings += amount
	print("Money: ₱%d / ₱%d" % [current_money, money_goal])



func spend_money(amount: int, category: String = "fishing") -> void:
	"""Deduct money and track daily expenses by category."""
	if amount <= 0:
		return
	current_money -= amount
	daily_expenses += amount
	match category:
		"family":
			daily_family_expenses += amount
			_record_expense("family", amount)
		"fishing":
			daily_fishing_expenses += amount
		"dock_fee":
			_record_expense("dock_fee", amount)
	if current_money < 0:
		current_money = 0

# ===== TASK SHEET (LISTAHAN) STATE =====
# Delivery orders are tracked here so progress persists no matter which
# scene a fish was caught in. Quest payouts are REAL spendable cash, so
# delivering pays into the shared wallet (current_money) and the goal simply
# reads that wallet against the existing money_goal.
signal task_sheet_changed

var ts_deliveries: Array = []
var ts_goal_claimed: bool = false

func _init_task_sheet_state() -> void:
	ts_deliveries = [
		{"stall": "ALING NENA", "fish": "Bangus", "current": 0, "target": 4, "pesos": 240, "delivered": false},
		{"stall": "MANG BERTO", "fish": "Tilapia", "current": 0, "target": 5, "pesos": 210, "delivered": false},
		{"stall": "SEAFRONT KUSINA", "fish": "Lapu-Lapu", "current": 0, "target": 2, "pesos": 360, "delivered": false},
		{"stall": "TITA GLORIA", "fish": "Galunggong", "current": 0, "target": 6, "pesos": 180, "delivered": false},
		{"stall": "FISHERMAN'S COOP", "fish": "Alimango", "current": 0, "target": 3, "pesos": 450, "delivered": false}
	]

func ts_record_catch(fish_name: String, count: int = 1) -> void:
	for item in ts_deliveries:
		if not item.delivered and item.fish.to_lower() == fish_name.to_lower():
			item.current = min(item.target, item.current + count)
			print("Listahan: %s progress %d/%d" % [fish_name, item.current, item.target])
			task_sheet_changed.emit()

func ts_deliver_order(fish_name: String) -> bool:
	for item in ts_deliveries:
		if not item.delivered and item.fish.to_lower() == fish_name.to_lower():
			if item.current >= item.target:
				item.delivered = true
				# Quest payout is real, spendable cash -> shared wallet
				add_money(item.pesos)
				print("Listahan: delivered %s, +P%d (wallet P%d)" % [fish_name, item.pesos, current_money])
				task_sheet_changed.emit()
				return true
	return false

func ts_goal_reached() -> bool:
	return current_money >= money_goal

func ts_claim_goal() -> void:
	if ts_goal_reached() and not ts_goal_claimed:
		ts_goal_claimed = true
		print("Listahan: goal P%d claimed! (wallet P%d)" % [money_goal, current_money])
		task_sheet_changed.emit()
		check_game_end()
		

func ts_get_open_count() -> int:
	var c := 0
	for item in ts_deliveries:
		if not item.delivered:
			c += 1
	return c

func add_fish_to_inventory(species_id: String, kg: float = -1.0) -> void:
	"""Store caught fish until sold at the talipapa and consume active bait."""
	var species := get_species(species_id)
	if species == null:
		return

	var final_kg: float = kg if kg > 0.0 else snappedf(randf_range(float(species.min_kg), float(species.max_kg)), 0.01)
	fish_inventory.append({
		"id": species_id,
		"kg": final_kg,
	})
	total_caught += 1

	# Record catch immediately
	_record_caught(species.name)
	# Track delivery progress in GameState (works in ANY scene)
	ts_record_catch(species.name)

func consume_active_bait() -> void:
	"""Consume 1 count of special bait upon successful catch."""
	if active_bait == "hipon" and hipon_bait_count > 0:
		hipon_bait_count -= 1
		if hipon_bait_count <= 0:
			active_bait = "kawil"
	elif active_bait == "tahong" and tahong_bait_count > 0:
		tahong_bait_count -= 1
		if tahong_bait_count <= 0:
			active_bait = "kawil"
	else:
		return

func has_fish_inventory() -> bool:
	return fish_inventory.size() > 0

const WEATHER_SELL_MULTIPLIER: Dictionary = {
	WEATHER_CLEAR: 1.0,
	WEATHER_CLOUDY: 1.1,
	WEATHER_RAIN: 1.25,
	WEATHER_STORM: 1.5,
}

func get_weather_sell_multiplier() -> float:
	if weather in WEATHER_SELL_MULTIPLIER:
		return WEATHER_SELL_MULTIPLIER[weather]
	return 1.0
	
func _get_fish_item_value(item: Variant, mult: float) -> int:
	var species_id: String = item["id"] if item is Dictionary else str(item)
	var s = get_species(species_id)
	if s == null:
		return 0

	var kg: float = float(item.get("kg", s.min_kg)) if item is Dictionary else float(s.min_kg)
	var kg_span: float = float(s.max_kg) - float(s.min_kg)
	var ratio: float = clampf((kg - float(s.min_kg)) / kg_span, 0.0, 1.0) if kg_span > 0.0 else 0.0
	var base_val: float = lerpf(float(s.min_value), float(s.max_value), ratio)
	return roundi(base_val * mult)

func get_fish_inventory_value() -> int:
	var total: int = 0
	var mult := get_weather_sell_multiplier()
	for item in fish_inventory:
		total += _get_fish_item_value(item, mult)
	return total

func get_fish_inventory_count() -> int:
	return fish_inventory.size()

func sell_all_fish() -> int:
	"""Sell all fish in inventory. Returns coins earned from the sale (includes weather bonus)."""
	if not has_fish_inventory():
		return 0

	var payout: int = 0
	var mult := get_weather_sell_multiplier()
	# Track both count and weight-scaled payout per species for the ledger
	var ledger_by_name: Dictionary = {}

	for item in fish_inventory:
		var species_id: String = item["id"] if item is Dictionary else str(item)
		var s = get_species(species_id)
		if s != null:
			var fish_name: String = s.name
			var item_payout: int = _get_fish_item_value(item, mult)
			payout += item_payout

			if not ledger_by_name.has(fish_name):
				ledger_by_name[fish_name] = { "count": 0, "total": 0 }
			ledger_by_name[fish_name]["count"] += 1
			ledger_by_name[fish_name]["total"] += item_payout

	for fish_name: String in ledger_by_name:
		var entry: Dictionary = ledger_by_name[fish_name]
		_record_catch_sold(fish_name, entry["count"], entry["total"])

	fish_inventory.clear()
	add_money(payout)
	return payout

func get_species(species_id: String) -> Dictionary:
	for s in SPECIES:
		if s.get("id", "") == species_id:
			return s
	return {}

func get_species_by_name(fish_name: String) -> Dictionary:
	for s in SPECIES:
		if s.get("name", "") == fish_name:
			return s
	return {}

func get_sea_zone(x_pos: float) -> String:
	if x_pos < 2000.0:
		return "Baybayin (Shallow)"
	elif x_pos < 4500.0:
		return "Gitnang Dagat (Mid)"
	else:
		return "Lalim ng Dagat (Deep)"

func roll_species_for_zone(x_pos: float) -> Dictionary:
	"""Pick a species weighted by time of day, depth zone, and active Filipino bait."""
	var weights := PackedFloat32Array()
	weights.resize(SPECIES.size())
	var total_weight: float = 0.0
	var time_key := get_time_of_day().to_lower()

	for i in SPECIES.size():
		var s: Dictionary = SPECIES[i]
		var allowed_times: Array = s.get("active_times", [])

		# 1. Time-of-day gate (empty array = available anytime)
		if not allowed_times.is_empty() and not (time_key in allowed_times):
			weights[i] = 0.0
			continue

		var id: String = s["id"]
		var w: float = float(s["weight"])

		# 2. Position weighting
		if x_pos < 2000.0:
			match id:
				"tilapia", "galunggong":
					w *= 1.8
				"turingan":
					w *= 0.5
				"alimango":
					w *= 0.4
				"lapulapu":
					w *= 0.1
		elif x_pos < 4500.0:
			match id:
				"tilapia":
					w *= 0.6
				"bangus":
					w *= 1.6
				"turingan":
					w *= 1.5
				"alimango":
					w *= 1.4
		else:
			match id:
				"tilapia":
					w *= 0.2
				"galunggong":
					w *= 0.35
				"turingan":
					w *= 1.5
				"alimango":
					w *= 2.5
				"lapulapu":
					w *= 2.8

		# 3. Active Paon (Bait) weighting
		if active_bait == "hipon":
			match id:
				"galunggong":
					w *= 1.5
				"bangus", "turingan":
					w *= 1.6
		elif active_bait == "tahong":
			match id:
				"alimango":
					w *= 2.2
				"lapulapu":
					w *= 2.4

		w = maxf(0.0, w)
		weights[i] = w
		total_weight += w

	# Safe fallback if every fish was filtered out
	if total_weight <= 0.0:
		return get_species("galunggong")

	var roll: float = randf_range(0.0, total_weight)
	for i in SPECIES.size():
		roll -= weights[i]
		if roll <= 0.0:
			return get_species(SPECIES[i]["id"])

	return get_species(SPECIES[-1]["id"])

func roll_species() -> Dictionary:
	"""Pick a species weighted by default rarity (fallback)."""
	return roll_species_for_zone(1000.0)

# Paon Purchasing
func can_afford_paon_hipon() -> bool:
	return current_money >= HIPON_BAIT_COST

func buy_paon_hipon() -> bool:
	if can_afford_paon_hipon():
		spend_money(HIPON_BAIT_COST, "fishing")
		_record_expense("bait", HIPON_BAIT_COST)
		hipon_bait_count += 5
		active_bait = "hipon"
		return true
	return false

func can_afford_paon_tahong() -> bool:
	return current_money >= TAHONG_BAIT_COST

func buy_paon_tahong() -> bool:
	if can_afford_paon_tahong():
		spend_money(TAHONG_BAIT_COST, "fishing")
		_record_expense("bait", TAHONG_BAIT_COST)
		tahong_bait_count += 3
		active_bait = "tahong"
		return true
	return false

func get_weather_bite_multiplier() -> float:
	if weather in WEATHER_BITE_MULTIPLIER:
		return WEATHER_BITE_MULTIPLIER[weather]
	return 1.0

# Shop helpers
func can_afford_bait() -> bool:
	return current_money >= BAIT_COST

func buy_bait() -> bool:
	if can_afford_bait():
		spend_money(BAIT_COST, "fishing")
		has_bait = true
		return true
	return false

func can_upgrade_rod() -> bool:
	return rod_level < MAX_ROD_LEVEL and current_money >= ROD_UPGRADE_COST * rod_level

func upgrade_rod() -> bool:
	if can_upgrade_rod():
		spend_money(ROD_UPGRADE_COST * rod_level, "fishing")
		rod_level += 1
		return true
	return false

func can_upgrade_boat() -> bool:
	return boat_level < MAX_BOAT_LEVEL and current_money >= BOAT_UPGRADE_COST

func upgrade_boat() -> bool:
	if can_upgrade_boat():
		spend_money(BOAT_UPGRADE_COST, "fishing")
		boat_level += 1
		max_gas += 1
		return true
	return false

func get_cast_power_multiplier() -> float:
	# Higher rod level = longer max cast distance
	return 1.0 + 0.35 * (rod_level - 1)

func get_rod_energy_cost() -> int:
	# Each rod level reduces casting energy by 3, floor at 1
	return max(1, fishing_energy_cost - 3 * (rod_level - 1))

func check_game_end() -> void:
	"""Check win/lose conditions and trigger end state."""
	if current_day >= max_days or ts_goal_claimed == true:
		# Capture results BEFORE reset so end screens can display them
		final_money = current_money
		if current_money >= money_goal:
			print("=== VICTORY! You reached ₱%d! ===" % money_goal)
			reset_game()
			get_tree().change_scene_to_file("res://scenes/ui/victory.tscn")
		else:
			print("=== GAME OVER - You earned ₱%d / ₱%d ===" % [current_money, money_goal])
			reset_game()
			get_tree().change_scene_to_file("res://scenes/ui/defeat.tscn")

func reset_game() -> void:
	"""Reset to initial state for new game."""
	current_day = 1
	current_time_index = 0
	current_energy = max_energy
	current_gas = max_gas
	current_money = 0
	total_caught = 0
	fish_inventory = ["tilapia", "tilapia", "bangus"]
	has_bait = false
	active_bait = "kawil"
	hipon_bait_count = 0
	tahong_bait_count = 0
	rod_level = 1
	boat_level = 1
	max_gas = 3
	weather = roll_weather()
	active_contract = {}
	generate_daily_contract()
	_init_task_sheet_state()

func roll_weather() -> String:
	randomize()
	return weather_rolls.pick_random()


# ===== DAILY LEDGER TRACKING =====

func _reset_daily_ledger() -> void:
	daily_catches = {}
	daily_expense_breakdown = {"bait": 0, "refuel": 0, "dock_fee": 0, "family": 0}
	daily_weather = weather

func _record_caught(fish_name: String) -> void:
	"""Record a fish catch in the daily ledger for display purposes."""
	if daily_catches.has(fish_name):
		daily_catches[fish_name].count += 1
	else:
		daily_catches[fish_name] = {"count": 1, "total": 0}

func _record_catch_sold(fish_name: String, count: int, total_value: int) -> void:
	if daily_catches.has(fish_name):
		daily_catches[fish_name].count += count
		daily_catches[fish_name].total += total_value
	else:
		daily_catches[fish_name] = {"count": count, "total": total_value}

func _record_expense(category: String, amount: int) -> void:
	if daily_expense_breakdown.has(category):
		daily_expense_breakdown[category] += amount



func _build_expenses_array() -> Array:
	var expenses: Array = []
	if daily_expense_breakdown.bait > 0:
		expenses.append({"label": "Bait", "amount": daily_expense_breakdown.bait})
	if daily_expense_breakdown.refuel > 0:
		expenses.append({"label": "Refuel", "amount": daily_expense_breakdown.refuel})
	if daily_expense_breakdown.dock_fee > 0:
		expenses.append({"label": "Dock Fee", "amount": daily_expense_breakdown.dock_fee})
	if daily_expense_breakdown.family > 0:
		expenses.append({"label": "Family", "amount": daily_expense_breakdown.family})
	return expenses
	
func create_caught_fish(species: Dictionary) -> Dictionary:
	var size_factor: float = randf()
	var caught_kg: float = snappedf(lerpf(species["min_kg"], species["max_kg"], size_factor), 0.01)
	var sell_value: int = roundi(lerpf(species["min_value"], species["max_value"], size_factor))

	return {
		"id": species["id"],
		"name": species["name"],
		"kg": caught_kg,
		"value": sell_value,
	}

func fix_boat():
	if current_money >= FIX_BOAT_COST:
		break_chance = 0.5
		current_money -= FIX_BOAT_COST
		boat_upgrade_bought = true
		return true 
