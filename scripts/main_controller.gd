extends Node3D

const PLAYER_SCRIPT: Script = preload("res://scripts/player_controller.gd")
const MATERIALS: Script = preload("res://scripts/visuals/procedural_materials.gd")
const ASSET_FACTORY: Script = preload("res://scripts/visuals/component_asset_factory.gd")
const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const ClientRankDataScript = preload("res://scripts/data/client_rank_data.gd")
const LicenseDataScript = preload("res://scripts/data/license_data.gd")
const OrderDataScript = preload("res://scripts/data/order_data.gd")
const CompatibilityEngineScript = preload("res://scripts/systems/compatibility_engine.gd")
const FacilitySimulationScript = preload("res://scripts/systems/facility_simulation.gd")
const ORDER_ID: String = "edge_media_001"

var player: CharacterBody3D
var hud: Label
var prompt: Label
var panel: PanelContainer
var panel_content: VBoxContainer
var panel_title: Label
var dimmer: ColorRect
var balance_label: Label
var inventory_label: Label
var status_label: Label
var active_panel: String = ""
var installed: Dictionary = {}
var mode_overlay: PanelContainer
var reopen_mode_menu: bool = false
var ui_root: Control
var top_bar: PanelContainer
var mobile_up: Button
var mobile_down: Button
var mobile_left: Button
var mobile_right: Button
var mobile_sprint: Button
var mobile_interact: Button
var mobile_joystick: Control
var mobile_grid: Control
var footer_label: Label
var settings_button: Button
var quality_button_ref: Button
var client_nameplate: Label3D
var client_delivery_complete: bool = false
var diagnostics_passed: bool = false
var station_roots: Dictionary = {}
var client_station_root: Node3D
var slot_marker_root: Node3D
var assembly_preview_root: Node3D
var assembly_preview_parts: Dictionary = {}
var layout_architecture_root: Node3D
var shop_search: LineEdit
var shop_category: OptionButton
var shop_results: VBoxContainer
var shop_summary: Label
var shop_balance_label: Label
var shop_more_button: Button
var shop_filter_timer: Timer
var shop_visible_limit: int = 32
var shop_category_types: Array[int] = [
	ComponentDataScript.ComponentType.CPU,
	ComponentDataScript.ComponentType.MOTHERBOARD,
	ComponentDataScript.ComponentType.RAM,
	ComponentDataScript.ComponentType.STORAGE,
	ComponentDataScript.ComponentType.GPU,
	ComponentDataScript.ComponentType.NIC,
	ComponentDataScript.ComponentType.PSU,
	ComponentDataScript.ComponentType.CHASSIS,
	ComponentDataScript.ComponentType.COOLER,
	ComponentDataScript.ComponentType.FAN,
	ComponentDataScript.ComponentType.CABLE,
	ComponentDataScript.ComponentType.SWITCH,
	ComponentDataScript.ComponentType.UPS,
	ComponentDataScript.ComponentType.PDU,
	ComponentDataScript.ComponentType.RACK
]
var bench_slot_nodes: Dictionary = {}
var bench_slot_positions: Dictionary = {}
var rack_slot_nodes: Array[Node3D] = []
var animated_fans: Array[MeshInstance3D] = []

func _ready() -> void:
	shop_filter_timer = Timer.new()
	shop_filter_timer.one_shot = true
	shop_filter_timer.wait_time = 0.18
	shop_filter_timer.timeout.connect(_on_shop_filter_timeout)
	add_child(shop_filter_timer)
	_build_room()
	_refresh_station_labels()
	_apply_room_layout()
	EventBus.build_changed.connect(_refresh_assembly_visuals)
	_build_player()
	_build_ui()
	LocaleManager.locale_changed.connect(_on_locale_changed)
	get_viewport().size_changed.connect(_layout_ui)
	_layout_ui()
	EventBus.component_dropped.connect(_handle_component_drop)
	if OrderManager.get_order(GameState.active_order_id) == null:
		OrderManager.select_order(ORDER_ID)
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		SaveManager.load_game()
		if OrderManager.get_order(GameState.active_order_id) == null:
			OrderManager.select_order(ORDER_ID)
	_sync_build_from_state()
	_refresh_assembly_visuals()
	_sync_rack_visuals()
	_refresh_client_nameplate()
	_refresh_hud()
	_show_mode_menu()

func _process(_delta: float) -> void:
	if player == null:
		return
	for fan: MeshInstance3D in animated_fans:
		fan.rotate_z(_delta * 2.8)
	var ray: RayCast3D = player.get_node("Head/Camera3D/RayCast3D")
	if ray.is_colliding() and ray.get_collider().has_meta("station_name"):
		prompt.text = LocaleManager.text("talk_prompt") if str(ray.get_collider().get_meta("station_id", "")) == "client" else "[E] " + str(ray.get_collider().get_meta("station_name"))
	elif ray.is_colliding() and ray.get_collider() is RigidBody3D:
		prompt.text = LocaleManager.text("pick_up") + str(ray.get_collider().get_meta("component_name"))
	elif player.held_item != null:
		prompt.text = LocaleManager.text("put_down") + str(player.held_item.get_meta("component_name"))
	else:
		prompt.text = LocaleManager.text("move_hint")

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
		"rack": _open_panel("cabling")
		"client": _open_panel("client")

func _build_room() -> void:
	_add_box("Floor", Vector3(18.0, 0.2, 14.0), Vector3(0.0, -0.1, 0.0), Color(0.42, 0.53, 0.64), true, "floor")
	_add_box("BackWall", Vector3(18.0, 5.0, 0.2), Vector3(0.0, 2.5, -7.0), Color(0.28, 0.35, 0.43), true, "steel")
	_add_box("LeftWall", Vector3(0.2, 5.0, 14.0), Vector3(-9.0, 2.5, 0.0), Color(0.25, 0.32, 0.41), true, "steel")
	_add_box("RightWall", Vector3(0.2, 5.0, 14.0), Vector3(9.0, 2.5, 0.0), Color(0.25, 0.32, 0.41), true, "steel")
	_add_box("Ceiling", Vector3(18.0, 0.2, 14.0), Vector3(0.0, 5.0, 0.0), Color(0.19, 0.24, 0.31), true, "steel")
	_add_box("BackWallAccent", Vector3(10.0, 0.035, 0.025), Vector3(0.0, 3.65, -5.87), Color(0.08, 0.7, 0.95), false, "screen", true)
	_add_station("Supplier", "Каталог поставщика", "shop", Vector3(-3.5, 0.8, -2.0), Vector3(1.2, 1.6, 0.8), Color(0.08, 0.67, 0.82))
	_add_station("Workbench", "Сборочный стол", "bench", Vector3(0.0, 0.5, -2.5), Vector3(2.0, 1.0, 1.0), Color(0.25, 0.85, 0.56))
	_add_station("OrderTerminal", "Терминал заказов", "terminal", Vector3(3.2, 0.9, -2.0), Vector3(1.0, 1.8, 0.7), Color(1.0, 0.65, 0.25))
	_add_client_character()
	_add_station("Rack", "Стойка / диагностика", "rack", Vector3(4.0, 1.2, 1.5), Vector3(1.2, 2.4, 0.9), Color(0.42, 0.56, 1.0))
	assembly_preview_root = Node3D.new()
	assembly_preview_root.name = "AssemblyPreview"
	add_child(assembly_preview_root)
	_add_more_room_detail()
	for index: int in range(4):
		var x: float = -4.5 + float(index) * 3.0
		_add_box("CeilingLight_%s" % index, Vector3(1.8, 0.045, 0.16), Vector3(x, 3.86, 0.5), Color(0.55, 0.87, 1.0), false, "screen", true)
	_add_box("CableTray_Back", Vector3(9.0, 0.12, 0.18), Vector3(0.0, 3.45, -5.68), Color(0.16, 0.22, 0.29), false, "steel")
	_add_box("CableTray_Left", Vector3(0.18, 0.12, 8.0), Vector3(-5.65, 3.45, -1.6), Color(0.16, 0.22, 0.29), false, "steel")
	_add_high_detail_infrastructure()
	_add_premium_datacenter_layout()
	var environment: WorldEnvironment = WorldEnvironment.new()
	environment.add_to_group("world_environment")
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.022, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.58, 0.76)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.64
	env.glow_strength = 0.82
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.65
	env.ssr_enabled = RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssr_max_steps = 32
	env.ssr_fade_in = 0.08
	env.ssr_fade_out = 0.28
	env.fog_enabled = true
	env.fog_light_color = Color(0.26, 0.38, 0.54)
	env.fog_light_energy = 0.28
	env.fog_density = 0.008
	env.fog_sky_affect = 0.12
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.06
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.18
	environment.environment = env
	add_child(environment)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55.0, -25.0, 0.0)
	light.light_color = Color(0.68, 0.82, 1.0)
	light.light_energy = 0.55
	light.shadow_enabled = true
	add_child(light)
	_apply_room_theme()

func _add_more_room_detail() -> void:
	# Expanded workshop: tool cabinets, storage racks, cooling manifold and doorway.
	_add_box("StorageCabinetLeft", Vector3(1.4, 2.0, 0.72), Vector3(-7.7, 1.0, -5.2), Color(0.16, 0.23, 0.29), true, "steel")
	_add_box("StorageCabinetRight", Vector3(1.4, 2.0, 0.72), Vector3(7.7, 1.0, -5.2), Color(0.16, 0.23, 0.29), true, "steel")
	for index: int in range(5):
		var y: float = 0.38 + float(index) * 0.34
		_add_box("DrawerLeft_%s" % index, Vector3(1.18, 0.025, 0.04), Vector3(-7.7, y, -4.84), Color(0.30, 0.46, 0.56), false, "steel")
		_add_box("DrawerRight_%s" % index, Vector3(1.18, 0.025, 0.04), Vector3(7.7, y, -4.84), Color(0.30, 0.46, 0.56), false, "steel")
	_add_box("CoolingManifold", Vector3(0.22, 3.2, 0.22), Vector3(-8.42, 1.6, 1.7), Color(0.14, 0.43, 0.58), false, "steel")
	_add_box("CoolantPipe", Vector3(0.12, 0.12, 9.2), Vector3(-8.42, 3.2, -2.2), Color(0.12, 0.58, 0.72), false, "screen", true)
	_add_box("DoorFrameLeft", Vector3(0.18, 4.2, 0.18), Vector3(-5.0, 2.1, 6.82), Color(0.22, 0.31, 0.40), false, "steel")
	_add_box("DoorFrameRight", Vector3(0.18, 4.2, 0.18), Vector3(5.0, 2.1, 6.82), Color(0.22, 0.31, 0.40), false, "steel")
	_add_box("DoorHeader", Vector3(10.2, 0.18, 0.18), Vector3(0.0, 4.2, 6.82), Color(0.22, 0.31, 0.40), false, "steel")
	for index: int in range(8):
		var rack_x: float = -6.8 + float(index) * 1.95
		_add_box("SpareRackFrame_%s" % index, Vector3(1.5, 2.9, 0.12), Vector3(rack_x, 1.45, 5.62), Color(0.10, 0.14, 0.19), false, "steel")
		for unit: int in range(5):
			_add_box("SpareRackUnit_%s_%s" % [index, unit], Vector3(1.18, 0.25, 0.10), Vector3(rack_x, 0.40 + float(unit) * 0.48, 5.49), Color(0.16, 0.21, 0.28), false, "steel")

func _add_premium_datacenter_layout() -> void:
	# Aisle-defining server galleries make the room read as a real data hall,
	# rather than a collection of isolated props.
	for row: int in range(2):
		var row_x: float = -5.8 + float(row) * 11.6
		for rack_index: int in range(4):
			var rack_z: float = -4.2 + float(rack_index) * 1.72
			var rack: StaticBody3D = StaticBody3D.new()
			rack.name = "PremiumRack_%s_%s" % [row, rack_index]
			rack.position = Vector3(row_x, 1.55, rack_z)
			add_child(rack)

			var frame: MeshInstance3D = MeshInstance3D.new()
			var frame_mesh: BoxMesh = BoxMesh.new()
			frame_mesh.size = Vector3(1.22, 3.10, 1.02)
			frame.mesh = frame_mesh
			frame.material_override = MATERIALS.make_surface(Color(0.075, 0.11, 0.15), "steel", 0.82, 0.20)
			rack.add_child(frame)

			var collision: CollisionShape3D = CollisionShape3D.new()
			var shape: BoxShape3D = BoxShape3D.new()
			shape.size = frame_mesh.size
			collision.shape = shape
			rack.add_child(collision)

			for unit: int in range(10):
				var server: MeshInstance3D = MeshInstance3D.new()
				var server_mesh: BoxMesh = BoxMesh.new()
				server_mesh.size = Vector3(0.96, 0.19, 0.10)
				server.mesh = server_mesh
				server.position = Vector3(0.0, -1.25 + float(unit) * 0.27, 0.56)
				server.material_override = MATERIALS.make_surface(Color(0.09, 0.14, 0.20), "steel", 0.68, 0.27)
				rack.add_child(server)

				for led: int in range(5):
					var status_led: MeshInstance3D = MeshInstance3D.new()
					var led_mesh: BoxMesh = BoxMesh.new()
					led_mesh.size = Vector3(0.018, 0.018, 0.010)
					status_led.mesh = led_mesh
					status_led.position = Vector3(-0.38 + float(led) * 0.08, server.position.y, 0.62)
					status_led.material_override = MATERIALS.make_emissive(
						Color(0.18, 0.95, 0.72) if led != 3 else Color(0.25, 0.48, 1.0),
						2.2
					)
					rack.add_child(status_led)

			var front_fan: MeshInstance3D = MeshInstance3D.new()
			var fan_mesh: CylinderMesh = CylinderMesh.new()
			fan_mesh.top_radius = 0.34
			fan_mesh.bottom_radius = 0.34
			fan_mesh.height = 0.026
			front_fan.mesh = fan_mesh
			front_fan.rotation.x = deg_to_rad(90.0)
			front_fan.position = Vector3(0.0, -1.52, 0.64)
			front_fan.material_override = MATERIALS.make_surface(Color(0.045, 0.07, 0.10), "rubber", 0.20, 0.36)
			rack.add_child(front_fan)
			animated_fans.append(front_fan)

	# Neon-lit architectural spine over the aisles.
	for spine: int in range(5):
		var spine_x: float = -6.8 + float(spine) * 3.4
		var beam: MeshInstance3D = MeshInstance3D.new()
		var beam_mesh: BoxMesh = BoxMesh.new()
		beam_mesh.size = Vector3(0.12, 0.10, 10.2)
		beam.mesh = beam_mesh
		beam.position = Vector3(spine_x, 4.36, 0.0)
		beam.material_override = MATERIALS.make_emissive(Color(0.08, 0.52, 0.78), 1.15)
		add_child(beam)

	# Large room signage gives a physical identity to the scene.
	var signage: Label3D = Label3D.new()
	signage.text = "NEXUS // CORE HALL"
	signage.position = Vector3(0.0, 4.24, -6.82)
	signage.font_size = 48
	signage.modulate = Color(0.18, 0.72, 0.92)
	signage.outline_modulate = Color(0.015, 0.035, 0.055)
	signage.outline_size = 8
	signage.pixel_size = 0.012
	signage.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(signage)

func _add_high_detail_infrastructure() -> void:
	# Raised-floor service panels and illuminated aisle markings.
	for x: int in range(-5, 6, 2):
		_add_box("FloorService_%s" % x, Vector3(1.72, 0.018, 1.72), Vector3(float(x), 0.012, 2.5), Color(0.30, 0.38, 0.44), false, "floor")
		var seam: MeshInstance3D = MeshInstance3D.new()
		var seam_mesh: BoxMesh = BoxMesh.new()
		seam_mesh.size = Vector3(1.72, 0.012, 0.022)
		seam.mesh = seam_mesh
		seam.position = Vector3(float(x), 0.028, 2.5)
		seam.material_override = MATERIALS.make_emissive(Color(0.12, 0.48, 0.66), 0.9)
		add_child(seam)
	_add_box("AisleMark_Left", Vector3(0.055, 0.018, 8.8), Vector3(-2.2, 0.022, 0.0), Color(0.22, 0.82, 1.0), false, "screen", true)
	_add_box("AisleMark_Right", Vector3(0.055, 0.018, 8.8), Vector3(2.2, 0.022, 0.0), Color(0.22, 0.82, 1.0), false, "screen", true)

	# Modular wall service panels.
	for index: int in range(6):
		var x: float = -5.0 + float(index) * 2.0
		_add_box("WallPanel_%s" % index, Vector3(1.72, 2.25, 0.06), Vector3(x, 2.1, -5.84), Color(0.14, 0.20, 0.27), false, "steel")
		_add_box("WallPanelRail_%s" % index, Vector3(1.86, 0.035, 0.03), Vector3(x, 3.18, -5.78), Color(0.28, 0.64, 0.78), false, "screen", true)
		if index % 2 == 0:
			for port: int in range(4):
				var led: MeshInstance3D = MeshInstance3D.new()
				var led_mesh: BoxMesh = BoxMesh.new()
				led_mesh.size = Vector3(0.06, 0.06, 0.018)
				led.mesh = led_mesh
				led.position = Vector3(x - 0.55 + float(port) * 0.36, 1.28, -5.74)
				led.material_override = MATERIALS.make_emissive(Color(0.15, 0.92, 0.75) if port % 2 == 0 else Color(0.25, 0.48, 1.0), 1.5)
				add_child(led)

	# Suspended ventilation duct with inspection sections.
	_add_box("VentilationMain", Vector3(7.8, 0.34, 0.34), Vector3(-0.8, 3.62, -4.8), Color(0.18, 0.22, 0.28), false, "steel")
	for index: int in range(7):
		var duct_x: float = -4.2 + float(index) * 1.4
		_add_box("VentSeal_%s" % index, Vector3(0.045, 0.38, 0.38), Vector3(duct_x, 3.62, -4.8), Color(0.32, 0.44, 0.54), false, "steel")
		var vent_light: OmniLight3D = OmniLight3D.new()
		vent_light.position = Vector3(duct_x, 3.42, -3.6)
		vent_light.light_color = Color(0.55, 0.75, 1.0)
		vent_light.light_energy = 0.18
		vent_light.omni_range = 2.2
		add_child(vent_light)

	# Dense cable routing under and along the rack.
	for index: int in range(12):
		var cable: MeshInstance3D = MeshInstance3D.new()
		var cable_mesh: CylinderMesh = CylinderMesh.new()
		cable_mesh.top_radius = 0.018
		cable_mesh.bottom_radius = 0.018
		cable_mesh.height = 4.1
		cable.mesh = cable_mesh
		cable.position = Vector3(3.65 + (float(index % 3) * 0.035), 0.42 + float(index % 4) * 0.055, 1.1)
		cable.rotation.z = deg_to_rad(-18.0 + float(index % 5) * 7.0)
		var cable_color: Color = Color(0.08, 0.65, 0.95) if index % 3 == 0 else (Color(1.0, 0.43, 0.20) if index % 3 == 1 else Color(0.20, 0.78, 0.55))
		cable.material_override = MATERIALS.make_surface(cable_color, "rubber", 0.12, 0.34)
		add_child(cable)
	_add_overhead_service_routes()

func _add_overhead_service_routes() -> void:
	# Suspended ladder trays make the ceiling read as maintainable infrastructure.
	for side: int in [-1, 1]:
		var rail_x: float = float(side) * 3.55
		for rail_offset: float in [-0.20, 0.20]:
			_add_room_detail_box(
				"OverheadTrayRail_%s_%s" % [side, rail_offset],
				Vector3(0.035, 0.10, 11.8),
				Vector3(rail_x + rail_offset, 4.62, 0.0),
				Color(0.22, 0.31, 0.39),
				"steel",
				0.82,
				0.28
			)
		for rung: int in range(30):
			var rung_z: float = -5.75 + float(rung) * 0.40
			_add_room_detail_box(
				"OverheadTrayRung_%s_%s" % [side, rung],
				Vector3(0.40, 0.022, 0.035),
				Vector3(rail_x, 4.60, rung_z),
				Color(0.31, 0.41, 0.49),
				"steel",
				0.74,
				0.34
			)
		for support: int in range(6):
			var support_z: float = -5.0 + float(support) * 2.0
			_add_room_detail_cylinder(
				"OverheadTraySupport_%s_%s" % [side, support],
				0.018,
				0.30,
				Vector3(rail_x, 4.80, support_z),
				Color(0.34, 0.43, 0.50),
				"steel",
				0.78,
				0.32
			)

	# Distinct supply and return coolant lines run along the two service walls.
	for wall_side: int in [-1, 1]:
		var wall_x: float = float(wall_side) * 8.38
		for pipe_index: int in range(2):
			var pipe_y: float = 3.92 + float(pipe_index) * 0.22
			var pipe_color: Color = Color(0.12, 0.62, 0.82) if pipe_index == 0 else Color(0.86, 0.35, 0.20)
			var pipe: MeshInstance3D = _add_room_detail_cylinder(
				"CoolantLine_%s_%s" % [wall_side, pipe_index],
				0.052,
				10.8,
				Vector3(wall_x, pipe_y, 0.0),
				pipe_color,
				"steel",
				0.56,
				0.30
			)
			pipe.rotation_degrees.x = 90.0
			for coupling: int in range(6):
				var coupling_mesh: MeshInstance3D = _add_room_detail_cylinder(
					"CoolantCoupling_%s_%s_%s" % [wall_side, pipe_index, coupling],
					0.070,
					0.075,
					Vector3(wall_x, pipe_y, -4.8 + float(coupling) * 1.92),
					Color(0.63, 0.73, 0.77),
					"steel",
					0.82,
					0.24
				)
				coupling_mesh.rotation_degrees.x = 90.0
		_add_room_detail_box(
			"CoolantFlowMarker_%s" % wall_side,
			Vector3(0.018, 0.034, 0.48),
			Vector3(wall_x - float(wall_side) * 0.07, 4.03, -5.60),
			Color(0.40, 0.86, 0.92),
			"screen",
			0.0,
			0.42
		)

	# Low-profile cooling cassettes sit over rack rows without blocking the aisle.
	for row: int in range(2):
		var row_x: float = -5.8 + float(row) * 11.6
		for cassette: int in range(3):
			var cassette_z: float = -3.4 + float(cassette) * 3.1
			_add_room_detail_box(
				"CeilingCoolingCassette_%s_%s" % [row, cassette],
				Vector3(1.28, 0.13, 1.12),
				Vector3(row_x, 4.48, cassette_z),
				Color(0.18, 0.25, 0.31),
				"steel",
				0.72,
				0.30
			)
			for louver: int in range(9):
				_add_room_detail_box(
					"CoolingCassetteLouver_%s_%s_%s" % [row, cassette, louver],
					Vector3(0.075, 0.018, 0.84),
					Vector3(row_x - 0.50 + float(louver) * 0.125, 4.395, cassette_z),
					Color(0.34, 0.45, 0.52),
					"steel",
					0.78,
					0.32
				)
			_add_room_detail_box(
				"CoolingCassetteStatus_%s_%s" % [row, cassette],
				Vector3(0.28, 0.012, 0.028),
				Vector3(row_x, 4.392, cassette_z + 0.46),
				Color(0.14, 0.80, 0.75),
				"screen",
				0.0,
				0.5,
				true
			)

func _add_room_detail_box(
	node_name: String,
	size: Vector3,
	position: Vector3,
	color: Color,
	pattern: String,
	metallic: float,
	roughness: float,
	emissive: bool = false
) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = MATERIALS.make_emissive(color, 1.25) if emissive else MATERIALS.make_surface(color, pattern, metallic, roughness)
	add_child(mesh_instance)
	return mesh_instance

func _add_room_detail_cylinder(
	node_name: String,
	radius: float,
	height: float,
	position: Vector3,
	color: Color,
	pattern: String,
	metallic: float,
	roughness: float
) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = MATERIALS.make_surface(color, pattern, metallic, roughness)
	add_child(mesh_instance)
	return mesh_instance

func _add_workbench_slots(bench_position: Vector3) -> void:
	slot_marker_root = Node3D.new()
	slot_marker_root.name = "AssemblySlotMarkers"
	slot_marker_root.position = bench_position
	add_child(slot_marker_root)
	var slot_types: Array[String] = ["cpu", "cooler", "ram", "motherboard", "storage", "gpu", "psu", "nic", "chassis"]
	for index: int in range(slot_types.size()):
		var slot_name: String = slot_types[index]
		var column: int = index % 3
		var row: int = index / 3
		var local_position: Vector3 = Vector3(-0.62 + float(column) * 0.62, 0.72, -0.28 + float(row) * 0.28)
		var world_position: Vector3 = bench_position + local_position
		bench_slot_positions[slot_name] = world_position
		var marker: MeshInstance3D = MeshInstance3D.new()
		marker.name = "SlotMarker_" + slot_name
		var marker_mesh: CylinderMesh = CylinderMesh.new()
		marker_mesh.top_radius = 0.12
		marker_mesh.bottom_radius = 0.12
		marker_mesh.height = 0.018
		marker.mesh = marker_mesh
		marker.position = local_position
		marker.material_override = MATERIALS.make_emissive(Color(0.16, 0.54, 0.68), 0.8)
		slot_marker_root.add_child(marker)
		var slot_label: Label3D = Label3D.new()
		slot_label.name = "SlotLabel_" + slot_name
		slot_label.text = slot_name.to_upper()
		slot_label.position = local_position + Vector3(0.0, 0.08, 0.0)
		slot_label.font_size = 18
		slot_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		slot_label.modulate = Color(0.42, 0.82, 0.95)
		slot_marker_root.add_child(slot_label)
		bench_slot_nodes[slot_name] = marker

func _add_station(node_name: String, station_name: String, station_id: String, position: Vector3, size: Vector3, color: Color) -> void:
	var station_root: Node3D = Node3D.new()
	station_root.name = node_name + "StationRoot"
	station_root.position = position
	add_child(station_root)
	station_roots[station_id] = station_root
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.set_meta("station_id", station_id)
	body.set_meta("station_name", station_name)
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = MATERIALS.make_surface(color, "steel", 0.58, 0.36)
	_register_room_surface(mesh_instance, color)
	body.add_child(mesh_instance)
	var face: MeshInstance3D = MeshInstance3D.new()
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(size.x * 0.76, size.y * 0.26, 0.045)
	face.mesh = face_mesh
	face.position = Vector3(0.0, size.y * 0.12, size.z * 0.5 + 0.028)
	face.material_override = MATERIALS.make_surface(Color(0.035, 0.065, 0.09), "rubber", 0.12, 0.4)
	_register_room_surface(face, Color(0.035, 0.065, 0.09))
	body.add_child(face)
	var status_strip: MeshInstance3D = MeshInstance3D.new()
	var strip_mesh: BoxMesh = BoxMesh.new()
	strip_mesh.size = Vector3(size.x * 0.62, 0.025, 0.018)
	status_strip.mesh = strip_mesh
	status_strip.position = Vector3(0.0, -size.y * 0.22, size.z * 0.5 + 0.06)
	status_strip.material_override = MATERIALS.make_emissive(color, 1.1)
	_register_room_surface(status_strip, color, true)
	body.add_child(status_strip)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	station_root.add_child(body)
	var label: Label3D = Label3D.new()
	label.name = "StationName"
	label.text = station_name
	label.position = Vector3(0.0, size.y * 0.5 + 0.35, 0.0)
	label.font_size = 32
	label.modulate = Color(0.72, 0.9, 1.0)
	station_root.add_child(label)
	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, size.y * 0.55, 0.1)
	light.light_color = color
	light.light_energy = 0.8
	light.omni_range = 3.8
	light.shadow_enabled = false
	station_root.add_child(light)
	if station_id == "rack":
		for unit: int in range(8):
			var vent: MeshInstance3D = MeshInstance3D.new()
			var vent_mesh: BoxMesh = BoxMesh.new()
			vent_mesh.size = Vector3(size.x * 0.72, 0.035, 0.025)
			vent.mesh = vent_mesh
			vent.position = Vector3(0.0, -size.y * 0.34 + float(unit) * 0.24, size.z * 0.5 + 0.04)
			vent.material_override = MATERIALS.make_surface(Color(0.08, 0.12, 0.18), "rubber", 0.15, 0.55)
			body.add_child(vent)
		for rail_side: int in [-1, 1]:
			var rail: MeshInstance3D = MeshInstance3D.new()
			var rail_mesh: BoxMesh = BoxMesh.new()
			rail_mesh.size = Vector3(0.055, size.y * 0.86, 0.06)
			rail.mesh = rail_mesh
			rail.position = Vector3(float(rail_side) * size.x * 0.43, 0.0, size.z * 0.54)
			rail.material_override = MATERIALS.make_surface(Color(0.34, 0.46, 0.56), "steel", 0.82, 0.24)
			body.add_child(rail)
		for unit: int in range(6):
			var server: MeshInstance3D = MeshInstance3D.new()
			var server_mesh: BoxMesh = BoxMesh.new()
			server_mesh.size = Vector3(size.x * 0.68, 0.17, 0.16)
			server.mesh = server_mesh
			server.position = Vector3(0.0, -size.y * 0.28 + float(unit) * 0.27, size.z * 0.58)
			server.material_override = MATERIALS.make_surface(Color(0.11, 0.15, 0.20), "steel", 0.66, 0.30)
			body.add_child(server)
			for led: int in range(3):
				var status: MeshInstance3D = MeshInstance3D.new()
				var status_mesh: BoxMesh = BoxMesh.new()
				status_mesh.size = Vector3(0.025, 0.025, 0.012)
				status.mesh = status_mesh
				status.position = Vector3(-0.27 + float(led) * 0.08, server.position.y, size.z * 0.68)
				status.material_override = MATERIALS.make_emissive(Color(0.14, 0.88, 0.68) if led != 1 else Color(0.25, 0.55, 1.0), 1.8)
				body.add_child(status)
	elif station_id == "bench":
		var assembly_mat: Material = MATERIALS.make_surface(Color(0.11, 0.16, 0.20), "rubber", 0.28, 0.36)
		var assembly_pad: MeshInstance3D = MeshInstance3D.new()
		var pad_mesh: BoxMesh = BoxMesh.new()
		pad_mesh.size = Vector3(1.48, 0.045, 0.92)
		assembly_pad.mesh = pad_mesh
		assembly_pad.position = Vector3(0.0, size.y * 0.52, 0.0)
		assembly_pad.material_override = assembly_mat
		body.add_child(assembly_pad)
		for edge: int in range(4):
			var edge_strip: MeshInstance3D = MeshInstance3D.new()
			var edge_mesh: BoxMesh = BoxMesh.new()
			edge_mesh.size = Vector3(1.5, 0.012, 0.018) if edge < 2 else Vector3(0.018, 0.012, 0.92)
			edge_strip.mesh = edge_mesh
			edge_strip.position = Vector3(0.0, size.y * 0.55, -0.46 if edge == 0 else 0.46) if edge < 2 else Vector3(-0.74 if edge == 2 else 0.74, size.y * 0.55, 0.0)
			edge_strip.material_override = MATERIALS.make_emissive(Color(0.12, 0.68, 0.83), 0.85)
			body.add_child(edge_strip)
		for vent_index: int in range(7):
			var bench_vent: MeshInstance3D = MeshInstance3D.new()
			var bench_vent_mesh: BoxMesh = BoxMesh.new()
			bench_vent_mesh.size = Vector3(0.025, 0.015, 0.012)
			bench_vent.mesh = bench_vent_mesh
			bench_vent.position = Vector3(-0.50 + float(vent_index) * 0.15, size.y * 0.67, 0.31)
			bench_vent.material_override = MATERIALS.make_surface(Color(0.06, 0.09, 0.12), "rubber", 0.2, 0.5)
			body.add_child(bench_vent)
		_add_workbench_slots(position)
		for fan_index: int in range(3):
			var fan: MeshInstance3D = MeshInstance3D.new()
			var fan_mesh: CylinderMesh = CylinderMesh.new()
			fan_mesh.top_radius = 0.07
			fan_mesh.bottom_radius = 0.07
			fan_mesh.height = 0.025
			fan.mesh = fan_mesh
			fan.rotation.x = deg_to_rad(90.0)
			fan.position = Vector3(-0.38 + float(fan_index) * 0.38, size.y * 0.65, 0.31)
			fan.material_override = MATERIALS.make_emissive(Color(0.12, 0.72, 1.0), 1.3)
			body.add_child(fan)

func _add_client_character() -> void:
	client_station_root = Node3D.new()
	client_station_root.name = "ClientStationRoot"
	client_station_root.position = Vector3(5.15, 0.0, -2.1)
	add_child(client_station_root)
	var client: StaticBody3D = StaticBody3D.new()
	client.name = "ClientRepresentative"
	client.rotation.y = -PI * 0.5
	client.set_meta("station_id", "client")
	client.set_meta("station_name", LocaleManager.text("talk_prompt"))
	var outfit_material: Material = MATERIALS.make_surface(Color(0.055, 0.36, 0.43), "steel", 0.24, 0.52)
	var skin_material: Material = MATERIALS.make_surface(Color(0.74, 0.52, 0.39), "steel", 0.0, 0.82)
	var dark_material: Material = MATERIALS.make_surface(Color(0.025, 0.07, 0.10), "steel", 0.12, 0.42)
	var torso: MeshInstance3D = MeshInstance3D.new()
	var torso_mesh: CapsuleMesh = CapsuleMesh.new()
	torso_mesh.radius = 0.29
	torso_mesh.height = 1.05
	torso.mesh = torso_mesh
	torso.position.y = 1.06
	torso.material_override = outfit_material
	client.add_child(torso)
	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.19
	head_mesh.height = 0.38
	head.mesh = head_mesh
	head.position.y = 1.79
	head.material_override = skin_material
	client.add_child(head)
	var hair: MeshInstance3D = MeshInstance3D.new()
	var hair_mesh: SphereMesh = SphereMesh.new()
	hair_mesh.radius = 0.195
	hair_mesh.height = 0.20
	hair.mesh = hair_mesh
	hair.position = Vector3(0.0, 1.92, 0.015)
	hair.material_override = dark_material
	client.add_child(hair)
	for side: int in [-1, 1]:
		var arm: MeshInstance3D = MeshInstance3D.new()
		var arm_mesh: CapsuleMesh = CapsuleMesh.new()
		arm_mesh.radius = 0.085
		arm_mesh.height = 0.72
		arm.mesh = arm_mesh
		arm.position = Vector3(float(side) * 0.32, 1.08, 0.0)
		arm.rotation.z = deg_to_rad(float(side) * -10.0)
		arm.material_override = outfit_material
		client.add_child(arm)
	var tablet: MeshInstance3D = MeshInstance3D.new()
	var tablet_mesh: BoxMesh = BoxMesh.new()
	tablet_mesh.size = Vector3(0.30, 0.22, 0.035)
	tablet.mesh = tablet_mesh
	tablet.position = Vector3(0.0, 0.90, 0.25)
	tablet.rotation.x = deg_to_rad(-12.0)
	tablet.material_override = MATERIALS.make_emissive(Color(0.06, 0.48, 0.64), 0.75)
	client.add_child(tablet)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.9
	collision.shape = shape
	collision.position.y = 0.95
	client.add_child(collision)
	client_station_root.add_child(client)
	client_nameplate = Label3D.new()
	client_nameplate.text = "CLIENT SERVICES"
	client_nameplate.position = Vector3(0.0, 2.25, 0.0)
	client_nameplate.font_size = 24
	client_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	client_nameplate.modulate = Color(0.55, 0.9, 1.0)
	client_station_root.add_child(client_nameplate)

func _add_box(node_name: String, size: Vector3, position: Vector3, color: Color, collision_enabled: bool, pattern: String = "steel", emissive: bool = false) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = position
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = MATERIALS.make_emissive(color, 1.35) if emissive else MATERIALS.make_surface(color, pattern, 0.38 if pattern == "steel" else 0.04, 0.56 if pattern == "steel" else 0.82)
	_register_room_surface(mesh_instance, color, emissive)
	body.add_child(mesh_instance)
	if collision_enabled:
		var collision: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
	add_child(body)

func _register_room_surface(mesh: MeshInstance3D, base_color: Color, emissive: bool = false) -> void:
	mesh.add_to_group("room_theme_surface")
	mesh.set_meta("room_base_color", base_color)
	mesh.set_meta("room_emissive", emissive)

func _apply_room_theme() -> void:
	var tint: Color
	match LocaleManager.room_theme:
		"amber": tint = Color(0.95, 0.57, 0.30)
		"violet": tint = Color(0.57, 0.46, 0.96)
		_: tint = Color(0.35, 0.72, 0.95)
	for node: Node in get_tree().get_nodes_in_group("room_theme_surface"):
		if not node is MeshInstance3D:
			continue
		var mesh: MeshInstance3D = node
		if not mesh.material_override is StandardMaterial3D:
			continue
		var material: StandardMaterial3D = mesh.material_override as StandardMaterial3D
		var base_color: Color = mesh.get_meta("room_base_color", Color.WHITE)
		var styled_color: Color = base_color.lerp(tint, 0.2)
		material.albedo_color = styled_color
		if bool(mesh.get_meta("room_emissive", false)):
			material.emission = styled_color

func _apply_room_layout() -> void:
	var positions: Dictionary
	match LocaleManager.room_layout:
		"operations_hall":
			positions = {
				"shop": Vector3(-6.3, 0.8, -1.6),
				"bench": Vector3(-2.2, 0.5, -2.0),
				"terminal": Vector3(3.0, 0.9, -2.0),
				"rack": Vector3(6.6, 1.2, 1.5),
				"client": Vector3(4.8, 0.0, -1.4)
			}
		"clean_lab":
			positions = {
				"shop": Vector3(-5.6, 0.8, -3.3),
				"bench": Vector3(-1.6, 0.5, -3.4),
				"terminal": Vector3(3.4, 0.9, -3.3),
				"rack": Vector3(6.3, 1.2, -2.1),
				"client": Vector3(4.8, 0.0, -3.4)
			}
		_:
			positions = {
				"shop": Vector3(-3.5, 0.8, -2.0),
				"bench": Vector3(0.0, 0.5, -2.5),
				"terminal": Vector3(3.2, 0.9, -2.0),
				"rack": Vector3(4.0, 1.2, 1.5),
				"client": Vector3(5.15, 0.0, -2.1)
			}
	for station_id: String in ["shop", "bench", "terminal", "rack"]:
		var station_root: Node3D = station_roots.get(station_id) as Node3D
		if station_root != null:
			station_root.position = positions[station_id]
	if client_station_root != null:
		client_station_root.position = positions["client"]
	if slot_marker_root != null:
		slot_marker_root.position = positions["bench"]
		for slot_name: String in bench_slot_positions:
			var marker: MeshInstance3D = bench_slot_nodes[slot_name]
			bench_slot_positions[slot_name] = slot_marker_root.to_global(marker.position)
	_refresh_assembly_visuals()

	if layout_architecture_root != null:
		remove_child(layout_architecture_root)
		layout_architecture_root.free()
	layout_architecture_root = Node3D.new()
	layout_architecture_root.name = "RoomLayoutArchitecture"
	add_child(layout_architecture_root)
	match LocaleManager.room_layout:
		"operations_hall":
			for side: int in [-1, 1]:
				_add_layout_box("AisleGuide_%s" % side, Vector3(0.12, 0.016, 9.0), Vector3(float(side) * 0.95, 0.012, -0.5), Color(0.07, 0.72, 0.93), true)
				_add_layout_box("AirflowPlenum_%s" % side, Vector3(0.26, 0.10, 11.0), Vector3(float(side) * 3.8, 3.78, -0.4), Color(0.14, 0.36, 0.46), false)
			_add_layout_box("HallBridge", Vector3(8.4, 0.10, 0.32), Vector3(0.0, 3.55, -0.8), Color(0.16, 0.25, 0.31), false)
		"clean_lab":
			for side: int in [-1, 1]:
				_add_layout_box("CleanRoomFrame_%s" % side, Vector3(0.12, 2.9, 0.12), Vector3(float(side) * 3.4, 1.45, -5.85), Color(0.34, 0.55, 0.65), false)
			_add_layout_box("CleanRoomHeader", Vector3(6.9, 0.12, 0.12), Vector3(0.0, 2.9, -5.85), Color(0.34, 0.55, 0.65), false)
			_add_layout_box("CleanRoomGlass", Vector3(6.72, 2.64, 0.035), Vector3(0.0, 1.48, -5.85), Color(0.23, 0.68, 0.82), false, true)
			for side: int in [-1, 1]:
				_add_layout_box("AirFilterTower_%s" % side, Vector3(0.62, 2.2, 0.54), Vector3(float(side) * 7.25, 1.1, 0.1), Color(0.30, 0.43, 0.50), false)
				for vent: int in range(7):
					_add_layout_box("AirFilterVent_%s_%s" % [side, vent], Vector3(0.42, 0.025, 0.018), Vector3(float(side) * 7.25, 0.46 + float(vent) * 0.20, 0.38), Color(0.08, 0.17, 0.22), false)

func _add_layout_box(node_name: String, size: Vector3, position: Vector3, color: Color, emissive: bool, glass: bool = false) -> void:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	if glass:
		var glass_material: StandardMaterial3D = StandardMaterial3D.new()
		glass_material.albedo_color = Color(color.r, color.g, color.b, 0.16)
		glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_material.metallic = 0.12
		glass_material.roughness = 0.12
		glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh_instance.material_override = glass_material
	elif emissive:
		mesh_instance.material_override = MATERIALS.make_emissive(color, 1.15)
	else:
		mesh_instance.material_override = MATERIALS.make_surface(color, "steel", 0.54, 0.34)
	layout_architecture_root.add_child(mesh_instance)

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
	camera.fov = 78.0
	camera.near = 0.055
	camera.far = 180.0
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
	var root: Control = Control.new()
	ui_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_ui_theme()
	layer.add_child(root)

	var vignette: ColorRect = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vignette_shader: Shader = Shader.new()
	vignette_shader.code = "shader_type canvas_item;\nvoid fragment(){\nvec2 p=UV*2.0-1.0;\nfloat r=dot(p,p);\nCOLOR=vec4(0.006,0.015,0.028,smoothstep(0.55,1.65,r)*0.72);\n}"
	var vignette_material: ShaderMaterial = ShaderMaterial.new()
	vignette_material.shader = vignette_shader
	vignette.material = vignette_material
	root.add_child(vignette)

	var crosshair: Label = Label.new()
	crosshair.text = "＋"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -12.0
	crosshair.offset_top = -18.0
	crosshair.offset_right = 12.0
	crosshair.offset_bottom = 18.0
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.add_theme_font_size_override("font_size", 18)
	crosshair.add_theme_color_override("font_color", Color(0.68, 0.93, 1.0, 0.82))
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	top_bar = PanelContainer.new()
	top_bar.position = Vector2(18.0, 16.0)
	top_bar.custom_minimum_size = Vector2(650.0, 68.0)
	top_bar.add_theme_stylebox_override("panel", _style_box(Color(0.025, 0.045, 0.075, 0.94), Color(0.16, 0.36, 0.49), 1, 13))
	root.add_child(top_bar)
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top_bar.add_child(top_row)
	var brand_mark: Label = Label.new()
	brand_mark.text = "DC"
	brand_mark.add_theme_font_size_override("font_size", 22)
	brand_mark.add_theme_color_override("font_color", Color(0.14, 0.82, 1.0))
	top_row.add_child(brand_mark)
	var brand: VBoxContainer = VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	top_row.add_child(brand)
	var brand_title: Label = Label.new()
	brand_title.text = "DATACORE"
	brand_title.add_theme_font_size_override("font_size", 18)
	brand_title.add_theme_color_override("font_color", Color(0.89, 0.96, 1.0))
	brand.add_child(brand_title)
	var brand_subtitle: Label = Label.new()
	brand_subtitle.text = "WORKSHOP / OPERATIONS"
	brand_subtitle.add_theme_font_size_override("font_size", 10)
	brand_subtitle.add_theme_color_override("font_color", Color(0.38, 0.58, 0.7))
	brand.add_child(brand_subtitle)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 12)
	hud.add_theme_color_override("font_color", Color(0.62, 0.78, 0.87))
	top_row.add_child(hud)
	balance_label = Label.new()
	balance_label.add_theme_font_size_override("font_size", 16)
	balance_label.add_theme_color_override("font_color", Color(0.47, 0.94, 0.67))
	top_row.add_child(balance_label)
	inventory_label = Label.new()
	inventory_label.add_theme_font_size_override("font_size", 12)
	inventory_label.add_theme_color_override("font_color", Color(0.5, 0.73, 0.84))
	top_row.add_child(inventory_label)

	dimmer = ColorRect.new()
	dimmer.color = Color(0.004, 0.012, 0.024, 0.78)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.visible = false
	root.add_child(dimmer)

	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 180.0
	panel.offset_top = 54.0
	panel.offset_right = -180.0
	panel.offset_bottom = -54.0
	panel.add_theme_stylebox_override("panel", _style_box(Color(0.025, 0.042, 0.068, 0.985), Color(0.16, 0.37, 0.49), 1, 18))
	panel.visible = false
	root.add_child(panel)
	var modal_margin: MarginContainer = MarginContainer.new()
	modal_margin.add_theme_constant_override("margin_left", 24)
	modal_margin.add_theme_constant_override("margin_top", 20)
	modal_margin.add_theme_constant_override("margin_right", 24)
	modal_margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(modal_margin)
	var modal_column: VBoxContainer = VBoxContainer.new()
	modal_column.add_theme_constant_override("separation", 15)
	modal_margin.add_child(modal_column)
	var modal_header: HBoxContainer = HBoxContainer.new()
	modal_column.add_child(modal_header)
	var heading_column: VBoxContainer = VBoxContainer.new()
	heading_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_header.add_child(heading_column)
	panel_title = Label.new()
	panel_title.text = LocaleManager.text("workshop_console")
	panel_title.add_theme_font_size_override("font_size", 22)
	panel_title.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	heading_column.add_child(panel_title)
	var modal_subtitle: Label = Label.new()
	modal_subtitle.text = "DATACORE SYSTEMS / LOCAL NETWORK"
	modal_subtitle.add_theme_font_size_override("font_size", 10)
	modal_subtitle.add_theme_color_override("font_color", Color(0.37, 0.58, 0.7))
	heading_column.add_child(modal_subtitle)
	var close_button: Button = Button.new()
	close_button.text = LocaleManager.text("close").to_upper() + " [ESC]"
	close_button.custom_minimum_size = Vector2(112.0, 36.0)
	close_button.pressed.connect(_close_panel)
	modal_header.add_child(close_button)
	var separator: ColorRect = ColorRect.new()
	separator.custom_minimum_size.y = 1.0
	separator.color = Color(0.13, 0.29, 0.39)
	modal_column.add_child(separator)
	panel_content = VBoxContainer.new()
	panel_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_content.add_theme_constant_override("separation", 12)
	modal_column.add_child(panel_content)

	var prompt_card: PanelContainer = PanelContainer.new()
	prompt_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_card.offset_left = -270.0
	prompt_card.offset_top = -72.0
	prompt_card.offset_right = 270.0
	prompt_card.offset_bottom = -20.0
	prompt_card.add_theme_stylebox_override("panel", _style_box(Color(0.025, 0.045, 0.07, 0.91), Color(0.13, 0.29, 0.39), 1, 12))
	root.add_child(prompt_card)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 14)
	prompt.add_theme_color_override("font_color", Color(0.76, 0.9, 0.97))
	prompt_card.add_child(prompt)

	status_label = Label.new()
	status_label.position = Vector2(22.0, 646.0)
	status_label.custom_minimum_size = Vector2(620.0, 28.0)
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", Color(0.5, 0.91, 0.72))
	root.add_child(status_label)
	var footer: Label = Label.new()
	footer.text = "WASD MOVE   /   MOUSE LOOK   /   E INTERACT   /   I BUILD   /   T CONTRACTS"
	footer.position = Vector2(22.0, 690.0)
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color(0.34, 0.49, 0.59))
	root.add_child(footer)
	footer_label = footer
	_build_mobile_controls()
	var quality_button: Button = Button.new()
	quality_button_ref = quality_button
	quality_button.text = LocaleManager.text("graphics_button") + ": " + GraphicsManager.Quality.keys()[int(GraphicsManager.quality)]
	quality_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quality_button.offset_left = -178.0
	quality_button.offset_top = 16.0
	quality_button.offset_right = -12.0
	quality_button.offset_bottom = 58.0
	quality_button.pressed.connect(_cycle_graphics_quality)
	root.add_child(quality_button)
	settings_button = Button.new()
	settings_button.text = LocaleManager.text("settings_button")
	settings_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	settings_button.offset_left = -306.0
	settings_button.offset_top = 16.0
	settings_button.offset_right = -190.0
	settings_button.offset_bottom = 58.0
	settings_button.pressed.connect(_open_panel.bind("settings"))
	root.add_child(settings_button)

func _show_mode_menu() -> void:
	if ui_root == null:
		return
	mode_overlay = PanelContainer.new()
	mode_overlay.set_anchors_preset(Control.PRESET_CENTER)
	mode_overlay.offset_left = -330.0
	mode_overlay.offset_top = -260.0
	mode_overlay.offset_right = 330.0
	mode_overlay.offset_bottom = 260.0
	mode_overlay.add_theme_stylebox_override("panel", _style_box(Color(0.018, 0.032, 0.052, 0.99), Color(0.12, 0.43, 0.58), 1, 22))
	ui_root.add_child(mode_overlay)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	mode_overlay.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title: Label = Label.new()
	title.text = LocaleManager.text("operation_select")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.65, 0.92, 1.0))
	column.add_child(title)
	var subtitle: Label = Label.new()
	subtitle.text = LocaleManager.text("mode_subtitle")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color(0.42, 0.62, 0.72))
	column.add_child(subtitle)
	_add_mode_card(column, LocaleManager.text("mode_free_title"), LocaleManager.text("mode_free_description"), GameState.GameMode.FREE_NETWORK)
	_add_mode_card(column, "ЦЕНТРАЛЬНЫЙ СКЛАД", "Экономическая система поставок, резервации и расширения торговой сети.", GameState.GameMode.SUPPLY_COMMAND)
	_add_mode_card(column, "ДОМАШНЯЯ ФАБРИКА", "Стройте серверы, стойки и цифровую инфраструктуру у себя дома.", GameState.GameMode.HOME_CLOUD)
	_add_mode_card(column, "ТИХАЯ МАСТЕРСКАЯ", "Песочница для сборки и тестов без ограничений экономики.", GameState.GameMode.SANDBOX)
	var options_button: Button = Button.new()
	options_button.text = LocaleManager.text("settings_button")
	options_button.custom_minimum_size = Vector2(180.0, 48.0)
	options_button.pressed.connect(_open_panel.bind("settings"))
	column.add_child(options_button)
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_layout_ui()

func _add_mode_card(parent: VBoxContainer, title: String, description: String, mode: GameState.GameMode) -> void:
	match mode:
		GameState.GameMode.FREE_NETWORK:
			title = LocaleManager.text("mode_free_title")
			description = LocaleManager.text("mode_free_description")
		GameState.GameMode.SUPPLY_COMMAND:
			title = LocaleManager.text("mode_supply_title")
			description = LocaleManager.text("mode_supply_description")
		GameState.GameMode.HOME_CLOUD:
			title = LocaleManager.text("mode_home_title")
			description = LocaleManager.text("mode_home_description")
		GameState.GameMode.SANDBOX:
			title = LocaleManager.text("mode_sandbox_title")
			description = LocaleManager.text("mode_sandbox_description")
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(610.0, 78.0)
	button.text = title + "\n" + description
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(_select_game_mode.bind(mode))
	parent.add_child(button)

func _select_game_mode(mode: GameState.GameMode) -> void:
	GameState.game_mode = mode
	GameState.sandbox_mode = mode == GameState.GameMode.SANDBOX
	if GameState.sandbox_mode:
		GameState.money = 999999999
	mode_overlay.queue_free()
	mode_overlay = null
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_status(LocaleManager.text("mode_activated") + _localized_mode_name(mode))
	_refresh_hud()

func _build_mobile_controls() -> void:
	if ui_root == null:
		return
	var joystick: PanelContainer = PanelContainer.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_left = 16.0
	joystick.offset_top = -218.0
	joystick.offset_right = 224.0
	joystick.offset_bottom = -12.0
	joystick.custom_minimum_size = Vector2(210.0, 210.0)
	joystick.add_theme_stylebox_override("panel", _style_box(Color(0.02, 0.04, 0.065, 0.46), Color(0.12, 0.36, 0.48), 1, 105))
	ui_root.add_child(joystick)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	grid.offset_left = 42.0
	grid.offset_top = -176.0
	grid.offset_right = 184.0
	grid.offset_bottom = -28.0
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	ui_root.add_child(grid)
	mobile_up = _mobile_button("W")
	mobile_down = _mobile_button("S")
	mobile_left = _mobile_button("A")
	mobile_right = _mobile_button("D")
	grid.add_child(Control.new())
	grid.add_child(mobile_up)
	grid.add_child(Control.new())
	grid.add_child(mobile_left)
	grid.add_child(mobile_down)
	grid.add_child(mobile_right)
	mobile_sprint = _mobile_button(LocaleManager.text("sprint"))
	mobile_sprint.custom_minimum_size = Vector2(74.0, 54.0)
	mobile_sprint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mobile_sprint.offset_left = -96.0
	mobile_sprint.offset_top = -82.0
	mobile_sprint.offset_right = -16.0
	mobile_sprint.offset_bottom = -20.0
	ui_root.add_child(mobile_sprint)
	mobile_interact = _mobile_button(LocaleManager.text("interact"))
	mobile_interact.custom_minimum_size = Vector2(92.0, 54.0)
	mobile_interact.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mobile_interact.offset_left = -202.0
	mobile_interact.offset_top = -82.0
	mobile_interact.offset_right = -104.0
	mobile_interact.offset_bottom = -20.0
	ui_root.add_child(mobile_interact)
	mobile_up.button_down.connect(func() -> void: player.mobile_move.y = -1.0)
	mobile_up.button_up.connect(func() -> void: player.mobile_move.y = 0.0)
	mobile_down.button_down.connect(func() -> void: player.mobile_move.y = 1.0)
	mobile_down.button_up.connect(func() -> void: player.mobile_move.y = 0.0)
	mobile_left.button_down.connect(func() -> void: player.mobile_move.x = -1.0)
	mobile_left.button_up.connect(func() -> void: player.mobile_move.x = 0.0)
	mobile_right.button_down.connect(func() -> void: player.mobile_move.x = 1.0)
	mobile_right.button_up.connect(func() -> void: player.mobile_move.x = 0.0)
	mobile_sprint.button_down.connect(func() -> void: player.sprint_requested = true)
	mobile_sprint.button_up.connect(func() -> void: player.sprint_requested = false)
	mobile_interact.pressed.connect(player.try_interact)
	if not DisplayServer.is_touchscreen_available():
		joystick.visible = false
		grid.visible = false
		mobile_sprint.visible = false
		mobile_interact.visible = false
	mobile_joystick = joystick
	mobile_grid = grid

func _cycle_graphics_quality() -> void:
	var next_quality: int = (int(GraphicsManager.quality) + 1) % 4
	GraphicsManager.set_quality(next_quality as GraphicsManager.Quality)
	_set_status(LocaleManager.text("graphics_button") + ": " + GraphicsManager.Quality.keys()[next_quality])

func _layout_ui() -> void:
	if ui_root == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var narrow: bool = viewport_size.x < 900.0
	var panel_width: float = minf(920.0, viewport_size.x - 24.0)
	var panel_height: float = minf(620.0, viewport_size.y - 24.0)
	if panel != null:
		var horizontal_margin: float = (viewport_size.x - panel_width) * 0.5
		var vertical_margin: float = (viewport_size.y - panel_height) * 0.5
		panel.offset_left = horizontal_margin
		panel.offset_right = -horizontal_margin
		panel.offset_top = vertical_margin
		panel.offset_bottom = -vertical_margin
	if mode_overlay != null and is_instance_valid(mode_overlay):
		var mode_width: float = minf(660.0, viewport_size.x - 24.0)
		var mode_height: float = minf(520.0, viewport_size.y - 24.0)
		mode_overlay.offset_left = -mode_width * 0.5
		mode_overlay.offset_right = mode_width * 0.5
		mode_overlay.offset_top = -mode_height * 0.5
		mode_overlay.offset_bottom = mode_height * 0.5
		for child: Node in mode_overlay.find_children("*", "Button", true, false):
			var mode_button: Button = child
			mode_button.custom_minimum_size.x = minf(610.0, mode_width - 48.0)
	if top_bar != null:
		top_bar.position = Vector2(12.0, 12.0)
		top_bar.custom_minimum_size.x = minf(650.0, viewport_size.x - 24.0)
		hud.visible = not narrow
		inventory_label.visible = not narrow
	if settings_button != null:
		settings_button.visible = true
		settings_button.offset_left = -128.0 if narrow else -306.0
		settings_button.offset_right = -12.0 if narrow else -190.0
	if footer_label != null:
		footer_label.visible = not narrow
		footer_label.position = Vector2(18.0, viewport_size.y - 26.0)
	if status_label != null:
		status_label.position = Vector2(18.0, 144.0 if narrow else viewport_size.y - 54.0)
		status_label.custom_minimum_size.x = minf(620.0, viewport_size.x - 36.0)
	if quality_button_ref != null:
		quality_button_ref.visible = viewport_size.x >= 760.0
	if mobile_joystick != null:
		var touch_mode: bool = DisplayServer.is_touchscreen_available() or narrow
		mobile_joystick.visible = touch_mode
		mobile_grid.visible = touch_mode
		mobile_sprint.visible = touch_mode
		mobile_interact.visible = touch_mode
	if prompt != null and prompt.get_parent() is Control:
		var prompt_card: Control = prompt.get_parent()
		var prompt_width: float = minf(540.0, viewport_size.x - 24.0)
		if narrow:
			prompt_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
			prompt_card.offset_top = 82.0
			prompt_card.offset_bottom = 132.0
		else:
			prompt_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
			prompt_card.offset_top = -72.0
			prompt_card.offset_bottom = -20.0
		prompt_card.offset_left = -prompt_width * 0.5
		prompt_card.offset_right = prompt_width * 0.5

func _on_locale_changed(_locale: String) -> void:
	if player != null:
		player.mouse_sensitivity = LocaleManager.mouse_sensitivity
		player.mobile_look_sensitivity = LocaleManager.touch_sensitivity
	if settings_button != null:
		settings_button.text = LocaleManager.text("settings_button")
	if mobile_sprint != null:
		mobile_sprint.text = LocaleManager.text("sprint")
	if mobile_interact != null:
		mobile_interact.text = LocaleManager.text("interact")
	if prompt != null:
		prompt.text = LocaleManager.text("move_hint")
	_refresh_station_labels()
	_refresh_client_nameplate()
	if mode_overlay != null and is_instance_valid(mode_overlay):
		reopen_mode_menu = active_panel == "settings"
		mode_overlay.queue_free()
		mode_overlay = null
		if not reopen_mode_menu:
			_show_mode_menu()
	if active_panel == "settings":
		_open_panel("settings")
	elif not active_panel.is_empty():
		_open_panel(active_panel)
	_set_status(LocaleManager.text("settings_saved"))

func _refresh_station_labels() -> void:
	var station_keys: Dictionary = {
		"shop": "station_shop",
		"bench": "station_bench",
		"terminal": "station_terminal",
		"rack": "station_rack"
	}
	for station_id: String in station_keys:
		var station_root: Node3D = station_roots.get(station_id) as Node3D
		if station_root == null:
			continue
		var station_label: Label3D = station_root.get_node_or_null("StationName") as Label3D
		var body: StaticBody3D = station_root.get_child(0) as StaticBody3D
		if station_label != null:
			station_label.text = LocaleManager.text(station_keys[station_id])
		if body != null:
			body.set_meta("station_name", LocaleManager.text(station_keys[station_id]))

func _localized_mode_name(mode: GameState.GameMode) -> String:
	match mode:
		GameState.GameMode.FREE_NETWORK: return LocaleManager.text("mode_free_name")
		GameState.GameMode.SUPPLY_COMMAND: return LocaleManager.text("mode_supply_name")
		GameState.GameMode.HOME_CLOUD: return LocaleManager.text("mode_home_name")
		_: return LocaleManager.text("mode_sandbox_name")

func _show_settings() -> void:
	_add_title(LocaleManager.text("settings"))
	var language_row: HBoxContainer = HBoxContainer.new()
	panel_content.add_child(language_row)
	var language_label: Label = Label.new()
	language_label.text = LocaleManager.text("language")
	language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_row.add_child(language_label)
	var language_options: OptionButton = OptionButton.new()
	language_options.add_item(LocaleManager.text("russian"))
	language_options.set_item_metadata(0, "ru")
	language_options.add_item(LocaleManager.text("english"))
	language_options.set_item_metadata(1, "en")
	language_options.select(LocaleManager.LOCALES.find(LocaleManager.locale))
	language_options.item_selected.connect(func(index: int) -> void:
		LocaleManager.set_locale(str(language_options.get_item_metadata(index)))
	)
	language_row.add_child(language_options)
	var theme_row: HBoxContainer = HBoxContainer.new()
	panel_content.add_child(theme_row)
	var theme_label: Label = Label.new()
	theme_label.text = LocaleManager.text("room_finish")
	theme_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_row.add_child(theme_label)
	var theme_options: OptionButton = OptionButton.new()
	for index: int in range(LocaleManager.ROOM_THEMES.size()):
		var theme_id: String = LocaleManager.ROOM_THEMES[index]
		theme_options.add_item(LocaleManager.text("room_" + theme_id))
		theme_options.set_item_metadata(index, theme_id)
	theme_options.select(LocaleManager.ROOM_THEMES.find(LocaleManager.room_theme))
	theme_options.item_selected.connect(func(index: int) -> void:
		_on_room_theme_selected(str(theme_options.get_item_metadata(index)))
	)
	theme_row.add_child(theme_options)
	var layout_row: HBoxContainer = HBoxContainer.new()
	panel_content.add_child(layout_row)
	var layout_label: Label = Label.new()
	layout_label.text = LocaleManager.text("room_layout")
	layout_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout_row.add_child(layout_label)
	var layout_options: OptionButton = OptionButton.new()
	for index: int in range(LocaleManager.ROOM_LAYOUTS.size()):
		var layout_id: String = LocaleManager.ROOM_LAYOUTS[index]
		layout_options.add_item(LocaleManager.text("layout_" + layout_id))
		layout_options.set_item_metadata(index, layout_id)
	layout_options.select(LocaleManager.ROOM_LAYOUTS.find(LocaleManager.room_layout))
	layout_options.item_selected.connect(func(index: int) -> void:
		_on_room_layout_selected(str(layout_options.get_item_metadata(index)))
	)
	layout_row.add_child(layout_options)
	var layout_hint: Label = Label.new()
	layout_hint.text = LocaleManager.text("room_variations_hint")
	layout_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout_hint.add_theme_color_override("font_color", Color(0.48, 0.69, 0.8))
	panel_content.add_child(layout_hint)
	_add_sensitivity_slider("mouse_sensitivity", LocaleManager.mouse_sensitivity, 0.0005, 0.006, 0.0001)
	_add_sensitivity_slider("touch_sensitivity", LocaleManager.touch_sensitivity, 0.001, 0.012, 0.0002)
	var hint: Label = Label.new()
	hint.text = LocaleManager.text("settings_hint")
	hint.add_theme_color_override("font_color", Color(0.48, 0.69, 0.8))
	panel_content.add_child(hint)
	_add_button(LocaleManager.text("close"), _close_panel)

func _on_room_theme_selected(theme_id: String) -> void:
	if LocaleManager.set_room_theme(theme_id):
		_apply_room_theme()
		_set_status(LocaleManager.text("room_" + theme_id))

func _on_room_layout_selected(layout_id: String) -> void:
	if LocaleManager.set_room_layout(layout_id):
		_apply_room_layout()
		_set_status(LocaleManager.text("layout_" + layout_id))

func _add_sensitivity_slider(key: String, current_value: float, minimum: float, maximum: float, step: float) -> void:
	var setting_row: VBoxContainer = VBoxContainer.new()
	setting_row.add_theme_constant_override("separation", 4)
	panel_content.add_child(setting_row)
	var label_row: HBoxContainer = HBoxContainer.new()
	setting_row.add_child(label_row)
	var label: Label = Label.new()
	label.text = LocaleManager.text(key)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_row.add_child(label)
	var value_label: Label = Label.new()
	var value_ratio: float = current_value / (0.002 if key == "mouse_sensitivity" else 0.004)
	value_label.text = LocaleManager.text("mouse_value") % value_ratio
	label_row.add_child(value_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = current_value
	slider.custom_minimum_size.y = 36.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void:
		var ratio: float = value / (0.002 if key == "mouse_sensitivity" else 0.004)
		value_label.text = LocaleManager.text("mouse_value") % ratio
		if key == "mouse_sensitivity":
			LocaleManager.set_mouse_sensitivity(value)
			player.mouse_sensitivity = value
		else:
			LocaleManager.set_touch_sensitivity(value)
			player.mobile_look_sensitivity = value
	)
	slider.drag_ended.connect(func(_value_changed: bool) -> void:
		LocaleManager.save_settings()
	)
	slider.focus_exited.connect(LocaleManager.save_settings)
	setting_row.add_child(slider)

func _mobile_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(56.0, 54.0)
	button.add_theme_font_size_override("font_size", 14)
	return button

func _make_ui_theme() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = 14
	theme.set_color("font_color", "Label", Color(0.75, 0.85, 0.92))
	theme.set_color("font_hover_color", "Button", Color(0.94, 0.99, 1.0))
	theme.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0))
	theme.set_color("font_color", "Button", Color(0.73, 0.88, 0.96))
	theme.set_stylebox("normal", "Button", _style_box(Color(0.055, 0.09, 0.13), Color(0.16, 0.31, 0.4), 1, 8))
	theme.set_stylebox("hover", "Button", _style_box(Color(0.075, 0.16, 0.22), Color(0.15, 0.69, 0.82), 1, 8))
	theme.set_stylebox("pressed", "Button", _style_box(Color(0.07, 0.25, 0.29), Color(0.22, 0.81, 0.88), 1, 8))
	theme.set_stylebox("disabled", "Button", _style_box(Color(0.035, 0.055, 0.08), Color(0.09, 0.15, 0.19), 1, 8))
	theme.set_stylebox("normal", "OptionButton", _style_box(Color(0.045, 0.075, 0.11), Color(0.14, 0.28, 0.37), 1, 7))
	theme.set_stylebox("hover", "OptionButton", _style_box(Color(0.07, 0.14, 0.19), Color(0.15, 0.63, 0.77), 1, 7))
	theme.set_stylebox("focus", "OptionButton", _style_box(Color(0.07, 0.14, 0.19), Color(0.15, 0.63, 0.77), 1, 7))
	theme.set_stylebox("panel", "PanelContainer", _style_box(Color(0.025, 0.045, 0.07), Color(0.14, 0.3, 0.4), 1, 10))
	theme.set_color("font_color", "OptionButton", Color(0.72, 0.87, 0.95))
	return theme

func _style_box(background: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0
	style.content_margin_top = 8.0
	style.content_margin_right = 14.0
	style.content_margin_bottom = 8.0
	return style

func _open_panel(panel_name: String) -> void:
	if panel_name != "shop" and shop_filter_timer != null:
		shop_filter_timer.stop()
	active_panel = panel_name
	if panel_name == "settings" and mode_overlay != null and is_instance_valid(mode_overlay):
		mode_overlay.visible = false
	panel.visible = true
	dimmer.visible = true
	prompt.get_parent().visible = false
	match panel_name:
		"shop": panel_title.text = LocaleManager.text("supply_network")
		"build": panel_title.text = LocaleManager.text("assembly_bay")
		"orders": panel_title.text = LocaleManager.text("contract_terminal")
		"diagnostics": panel_title.text = LocaleManager.text("rack_telemetry")
		"cabling": panel_title.text = LocaleManager.text("fabric_routing")
		"licenses": panel_title.text = LocaleManager.text("licenses_title")
		"client": panel_title.text = LocaleManager.text("client_title")
		"settings": panel_title.text = LocaleManager.text("settings").to_upper()
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear_panel()
	match panel_name:
		"shop": _show_shop()
		"build": _show_build()
		"orders": _show_order()
		"diagnostics": _show_diagnostics()
		"cabling": _show_cabling()
		"licenses": _show_licenses()
		"client": _show_client_dialogue()
		"settings": _show_settings()

func _close_panel() -> void:
	panel.visible = false
	dimmer.visible = false
	prompt.get_parent().visible = true
	active_panel = ""
	if reopen_mode_menu:
		reopen_mode_menu = false
		_show_mode_menu()
	elif mode_overlay != null and is_instance_valid(mode_overlay):
		mode_overlay.visible = true
		player.controls_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		player.controls_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _clear_panel() -> void:
	for child: Node in panel_content.get_children():
		panel_content.remove_child(child)
		child.free()

func _add_title(text: String) -> void:
	var title: Label = Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.34, 0.84, 0.97))
	panel_content.add_child(title)

func _add_button(text: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.y = 38.0
	button.pressed.connect(callback)
	panel_content.add_child(button)

func _show_shop() -> void:
	var compact_layout: bool = get_viewport().get_visible_rect().size.x < 760.0
	_add_title(LocaleManager.text("shop_catalog"))
	var money: Label = Label.new()
	shop_balance_label = money
	money.text = LocaleManager.text("shop_available") % GameState.money
	money.add_theme_color_override("font_color", Color(0.52, 0.72, 0.82))
	panel_content.add_child(money)
	_add_button(LocaleManager.text("shop_licenses"), _open_license_panel)
	var filters: HBoxContainer = HBoxContainer.new()
	filters.add_theme_constant_override("separation", 10)
	panel_content.add_child(filters)
	shop_search = LineEdit.new()
	shop_search.placeholder_text = LocaleManager.text("shop_search")
	shop_search.clear_button_enabled = true
	shop_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_search.custom_minimum_size.y = 42.0
	shop_search.text_changed.connect(_schedule_shop_filter)
	filters.add_child(shop_search)
	shop_category = OptionButton.new()
	shop_category.custom_minimum_size = Vector2(188.0 if not compact_layout else 132.0, 42.0)
	shop_category.add_item(LocaleManager.text("shop_all_categories"))
	shop_category.set_item_metadata(0, -1)
	for component_type: int in shop_category_types:
		var category_key: String = _shop_category_key(component_type)
		shop_category.add_item(LocaleManager.text(category_key))
		shop_category.set_item_metadata(shop_category.item_count - 1, component_type)
	shop_category.item_selected.connect(func(_index: int) -> void:
		shop_visible_limit = 32
		_refresh_shop_results("")
	)
	filters.add_child(shop_category)
	shop_summary = Label.new()
	shop_summary.add_theme_color_override("font_color", Color(0.48, 0.72, 0.82))
	panel_content.add_child(shop_summary)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_content.add_child(scroll)
	shop_results = VBoxContainer.new()
	shop_results.add_theme_constant_override("separation", 8)
	shop_results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(shop_results)
	shop_more_button = Button.new()
	shop_more_button.text = LocaleManager.text("shop_show_more")
	shop_more_button.custom_minimum_size.y = 46.0
	shop_more_button.pressed.connect(func() -> void:
		shop_visible_limit += 32
		_refresh_shop_results("")
	)
	panel_content.add_child(shop_more_button)
	shop_visible_limit = 32
	_refresh_shop_results("")
	_add_button(LocaleManager.text("close"), _close_panel)

func _refresh_shop_results(_query: String) -> void:
	if shop_results == null or not is_instance_valid(shop_results):
		return
	for child: Node in shop_results.get_children():
		shop_results.remove_child(child)
		child.free()
	var needle: String = shop_search.text.strip_edges().to_lower()
	var selected_type: int = int(shop_category.get_item_metadata(shop_category.selected))
	var matches: Array[ComponentDataScript] = []
	for component: ComponentDataScript in ComponentDatabase.get_all_components():
		if selected_type >= 0 and component.component_type != selected_type:
			continue
		var searchable: String = "%s %s %s %s" % [
			component.id, component.display_name, component.brand_stub, _component_detail(component)
		]
		if not needle.is_empty() and not searchable.to_lower().contains(needle):
			continue
		matches.append(component)
	matches.sort_custom(func(a: ComponentDataScript, b: ComponentDataScript) -> bool:
		var a_price: int = EconomyManager.price_for(a)
		var b_price: int = EconomyManager.price_for(b)
		if a_price == b_price:
			return a.display_name.naturalcasecmp_to(b.display_name) < 0
		return a_price < b_price
	)
	var visible_count: int = mini(matches.size(), shop_visible_limit)
	shop_summary.text = LocaleManager.text("shop_results") % [matches.size(), visible_count]
	shop_more_button.visible = visible_count < matches.size()
	if matches.is_empty():
		var empty: Label = Label.new()
		empty.text = LocaleManager.text("shop_empty")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size.y = 72.0
		shop_results.add_child(empty)
		return
	var compact_layout: bool = get_viewport().get_visible_rect().size.x < 760.0
	for index: int in range(visible_count):
		_add_shop_component_card(matches[index], compact_layout)

func _add_shop_component_card(component: ComponentDataScript, compact_layout: bool) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.067, 0.1), Color(0.1, 0.21, 0.29), 1, 9))
	shop_results.add_child(card)
	var row: BoxContainer = VBoxContainer.new() if compact_layout else HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var icon: TextureRect = TextureRect.new()
	icon.texture = ASSET_FACTORY.make_icon(component)
	icon.custom_minimum_size = Vector2(56.0, 56.0) if compact_layout else Vector2(72.0, 72.0)
	icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 2)
	row.add_child(details)
	var item_name: Label = Label.new()
	item_name.text = component.display_name
	item_name.add_theme_color_override("font_color", Color(0.84, 0.93, 0.98))
	details.add_child(item_name)
	var item_specs: Label = Label.new()
	item_specs.text = "%s  /  %s" % [
		_component_detail(component), LocaleManager.text("condition_" + component.condition)
	]
	item_specs.add_theme_font_size_override("font_size", 11)
	item_specs.add_theme_color_override("font_color", Color(0.43, 0.61, 0.71))
	details.add_child(item_specs)
	var current_price: int = EconomyManager.price_for(component)
	var market_price: Label = Label.new()
	market_price.text = LocaleManager.text("shop_market_price") % [current_price, component.price]
	market_price.add_theme_font_size_override("font_size", 11)
	market_price.add_theme_color_override("font_color", Color(0.62, 0.78, 0.85))
	details.add_child(market_price)
	var owned_count: int = int(GameState.cable_inventory.get(component.id, 0)) if component.component_type == ComponentDataScript.ComponentType.CABLE else int(GameState.inventory.get(component.id, 0))
	var stock: Label = Label.new()
	stock.text = LocaleManager.text("shop_in_stock") % owned_count
	stock.add_theme_font_size_override("font_size", 11)
	stock.add_theme_color_override("font_color", Color(0.35, 0.75, 0.61))
	details.add_child(stock)
	var required_license: LicenseDataScript = LicenseManager.get_license_for_component(component.component_type)
	var license_locked: bool = required_license != null and not GameState.owned_licenses.has(required_license.id)
	if license_locked:
		var license_hint: Label = Label.new()
		license_hint.text = LocaleManager.text("license_requires") % required_license.display_name(LocaleManager.locale)
		license_hint.add_theme_font_size_override("font_size", 11)
		license_hint.add_theme_color_override("font_color", Color(0.9, 0.68, 0.35))
		details.add_child(license_hint)
	var button: Button = Button.new()
	button.text = LocaleManager.text("license_required") if license_locked else LocaleManager.text("shop_buy") % current_price
	button.custom_minimum_size = Vector2(0.0 if compact_layout else 146.0, 48.0 if compact_layout else 42.0)
	if license_locked:
		button.pressed.connect(_open_license_panel)
	else:
		button.pressed.connect(_purchase.bind(component.id))
	row.add_child(button)

func _open_license_panel() -> void:
	call_deferred("_open_panel", "licenses")

func _show_licenses() -> void:
	_add_title(LocaleManager.text("licenses_title"))
	for license: LicenseDataScript in LicenseManager.get_all_licenses():
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.067, 0.1), Color(0.1, 0.21, 0.29), 1, 9))
		panel_content.add_child(card)
		var content: VBoxContainer = VBoxContainer.new()
		content.add_theme_constant_override("separation", 6)
		card.add_child(content)
		var title: Label = Label.new()
		title.text = license.display_name(LocaleManager.locale)
		title.add_theme_color_override("font_color", Color(0.84, 0.93, 0.98))
		content.add_child(title)
		var description: Label = Label.new()
		description.text = license.description(LocaleManager.locale)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.add_theme_color_override("font_color", Color(0.56, 0.73, 0.82))
		content.add_child(description)
		var requirement: Label = Label.new()
		requirement.text = LocaleManager.text("license_requirements") % [
			license.required_level, license.required_reputation
		]
		content.add_child(requirement)
		var owned: bool = GameState.owned_licenses.has(license.id)
		var purchase: Button = Button.new()
		purchase.text = LocaleManager.text("license_owned") if owned else LocaleManager.text("license_buy") % license.price
		purchase.disabled = owned or not LicenseManager.can_purchase(license.id)
		if not owned and purchase.disabled:
			purchase.tooltip_text = LocaleManager.text("license_locked")
		purchase.pressed.connect(_purchase_license.bind(license.id))
		content.add_child(purchase)
	_add_button(LocaleManager.text("license_back_to_shop"), func() -> void:
		_open_panel("shop")
	)

func _purchase_license(license_id: String) -> void:
	var license: LicenseDataScript = LicenseManager.get_license(license_id)
	if license == null:
		push_error("Cannot show unknown license: " + license_id)
		return
	if not EconomyManager.purchase_license(license_id):
		_set_status(LocaleManager.text("license_purchase_failed"))
		call_deferred("_open_panel", "licenses")
		return
	_set_status(LocaleManager.text("license_purchased") % license.display_name(LocaleManager.locale))
	call_deferred("_open_panel", "licenses")

func _schedule_shop_filter(_query: String) -> void:
	shop_visible_limit = 32
	if shop_filter_timer != null:
		shop_filter_timer.start()

func _on_shop_filter_timeout() -> void:
	_refresh_shop_results("")

func _shop_category_key(component_type: int) -> String:
	match component_type:
		ComponentDataScript.ComponentType.CPU: return "category_cpu"
		ComponentDataScript.ComponentType.MOTHERBOARD: return "category_motherboard"
		ComponentDataScript.ComponentType.RAM: return "category_ram"
		ComponentDataScript.ComponentType.STORAGE: return "category_storage"
		ComponentDataScript.ComponentType.GPU: return "category_gpu"
		ComponentDataScript.ComponentType.NIC: return "category_nic"
		ComponentDataScript.ComponentType.PSU: return "category_psu"
		ComponentDataScript.ComponentType.CHASSIS: return "category_chassis"
		ComponentDataScript.ComponentType.COOLER: return "category_cooler"
		ComponentDataScript.ComponentType.FAN: return "category_fan"
		ComponentDataScript.ComponentType.CABLE: return "category_cable"
		ComponentDataScript.ComponentType.SWITCH: return "category_switch"
		ComponentDataScript.ComponentType.UPS: return "category_ups"
		ComponentDataScript.ComponentType.PDU: return "category_pdu"
		ComponentDataScript.ComponentType.RACK: return "category_rack"
		_: return "shop_all_categories"

func _category_code(component: ComponentDataScript) -> String:
	match component.component_type:
		ComponentDataScript.ComponentType.CPU: return "CPU"
		ComponentDataScript.ComponentType.MOTHERBOARD: return "BOARD"
		ComponentDataScript.ComponentType.RAM: return "MEM"
		ComponentDataScript.ComponentType.STORAGE: return "SSD"
		ComponentDataScript.ComponentType.GPU: return "AI"
		ComponentDataScript.ComponentType.PSU: return "POWER"
		ComponentDataScript.ComponentType.CHASSIS: return "CASE"
		ComponentDataScript.ComponentType.COOLER: return "THERM"
		ComponentDataScript.ComponentType.NIC: return "NET"
		_: return "PART"

func _component_detail(component: ComponentDataScript) -> String:
	if component.component_type == ComponentDataScript.ComponentType.CPU:
		return "%s-core / %s / score %s / %s nm / %s W" % [component.core_count, component.socket, component.performance_score, component.process_node_nm, component.tdp_watts] if component.core_count > 0 else "%s / score %s / %s W" % [component.socket, component.performance_score, component.tdp_watts]
	if component.component_type == ComponentDataScript.ComponentType.MOTHERBOARD:
		return "%s / %s / PCIe %s.0 / max %s GB" % [component.socket, component.ram_type, component.pcie_generation, component.max_memory_gb]
	if component.component_type == ComponentDataScript.ComponentType.RAM:
		return "%s / %s GB / %s GB/s%s" % [component.ram_type, component.memory_gb, component.memory_bandwidth_gbps, " / ECC" if component.ecc_memory else ""]
	if component.component_type == ComponentDataScript.ComponentType.STORAGE:
		return "%s GB / %s" % [component.storage_gb, component.technology]
	if component.component_type == ComponentDataScript.ComponentType.GPU:
		return "%s GB HBM / %s TFLOPS / PCIe %s.0 / %s W" % [component.accelerator_memory_gb, component.tensor_tflops, component.pcie_generation, component.power_watts]
	if component.component_type == ComponentDataScript.ComponentType.NIC:
		return "%s Mbps" % component.network_mbps
	if component.component_type == ComponentDataScript.ComponentType.PSU:
		return "%s W" % component.power_watts
	if component.component_type == ComponentDataScript.ComponentType.COOLER:
		return "%s W cooling / %s" % [component.cooling_capacity_watts, component.technology]
	return component.socket if component.socket != "" else component.form_factor

func _purchase(component_id: String) -> void:
	var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
	if component == null:
		_set_status(LocaleManager.text("purchase_component_missing"))
		return
	var current_price: int = EconomyManager.price_for(component)
	if current_price < 0:
		_set_status(LocaleManager.text("purchase_failed"))
		return
	if GameState.contract_accepted and not OrderManager.can_purchase(current_price):
		_set_status(LocaleManager.text("contract_budget_exceeded"))
		return
	if not EconomyManager.purchase(component_id):
		_set_status(LocaleManager.text("purchase_failed"))
		return
	var visual_created: bool = true
	if component.component_type != ComponentDataScript.ComponentType.CABLE:
		visual_created = _spawn_physical_component(component) != null
	_set_status(
		LocaleManager.text("purchase_complete") % component.display_name
		if visual_created
		else LocaleManager.text("purchase_model_missing")
	)
	_refresh_hud()
	if active_panel == "shop":
		shop_balance_label.text = LocaleManager.text("shop_available") % GameState.money
		_refresh_shop_results("")
	else:
		_open_panel("shop")

func _handle_component_drop(component_id: String, world_position: Vector3) -> void:
	var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
	if component == null:
		return
	var slot_name: String = _slot_for(component)
	if slot_name == "":
		_set_status(LocaleManager.text("component_not_installable"))
		return
	if not bench_slot_positions.has(slot_name):
		_set_status(LocaleManager.text("assembly_slot_missing"))
		return
	var target: Vector3 = bench_slot_positions[slot_name]
	if world_position.distance_to(target) > 1.25:
		_set_status(LocaleManager.text("component_not_over_slot") % slot_name.to_upper())
		return
	if not GameState.remove_inventory(component_id):
		_set_status(LocaleManager.text("inventory_missing"))
		return
	var existing: String = GameState.server_build.get_part_id(slot_name)
	if existing != "" and not GameState.add_inventory(existing):
		GameState.add_inventory(component_id)
		_set_status(LocaleManager.text("inventory_return_failed"))
		return
	GameState.server_build.parts[slot_name] = component_id
	GameState.server_build.mark_step(slot_name)
	var snap_item: RigidBody3D = null
	for child: Node in get_children():
		if child is RigidBody3D and str(child.get_meta("component_id", "")) == component_id and not bool(child.get_meta("installed", false)):
			var candidate: RigidBody3D = child
			if snap_item == null or candidate.global_position.distance_to(world_position) < snap_item.global_position.distance_to(world_position):
				snap_item = candidate
	if snap_item != null:
		snap_item.queue_free()
	_refresh_assembly_visuals()
	if slot_name == "cpu":
		GameState.server_build.mark_step("cpu-installed")
	elif slot_name == "cooler":
		GameState.server_build.mark_step("cooler-installed")
	_set_status(LocaleManager.text("component_installed") % component.display_name)
	EventBus.build_changed.emit()
	_refresh_hud()

func _spawn_physical_component(component: ComponentDataScript) -> RigidBody3D:
	var model: Node3D = ASSET_FACTORY.make_model(component)
	if model == null:
		return null
	var item: RigidBody3D = RigidBody3D.new()
	item.name = "Physical_" + component.id
	item.position = Vector3(0.0, 1.25, -2.1)
	item.position.x += randf_range(-0.7, 0.7)
	item.position.z += randf_range(-0.45, 0.45)
	item.mass = maxf(component.weight_kg, 0.1)
	item.set_meta("component_id", component.id)
	item.set_meta("component_name", component.display_name)
	item.set_meta("component_type", int(component.component_type))
	item.set_meta("held", false)
	item.add_child(model)
	var visual_size: Vector3 = ASSET_FACTORY.visual_bounds(component)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = visual_size
	collision.shape = shape
	item.add_child(collision)
	var label: Label3D = Label3D.new()
	label.text = component.display_name
	label.position = Vector3(0.0, visual_size.y * 0.75, 0.0)
	label.font_size = 26
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.75, 0.94, 1.0)
	item.add_child(label)
	add_child(item)
	return item

func _show_build() -> void:
	var compact_layout: bool = get_viewport().get_visible_rect().size.x < 760.0
	_add_title(LocaleManager.text("build_configuration"))
	var hint: Label = Label.new()
	hint.text = LocaleManager.text("build_hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.52, 0.72, 0.82))
	panel_content.add_child(hint)
	var sequence: HBoxContainer = HBoxContainer.new()
	panel_content.add_child(sequence)
	var paste_button: Button = Button.new()
	paste_button.text = LocaleManager.text("apply_thermal_paste") % GameState.thermal_paste
	paste_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_button.pressed.connect(_apply_thermal_paste)
	sequence.add_child(paste_button)
	var fastener_button: Button = Button.new()
	fastener_button.text = LocaleManager.text("fasteners") % GameState.server_build.fasteners_installed
	fastener_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fastener_button.pressed.connect(_install_fasteners)
	sequence.add_child(fastener_button)
	var steps_label: Label = Label.new()
	steps_label.text = LocaleManager.text("assembly_steps") + (" → ".join(GameState.server_build.assembly_steps) if not GameState.server_build.assembly_steps.is_empty() else LocaleManager.text("empty_case"))
	steps_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	steps_label.add_theme_font_size_override("font_size", 11)
	panel_content.add_child(steps_label)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_content.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var slots: Array[String] = ["chassis", "motherboard", "cpu", "cooler", "ram", "storage", "gpu", "psu", "nic"]
	for slot_name: String in slots:
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style_box(Color(0.035, 0.058, 0.088), Color(0.09, 0.18, 0.25), 1, 7))
		list.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var current_id: String = GameState.server_build.get_part_id(slot_name)
		var label: Label = Label.new()
		label.text = "%s  /  %s" % [slot_name.to_upper(), ComponentDatabase.get_component(current_id).display_name if current_id != "" and ComponentDatabase.get_component(current_id) != null else LocaleManager.text("empty_slot")]
		label.custom_minimum_size.x = 96.0 if compact_layout else 280.0
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color(0.72, 0.85, 0.92))
		row.add_child(label)
		var options: OptionButton = OptionButton.new()
		options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		options.custom_minimum_size.x = 128.0 if compact_layout else 280.0
		options.add_item(LocaleManager.text("install_from_inventory"))
		options.set_item_metadata(0, "")
		var item_index: int = 1
		for component: ComponentDataScript in ComponentDatabase.get_all_components():
			if _slot_for(component) == slot_name and int(GameState.inventory.get(component.id, 0)) > 0:
				options.add_item("%s (x%s)" % [component.display_name, GameState.inventory[component.id]])
				options.set_item_metadata(item_index, component.id)
				item_index += 1
		options.item_selected.connect(_install_selected.bind(slot_name, options))
		row.add_child(options)
		if current_id != "":
			var remove_button: Button = Button.new()
			remove_button.text = LocaleManager.text("remove_part")
			remove_button.pressed.connect(_remove_part.bind(slot_name))
			row.add_child(remove_button)
	var result: Dictionary = CompatibilityEngineScript.validate(GameState.server_build, ComponentDatabase)
	var check: Label = Label.new()
	check.text = LocaleManager.text("build_status") + (LocaleManager.text("compatible") if result["valid"] else LocaleManager.text("needs_validation") % result["errors"].size())
	check.add_theme_color_override("font_color", Color(0.55, 0.9, 0.68) if result["valid"] else Color(1.0, 0.72, 0.45))
	panel_content.add_child(check)
	_add_button(LocaleManager.text("run_build_test"), _run_test)
	_add_button(LocaleManager.text("install_rack"), _install_server_to_rack)
	_add_button(LocaleManager.text("close"), _close_panel)

func _apply_thermal_paste() -> void:
	if GameState.server_build.thermal_paste_applied:
		_set_status(LocaleManager.text("thermal_paste_already_applied"))
		_open_panel("build")
		return
	if GameState.server_build.get_part_id("cpu") == "" or GameState.server_build.get_part_id("cooler") == "":
		_set_status(LocaleManager.text("install_cpu_cooler_first"))
		_open_panel("build")
		return
	if GameState.thermal_paste <= 0:
		_set_status(LocaleManager.text("thermal_paste_empty"))
		_open_panel("build")
		return
	GameState.thermal_paste -= 1
	GameState.server_build.thermal_paste_applied = true
	GameState.server_build.mark_step("thermal-paste")
	diagnostics_passed = false
	_set_status(LocaleManager.text("thermal_paste_applied"))
	_open_panel("build")

func _install_fasteners() -> void:
	if GameState.server_build.fasteners_installed >= 8:
		_set_status(LocaleManager.text("fasteners_already_installed"))
		_open_panel("build")
		return
	GameState.server_build.fasteners_installed += 1
	diagnostics_passed = false
	if GameState.server_build.fasteners_installed == 8:
		GameState.server_build.mark_step("fasteners")
		_set_status(LocaleManager.text("chassis_fasteners_complete"))
	else:
		_set_status(LocaleManager.text("fastener_progress") % GameState.server_build.fasteners_installed)
	_open_panel("build")

func _install_server_to_rack() -> void:
	var result: Dictionary = CompatibilityEngineScript.validate(GameState.server_build, ComponentDatabase)
	if not result["valid"]:
		var localized_errors: Array[String] = []
		for error: Variant in result["errors"]:
			localized_errors.append(LocaleManager.diagnostic_error(str(error)))
		_set_status(LocaleManager.text("rack_install_incompatible") + "\n".join(localized_errors))
		_open_panel("build")
		return
	if GameState.rack_used_u + 2 > GameState.rack_capacity_u:
		_set_status(LocaleManager.text("rack_units_full"))
		_open_panel("build")
		return
	var projected_rack_power: int = FacilitySimulationScript.rack_power_watts(GameState.rack_servers) + int(result["estimated_power"])
	if projected_rack_power > FacilitySimulationScript.RACK_POWER_CAPACITY_WATTS:
		_set_status(LocaleManager.text("rack_power_limit") % [
			projected_rack_power, FacilitySimulationScript.RACK_POWER_CAPACITY_WATTS
		])
		_open_panel("build")
		return
	if not CableManager.power_connected() or not CableManager.network_connected():
		_set_status(LocaleManager.text("rack_connections_required"))
		_open_panel("build")
		return
	var server_index: int = GameState.rack_servers.size()
	GameState.rack_servers.append({
		"name": "Node-" + str(server_index + 1).pad_zeros(2),
		"build": GameState.server_build.parts.duplicate(true),
		"power_watts": result["estimated_power"],
		"u": 2,
		"online": true
	})
	GameState.rack_used_u += 2
	_spawn_rack_server(server_index)
	_set_status(LocaleManager.text("rack_server_installed"))
	_open_panel("build")

func _spawn_rack_server(index: int) -> void:
	var server: MeshInstance3D = MeshInstance3D.new()
	server.name = "RackServer_%s" % index
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.82, 0.34, 0.66)
	server.mesh = mesh
	server.position = Vector3(4.0, -0.44 + float(index % 10) * 0.27, 1.96)
	server.material_override = MATERIALS.make_surface(Color(0.10, 0.16, 0.22), "steel", 0.72, 0.26)
	add_child(server)
	for led_index: int in range(4):
		var led: MeshInstance3D = MeshInstance3D.new()
		var led_mesh: BoxMesh = BoxMesh.new()
		led_mesh.size = Vector3(0.025, 0.025, 0.012)
		led.mesh = led_mesh
		led.position = Vector3(-0.28 + float(led_index) * 0.11, 0.0, 0.34)
		led.material_override = MATERIALS.make_emissive(Color(0.15, 0.92, 0.68) if led_index != 2 else Color(0.25, 0.55, 1.0), 1.8)
		server.add_child(led)
	var fan: MeshInstance3D = MeshInstance3D.new()
	var fan_mesh: CylinderMesh = CylinderMesh.new()
	fan_mesh.top_radius = 0.08
	fan_mesh.bottom_radius = 0.08
	fan_mesh.height = 0.018
	fan.mesh = fan_mesh
	fan.position = Vector3(0.24, 0.0, 0.34)
	fan.rotation.x = deg_to_rad(90.0)
	fan.material_override = MATERIALS.make_surface(Color(0.05, 0.09, 0.13), "rubber", 0.25, 0.32)
	server.add_child(fan)
	rack_slot_nodes.append(server)

func _sync_rack_visuals() -> void:
	for child: Node in get_children():
		if str(child.name).begins_with("RackServer_"):
			remove_child(child)
			child.free()
	rack_slot_nodes.clear()
	for index: int in range(GameState.rack_servers.size()):
		_spawn_rack_server(index)

func _slot_for(component: ComponentDataScript) -> String:
	match component.component_type:
		ComponentDataScript.ComponentType.CHASSIS: return "chassis"
		ComponentDataScript.ComponentType.MOTHERBOARD: return "motherboard"
		ComponentDataScript.ComponentType.CPU: return "cpu"
		ComponentDataScript.ComponentType.COOLER: return "cooler"
		ComponentDataScript.ComponentType.RAM: return "ram"
		ComponentDataScript.ComponentType.STORAGE: return "storage"
		ComponentDataScript.ComponentType.GPU: return "gpu"
		ComponentDataScript.ComponentType.PSU: return "psu"
		ComponentDataScript.ComponentType.NIC: return "nic"
		_: return ""

func _install_selected(index: int, slot_name: String, options: OptionButton) -> void:
	if index == 0:
		return
	var component_id: String = str(options.get_item_metadata(index))
	if component_id == "":
		return
	var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
	if component == null or _slot_for(component) != slot_name:
		_set_status(LocaleManager.text("component_wrong_slot"))
		return
	if not GameState.remove_inventory(component_id):
		_set_status(LocaleManager.text("inventory_missing"))
		return
	var existing: String = GameState.server_build.get_part_id(slot_name)
	if existing != "" and not GameState.add_inventory(existing):
		GameState.add_inventory(component_id)
		_set_status(LocaleManager.text("inventory_return_failed"))
		return
	GameState.server_build.parts[slot_name] = component_id
	diagnostics_passed = false
	EventBus.build_changed.emit()
	_refresh_hud()
	_open_panel("build")

func _remove_part(slot_name: String) -> void:
	var component_id: String = GameState.server_build.get_part_id(slot_name)
	if component_id != "":
		if not GameState.add_inventory(component_id):
			_set_status(LocaleManager.text("inventory_return_failed"))
			return
		GameState.server_build.remove_part(slot_name)
		diagnostics_passed = false
		_refresh_assembly_visuals()
	EventBus.build_changed.emit()
	_open_panel("build")

func _run_test() -> void:
	EventBus.diagnostics_started.emit()
	var compatibility: Dictionary = CompatibilityEngineScript.validate(GameState.server_build, ComponentDatabase)
	var result: Dictionary = compatibility.duplicate(true)
	result["post"] = compatibility["valid"]
	var rack_power: int = FacilitySimulationScript.rack_power_watts(GameState.rack_servers)
	result["rack_power_watts"] = rack_power
	result["total_power_watts"] = FacilitySimulationScript.estimate_total_power(
		GameState.server_build, ComponentDatabase, GameState.rack_servers
	)
	result["temperature_c"] = roundi(FacilitySimulationScript.estimate_temperature(
		GameState.server_build,
		ComponentDatabase,
		rack_power,
		FacilitySimulationScript.estimate_airflow_bonus(LocaleManager.room_layout),
		FacilitySimulationScript.cooling_airflow_bonus(GameState.cooling_mode)
	))
	result["cooling_mode"] = GameState.cooling_mode
	result["cooling_power_watts"] = FacilitySimulationScript.cooling_power_watts(GameState.cooling_mode)
	result["cooling_airflow_bonus_c"] = FacilitySimulationScript.cooling_airflow_bonus(GameState.cooling_mode)
	result["performance"] = 0
	var cpu: ComponentDataScript = ComponentDatabase.get_component(GameState.server_build.get_part_id("cpu"))
	if cpu != null:
		result["performance"] = cpu.performance_score
	result["fan_rpm"] = 0
	if compatibility["valid"]:
		result["fan_rpm"] = 950 + int(result["temperature_c"] * 48)
	result["rack_nodes"] = GameState.rack_servers.size()
	result["rack_used_u"] = GameState.rack_used_u
	result["power_link"] = CableManager.power_connected()
	result["network_link"] = CableManager.network_connected()
	result["network_capacity_mbps"] = CableManager.network_bandwidth_mbps()
	var thermal_limit_c: int = 82
	var active_order: OrderDataScript = OrderManager.get_order(GameState.active_order_id)
	if active_order != null:
		thermal_limit_c = active_order.max_temperature_c
	var infrastructure_ready: bool = true
	if int(result["total_power_watts"]) > FacilitySimulationScript.RACK_POWER_CAPACITY_WATTS:
		infrastructure_ready = false
		result["errors"].append("Rack electrical capacity exceeded")
	if GameState.contract_accepted and active_order != null:
		if not result["power_link"]:
			infrastructure_ready = false
			result["errors"].append("Power connection to the PDU is missing")
		if not result["network_link"] or int(result["network_capacity_mbps"]) < active_order.min_network_mbps:
			infrastructure_ready = false
			result["errors"].append("Fabric link bandwidth is below the contract requirement")
	if result["temperature_c"] > thermal_limit_c:
		result["errors"].append("Thermal limit exceeded: %s C > %s C" % [result["temperature_c"], thermal_limit_c])
	result["success"] = compatibility["valid"] and result["temperature_c"] <= thermal_limit_c and infrastructure_ready
	diagnostics_passed = bool(result["success"])
	EventBus.diagnostics_finished.emit(result)
	_set_status(LocaleManager.text("diagnostics_status") % [
		LocaleManager.text("diagnostics_post_ok") if result["post"] else LocaleManager.text("diagnostics_post_failed"),
		result["temperature_c"],
		result["performance"]
	])
	_show_diagnostics_result(result)

func _show_diagnostics_result(result: Dictionary) -> void:
	_clear_panel()
	_add_title(LocaleManager.text("diagnostics_report_title"))
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.07, 0.1), Color(0.12, 0.26, 0.35), 1, 10))
	panel_content.add_child(card)
	var text: Label = Label.new()
	text.text = LocaleManager.text("diagnostics_report") % [
		LocaleManager.text("diagnostics_post_ok") if result["post"] else LocaleManager.text("diagnostics_post_failed"),
		result["temperature_c"],
		result.get("total_power_watts", result.get("estimated_power", 0)),
		result["performance"]
	]
	if result.has("fan_rpm"):
		text.text += LocaleManager.text("diagnostics_details") % [
			result["fan_rpm"], result["rack_nodes"], result["rack_used_u"], GameState.rack_capacity_u,
			result.get("rack_power_watts", 0), FacilitySimulationScript.RACK_POWER_CAPACITY_WATTS,
			LocaleManager.text("power_ok") if result.get("power_link", false) else LocaleManager.text("power_missing"),
			LocaleManager.text("power_ok") if result.get("network_link", false) else LocaleManager.text("power_missing"),
			result.get("network_capacity_mbps", 0)
		]
	if result.has("cooling_mode"):
		text.text += LocaleManager.text("diagnostics_cooling") % [
			LocaleManager.cooling_mode_label(int(result["cooling_mode"])),
			result.get("cooling_power_watts", 0),
			result.get("cooling_airflow_bonus_c", 0)
		]
	text.add_theme_font_size_override("font_size", 16)
	text.add_theme_color_override("font_color", Color(0.78, 0.89, 0.95))
	if not result["errors"].is_empty():
		var localized_errors: Array[String] = []
		for error: Variant in result["errors"]:
			localized_errors.append(LocaleManager.diagnostic_error(str(error)))
		text.text += LocaleManager.text("diagnostics_issues") + "\n— ".join(localized_errors)
	else:
		text.text += LocaleManager.text("diagnostics_passed")
		text.add_theme_color_override("font_color", Color(0.55, 0.92, 0.73))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(text)
	_add_button(LocaleManager.text("diagnostics_submit"), _submit_order)
	_add_button(LocaleManager.text("return_to_assembly"), func() -> void:
		_clear_panel()
		_show_build()
	)
	_add_button(LocaleManager.text("close"), _close_panel)

func _show_cabling() -> void:
	_add_title(LocaleManager.text("cabling_title"))
	var summary: Label = Label.new()
	summary.text = LocaleManager.text("cabling_summary") % [
		LocaleManager.text("connected") if CableManager.power_connected() else LocaleManager.text("disconnected"),
		LocaleManager.text("connected") if CableManager.network_connected() else LocaleManager.text("disconnected"),
		GameState.cable_connections.size()
	]
	summary.add_theme_color_override("font_color", Color(0.55, 0.83, 0.96))
	panel_content.add_child(summary)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_content.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var available: Array[ComponentDataScript] = []
	for cable_id: Variant in GameState.cable_inventory.keys():
		var cable: ComponentDataScript = ComponentDatabase.get_component(str(cable_id))
		if cable != null:
			available.append(cable)
	if available.is_empty():
		var empty: Label = Label.new()
		empty.text = LocaleManager.text("cabling_empty")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(empty)
	for cable: ComponentDataScript in available:
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.07, 0.1), Color(0.12, 0.26, 0.35), 1, 9))
		list.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		card.add_child(row)
		var icon: Label = Label.new()
		icon.text = "NET" if cable.cable_type in CableManager.NETWORK_TYPES else "PWR"
		icon.custom_minimum_size = Vector2(68.0, 42.0)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.add_theme_color_override("font_color", Color(0.17, 0.82, 0.94))
		row.add_child(icon)
		var info: Label = Label.new()
		info.text = "%s\n%s / %s m / x%s" % [cable.display_name, cable.connector_a + "-" + cable.connector_b, cable.cable_length_m, GameState.cable_inventory[cable.id]]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var power_button: Button = Button.new()
		power_button.text = LocaleManager.text("cable_to_pdu")
		power_button.disabled = cable.cable_type not in CableManager.POWER_TYPES
		power_button.pressed.connect(_route_cable.bind(cable.id, "Server PSU", "PDU"))
		row.add_child(power_button)
		var net_button: Button = Button.new()
		net_button.text = LocaleManager.text("cable_to_switch")
		net_button.disabled = cable.cable_type not in CableManager.NETWORK_TYPES
		net_button.pressed.connect(_route_cable.bind(cable.id, "Server NIC", "Fabric Switch"))
		row.add_child(net_button)
	for index: int in range(GameState.cable_connections.size()):
		var connection: Dictionary = GameState.cable_connections[index]
		var connection_row: HBoxContainer = HBoxContainer.new()
		list.add_child(connection_row)
		var line: Label = Label.new()
		line.text = "%s  /  %s -> %s" % [connection["type"], connection["source"], connection["destination"]]
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		connection_row.add_child(line)
		var remove: Button = Button.new()
		remove.text = LocaleManager.text("remove_cable")
		remove.pressed.connect(_disconnect_cable.bind(index))
		connection_row.add_child(remove)
	_add_button(LocaleManager.text("connector_diagnostics"), _run_test)
	_add_button(LocaleManager.text("close"), _close_panel)

func _route_cable(cable_id: String, source: String, destination: String) -> void:
	var result: Dictionary = CableManager.route_cable(source, destination, cable_id)
	if not result["success"]:
		_set_status(LocaleManager.diagnostic_error(str(result["reason"])))
	else:
		_set_status(LocaleManager.text("cable_routed") % [source, destination])
		_add_visual_cable(source, destination, str(result["connection"]["type"]))
	_open_panel("cabling")

func _disconnect_cable(index: int) -> void:
	CableManager.remove_connection(index)
	_set_status(LocaleManager.text("cable_removed"))
	_open_panel("cabling")

func _add_visual_cable(source: String, destination: String, cable_type: String) -> void:
	var cable: MeshInstance3D = MeshInstance3D.new()
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = 0.018
	tube.bottom_radius = 0.018
	tube.height = 4.2
	cable.mesh = tube
	cable.position = Vector3(1.5 if cable_type in CableManager.NETWORK_TYPES else -1.5, 0.85, 0.0)
	cable.rotation.z = deg_to_rad(18.0)
	cable.material_override = MATERIALS.make_surface(Color(0.05, 0.72, 0.92) if cable_type in CableManager.NETWORK_TYPES else Color(1.0, 0.38, 0.18), "rubber", 0.1, 0.38)
	add_child(cable)

func _show_diagnostics() -> void:
	_add_title(LocaleManager.text("diagnostics_title"))
	var explanation: Label = Label.new()
	explanation.text = LocaleManager.text("diagnostics_explain")
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel_content.add_child(explanation)
	var cooling_label: Label = Label.new()
	cooling_label.text = LocaleManager.text("cooling_status") % [
		LocaleManager.cooling_mode_label(GameState.cooling_mode),
		FacilitySimulationScript.cooling_airflow_bonus(GameState.cooling_mode),
		FacilitySimulationScript.cooling_power_watts(GameState.cooling_mode)
	]
	cooling_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cooling_label.add_theme_color_override("font_color", Color(0.55, 0.83, 0.96))
	panel_content.add_child(cooling_label)
	_add_button(LocaleManager.text("cooling_cycle"), _cycle_cooling_mode)
	_add_button(LocaleManager.text("start_diagnostics"), _run_test)
	_add_button(LocaleManager.text("close"), _close_panel)

func _cycle_cooling_mode() -> void:
	GameState.cooling_mode = (GameState.cooling_mode + 1) % 3
	diagnostics_passed = false
	_set_status(LocaleManager.text("cooling_changed") % LocaleManager.cooling_mode_label(GameState.cooling_mode))
	_open_panel("diagnostics")

func _show_client_dialogue() -> void:
	_add_title(LocaleManager.text("client_title"))
	var order: OrderDataScript = OrderManager.get_order(GameState.active_order_id)
	var dialogue: Label = Label.new()
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.custom_minimum_size.y = 150.0
	dialogue.add_theme_font_size_override("font_size", 17)
	dialogue.add_theme_color_override("font_color", Color(0.78, 0.9, 0.96))
	if client_delivery_complete:
		dialogue.text = LocaleManager.text("client_delivered")
	elif order == null:
		dialogue.text = LocaleManager.text("client_no_order")
	elif not GameState.contract_accepted:
		dialogue.text = LocaleManager.text("client_offer_available") % [order.client_name, order.title]
	else:
		dialogue.text = LocaleManager.text("client_welcome") % [order.client_name, order.title]
	panel_content.add_child(dialogue)
	var rank_label: Label = Label.new()
	rank_label.text = _client_rank_summary()
	rank_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rank_label.add_theme_color_override("font_color", Color(0.55, 0.83, 0.96))
	panel_content.add_child(rank_label)
	_add_client_rank_progress_bar()
	var action_card: PanelContainer = PanelContainer.new()
	action_card.add_theme_stylebox_override("panel", _style_box(Color(0.035, 0.065, 0.095), Color(0.11, 0.42, 0.54), 1, 12))
	panel_content.add_child(action_card)
	var action_column: VBoxContainer = VBoxContainer.new()
	action_column.add_theme_constant_override("separation", 10)
	action_card.add_child(action_column)
	var client_status: Label = Label.new()
	client_status.text = LocaleManager.text("client_title") + "  /  " + (order.client_name if order != null else "—")
	client_status.add_theme_color_override("font_color", Color(0.48, 0.83, 0.93))
	action_column.add_child(client_status)
	var contracts_button: Button = Button.new()
	contracts_button.text = LocaleManager.text("client_contracts")
	contracts_button.custom_minimum_size.y = 48.0
	contracts_button.pressed.connect(_open_panel.bind("orders"))
	action_column.add_child(contracts_button)
	var handoff_button: Button = Button.new()
	handoff_button.text = LocaleManager.text("client_deliver")
	handoff_button.custom_minimum_size.y = 52.0
	handoff_button.disabled = order == null or not GameState.contract_accepted or client_delivery_complete
	handoff_button.pressed.connect(_deliver_to_client)
	action_column.add_child(handoff_button)
	_add_button(LocaleManager.text("client_leave"), _close_panel)

func _deliver_to_client() -> void:
	var order: OrderDataScript = OrderManager.get_order(GameState.active_order_id)
	if order == null:
		_set_status(LocaleManager.text("client_no_order"))
		_open_panel("client")
		return
	if not GameState.contract_accepted:
		_set_status(LocaleManager.text("client_contract_not_accepted"))
		_open_panel("client")
		return
	if not diagnostics_passed:
		_set_status(LocaleManager.text("client_order_failed") + "DIAGNOSTICS")
		_open_panel("client")
		return
	var result: Dictionary = OrderManager.evaluate(GameState.server_build)
	if not result["success"]:
		_set_status(LocaleManager.text("client_order_failed") + str(result["reason"]))
		_open_panel("client")
		return
	if not OrderManager.complete_order():
		_set_status(LocaleManager.text("client_order_failed") + "POST")
		_open_panel("client")
		return
	client_delivery_complete = true
	diagnostics_passed = false
	_refresh_client_nameplate()
	_set_status(LocaleManager.text("client_delivered_status") + order.client_name)
	_refresh_hud()
	_open_panel("client")

func _show_order() -> void:
	var rotating_offers: Array[OrderDataScript] = OrderManager.get_rotating_offers()
	if not GameState.contract_accepted and not rotating_offers.is_empty():
		var active_order_is_offered: bool = false
		for offer: OrderDataScript in rotating_offers:
			if offer.id == GameState.active_order_id:
				active_order_is_offered = true
				break
		if not active_order_is_offered:
			OrderManager.select_order(rotating_offers[0].id)
	_add_title(LocaleManager.text("orders_title"))
	var rank_summary: Label = Label.new()
	rank_summary.text = _client_rank_summary()
	rank_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rank_summary.add_theme_color_override("font_color", Color(0.55, 0.83, 0.96))
	panel_content.add_child(rank_summary)
	_add_client_rank_progress_bar()
	var selector_row: HBoxContainer = HBoxContainer.new()
	panel_content.add_child(selector_row)
	var selector_label: Label = Label.new()
	selector_label.text = LocaleManager.text("available_contracts")
	selector_label.custom_minimum_size.x = 220.0
	selector_label.add_theme_color_override("font_color", Color(0.48, 0.69, 0.8))
	selector_row.add_child(selector_label)
	var rotation_hint: Label = Label.new()
	rotation_hint.text = LocaleManager.text("contract_rotation_hint") % OrderManager.days_until_offer_rotation()
	rotation_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rotation_hint.add_theme_color_override("font_color", Color(0.48, 0.69, 0.8))
	panel_content.add_child(rotation_hint)
	var contracts: OptionButton = OptionButton.new()
	contracts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector_row.add_child(contracts)
	var selected_index: int = 0
	var contract_index: int = 0
	for available_order: OrderDataScript in OrderManager.get_board_orders():
		var unlocked: bool = OrderManager.is_unlocked(available_order.id)
		var contract_label: String = "%s  /  %s" % [available_order.title, available_order.client_name]
		if not unlocked:
			contract_label += "  /  " + (LocaleManager.text("order_locked") % [
				OrderManager.required_level(available_order),
				OrderManager.required_reputation(available_order)
			])
		contracts.add_item(contract_label)
		contracts.set_item_metadata(contract_index, available_order.id)
		contracts.set_item_disabled(contract_index, not unlocked)
		if available_order.id == GameState.active_order_id:
			selected_index = contract_index
		contract_index += 1
	contracts.select(selected_index)
	contracts.disabled = GameState.contract_accepted
	contracts.item_selected.connect(_select_contract.bind(contracts))

	var order: OrderDataScript = OrderManager.get_order(GameState.active_order_id)
	if order == null:
		_set_status(LocaleManager.text("no_contracts"))
		return
	var requirements: String = LocaleManager.text("req_cpu") % [
		order.min_cpu_score, order.min_ram_gb, order.min_storage_gb, order.min_network_mbps
	]
	if order.min_memory_bandwidth_gbps > 0:
		requirements += LocaleManager.text("req_memory_bandwidth") % order.min_memory_bandwidth_gbps
	if order.requires_accelerator:
		requirements += LocaleManager.text("req_accelerator") % [
			order.min_accelerator_memory_gb, order.min_tensor_tflops
		]
	var details: Label = Label.new()
	details.text = LocaleManager.text("contract_details") % [
		order.title, order.client_name, order.description, requirements, order.max_power_watts,
		order.budget, order.reward, order.xp_reward, order.reputation_reward, order.deadline_days
	]
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_font_size_override("font_size", 15)
	details.add_theme_color_override("font_color", Color(0.75, 0.87, 0.93))
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size.y = 270.0
	card.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.07, 0.1), Color(0.12, 0.26, 0.35), 1, 10))
	panel_content.add_child(card)
	card.add_child(details)
	var finance_summary: Label = Label.new()
	var daily_costs: Dictionary = EconomyManager.estimate_daily_operating_cost()
	finance_summary.text = LocaleManager.text("finance_summary") % [
		GameState.workdays_elapsed,
		GameState.lifetime_operating_costs,
		daily_costs["total"]
	]
	finance_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	finance_summary.add_theme_color_override("font_color", Color(0.48, 0.72, 0.82))
	panel_content.add_child(finance_summary)
	var cooling_summary: Label = Label.new()
	cooling_summary.text = LocaleManager.text("facility_cooling_summary") % [
		LocaleManager.cooling_mode_label(GameState.cooling_mode),
		daily_costs["cooling_power_watts"],
		daily_costs["electricity"]
	]
	cooling_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cooling_summary.add_theme_color_override("font_color", Color(0.48, 0.72, 0.82))
	panel_content.add_child(cooling_summary)
	if GameState.contract_accepted:
		var contract_progress: Label = Label.new()
		contract_progress.text = LocaleManager.text("contract_progress") % [
			GameState.contract_days_remaining, GameState.contract_budget_spent, order.budget
		]
		contract_progress.add_theme_color_override("font_color", Color(0.55, 0.92, 0.73))
		panel_content.add_child(contract_progress)
		var active_label: Label = Label.new()
		active_label.text = LocaleManager.text("contract_active") + "  /  " + order.title
		active_label.add_theme_color_override("font_color", Color(0.55, 0.92, 0.73))
		panel_content.add_child(active_label)
		var end_day_button: Button = Button.new()
		end_day_button.text = LocaleManager.text("end_workday")
		end_day_button.custom_minimum_size.y = 44.0
		end_day_button.pressed.connect(_end_workday)
		panel_content.add_child(end_day_button)
	else:
		var accept_button: Button = Button.new()
		accept_button.text = LocaleManager.text("accept_contract") % order.title
		accept_button.disabled = not OrderManager.is_unlocked(order.id)
		accept_button.custom_minimum_size.y = 42.0
		accept_button.pressed.connect(_accept_contract.bind(order.id))
		panel_content.add_child(accept_button)
		if not OrderManager.is_unlocked(order.id):
			var unlock_hint: Label = Label.new()
			unlock_hint.text = LocaleManager.text("order_locked") % [
				OrderManager.required_level(order),
				OrderManager.required_reputation(order)
			]
			panel_content.add_child(unlock_hint)
	_add_button(LocaleManager.text("submit_server"), _submit_order)
	var save_row: HBoxContainer = HBoxContainer.new()
	panel_content.add_child(save_row)
	var save_button: Button = Button.new()
	save_button.text = LocaleManager.text("save_button")
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_save_game)
	save_row.add_child(save_button)
	var load_button: Button = Button.new()
	load_button.text = LocaleManager.text("load_button")
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_button.pressed.connect(_load_game)
	save_row.add_child(load_button)
	_add_button(LocaleManager.text("close"), _close_panel)

func _select_contract(index: int, contracts: OptionButton) -> void:
	if GameState.contract_accepted:
		return
	var order_id: String = str(contracts.get_item_metadata(index))
	if order_id != "":
		OrderManager.select_order(order_id)
		client_delivery_complete = false
		_refresh_client_nameplate()
		_open_panel("orders")

func _accept_contract(order_id: String) -> void:
	if not OrderManager.is_unlocked(order_id):
		var locked_order: OrderDataScript = OrderManager.get_order(order_id)
		if locked_order != null:
			_set_status(LocaleManager.text("order_locked") % [
				OrderManager.required_level(locked_order),
				OrderManager.required_reputation(locked_order)
			])
		return
	if not OrderManager.accept_order(order_id):
		_set_status(LocaleManager.text("contract_accept_failed"))
		return
	client_delivery_complete = false
	_refresh_client_nameplate()
	_set_status(LocaleManager.text("contract_accepted") + OrderManager.get_order(order_id).title)
	_open_panel("orders")

func _end_workday() -> void:
	var result: Dictionary = OrderManager.advance_workday()
	if not result["success"]:
		if result["reason"] == "insufficient_funds":
			_set_status(LocaleManager.text("workday_insufficient_funds") % int(result["expenses"]["total"]))
		else:
			_set_status(str(result["reason"]))
	elif result["expired"]:
		client_delivery_complete = false
		diagnostics_passed = false
		_refresh_client_nameplate()
		_set_status((LocaleManager.text("contract_expired") % str(result["order_id"])) + "\n" + _format_finance_receipt(result["expenses"]))
	else:
		_set_status((LocaleManager.text("contract_day_advanced") % int(result["days_remaining"])) + "\n" + _format_finance_receipt(result["expenses"]))
	_refresh_hud()
	_open_panel("orders")

func _format_finance_receipt(expenses: Dictionary) -> String:
	return LocaleManager.text("finance_receipt") % [
		int(expenses["total"]),
		int(expenses["rent"]),
		int(expenses["electricity"])
	]

func _refresh_client_nameplate() -> void:
	if client_nameplate == null:
		return
	var order: OrderDataScript = OrderManager.get_order(GameState.active_order_id)
	client_nameplate.text = order.client_name if order != null else "CLIENT SERVICES"

func _submit_order() -> void:
	if not diagnostics_passed:
		_set_status(LocaleManager.text("client_order_failed") + LocaleManager.text("diagnostics_handoff_required"))
		_open_panel("diagnostics")
		return
	var result: Dictionary = OrderManager.evaluate(GameState.server_build)
	if not result["success"]:
		_set_status(LocaleManager.text("client_order_failed") + LocaleManager.diagnostic_error(str(result["reason"])))
		if active_panel != "orders":
			_show_diagnostics_result({
				"post": false,
				"temperature_c": CompatibilityEngineScript.estimate_power(GameState.server_build, ComponentDatabase),
				"estimated_power": CompatibilityEngineScript.estimate_power(GameState.server_build, ComponentDatabase),
				"performance": 0,
				"errors": [str(result["reason"])]
			})
		return
	if OrderManager.complete_order():
		_set_status(LocaleManager.text("order_completed") % result["reward"])
		diagnostics_passed = false
		_refresh_client_nameplate()
		_refresh_hud()
	else:
		_set_status(LocaleManager.text("order_completion_failed"))

func _save_game() -> void:
	_set_status(LocaleManager.text("save_success") if SaveManager.save_game() else LocaleManager.text("save_failed"))

func _load_game() -> void:
	var loaded: bool = SaveManager.load_game()
	_set_status(LocaleManager.text("load_success") if loaded else LocaleManager.text("load_failed"))
	if loaded:
		diagnostics_passed = false
		_sync_build_from_state()
		_refresh_assembly_visuals()
		_sync_rack_visuals()
		_refresh_client_nameplate()
	_refresh_hud()
	if active_panel == "orders":
		_open_panel("orders")

func _sync_build_from_state() -> void:
	installed = GameState.server_build.parts.duplicate(true)

func _refresh_assembly_visuals() -> void:
	if assembly_preview_root == null or not is_instance_valid(assembly_preview_root):
		return
	for child: Node in assembly_preview_root.get_children():
		assembly_preview_root.remove_child(child)
		child.free()
	assembly_preview_parts.clear()
	for slot_name: String in ["chassis", "motherboard", "cpu", "cooler", "ram", "storage", "gpu", "psu", "nic"]:
		var component_id: String = GameState.server_build.get_part_id(slot_name)
		var marker: MeshInstance3D = bench_slot_nodes.get(slot_name) as MeshInstance3D
		if marker != null:
			marker.material_override = MATERIALS.make_emissive(
				Color(0.15, 0.88, 0.63) if not component_id.is_empty() else Color(0.16, 0.54, 0.68),
				1.15 if not component_id.is_empty() else 0.8
			)
		if component_id.is_empty():
			continue
		var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
		if component == null:
			push_error("Cannot preview unknown installed component: " + component_id)
			continue
		var model: Node3D = ASSET_FACTORY.make_model(component)
		if model == null:
			continue
		model.name = "Installed_" + slot_name
		model.position = bench_slot_positions.get(slot_name, Vector3.ZERO) + Vector3(0.0, 0.04, 0.0)
		assembly_preview_root.add_child(model)
		assembly_preview_parts[slot_name] = model

func _refresh_hud() -> void:
	if hud != null:
		var rank: ClientRankDataScript = ClientRankManager.get_current_rank(GameState.reputation)
		hud.text = LocaleManager.text("hud_level") % [
			GameState.level, GameState.xp % 500, GameState.reputation
		] + "\n" + LocaleManager.text("hud_rank") % rank.display_name(LocaleManager.locale)
		balance_label.text = "%s CR" % GameState.money
		inventory_label.text = LocaleManager.text("hud_parts") % _inventory_count()

func _client_rank_summary() -> String:
	var rank_progress: Dictionary = ClientRankManager.progress(GameState.reputation)
	var current_rank: ClientRankDataScript = rank_progress["current"] as ClientRankDataScript
	var summary: String = LocaleManager.text("client_rank_status") % [
		current_rank.display_name(LocaleManager.locale), GameState.reputation
	]
	var next_rank: ClientRankDataScript = rank_progress["next"] as ClientRankDataScript
	if next_rank == null:
		return summary + "\n" + LocaleManager.text("client_rank_max")
	return summary + "\n" + (LocaleManager.text("client_rank_next") % [
		next_rank.display_name(LocaleManager.locale), rank_progress["points_to_next"]
	])

func _add_client_rank_progress_bar() -> void:
	var rank_progress: Dictionary = ClientRankManager.progress(GameState.reputation)
	var progress_bar: ProgressBar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = float(rank_progress["fraction"]) * 100.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size.y = 12.0
	panel_content.add_child(progress_bar)

func _inventory_count() -> int:
	var total: int = 0
	for quantity: Variant in GameState.inventory.values():
		total += int(quantity)
	return total

func _set_status(message: String) -> void:
	status_label.text = message
	_refresh_hud()
