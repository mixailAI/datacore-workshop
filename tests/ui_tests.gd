extends Node

func _ready() -> void:
	var original_locale: String = LocaleManager.locale
	var original_theme: String = LocaleManager.room_theme
	var original_layout: String = LocaleManager.room_layout
	var original_mouse_sensitivity: float = LocaleManager.mouse_sensitivity
	var original_touch_sensitivity: float = LocaleManager.touch_sensitivity
	var original_build: Resource = GameState.server_build.duplicate(true)
	var original_inventory: Dictionary = GameState.inventory.duplicate(true)
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.call("_on_station_interacted", "client")
	assert(game.get("active_panel") == "client", "Interacting with the customer station must open its dialogue")
	var client_content: VBoxContainer = game.get("panel_content")
	assert(client_content.get_child(1).text.contains(OrderManager.get_order(GameState.active_order_id).client_name), "Client dialogue must name the active contract customer")
	game.call("_close_panel")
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
	GameState.server_build = original_build
	GameState.inventory = original_inventory
	game.call("_refresh_assembly_visuals")
	game.call("_close_panel")
	game.call("_open_panel", "client")
	var english_dialogue: Label = game.get("panel_content").get_child(1)
	assert(english_dialogue.text.begins_with("“Hello!"), "Client dialogue must follow the selected language")
	LocaleManager.set_locale(original_locale)
	LocaleManager.set_mouse_sensitivity(original_mouse_sensitivity)
	LocaleManager.set_touch_sensitivity(original_touch_sensitivity)
	LocaleManager.save_settings()
	game.queue_free()
	print("Client dialogue, assembly preview, room layouts, responsive controls, and localization passed")
	get_tree().quit()
