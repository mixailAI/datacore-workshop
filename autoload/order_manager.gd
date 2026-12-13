extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const OrderDataScript = preload("res://scripts/data/order_data.gd")
const ServerBuildScript = preload("res://scripts/data/server_build.gd")
const CompatibilityEngineScript = preload("res://scripts/systems/compatibility_engine.gd")

var orders: Dictionary = {}

func _ready() -> void:
	load_orders()

func load_orders() -> void:
	var path: String = "res://resources/orders"
	if not DirAccess.dir_exists_absolute(path):
		return
	var directory: DirAccess = DirAccess.open(path)
	directory.list_dir_begin()
	var name: String = directory.get_next()
	while name != "":
		if name.ends_with(".tres") or name.ends_with(".res"):
			var order: Resource = load(path + "/" + name)
			if order is OrderDataScript:
				orders[order.id] = order
		name = directory.get_next()
	directory.list_dir_end()

func get_order(order_id: String) -> OrderDataScript:
	return orders.get(order_id) as OrderDataScript

func select_order(order_id: String) -> void:
	if orders.has(order_id):
		GameState.active_order_id = order_id
		EventBus.order_selected.emit(order_id)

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
	if not problems.is_empty():
		return {"success": false, "reason": "\n".join(problems)}

	return {"success": true, "reason": "Requirements verified", "reward": order.reward}

func complete_order() -> bool:
	var result: Dictionary = evaluate(GameState.server_build)
	if not result["success"]:
		return false
	var order: OrderDataScript = get_order(GameState.active_order_id)
	GameState.money += int(result["reward"])
	GameState.reputation += order.reputation_reward
	GameState.xp += order.xp_reward
	GameState.level = 1 + int(GameState.xp / 500)
	EventBus.order_completed.emit(int(result["reward"]))
	GameState.active_order_id = ""
	return true
