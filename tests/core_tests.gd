extends Node

func _ready() -> void:
	await get_tree().process_frame
	var build: ServerBuild = ServerBuild.new()
	build.parts = {
		"chassis": "chassis_atlas",
		"motherboard": "board_nova",
		"cpu": "cpu_helios",
		"cooler": "cooler_flow",
		"ram": "ram_vector32",
		"storage": "ssd_quantum",
		"psu": "psu_grid650",
		"nic": "nic_link10g"
	}
	var result: Dictionary = CompatibilityEngine.validate(build, ComponentDatabase)
	assert(result["valid"], "The reference build must be compatible: %s" % [result["errors"]])

	var motherboard: ComponentData = ComponentDatabase.get_component("board_nova")
	motherboard.socket = "WRONG_SOCKET"
	result = CompatibilityEngine.validate(build, ComponentDatabase)
	assert(not result["valid"], "Mismatched CPU socket must fail validation")
	assert(result["errors"].has("CPU socket does not match motherboard"))
	motherboard.socket = "S1"

	var original_money: int = GameState.money
	GameState.money = 0
	assert(not EconomyManager.purchase("cpu_helios"), "Purchase must fail with insufficient funds")
	assert(GameState.money == 0, "Failed purchase must not change balance")
	GameState.money = original_money

	var order: OrderData = OrderManager.get_order("edge_media_001")
	assert(order != null, "Starter order resource must load")
	print("Core tests passed: compatibility, socket mismatch, economy, order resource.")
	get_tree().quit()
