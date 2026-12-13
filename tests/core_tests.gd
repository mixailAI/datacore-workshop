extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const OrderDataScript = preload("res://scripts/data/order_data.gd")
const ServerBuildScript = preload("res://scripts/data/server_build.gd")
const CompatibilityEngineScript = preload("res://scripts/systems/compatibility_engine.gd")
const ComponentAssetFactoryScript = preload("res://scripts/visuals/component_asset_factory.gd")

func _contains_mesh_instance(node: Node) -> bool:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return true
	for child: Node in node.get_children():
		if _contains_mesh_instance(child):
			return true
	return false

func _mesh_surface_count(node: Node) -> int:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh.get_surface_count()
	for child: Node in node.get_children():
		var count: int = _mesh_surface_count(child)
		if count > 0:
			return count
	return 0

func _mesh_vertex_count(node: Node) -> int:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var total: int = 0
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for surface_index in mesh.get_surface_count():
			total += mesh.surface_get_array_len(surface_index)
		return total
	for child: Node in node.get_children():
		var count: int = _mesh_vertex_count(child)
		if count > 0:
			return count
	return 0

func _ready() -> void:
	await get_tree().process_frame
	var current_locale: String = LocaleManager.locale
	LocaleManager.locale = "ru"
	assert(LocaleManager.text("settings") == "Настройки", "Russian settings labels must be available")
	LocaleManager.locale = "en"
	assert(LocaleManager.text("settings") == "Settings", "English settings labels must be available")
	LocaleManager.locale = current_locale
	var build: ServerBuildScript = ServerBuildScript.new()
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
	build.thermal_paste_applied = true
	build.fasteners_installed = 8
	var result: Dictionary = CompatibilityEngineScript.validate(build, ComponentDatabase)
	assert(result["valid"], "The reference build must be compatible: %s" % [result["errors"]])

	var motherboard: ComponentDataScript = ComponentDatabase.get_component("board_nova")
	motherboard.socket = "WRONG_SOCKET"
	result = CompatibilityEngineScript.validate(build, ComponentDatabase)
	assert(not result["valid"], "Mismatched CPU socket must fail validation")
	assert(result["errors"].has("CPU socket does not match motherboard"))
	motherboard.socket = "S1"
	var invalid_build: ServerBuildScript = build.duplicate(true) as ServerBuildScript
	invalid_build.parts["cpu"] = "missing_component"
	result = CompatibilityEngineScript.validate(invalid_build, ComponentDatabase)
	assert(not result["valid"], "Unknown component IDs must fail validation")
	invalid_build.parts["cpu"] = "board_nova"
	result = CompatibilityEngineScript.validate(invalid_build, ComponentDatabase)
	assert(not result["valid"], "A component of the wrong type must fail slot validation")
	var null_build_result: Dictionary = CompatibilityEngineScript.validate(null, ComponentDatabase)
	assert(not null_build_result["valid"], "A missing build must fail validation safely")

	build.thermal_paste_applied = false
	var thermal_result: Dictionary = CompatibilityEngineScript.validate(build, ComponentDatabase)
	assert(not thermal_result["valid"], "Missing thermal paste must block compatible assembly")
	build.thermal_paste_applied = true
	build.fasteners_installed = 7
	var fastener_result: Dictionary = CompatibilityEngineScript.validate(build, ComponentDatabase)
	assert(not fastener_result["valid"], "Missing chassis fasteners must block diagnostic submission")
	build.fasteners_installed = 8
	build.mark_step("thermal-paste")
	assert(build.assembly_steps.has("thermal-paste"), "Assembly stage should be recorded")

	var ai_build: ServerBuildScript = ServerBuildScript.new()
	ai_build.parts = {
		"chassis": "chassis_atlas",
		"motherboard": "board_matrix_z6",
		"cpu": "cpu_quartz32",
		"cooler": "cooler_coldloop360",
		"ram": "ram_vault128",
		"storage": "ssd_strata4tb",
		"gpu": "accelerator_atlas96",
		"psu": "psu_grid1600",
		"nic": "nic_link200g"
	}
	ai_build.thermal_paste_applied = true
	ai_build.fasteners_installed = 8
	OrderManager.select_order("ai_inference_002")
	var ai_result: Dictionary = OrderManager.evaluate(ai_build)
	assert(ai_result["success"], "Next-generation AI build must meet the advanced contract: %s" % [ai_result["reason"]])
	ai_build.parts["psu"] = "psu_grid650"
	var undersized_power_result: Dictionary = CompatibilityEngineScript.validate(ai_build, ComponentDatabase)
	assert(not undersized_power_result["valid"], "An accelerator build must reject an undersized PSU")

	var cable_count: int = 0
	for component: ComponentDataScript in ComponentDatabase.get_all_components():
		if component.component_type == ComponentDataScript.ComponentType.CABLE:
			cable_count += 1
	print("Cable catalog count: ", cable_count)
	assert(cable_count >= 120, "The cable catalog must contain at least 120 parts")
	CableManager.add_cable("LinkTrace_Cable_003")
	var cable_result: Dictionary = CableManager.route_cable("Server NIC", "Fabric Switch", "LinkTrace_Cable_003")
	assert(cable_result["success"], "A network cable should be routable")
	assert(CableManager.network_connected(), "Network cable state should be connected")
	CableManager.remove_connection(GameState.cable_connections.size() - 1)

	GameState.rack_servers.clear()
	GameState.rack_used_u = 0
	assert(GameState.rack_capacity_u >= 24, "Rack capacity must support at least 24 U")

	var gpu: ComponentDataScript = ComponentDatabase.get_component("accelerator_atlas96")
	if gpu != null:
		var icon: Texture2D = ComponentAssetFactoryScript.make_icon(gpu)
		assert(icon != null, "GPU catalog icon must be generated")
		var model: Node3D = ComponentAssetFactoryScript.make_model(gpu)
		assert(model != null and _contains_mesh_instance(model), "GPU physical model must contain a loaded static mesh")
		assert(_mesh_surface_count(model) >= 8, "The authored accelerator must retain its separate material surfaces")
		var accelerator_vertex_count: int = _mesh_vertex_count(model)
		assert(accelerator_vertex_count >= 3000, "The authored accelerator must retain its detailed geometry (%d vertices)" % accelerator_vertex_count)
		model.queue_free()

	var original_money: int = GameState.money
	GameState.money = 0
	assert(not EconomyManager.purchase("cpu_helios"), "Purchase must fail with insufficient funds")
	assert(GameState.money == 0, "Failed purchase must not change balance")
	var valid_save: Dictionary = {
		"version": 1, "money": 0, "xp": 0, "level": 1, "reputation": 0,
		"inventory": {}, "active_order_id": "", "server_build": {},
		"thermal_paste_applied": false, "fasteners_installed": 0, "assembly_steps": [],
		"thermal_paste": 0, "game_mode": int(GameState.game_mode), "sandbox_mode": false,
		"cable_inventory": {}, "cable_connections": [], "rack_used_u": 0, "rack_servers": []
	}
	assert(SaveManager._validate_save(valid_save).is_empty(), "A valid empty save must pass validation")
	var invalid_save: Dictionary = valid_save.duplicate(true)
	invalid_save["money"] = -1
	assert(not SaveManager._validate_save(invalid_save).is_empty(), "Negative balances must be rejected")
	assert(SaveManager._validate_counts({"cpu_helios": 0}, false) != "", "Zero inventory quantities must be rejected")
	assert(SaveManager._validate_counts({"missing_component": 1}, false) != "", "Unknown inventory component IDs must be rejected")
	assert(SaveManager._validate_save({"version": 1}) != "", "Incomplete save data must be rejected before loading")
	assert(GameState.money == 0, "Save validation must not mutate player state")
	GameState.money = original_money

	var order: OrderDataScript = OrderManager.get_order("edge_media_001")
	assert(order != null, "Starter order resource must load")
	print("Core tests passed: compatibility, invalid data, economy, order resource.")
	get_tree().quit()
