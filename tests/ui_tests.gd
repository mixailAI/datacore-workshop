extends Node

const OrderDataScript = preload("res://scripts/data/order_data.gd")
const ComponentDataScript = preload("res://scripts/data/component_data.gd")

func _ready() -> void:
	var original_locale: String = LocaleManager.locale
	var original_theme: String = LocaleManager.room_theme
	var original_layout: String = LocaleManager.room_layout
	var original_mouse_sensitivity: float = LocaleManager.mouse_sensitivity
	var original_touch_sensitivity: float = LocaleManager.touch_sensitivity
	var original_build: Resource = GameState.server_build.duplicate(true)
	var original_inventory: Dictionary = GameState.inventory.duplicate(true)
	var original_money: int = GameState.money
	LocaleManager.set_locale("en")
	assert(LocaleManager.diagnostic_error("CPU socket does not match motherboard") == "CPU socket does not match the motherboard.", "Diagnostic compatibility errors must be localized in English")
	assert(LocaleManager.diagnostic_error("Missing component: cpu") == "Required component is missing: cpu.", "Parameterized diagnostic errors must be localized")
	assert(LocaleManager.diagnostic_error("Thermal limit exceeded: 91 C > 82 C") == "Thermal limit exceeded: 91 °C > 82 °C.", "Thermal diagnostics must preserve measured values")
	assert(LocaleManager.diagnostic_error("CPU socket does not match motherboard\nInsufficient RAM") == "CPU socket does not match the motherboard.\nInsufficient RAM.", "Combined order diagnostics must localize each issue")
	LocaleManager.set_locale("ru")
	assert(LocaleManager.diagnostic_error("CPU socket does not match motherboard") == "Сокет процессора не совпадает с материнской платой.", "Diagnostic compatibility errors must be localized in Russian")
	LocaleManager.set_locale(original_locale)
	var original_rack_servers: Array[Dictionary] = GameState.rack_servers.duplicate(true)
	var original_rack_used_u: int = GameState.rack_used_u
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var original_cooling_mode: int = GameState.cooling_mode
	var original_owned_licenses: Array[String] = GameState.owned_licenses.duplicate()
	var original_license_balance: int = GameState.money
	var original_license_level: int = GameState.level
	var original_license_reputation: int = GameState.reputation
	GameState.owned_licenses.clear()
	LocaleManager.set_locale("en")
	game.call("_refresh_hud")
	assert((game.get("hud") as Label).text.begins_with("LV."), "HUD progression must follow the selected language")
	var current_rank_name: String = ClientRankManager.get_current_rank(GameState.reputation).display_name("en")
	assert((game.get("hud") as Label).text.contains(current_rank_name), "HUD must display the current customer relationship tier")
	assert((game.get("inventory_label") as Label).text.begins_with("PARTS "), "HUD inventory label must be localized")
	game.set("diagnostics_passed", true)
	game.call("_open_panel", "diagnostics")
	game.call("_cycle_cooling_mode")
	assert(GameState.cooling_mode == (original_cooling_mode + 1) % 3, "Cooling control must cycle through its three operating modes")
	assert(not game.get("diagnostics_passed"), "Changing cooling must invalidate a previous diagnostic pass")
	GameState.cooling_mode = original_cooling_mode
	game.call("_open_panel", "diagnostics")
	game.call("_show_diagnostics_result", {
		"post": false,
		"temperature_c": 91,
		"estimated_power": 500,
		"performance": 100,
		"errors": ["CPU socket does not match motherboard"]
	})
	var report_labels: Array[Node] = game.get("panel_content").find_children("*", "Label", true, false)
	var localized_report_error: bool = false
	for report_label: Node in report_labels:
		if (report_label as Label).text.contains("CPU socket does not match the motherboard."):
			localized_report_error = true
	assert(localized_report_error, "Diagnostic report must render localized compatibility errors")
	LocaleManager.set_locale("ru")
	game.call("_open_panel", "cabling")
	var cabling_labels: Array[Node] = game.get("panel_content").find_children("*", "Label", true, false)
	var localized_cabling_summary: bool = false
	for cabling_label: Node in cabling_labels:
		if (cabling_label as Label).text.begins_with("Питание:"):
			localized_cabling_summary = true
	assert(localized_cabling_summary, "Cabling summary must be localized")
	game.call("_close_panel")
	LocaleManager.set_locale(original_locale)
	var original_order_id: String = GameState.active_order_id
	var original_contract_accepted: bool = GameState.contract_accepted
	var original_contract_days: int = GameState.contract_days_remaining
	var original_contract_spent: int = GameState.contract_budget_spent
	var original_reputation: int = GameState.reputation
	var original_workdays_elapsed: int = GameState.workdays_elapsed
	var original_lifetime_costs: int = GameState.lifetime_operating_costs
	var original_last_expense: int = GameState.last_daily_expense
	var original_level: int = GameState.level
	GameState.contract_accepted = false
	GameState.contract_days_remaining = 0
	GameState.contract_budget_spent = 0
	game.call("_on_station_interacted", "client")
	assert(game.get("active_panel") == "client", "Interacting with the customer station must open its dialogue")
	var client_content: VBoxContainer = game.get("panel_content")
	assert(client_content.get_child(1).text.contains(OrderManager.get_order(GameState.active_order_id).client_name), "Client dialogue must name the active contract customer")
	var client_buttons: Array[Node] = client_content.find_children("*", "Button", true, false)
	var handoff_button_found: bool = false
	for client_button: Node in client_buttons:
		if (client_button as Button).text == LocaleManager.text("client_deliver"):
			handoff_button_found = true
			assert((client_button as Button).disabled, "Customer handoff must be disabled until a contract is accepted")
	assert(handoff_button_found, "Customer handoff action must be present in the dialogue")
	game.call("_close_panel")
	GameState.contract_accepted = false
	GameState.contract_days_remaining = 0
	GameState.contract_budget_spent = 0
	GameState.level = 1
	assert(OrderManager.select_order("edge_media_001"), "UI contract test must select a known contract")
	game.call("_open_panel", "orders")
	var contract_selectors: Array[Node] = game.get("panel_content").find_children("*", "OptionButton", true, false)
	assert(contract_selectors.size() == 1, "Order terminal must display its contract selector")
	assert(game.get("panel_content").find_children("*", "ProgressBar", true, false).size() == 1, "Order terminal must visualize progress toward the next client rank")
	assert(
		(contract_selectors[0] as OptionButton).item_count <= OrderManager.OFFER_COUNT + 4,
		"Contract selector must show the rotating offers, current contract, and only a small locked preview"
	)
	var rotation_hint_found: bool = false
	for rotation_label: Node in game.get("panel_content").find_children("*", "Label", true, false):
		if (rotation_label as Label).text == LocaleManager.text("contract_rotation_hint") % OrderManager.days_until_offer_rotation():
			rotation_hint_found = true
	assert(rotation_hint_found, "Order terminal must show when the offer board refreshes")
	var locked_contract_index: int = -1
	for index: int in range((contract_selectors[0] as OptionButton).item_count):
		if (contract_selectors[0] as OptionButton).is_item_disabled(index):
			locked_contract_index = index
			break
	assert(locked_contract_index >= 0, "The contract board must preview locked future work")
	var locked_order_id: String = str((contract_selectors[0] as OptionButton).get_item_metadata(locked_contract_index))
	var locked_order: OrderDataScript = OrderManager.get_order(locked_order_id)
	var lock_label: String = LocaleManager.text("order_locked") % [
		OrderManager.required_level(locked_order), OrderManager.required_reputation(locked_order)
	]
	assert((contract_selectors[0] as OptionButton).get_item_text(locked_contract_index).contains(lock_label), "Locked previews must show both level and reputation requirements")
	game.call("_close_panel")
	var available_order: OrderDataScript = OrderManager.get_order(GameState.active_order_id)
	game.call("_accept_contract", available_order.id)
	assert(GameState.contract_accepted, "Accepting a contract from the terminal must activate it")
	assert(GameState.contract_days_remaining == available_order.deadline_days, "Accepted contract must show its configured deadline")
	var accepted_days: int = GameState.contract_days_remaining
	game.call("_end_workday")
	assert(GameState.contract_days_remaining == accepted_days - 1, "Ending a workday must update the visible contract deadline")
	GameState.active_order_id = original_order_id
	GameState.contract_accepted = original_contract_accepted
	GameState.contract_days_remaining = original_contract_days
	GameState.contract_budget_spent = original_contract_spent
	GameState.reputation = original_reputation
	GameState.money = original_money
	GameState.workdays_elapsed = original_workdays_elapsed
	GameState.lifetime_operating_costs = original_lifetime_costs
	GameState.last_daily_expense = original_last_expense
	GameState.level = original_level
	game.call("_refresh_client_nameplate")
	game.call("_open_panel", "settings")
	assert(game.get("active_panel") == "settings")
	var player: CharacterBody3D = game.get("player")
	assert(not player.controls_enabled)
	var sliders: Array[Node] = game.get("panel_content").find_children("*", "HSlider", true, false)
	assert(sliders.size() == 2, "Settings must expose separate mouse and touch sensitivity controls")
	var mouse_slider: HSlider = sliders[0] as HSlider
	mouse_slider.value = minf(mouse_slider.max_value, original_mouse_sensitivity + mouse_slider.step)
	assert(is_equal_approx(player.mouse_sensitivity, mouse_slider.value), "Mouse sensitivity must apply immediately")
	get_viewport().size = Vector2i(640, 360)
	game.call("_layout_ui")
	var modal: Control = game.get("panel")
	assert(is_equal_approx(modal.offset_left, 12.0) and is_equal_approx(modal.offset_right, -12.0), "Modal panel must fit a narrow viewport")
	assert(game.get("mobile_joystick").visible, "Touch controls must appear on narrow screens")
	var floor_body: StaticBody3D = game.find_child("Floor", true, false)
	var floor_mesh: MeshInstance3D = floor_body.get_child(0)
	var original_color: Color = (floor_mesh.material_override as StandardMaterial3D).albedo_color
	game.call("_on_room_theme_selected", "amber")
	var themed_color: Color = (floor_mesh.material_override as StandardMaterial3D).albedo_color
	assert(original_color != themed_color, "Selecting a room finish must recolor the active workshop")
	var original_bench_position: Vector3 = (game.get("station_roots") as Dictionary)["bench"].position
	game.call("_on_room_layout_selected", "clean_lab")
	var clean_lab_layout: Node3D = game.find_child("RoomLayoutArchitecture", true, false)
	assert(clean_lab_layout.find_child("CleanRoomGlass", true, false) != null, "Clean laboratory layout must add its glass architecture")
	assert((game.get("station_roots") as Dictionary)["bench"].position != original_bench_position, "Changing layouts must reposition work areas")
	game.call("_on_room_layout_selected", original_layout)
	LocaleManager.set_locale("en")
	assert(game.get("panel_title").text == "SETTINGS")
	var supplier_root: Node3D = (game.get("station_roots") as Dictionary)["shop"]
	assert(supplier_root.get_node("StationName").text == "Parts supplier", "Station prompts must switch language with the UI")
	game.call("_close_panel")
	assert(game.get("mode_overlay") != null)
	assert(not player.controls_enabled)
	game.call("_on_room_theme_selected", original_theme)
	game.call("_select_game_mode", GameState.GameMode.HOME_CLOUD)
	assert(player.controls_enabled)
	LocaleManager.set_locale("en")
	game.call("_open_panel", "build")
	assert(game.get("panel_title").text == "ASSEMBLY BAY")
	GameState.server_build.parts = {"cpu": "cpu_helios", "ram": "ram_vector32"}
	game.call("_refresh_assembly_visuals")
	assert(game.get("assembly_preview_parts").size() == 2, "Installed components must appear as 3D assembly preview models")
	assert(game.find_child("AssemblyPreview", true, false).get_child_count() == 2)
	game.call("_submit_order")
	assert(game.get("active_panel") == "diagnostics", "A contract submission must require a successful diagnostics pass")
	GameState.server_build = original_build
	GameState.inventory = original_inventory
	GameState.money = original_money
	GameState.rack_servers = [{"name": "Restored-Server", "build": {}, "power_watts": 500, "u": 2, "online": true}]
	GameState.rack_used_u = 2
	game.call("_sync_rack_visuals")
	assert(game.find_child("RackServer_0", true, false) != null, "Loading rack state must restore the rack server visual")
	GameState.rack_servers = []
	GameState.rack_used_u = 0
	game.call("_sync_rack_visuals")
	assert(game.find_child("RackServer_0", true, false) == null, "Restored rack visuals must be removed when rack state is empty")
	GameState.rack_servers = original_rack_servers
	GameState.rack_used_u = original_rack_used_u
	GameState.cooling_mode = original_cooling_mode
	game.call("_sync_rack_visuals")
	game.call("_refresh_assembly_visuals")
	game.call("_close_panel")
	game.call("_open_panel", "shop")
	var supplier_buttons: Array[Node] = game.get("panel_content").find_children("*", "Button", true, false)
	var licenses_button: Button
	for supplier_button: Node in supplier_buttons:
		if (supplier_button as Button).text == LocaleManager.text("shop_licenses"):
			licenses_button = supplier_button as Button
			break
	assert(licenses_button != null, "Supplier catalog must expose license management")
	licenses_button.emit_signal("pressed")
	await get_tree().process_frame
	assert(game.get("active_panel") == "licenses", "License management must open from the supplier")
	assert(game.get("panel_title").text == LocaleManager.text("licenses_title"))
	assert(game.get("panel_content").find_children("*", "PanelContainer", true, false).size() == 3, "License catalog must show all three data-driven licenses")
	var accelerator_license: Resource = LicenseManager.get_license("accelerator_integration")
	assert(accelerator_license != null, "Accelerator license Resource must be available")
	GameState.money = 20000
	GameState.level = 3
	GameState.reputation = 15
	game.call("_open_panel", "licenses")
	var license_buttons: Array[Node] = game.get("panel_content").find_children("*", "Button", true, false)
	var accelerator_license_button: Button
	for license_button: Node in license_buttons:
		if (license_button as Button).text == LocaleManager.text("license_buy") % accelerator_license.price:
			accelerator_license_button = license_button as Button
			break
	assert(accelerator_license_button != null and not accelerator_license_button.disabled, "Eligible license purchase must be enabled")
	accelerator_license_button.emit_signal("pressed")
	await get_tree().process_frame
	assert(GameState.owned_licenses.has("accelerator_integration"), "Purchasing a license in the UI must persist the unlock in game state")
	GameState.owned_licenses = original_owned_licenses
	GameState.money = original_license_balance
	GameState.level = original_license_level
	GameState.reputation = original_license_reputation
	game.call("_close_panel")
	game.call("_open_panel", "shop")
	assert(game.get("shop_results").get_child_count() == 32, "Large supplier catalog must create only the first page of item cards")
	var more_button: Button = game.get("shop_more_button")
	assert(more_button.visible, "Supplier must offer another page when the catalog has more results")
	more_button.emit_signal("pressed")
	assert(game.get("shop_results").get_child_count() == 64, "Supplier pagination must append one bounded page at a time")
	var shop_search: LineEdit = game.get("shop_search")
	shop_search.text = "cpu_helios"
	game.call("_refresh_shop_results", "")
	assert(game.get("shop_results").get_child_count() == 1, "Supplier search must filter catalog entries by component ID")
	var supplier_details: VBoxContainer = game.get("shop_results").get_child(0).get_child(0).get_child(1)
	var cpu_helios: ComponentDataScript = ComponentDatabase.get_component("cpu_helios")
	assert(
		(supplier_details.get_child(1) as Label).text.contains(LocaleManager.text("condition_refurbished")),
		"Supplier cards must expose the component condition"
	)
	assert(
		(supplier_details.get_child(2) as Label).text ==
		LocaleManager.text("shop_market_price") % [EconomyManager.current_price("cpu_helios"), cpu_helios.price],
		"Supplier cards must show the exact current and base prices"
	)
	var supplier_buy_buttons: Array[Node] = game.get("shop_results").find_children("*", "Button", true, false)
	assert(
		supplier_buy_buttons.size() == 1 and
		(supplier_buy_buttons[0] as Button).text == LocaleManager.text("shop_buy") % EconomyManager.current_price("cpu_helios"),
		"Supplier purchase buttons must use the current market price"
	)
	GameState.money = 10000
	var purchase_balance: int = GameState.money
	game.call("_purchase", "cpu_helios")
	assert(GameState.money < purchase_balance, "Buying a filtered supplier item must charge the player")
	assert((game.get("shop_search") as LineEdit).text == "cpu_helios", "Purchases must preserve the current supplier search")
	var card_stock: Label = game.get("shop_results").get_child(0).get_child(0).get_child(1).get_child(3)
	assert(card_stock.text.ends_with("1"), "Supplier card stock must refresh immediately after purchase")
	var category_picker: OptionButton = game.get("shop_category")
	category_picker.select(2)
	game.call("_refresh_shop_results", "")
	assert(game.get("shop_results").get_child_count() == 1 and game.get("shop_results").get_child(0) is Label, "Category filter must show an empty-state message when no items match")
	category_picker.select(0)
	shop_search.clear()
	game.call("_refresh_shop_results", "")
	assert(game.get("shop_results").get_child_count() == 32, "Returning to all categories must restore the first supplier page")
	shop_search.text = "accelerator_atlas96"
	game.call("_refresh_shop_results", "")
	var accelerator_buttons: Array[Node] = game.get("shop_results").find_children("*", "Button", true, false)
	assert(accelerator_buttons.size() == 1 and (accelerator_buttons[0] as Button).text == LocaleManager.text("license_required"), "Unlicensed accelerators must link to the license catalog")
	(accelerator_buttons[0] as Button).emit_signal("pressed")
	await get_tree().process_frame
	assert(game.get("active_panel") == "licenses", "Selecting a locked component must open license management")
	game.call("_close_panel")
	game.call("_open_panel", "shop")
	GameState.owned_licenses = original_owned_licenses
	game.call("_close_panel")
	game.call("_open_panel", "client")
	var english_dialogue: Label = game.get("panel_content").get_child(1)
	assert(english_dialogue.text.begins_with("“Hello!"), "Client dialogue must follow the selected language")
	assert((game.get("panel_content").get_child(2) as Label).text.contains("Client standing:"), "Client dialogue must show the operator's current relationship rank")
	LocaleManager.set_locale(original_locale)
	LocaleManager.set_mouse_sensitivity(original_mouse_sensitivity)
	LocaleManager.set_touch_sensitivity(original_touch_sensitivity)
	LocaleManager.save_settings()
	game.queue_free()
	print("Client dialogue, assembly preview, room layouts, responsive controls, and localization passed")
	get_tree().quit()
