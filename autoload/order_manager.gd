extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const OrderDataScript = preload("res://scripts/data/order_data.gd")
const ServerBuildScript = preload("res://scripts/data/server_build.gd")
const CompatibilityEngineScript = preload("res://scripts/systems/compatibility_engine.gd")
const FacilitySimulationScript = preload("res://scripts/systems/facility_simulation.gd")
const OFFER_COUNT: int = 5
const ROTATION_PERIOD_DAYS: int = 3

var orders: Dictionary = {}

func _ready() -> void:
	load_orders()

func load_orders() -> void:
	var path: String = "res://resources/orders"
	if not DirAccess.dir_exists_absolute(path):
		push_error("Order catalog folder is missing: " + path)
		return
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		push_error("Cannot open order catalog '%s': %s" % [path, error_string(DirAccess.get_open_error())])
		return
	var begin_error: Error = directory.list_dir_begin()
	if begin_error != OK:
		push_error("Cannot list order catalog '%s': %s" % [path, error_string(begin_error)])
		return
	var name: String = directory.get_next()
	while name != "":
		if name.ends_with(".tres") or name.ends_with(".res"):
			_load_order(path + "/" + name)
		name = directory.get_next()
	directory.list_dir_end()
	if orders.is_empty():
		push_error("Order catalog is empty")

func _load_order(resource_path: String) -> void:
	var resource: Resource = load(resource_path)
	if not resource is OrderDataScript:
		push_error("Order Resource failed to load or has the wrong type: " + resource_path)
		return
	var order: OrderDataScript = resource as OrderDataScript
	if order.id.strip_edges().is_empty() or order.title.strip_edges().is_empty():
		push_error("Order Resource has an empty ID or title: " + resource_path)
		return
	if order.reward < 0 or order.reputation_reward < 0 or order.xp_reward < 0 or order.budget < 0:
		push_error("Order Resource has a negative reward or budget: " + resource_path)
		return
	if order.deadline_days <= 0 or order.max_power_watts < 0 or order.difficulty < 0 or order.min_reputation < 0:
		push_error("Order Resource has invalid deadline, power, difficulty, or reputation requirement: " + resource_path)
		return
	if orders.has(order.id):
		push_error("Duplicate order ID '%s' in %s" % [order.id, resource_path])
		return
	orders[order.id] = order

func get_order(order_id: String) -> OrderDataScript:
	return orders.get(order_id) as OrderDataScript

func required_level(order: OrderDataScript) -> int:
	if order == null:
		return 2147483647
	return 1 + maxi(0, order.difficulty - 1) * 2

func is_unlocked(order_id: String) -> bool:
	var order: OrderDataScript = get_order(order_id)
	if order == null:
		return false
	return GameState.level >= required_level(order) and GameState.reputation >= order.min_reputation

func get_rotating_offers() -> Array[OrderDataScript]:
	var eligible_orders: Array[OrderDataScript] = []
	for order: OrderDataScript in orders.values():
		if is_unlocked(order.id):
			eligible_orders.append(order)
	eligible_orders.sort_custom(func(a: OrderDataScript, b: OrderDataScript) -> bool:
		if a.difficulty != b.difficulty:
			return a.difficulty < b.difficulty
		return a.id < b.id
	)
	var offers: Array[OrderDataScript] = []
	if eligible_orders.is_empty():
		return offers
	var rotation_index: int = int(GameState.workdays_elapsed / ROTATION_PERIOD_DAYS)
	var start_index: int = posmod(rotation_index, eligible_orders.size())
	var offer_count: int = mini(OFFER_COUNT, eligible_orders.size())
	for index: int in range(offer_count):
		offers.append(eligible_orders[(start_index + index) % eligible_orders.size()])
	return offers

func get_board_orders() -> Array[OrderDataScript]:
	var board_orders: Array[OrderDataScript] = get_rotating_offers()
	var included_ids: Dictionary = {}
	for order: OrderDataScript in board_orders:
		included_ids[order.id] = true
	var active_order: OrderDataScript = get_order(GameState.active_order_id)
	if active_order != null and not included_ids.has(active_order.id):
		board_orders.append(active_order)
		included_ids[active_order.id] = true
	var locked_orders: Array[OrderDataScript] = []
	for order: OrderDataScript in orders.values():
		if not is_unlocked(order.id):
			locked_orders.append(order)
	locked_orders.sort_custom(func(a: OrderDataScript, b: OrderDataScript) -> bool:
		if required_level(a) != required_level(b):
			return required_level(a) < required_level(b)
		if a.min_reputation != b.min_reputation:
			return a.min_reputation < b.min_reputation
		return a.id < b.id
	)
	var preview_count: int = mini(3, locked_orders.size())
	for index: int in range(preview_count):
		if not included_ids.has(locked_orders[index].id):
			board_orders.append(locked_orders[index])
	return board_orders

func days_until_offer_rotation() -> int:
	return ROTATION_PERIOD_DAYS - posmod(GameState.workdays_elapsed, ROTATION_PERIOD_DAYS)

func required_reputation(order: OrderDataScript) -> int:
	return order.min_reputation if order != null else 2147483647

func select_order(order_id: String) -> bool:
	if not is_unlocked(order_id):
		return false
	if GameState.contract_accepted and GameState.active_order_id != order_id:
		return false
	GameState.active_order_id = order_id
	EventBus.order_selected.emit(order_id)
	return true

func accept_order(order_id: String) -> bool:
	var order: OrderDataScript = get_order(order_id)
	if order == null or GameState.contract_accepted or not is_unlocked(order_id):
		return false
	GameState.active_order_id = order_id
	GameState.contract_accepted = true
	GameState.contract_days_remaining = order.deadline_days
	GameState.contract_budget_spent = 0
	EventBus.order_selected.emit(order_id)
	EventBus.order_accepted.emit(order_id)
	return true

func can_purchase(amount: int) -> bool:
	if amount < 0:
		return false
	if not GameState.contract_accepted:
		return true
	var order: OrderDataScript = get_order(GameState.active_order_id)
	return order != null and GameState.contract_budget_spent + amount <= order.budget

func record_purchase(amount: int) -> bool:
	if amount < 0 or not can_purchase(amount):
		return false
	if GameState.contract_accepted:
		GameState.contract_budget_spent += amount
	return true

func advance_workday() -> Dictionary:
	if not GameState.contract_accepted:
		return {"success": false, "expired": false, "reason": "No accepted contract"}
	if GameState.contract_days_remaining <= 0:
		return {"success": false, "expired": false, "reason": "Contract deadline is invalid"}
	var finance_result: Dictionary = EconomyManager.settle_daily_operating_cost()
	if not finance_result["success"]:
		return {
			"success": false,
			"expired": false,
			"reason": "insufficient_funds",
			"expenses": finance_result
		}
	GameState.contract_days_remaining -= 1
	if GameState.contract_days_remaining > 0:
		return {
			"success": true,
			"expired": false,
			"days_remaining": GameState.contract_days_remaining,
			"expenses": finance_result
		}
	var expired_id: String = GameState.active_order_id
	GameState.reputation = maxi(0, GameState.reputation - 5)
	_clear_active_contract()
	EventBus.order_expired.emit(expired_id)
	return {
		"success": true,
		"expired": true,
		"order_id": expired_id,
		"expenses": finance_result
	}

func _clear_active_contract() -> void:
	GameState.active_order_id = ""
	GameState.contract_accepted = false
	GameState.contract_days_remaining = 0
	GameState.contract_budget_spent = 0

func evaluate(build: ServerBuildScript) -> Dictionary:
	var order: OrderDataScript = get_order(GameState.active_order_id)
	if order == null:
		return {"success": false, "reason": "No active order"}

	var build_result: Dictionary = CompatibilityEngineScript.validate(build, ComponentDatabase)
	if not build_result["valid"]:
		return {"success": false, "reason": "\n".join(build_result["errors"])}

	var cpu: ComponentDataScript = ComponentDatabase.get_component(build.get_part_id("cpu"))
	var ram: ComponentDataScript = ComponentDatabase.get_component(build.get_part_id("ram"))
	var storage: ComponentDataScript = ComponentDatabase.get_component(build.get_part_id("storage"))
	var nic: ComponentDataScript = ComponentDatabase.get_component(build.get_part_id("nic"))
	var accelerator: ComponentDataScript = ComponentDatabase.get_component(build.get_part_id("gpu"))

	var problems: Array[String] = []
	if cpu == null or cpu.performance_score < order.min_cpu_score:
		problems.append("CPU performance is too low")
	if ram == null or ram.memory_gb < order.min_ram_gb:
		problems.append("Insufficient RAM")
	if storage == null or storage.storage_gb < order.min_storage_gb:
		problems.append("Insufficient storage")
	if nic == null or nic.network_mbps < order.min_network_mbps:
		problems.append("Network speed is insufficient")
	if ram == null or ram.memory_bandwidth_gbps < order.min_memory_bandwidth_gbps:
		problems.append("Memory bandwidth is insufficient")
	if order.requires_accelerator and accelerator == null:
		problems.append("A compute accelerator is required")
	if order.min_accelerator_memory_gb > 0 and (accelerator == null or accelerator.accelerator_memory_gb < order.min_accelerator_memory_gb):
		problems.append("Accelerator memory capacity is insufficient")
	if order.min_tensor_tflops > 0 and (accelerator == null or accelerator.tensor_tflops < order.min_tensor_tflops):
		problems.append("Accelerator compute performance is insufficient")
	if int(build_result["estimated_power"]) > order.max_power_watts:
		problems.append("Power budget exceeded")
	var rack_power: int = FacilitySimulationScript.rack_power_watts(GameState.rack_servers)
	if FacilitySimulationScript.estimate_total_power(build, ComponentDatabase, GameState.rack_servers) > FacilitySimulationScript.RACK_POWER_CAPACITY_WATTS:
		problems.append("Rack electrical capacity exceeded")
	var temperature_c: float = FacilitySimulationScript.estimate_temperature(
		build,
		ComponentDatabase,
		rack_power,
		FacilitySimulationScript.estimate_airflow_bonus(LocaleManager.room_layout)
	)
	if temperature_c > order.max_temperature_c:
		problems.append("Thermal limit exceeded")
	if not problems.is_empty():
		return {"success": false, "reason": "\n".join(problems)}

	return {"success": true, "reason": "Requirements verified", "reward": order.reward}

func complete_order() -> bool:
	if not GameState.contract_accepted or GameState.contract_days_remaining <= 0:
		return false
	var result: Dictionary = evaluate(GameState.server_build)
	if not result["success"]:
		return false
	var order: OrderDataScript = get_order(GameState.active_order_id)
	if GameState.contract_budget_spent > order.budget:
		return false
	GameState.money += int(result["reward"])
	GameState.reputation += order.reputation_reward
	GameState.xp += order.xp_reward
	GameState.level = 1 + int(GameState.xp / 500)
	EventBus.order_completed.emit(int(result["reward"]))
	_clear_active_contract()
	return true
