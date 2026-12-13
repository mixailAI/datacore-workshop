extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const OrderDataScript = preload("res://scripts/data/order_data.gd")
const ServerBuildScript = preload("res://scripts/data/server_build.gd")
const CompatibilityEngineScript = preload("res://scripts/systems/compatibility_engine.gd")
const FacilitySimulationScript = preload("res://scripts/systems/facility_simulation.gd")
const ComponentAssetFactoryScript = preload("res://scripts/visuals/component_asset_factory.gd")

func _contains_mesh_instance(node: Node) -> bool:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return true
	for child: Node in node.get_children():
		if _contains_mesh_instance(child):
			return true
	return false

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var mesh_instance: MeshInstance3D = _find_mesh_instance(child)
		if mesh_instance != null:
			return mesh_instance
	return null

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
	var local_rank_progress: Dictionary = ClientRankManager.progress(0)
	assert(local_rank_progress["current"].id == "local", "Starting reputation must map to the local client rank")
	assert(local_rank_progress["next"].id == "regional" and local_rank_progress["points_to_next"] == 10, "Rank progress must report the next tier and remaining reputation")
	var mid_rank_progress: Dictionary = ClientRankManager.progress(25)
	assert(mid_rank_progress["current"].id == "trusted" and is_equal_approx(mid_rank_progress["fraction"], 1.0 / 3.0), "Rank bar progress must reflect the current reputation tier")
	var maximum_rank_progress: Dictionary = ClientRankManager.progress(50)
	assert(maximum_rank_progress["current"].id == "premier" and maximum_rank_progress["next"] == null, "Top reputation must stop at the highest client rank")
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
	var original_market_day: int = GameState.workdays_elapsed
	var market_fixture: ComponentDataScript = ComponentDataScript.new()
	market_fixture.id = "market_test_processor"
	market_fixture.price = 10000
	var first_market_price: int = EconomyManager.price_for(market_fixture)
	assert(first_market_price == EconomyManager.price_for(market_fixture), "Market pricing must remain stable during a workday")
	var observed_market_prices: Dictionary = {}
	for day_offset: int in range(EconomyManager.MARKET_PRICE_DELTAS.size()):
		GameState.workdays_elapsed = original_market_day + day_offset
		observed_market_prices[EconomyManager.price_for(market_fixture)] = true
	assert(observed_market_prices.size() > 1, "Market prices must vary between workdays")
	GameState.workdays_elapsed = original_market_day
	market_fixture.condition = "used"
	assert(
		EconomyManager.price_for(market_fixture) < first_market_price,
		"Used equipment must cost less than the same new part at the same market time"
	)
	GameState.workdays_elapsed = original_market_day
	var original_offer_level: int = GameState.level
	var original_offer_reputation: int = GameState.reputation
	var original_offer_order_id: String = GameState.active_order_id
	var original_offer_contract_accepted: bool = GameState.contract_accepted
	GameState.level = 30
	GameState.reputation = 100
	var initial_offers: Array[OrderDataScript] = OrderManager.get_rotating_offers()
	assert(initial_offers.size() == OrderManager.OFFER_COUNT, "The contract board must display a bounded set of rotating offers")
	var initial_offer_ids: Array[String] = []
	for offer: OrderDataScript in initial_offers:
		initial_offer_ids.append(offer.id)
		assert(OrderManager.is_unlocked(offer.id), "Rotating offers must meet the current level and reputation requirements")
	GameState.workdays_elapsed = original_market_day + 2
	var same_cycle_offers: Array[OrderDataScript] = OrderManager.get_rotating_offers()
	assert(same_cycle_offers[0].id == initial_offer_ids[0], "Contract offers must remain stable within a rotation period")
	GameState.workdays_elapsed = original_market_day + 3
	var next_cycle_offers: Array[OrderDataScript] = OrderManager.get_rotating_offers()
	assert(next_cycle_offers[0].id != initial_offer_ids[0], "The contract board must rotate after its configured workday interval")
	assert(
		not next_cycle_offers.any(func(offer: OrderDataScript) -> bool: return offer.id == initial_offer_ids[0]),
		"The first offer must leave the featured set when the full catalog is larger than the board"
	)
	GameState.active_order_id = initial_offer_ids[0]
	GameState.contract_accepted = true
	var retained_contract_is_listed: bool = false
	for board_order: OrderDataScript in OrderManager.get_board_orders():
		if board_order.id == GameState.active_order_id:
			retained_contract_is_listed = true
			break
	assert(retained_contract_is_listed, "An accepted contract must remain visible after the offer board rotates")
	GameState.active_order_id = original_offer_order_id
	GameState.contract_accepted = original_offer_contract_accepted
	GameState.workdays_elapsed = original_market_day
	GameState.level = original_offer_level
	GameState.reputation = original_offer_reputation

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

	var gpu_component: ComponentDataScript = ComponentDatabase.get_component("accelerator_atlas96")
	assert(gpu_component != null, "Licensed accelerator fixture must exist")
	var original_licenses: Array[String] = GameState.owned_licenses.duplicate()
	var original_license_money: int = GameState.money
	var original_license_level: int = GameState.level
	var original_license_reputation: int = GameState.reputation
	GameState.owned_licenses.clear()
	GameState.money = 20000
	GameState.level = 3
	GameState.reputation = 15
	assert(not LicenseManager.is_component_allowed(gpu_component), "Accelerators must require their integration license")
	assert(not EconomyManager.purchase(gpu_component.id), "Unlicensed components must not be purchasable")
	assert(EconomyManager.purchase_license("accelerator_integration"), "Eligible operators must be able to acquire the accelerator license")
	assert(LicenseManager.is_component_allowed(gpu_component), "Acquiring a license must unlock its component categories")
	var gpu_price: int = EconomyManager.current_price(gpu_component.id)
	var money_before_gpu_purchase: int = GameState.money
	assert(EconomyManager.purchase(gpu_component.id), "Licensed components must become purchasable")
	assert(GameState.money == money_before_gpu_purchase - gpu_price, "Component purchases must charge the current market price")
	assert(GameState.remove_inventory(gpu_component.id), "License purchase test must restore its purchased component")
	GameState.owned_licenses = original_licenses
	GameState.money = original_license_money
	GameState.level = original_license_level
	GameState.reputation = original_license_reputation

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
	var original_level_for_progression: int = GameState.level
	var original_reputation_for_progression: int = GameState.reputation
	GameState.level = 1
	GameState.reputation = 0
	assert(OrderManager.required_level(OrderManager.get_order("ai_inference_002")) == 5, "Difficulty 3 work orders must have a clear level requirement")
	assert(OrderManager.required_reputation(OrderManager.get_order("ai_inference_002")) == 20, "Advanced work order reputation requirements must come from its Resource")
	assert(not OrderManager.is_unlocked("ai_inference_002"), "Advanced work orders must be locked below their level requirement")
	assert(not OrderManager.accept_order("ai_inference_002"), "Locked work orders must not be accepted")
	GameState.level = 5
	assert(not OrderManager.is_unlocked("ai_inference_002"), "Meeting only the level requirement must not bypass a reputation gate")
	GameState.reputation = 20
	assert(OrderManager.is_unlocked("ai_inference_002"), "Advanced work orders must unlock at their required level")
	OrderManager.select_order("ai_inference_002")
	var ai_result: Dictionary = OrderManager.evaluate(ai_build)
	assert(ai_result["success"], "Next-generation AI build must meet the advanced contract: %s" % [ai_result["reason"]])
	GameState.level = original_level_for_progression
	GameState.reputation = original_reputation_for_progression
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
	assert(CableManager.network_bandwidth_mbps() >= 200000, "Network diagnostics must use cable throughput")
	CableManager.remove_connection(GameState.cable_connections.size() - 1)
	CableManager.add_cable("LinkTrace_Cable_003")
	var invalid_endpoint_result: Dictionary = CableManager.route_cable("Unknown NIC", "Fabric Switch", "LinkTrace_Cable_003")
	assert(not invalid_endpoint_result["success"], "Network cable must reject unsupported endpoints")
	CableManager.remove_cable("LinkTrace_Cable_003")
	CableManager.add_cable("GridLine_Cable_001")
	var invalid_power_endpoint_result: Dictionary = CableManager.route_cable("Server PSU", "Unknown PDU", "GridLine_Cable_001")
	assert(not invalid_power_endpoint_result["success"], "Power cable must reject unsupported endpoints")
	var power_result: Dictionary = CableManager.route_cable("PDU", "Server PSU", "GridLine_Cable_001")
	assert(power_result["success"] and CableManager.power_connected(), "Power tests must require an actual PSU-to-PDU connection")
	CableManager.remove_connection(GameState.cable_connections.size() - 1)
	var rack_profile: Array[Dictionary] = [
		{"power_watts": 3500},
		{"power_watts": 4200}
	]
	assert(FacilitySimulationScript.rack_power_watts(rack_profile) == 7700, "Rack electrical load must aggregate installed server draw")
	var mounted_build_profile: Array[Dictionary] = [{
		"power_watts": 900,
		"online": true,
		"build": build.parts.duplicate(true)
	}]
	assert(
		FacilitySimulationScript.estimate_total_power(build, ComponentDatabase, mounted_build_profile) == 900,
		"Diagnostics must not double-count the server currently installed in the rack"
	)
	var cool_room_temperature: float = FacilitySimulationScript.estimate_temperature(build, ComponentDatabase, 0)
	var loaded_rack_temperature: float = FacilitySimulationScript.estimate_temperature(build, ComponentDatabase, 5000)
	assert(loaded_rack_temperature > cool_room_temperature, "Rack power load must raise server operating temperature")
	assert(
		FacilitySimulationScript.estimate_temperature(build, ComponentDatabase, 0, 4.0) < cool_room_temperature,
		"Improved room airflow must reduce operating temperature"
	)
	assert(
		FacilitySimulationScript.estimate_temperature(
			build, ComponentDatabase, 0, 0.0,
			FacilitySimulationScript.cooling_airflow_bonus(FacilitySimulationScript.COOLING_MODE_BOOST)
		) < cool_room_temperature,
		"Boost cooling must reduce operating temperature"
	)
	assert(
		FacilitySimulationScript.cooling_power_watts(FacilitySimulationScript.COOLING_MODE_BOOST) >
		FacilitySimulationScript.cooling_power_watts(FacilitySimulationScript.COOLING_MODE_ECO),
		"Stronger cooling must consume more power"
	)

	var original_contract_state: Dictionary = {
		"order_id": GameState.active_order_id,
		"accepted": GameState.contract_accepted,
		"days": GameState.contract_days_remaining,
		"spent": GameState.contract_budget_spent,
		"reputation": GameState.reputation,
		"money": GameState.money,
		"workdays": GameState.workdays_elapsed,
		"lifetime_expenses": GameState.lifetime_operating_costs,
		"last_expense": GameState.last_daily_expense,
		"cooling_mode": GameState.cooling_mode
	}
	GameState.active_order_id = ""
	GameState.contract_accepted = false
	GameState.contract_days_remaining = 0
	GameState.contract_budget_spent = 0
	GameState.level = maxi(original_level_for_progression, 5)
	GameState.reputation = maxi(int(original_contract_state["reputation"]), 20)
	assert(OrderManager.accept_order("ai_inference_002"), "A valid work order must be accepted")
	assert(GameState.contract_days_remaining == OrderManager.get_order("ai_inference_002").deadline_days, "Accepted work order must initialize its deadline")
	assert(OrderManager.can_purchase(11500), "Purchases within the active work order budget must be allowed")
	assert(not OrderManager.can_purchase(11501), "Purchases above the active work order budget must be rejected")
	assert(OrderManager.record_purchase(500), "Allowed contract purchases must update budget usage")
	assert(GameState.contract_budget_spent == 500, "Contract purchase budget must be tracked")
	assert(not OrderManager.select_order("edge_media_001"), "An accepted contract cannot be replaced from the selector")
	var saved_money: int = GameState.money
	var saved_inventory: Dictionary = GameState.inventory.duplicate(true)
	GameState.money = 200000
	GameState.contract_budget_spent = OrderManager.get_order("ai_inference_002").budget
	assert(not EconomyManager.purchase("cpu_helios"), "Purchasing beyond the accepted contract budget must fail")
	assert(GameState.money == 200000 and GameState.inventory == saved_inventory, "Rejected over-budget purchase must not change balance or inventory")
	GameState.money = saved_money
	GameState.inventory = saved_inventory
	GameState.contract_budget_spent = 500
	var saved_cooling_mode: int = GameState.cooling_mode
	GameState.cooling_mode = FacilitySimulationScript.COOLING_MODE_ECO
	var eco_cost_estimate: Dictionary = EconomyManager.estimate_daily_operating_cost()
	GameState.cooling_mode = FacilitySimulationScript.COOLING_MODE_BOOST
	var boost_cost_estimate: Dictionary = EconomyManager.estimate_daily_operating_cost()
	assert(
		int(boost_cost_estimate["electricity"]) > int(eco_cost_estimate["electricity"]),
		"Boost cooling must increase the daily electricity bill"
	)
	GameState.cooling_mode = saved_cooling_mode
	var daily_cost_estimate: Dictionary = EconomyManager.estimate_daily_operating_cost()
	var money_before_workday: int = GameState.money
	var workdays_before: int = GameState.workdays_elapsed
	var workday_result: Dictionary = OrderManager.advance_workday()
	assert(workday_result["success"] and not workday_result["expired"], "Ending a workday must advance an unexpired contract")
	assert(GameState.money == money_before_workday - int(daily_cost_estimate["total"]), "Ending a workday must collect rent and electricity")
	assert(GameState.workdays_elapsed == workdays_before + 1, "Paid workdays must be recorded")
	var days_before_unpaid_workday: int = GameState.contract_days_remaining
	var money_before_unpaid_workday: int = GameState.money
	GameState.money = 0
	var unpaid_workday_result: Dictionary = OrderManager.advance_workday()
	assert(not unpaid_workday_result["success"], "A workday must not advance when operating expenses cannot be paid")
	assert(GameState.contract_days_remaining == days_before_unpaid_workday, "Unpaid operating expenses must not consume contract time")
	GameState.money = money_before_unpaid_workday
	GameState.contract_days_remaining = 1
	var reputation_before_expiry: int = GameState.reputation
	var expiry_result: Dictionary = OrderManager.advance_workday()
	assert(expiry_result["success"] and expiry_result["expired"], "Contract must expire when its final day ends")
	assert(not GameState.contract_accepted and GameState.active_order_id.is_empty(), "Expired contract must be cleared")
	assert(GameState.reputation == maxi(0, reputation_before_expiry - 5), "Expired contract must apply the reputation penalty")
	GameState.active_order_id = original_contract_state["order_id"]
	GameState.contract_accepted = original_contract_state["accepted"]
	GameState.contract_days_remaining = original_contract_state["days"]
	GameState.contract_budget_spent = original_contract_state["spent"]
	GameState.reputation = original_contract_state["reputation"]
	GameState.money = original_contract_state["money"]
	GameState.workdays_elapsed = original_contract_state["workdays"]
	GameState.lifetime_operating_costs = original_contract_state["lifetime_expenses"]
	GameState.last_daily_expense = original_contract_state["last_expense"]
	GameState.cooling_mode = original_contract_state["cooling_mode"]
	var saved_build_before_completion: ServerBuildScript = GameState.server_build.duplicate(true) as ServerBuildScript
	var saved_money_before_completion: int = GameState.money
	var saved_xp_before_completion: int = GameState.xp
	var saved_level_before_completion: int = GameState.level
	var saved_reputation_before_completion: int = GameState.reputation
	GameState.contract_accepted = false
	GameState.contract_days_remaining = 0
	GameState.contract_budget_spent = 0
	GameState.level = maxi(saved_level_before_completion, 5)
	GameState.reputation = maxi(saved_reputation_before_completion, 20)
	ai_build.parts["psu"] = "psu_grid1600"
	GameState.server_build = ai_build
	assert(OrderManager.accept_order("ai_inference_002"), "A second valid contract must be accepted for completion testing")
	var completion_order: OrderDataScript = OrderManager.get_order("ai_inference_002")
	assert(OrderManager.complete_order(), "A valid accepted contract must complete successfully")
	assert(GameState.money == saved_money_before_completion + completion_order.reward, "Successful contract completion must pay its reward")
	assert(not GameState.contract_accepted and GameState.active_order_id.is_empty(), "Completed contract must be cleared")
	GameState.server_build = saved_build_before_completion
	GameState.money = saved_money_before_completion
	GameState.xp = saved_xp_before_completion
	GameState.level = saved_level_before_completion
	GameState.reputation = saved_reputation_before_completion
	GameState.active_order_id = original_contract_state["order_id"]
	GameState.contract_accepted = original_contract_state["accepted"]
	GameState.contract_days_remaining = original_contract_state["days"]
	GameState.contract_budget_spent = original_contract_state["spent"]
	GameState.level = original_level_for_progression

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
		var standard_component: ComponentDataScript = ComponentDatabase.get_component("cpu_helios")
		var standard_model: Node3D = ComponentAssetFactoryScript.make_model(standard_component)
		var standard_mesh: MeshInstance3D = _find_mesh_instance(standard_model)
		assert(standard_mesh != null and standard_mesh.mesh != null, "Catalog model must expose its authored mesh")
		var standard_material: Material = standard_mesh.mesh.surface_get_material(0)
		assert(
			standard_material is StandardMaterial3D and (standard_material as StandardMaterial3D).albedo_texture != null,
			"Imported model material must resolve its shared component-type color texture"
		)
		assert(
			(standard_material as StandardMaterial3D).normal_texture != null and
			(standard_material as StandardMaterial3D).roughness_texture != null,
			"Imported model material must retain shared normal and roughness detail"
		)
		standard_model.queue_free()
		var accelerator_vertex_count: int = _mesh_vertex_count(model)
		assert(accelerator_vertex_count >= 3000, "The authored accelerator must retain its detailed geometry (%d vertices)" % accelerator_vertex_count)
		model.queue_free()

	var original_money: int = GameState.money
	GameState.money = 0
	assert(not EconomyManager.purchase("cpu_helios"), "Purchase must fail with insufficient funds")
	assert(GameState.money == 0, "Failed purchase must not change balance")
	var valid_save: Dictionary = {
		"version": 5, "money": 0, "xp": 0, "level": 1, "reputation": 0,
		"inventory": {}, "active_order_id": "", "contract_accepted": false,
		"contract_days_remaining": 0, "contract_budget_spent": 0, "server_build": {},
		"workdays_elapsed": 0, "lifetime_operating_costs": 0, "last_daily_expense": 0,
		"cooling_mode": 1,
		"owned_licenses": [],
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
	var legacy_save: Dictionary = valid_save.duplicate(true)
	legacy_save["version"] = 1
	legacy_save.erase("contract_accepted")
	legacy_save.erase("contract_days_remaining")
	legacy_save.erase("contract_budget_spent")
	legacy_save.erase("cooling_mode")
	legacy_save.erase("owned_licenses")
	var migrated_save: Dictionary = SaveManager._migrate_save(legacy_save)
	assert(SaveManager._validate_save(migrated_save).is_empty(), "Version 1 saves must migrate to the current contract schema")
	legacy_save["active_order_id"] = "edge_media_001"
	migrated_save = SaveManager._migrate_save(legacy_save)
	assert(migrated_save["contract_accepted"] and migrated_save["contract_days_remaining"] == OrderManager.get_order("edge_media_001").deadline_days, "Legacy active work orders must migrate with their original deadline")
	assert(SaveManager._validate_save(migrated_save).is_empty(), "Migrated active work orders must remain valid")
	var version_two_save: Dictionary = valid_save.duplicate(true)
	version_two_save["version"] = 2
	version_two_save.erase("workdays_elapsed")
	version_two_save.erase("lifetime_operating_costs")
	version_two_save.erase("last_daily_expense")
	version_two_save.erase("cooling_mode")
	version_two_save.erase("owned_licenses")
	var migrated_v2_save: Dictionary = SaveManager._migrate_save(version_two_save)
	assert(SaveManager._validate_save(migrated_v2_save).is_empty(), "Version 2 saves must migrate to the current finance schema")
	var version_three_save: Dictionary = valid_save.duplicate(true)
	version_three_save["version"] = 3
	version_three_save.erase("cooling_mode")
	version_three_save.erase("owned_licenses")
	var migrated_v3_save: Dictionary = SaveManager._migrate_save(version_three_save)
	assert(migrated_v3_save["cooling_mode"] == 1, "Version 3 saves must migrate to balanced cooling")
	assert(SaveManager._validate_save(migrated_v3_save).is_empty(), "Version 3 saves must migrate to the current cooling schema")
	var version_four_save: Dictionary = valid_save.duplicate(true)
	version_four_save["version"] = 4
	version_four_save.erase("owned_licenses")
	var migrated_v4_save: Dictionary = SaveManager._migrate_save(version_four_save)
	assert(migrated_v4_save["owned_licenses"].is_empty(), "Version 4 saves must migrate without granting paid licenses")
	assert(SaveManager._validate_save(migrated_v4_save).is_empty(), "Version 4 saves must migrate to the current license schema")
	var invalid_cooling_save: Dictionary = valid_save.duplicate(true)
	invalid_cooling_save["cooling_mode"] = 3
	assert(not SaveManager._validate_save(invalid_cooling_save).is_empty(), "Unsupported cooling modes must be rejected in saves")
	var invalid_license_save: Dictionary = valid_save.duplicate(true)
	invalid_license_save["owned_licenses"] = ["unknown_license"]
	assert(not SaveManager._validate_save(invalid_license_save).is_empty(), "Saves must reject unknown license IDs")
	assert(GameState.money == 0, "Save validation must not mutate player state")
	GameState.money = original_money

	var order: OrderDataScript = OrderManager.get_order("edge_media_001")
	assert(order != null, "Starter order resource must load")
	print("Core tests passed: compatibility, invalid data, economy, order resource.")
	get_tree().quit()
