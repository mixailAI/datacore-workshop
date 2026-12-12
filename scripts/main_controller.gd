extends Node3D

const PLAYER_SCRIPT: Script = preload("res://scripts/player_controller.gd")
const ORDER_ID: String = "edge_media_001"

var player: CharacterBody3D
var hud: Label
var prompt: Label
var panel: PanelContainer
var panel_content: VBoxContainer
var status_label: Label
var active_panel: String = ""
var installed: Dictionary = {}

func _ready() -> void:
	_build_room()
	_build_player()
	_build_ui()
	OrderManager.select_order(ORDER_ID)
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		SaveManager.load_game()
	_sync_build_from_state()
	_refresh_hud()

func _process(_delta: float) -> void:
	if player == null:
		return
	var ray: RayCast3D = player.get_node("Head/Camera3D/RayCast3D")
	prompt.text = "[E] " + str(ray.get_collider().get_meta("station_name")) if ray.is_colliding() and ray.get_collider().has_meta("station_name") else "WASD — движение  |  мышь — обзор  |  E — взаимодействие"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_inventory"):
		_open_panel("build")
	elif event.is_action_pressed("toggle_terminal"):
		_open_panel("orders")
	elif event.is_action_pressed("cancel") and active_panel != "":
		_close_panel()

func _on_station_interacted(station_id: String) -> void:
	match station_id:
		"shop": _open_panel("shop")
		"bench": _open_panel("build")
		"terminal": _open_panel("orders")
		"rack": _open_panel("diagnostics")

func _build_room() -> void:
	_add_box("Floor", Vector3(12.0, 0.2, 12.0), Vector3(0.0, -0.1, 0.0), Color(0.12, 0.16, 0.2), true)
	_add_box("BackWall", Vector3(12.0, 4.0, 0.2), Vector3(0.0, 2.0, -6.0), Color(0.08, 0.11, 0.15), true)
	_add_box("LeftWall", Vector3(0.2, 4.0, 12.0), Vector3(-6.0, 2.0, 0.0), Color(0.08, 0.11, 0.15), true)
	_add_box("RightWall", Vector3(0.2, 4.0, 12.0), Vector3(6.0, 2.0, 0.0), Color(0.08, 0.11, 0.15), true)
	_add_box("Ceiling", Vector3(12.0, 0.2, 12.0), Vector3(0.0, 4.0, 0.0), Color(0.07, 0.09, 0.12), true)
	_add_station("Supplier", "Каталог поставщика", "shop", Vector3(-3.5, 0.8, -2.0), Vector3(1.2, 1.6, 0.8), Color(0.1, 0.42, 0.5))
	_add_station("Workbench", "Сборочный стол", "bench", Vector3(0.0, 0.5, -2.5), Vector3(2.0, 1.0, 1.0), Color(0.24, 0.42, 0.3))
	_add_station("OrderTerminal", "Терминал заказов", "terminal", Vector3(3.2, 0.9, -2.0), Vector3(1.0, 1.8, 0.7), Color(0.44, 0.29, 0.12))
	_add_station("Rack", "Стойка / диагностика", "rack", Vector3(4.0, 1.2, 1.5), Vector3(1.2, 2.4, 0.9), Color(0.25, 0.29, 0.39))
	var environment: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.04, 0.065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.66, 0.78)
	env.ambient_light_energy = 0.65
	environment.environment = env
	add_child(environment)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55.0, -25.0, 0.0)
	light.light_energy = 0.9
	add_child(light)

func _add_station(node_name: String, station_name: String, station_id: String, position: Vector3, size: Vector3, color: Color) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = position
	body.set_meta("station_id", station_id)
	body.set_meta("station_name", station_name)
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _material(color)
	body.add_child(mesh_instance)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	var label: Label3D = Label3D.new()
	label.text = station_name
	label.position = position + Vector3(0.0, size.y * 0.5 + 0.35, 0.0)
	label.font_size = 32
	label.modulate = Color(0.72, 0.9, 1.0)
	add_child(label)

func _add_box(node_name: String, size: Vector3, position: Vector3, color: Color, collision_enabled: bool) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = position
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _material(color)
	body.add_child(mesh_instance)
	if collision_enabled:
		var collision: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
	add_child(body)

func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.72
	return material

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = Vector3(0.0, 1.0, 3.5)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.7
	collision.shape = capsule
	player.add_child(collision)
	var head: Node3D = Node3D.new()
	head.name = "Head"
	head.position.y = 0.58
	player.add_child(head)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	head.add_child(camera)
	var ray: RayCast3D = RayCast3D.new()
	ray.name = "RayCast3D"
	ray.target_position = Vector3(0.0, 0.0, -3.2)
	ray.collide_with_areas = true
	camera.add_child(ray)
	add_child(player)

func _build_ui() -> void:
	EventBus.station_interacted.connect(_on_station_interacted)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(18.0, 14.0)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color(0.72, 0.91, 1.0))
	layer.add_child(hud)
	prompt = Label.new()
	prompt.anchor_left = 0.0
	prompt.anchor_right = 1.0
	prompt.anchor_top = 1.0
	prompt.anchor_bottom = 1.0
	prompt.offset_top = -52.0
	prompt.offset_bottom = -18.0
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 17)
	prompt.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	layer.add_child(prompt)
	panel = PanelContainer.new()
	panel.position = Vector2(250.0, 80.0)
	panel.size = Vector2(780.0, 560.0)
	panel.visible = false
	layer.add_child(panel)
	panel_content = VBoxContainer.new()
	panel_content.add_theme_constant_override("separation", 10)
	panel.add_child(panel_content)
	status_label = Label.new()
	status_label.add_theme_color_override("font_color", Color(0.55, 0.9, 0.68))
	layer.add_child(status_label)
	status_label.position = Vector2(18.0, 660.0)
	var help: Label = Label.new()
	help.text = "DataCore Workshop  •  E: взаимодействие  •  I: сборка  •  T: заказы  •  Esc: закрыть"
	help.position = Vector2(18.0, 688.0)
	help.add_theme_color_override("font_color", Color(0.5, 0.59, 0.68))
	layer.add_child(help)

func _open_panel(panel_name: String) -> void:
	active_panel = panel_name
	panel.visible = true
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_panel()
	match panel_name:
		"shop": _show_shop()
		"build": _show_build()
		"orders": _show_order()
		"diagnostics": _show_diagnostics()

func _close_panel() -> void:
	panel.visible = false
	active_panel = ""
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _clear_panel() -> void:
	for child: Node in panel_content.get_children():
		child.queue_free()

func _add_title(text: String) -> void:
	var title: Label = Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	panel_content.add_child(title)

func _add_button(text: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.y = 38.0
	button.pressed.connect(callback)
	panel_content.add_child(button)

func _show_shop() -> void:
	_add_title("ПОСТАВЩИК / каталог оборудования")
	var money: Label = Label.new()
	money.text = "Баланс: %s cr — кликни компонент, чтобы купить" % GameState.money
	panel_content.add_child(money)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_content.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for component: ComponentData in ComponentDatabase.get_all_components():
		var button: Button = Button.new()
		button.text = "%s  —  %s cr  |  %s" % [component.display_name, component.price, _component_detail(component)]
		button.custom_minimum_size.y = 38.0
		button.pressed.connect(_purchase.bind(component.id))
		list.add_child(button)
	_add_button("Закрыть", _close_panel)

func _component_detail(component: ComponentData) -> String:
	if component.component_type == ComponentData.ComponentType.CPU:
		return "%s / score %s / %s W" % [component.socket, component.performance_score, component.tdp_watts]
	if component.component_type == ComponentData.ComponentType.RAM:
		return "%s / %s GB" % [component.ram_type, component.memory_gb]
	if component.component_type == ComponentData.ComponentType.STORAGE:
		return "%s GB" % component.storage_gb
	if component.component_type == ComponentData.ComponentType.NIC:
		return "%s Mbps" % component.network_mbps
	if component.component_type == ComponentData.ComponentType.PSU:
		return "%s W" % component.power_watts
	return component.socket if component.socket != "" else component.form_factor

func _purchase(component_id: String) -> void:
	var component: ComponentData = ComponentDatabase.get_component(component_id)
	if not EconomyManager.purchase(component_id):
		_set_status("Покупка не выполнена: недостаточно средств или неизвестная деталь.")
		return
	_set_status("Куплено: " + component.display_name)
	_refresh_hud()
	_open_panel("shop")

func _show_build() -> void:
	_add_title("СБОРКА / сборочный стол")
	var hint: Label = Label.new()
	hint.text = "Выбери слот, затем установи деталь из инвентаря. Сборка требует все 8 базовых компонентов."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_content.add_child(hint)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_content.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var slots: Array[String] = ["chassis", "motherboard", "cpu", "cooler", "ram", "storage", "psu", "nic"]
	for slot_name: String in slots:
		var row: HBoxContainer = HBoxContainer.new()
		list.add_child(row)
		var current_id: String = GameState.server_build.get_part_id(slot_name)
		var label: Label = Label.new()
		label.text = "%s: %s" % [slot_name.to_upper(), ComponentDatabase.get_component(current_id).display_name if current_id != "" and ComponentDatabase.get_component(current_id) != null else "—"]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var options: OptionButton = OptionButton.new()
		options.custom_minimum_size.x = 300.0
		options.add_item("Установить из инвентаря")
		options.set_item_metadata(0, "")
		var item_index: int = 1
		for component: ComponentData in ComponentDatabase.get_all_components():
			if _slot_for(component) == slot_name and int(GameState.inventory.get(component.id, 0)) > 0:
				options.add_item("%s (x%s)" % [component.display_name, GameState.inventory[component.id]])
				options.set_item_metadata(item_index, component.id)
				item_index += 1
		options.item_selected.connect(_install_selected.bind(slot_name, options))
		row.add_child(options)
		if current_id != "":
			var remove_button: Button = Button.new()
			remove_button.text = "Снять"
			remove_button.pressed.connect(_remove_part.bind(slot_name))
			row.add_child(remove_button)
	var result: Dictionary = CompatibilityEngine.validate(GameState.server_build, ComponentDatabase)
	var check: Label = Label.new()
	check.text = "Текущий статус: " + ("совместимо" if result["valid"] else "нужна проверка; ошибок: %s" % result["errors"].size())
	check.add_theme_color_override("font_color", Color(0.55, 0.9, 0.68) if result["valid"] else Color(1.0, 0.72, 0.45))
	panel_content.add_child(check)
	_add_button("ТЕСТИРОВАТЬ СБОРКУ", _run_test)
	_add_button("Закрыть", _close_panel)

func _slot_for(component: ComponentData) -> String:
	match component.component_type:
		ComponentData.ComponentType.CHASSIS: return "chassis"
		ComponentData.ComponentType.MOTHERBOARD: return "motherboard"
		ComponentData.ComponentType.CPU: return "cpu"
		ComponentData.ComponentType.COOLER: return "cooler"
		ComponentData.ComponentType.RAM: return "ram"
		ComponentData.ComponentType.STORAGE: return "storage"
		ComponentData.ComponentType.PSU: return "psu"
		ComponentData.ComponentType.NIC: return "nic"
		_: return ""

func _install_selected(index: int, slot_name: String, options: OptionButton) -> void:
	if index == 0:
		return
	var component_id: String = str(options.get_item_metadata(index))
	if component_id == "":
		return
	var existing: String = GameState.server_build.get_part_id(slot_name)
	if existing != "":
		GameState.add_inventory(existing)
	if not GameState.remove_inventory(component_id):
		return
	GameState.server_build.parts[slot_name] = component_id
	EventBus.build_changed.emit()
	_refresh_hud()
	_open_panel("build")

func _remove_part(slot_name: String) -> void:
	var component_id: String = GameState.server_build.get_part_id(slot_name)
	if component_id != "":
		GameState.add_inventory(component_id)
		GameState.server_build.remove_part(slot_name)
	EventBus.build_changed.emit()
	_open_panel("build")

func _run_test() -> void:
	EventBus.diagnostics_started.emit()
	var compatibility: Dictionary = CompatibilityEngine.validate(GameState.server_build, ComponentDatabase)
	var result: Dictionary = compatibility.duplicate(true)
	result["post"] = compatibility["valid"]
	result["temperature_c"] = 34 + int(compatibility["estimated_power"] / 30)
	result["performance"] = 0
	var cpu: ComponentData = ComponentDatabase.get_component(GameState.server_build.get_part_id("cpu"))
	if cpu != null:
		result["performance"] = cpu.performance_score
	result["success"] = compatibility["valid"] and result["temperature_c"] <= 82
	if result["temperature_c"] > 82:
		result["errors"].append("Перегрев: температура превышает 82 C")
	EventBus.diagnostics_finished.emit(result)
	_set_status("POST: %s  |  %s C  |  Производительность: %s" % ["OK" if result["post"] else "ОШИБКА", result["temperature_c"], result["performance"]])
	_show_diagnostics_result(result)

func _show_diagnostics_result(result: Dictionary) -> void:
	_clear_panel()
	_add_title("РЕЗУЛЬТАТ ДИАГНОСТИКИ")
	var text: Label = Label.new()
	text.text = "POST: %s\nРасчётная температура: %s C\nПотребление: %s W\nBenchmark: %s" % [
		"УСПЕШНО" if result["post"] else "ОШИБКА",
		result["temperature_c"],
		result["estimated_power"],
		result["performance"]
	]
	if not result["errors"].is_empty():
		text.text += "\n\nПроблемы:\n• " + "\n• ".join(result["errors"])
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_content.add_child(text)
	_add_button("Сдать заказ", _submit_order)
	_add_button("Вернуться к сборке", _show_build)
	_add_button("Закрыть", _close_panel)

func _show_diagnostics() -> void:
	_add_title("СТОЙКА / диагностика")
	var explanation: Label = Label.new()
	explanation.text = "Установи сервер на рабочем столе и запусти POST и нагрузочный тест. После успешной проверки можно сдавать заказ в терминале."
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_content.add_child(explanation)
	_add_button("ЗАПУСТИТЬ ДИАГНОСТИКУ", _run_test)
	_add_button("Закрыть", _close_panel)

func _show_order() -> void:
	_add_title("ТЕРМИНАЛ ЗАКАЗОВ")
	var order: OrderData = OrderManager.get_order(ORDER_ID)
	if order == null:
		_set_status("Ошибка: ресурс стартового заказа не загружен.")
		return
	var details: Label = Label.new()
	details.text = "%s\nКлиент: %s\n\n%s\n\nТребования: CPU %s+, RAM %s GB, диск %s GB, сеть %s Mbps.\nЛимит питания: %s W\nБюджет: %s cr  |  Награда: %s cr\nОпыт: %s  |  Репутация: +%s  |  Дедлайн: %s дня" % [
		order.title, order.client_name, order.description, order.min_cpu_score, order.min_ram_gb,
		order.min_storage_gb, order.min_network_mbps, order.max_power_watts, order.budget,
		order.reward, order.xp_reward, order.reputation_reward, order.deadline_days
	]
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_content.add_child(details)
	_add_button("Принять заказ", func() -> void:
		OrderManager.select_order(ORDER_ID)
		_set_status("Заказ принят: " + order.title)
		_refresh_hud()
	)
	_add_button("Проверить и сдать сервер", _submit_order)
	_add_button("Сохранить игру", _save_game)
	_add_button("Загрузить игру", _load_game)
	_add_button("Закрыть", _close_panel)

func _submit_order() -> void:
	var result: Dictionary = OrderManager.evaluate(GameState.server_build)
	if not result["success"]:
		_set_status("Заказ не принят: " + str(result["reason"]))
		if active_panel != "orders":
			_show_diagnostics_result({
				"post": false,
				"temperature_c": CompatibilityEngine.estimate_power(GameState.server_build, ComponentDatabase),
				"estimated_power": CompatibilityEngine.estimate_power(GameState.server_build, ComponentDatabase),
				"performance": 0,
				"errors": [str(result["reason"])]
			})
		return
	if OrderManager.complete_order():
		_set_status("Заказ выполнен! Получено %s cr." % result["reward"])
		_refresh_hud()
	else:
		_set_status("Не удалось завершить заказ.")

func _save_game() -> void:
	_set_status("Сохранение " + ("успешно." if SaveManager.save_game() else "не удалось."))

func _load_game() -> void:
	_set_status("Загрузка " + ("успешна." if SaveManager.load_game() else "не удалась или сейв отсутствует."))
	_refresh_hud()
	_open_panel("orders")

func _sync_build_from_state() -> void:
	installed = GameState.server_build.parts.duplicate(true)

func _refresh_hud() -> void:
	if hud != null:
		hud.text = "DataCore Workshop  |  %s cr  |  Lv.%s  |  Репутация %s  |  Инвентарь %s шт." % [
			GameState.money, GameState.level, GameState.reputation, _inventory_count()
		]

func _inventory_count() -> int:
	var total: int = 0
	for quantity: Variant in GameState.inventory.values():
		total += int(quantity)
	return total

func _set_status(message: String) -> void:
	status_label.text = message
	_refresh_hud()
