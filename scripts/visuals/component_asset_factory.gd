class_name ComponentAssetFactory
extends RefCounted

static var icon_cache: Dictionary = {}

static func hash_color(component: ComponentData) -> Color:
	var seed: int = component.id.hash()
	var r: float = 0.42 + float((seed >> 8) & 255) / 255.0 * 0.42
	var g: float = 0.48 + float((seed >> 16) & 255) / 255.0 * 0.36
	var b: float = 0.62 + float((seed >> 24) & 255) / 255.0 * 0.38
	return Color(r, g, b)

static func make_icon(component: ComponentData) -> Texture2D:
	if icon_cache.has(component.id):
		return icon_cache[component.id] as Texture2D
	const size: int = 128
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var accent: Color = hash_color(component)
	var dark: Color = Color(0.025, 0.045, 0.065)
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = float(abs(x - 64)) / 64.0
			var dy: float = float(abs(y - 64)) / 64.0
			var edge: float = maxf(dx, dy)
			var color: Color = dark
			if edge < 0.86:
				var scan: float = sin(float(y) * 0.62) * 0.018
				color = accent.lerp(dark, 0.38 + edge * 0.30 + scan)
			if x % 16 < 2 or y % 16 < 2:
				color = color.lerp(accent, 0.36)
			image.set_pixel(x, y, color)
	_draw_icon_details(image, component, accent)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	icon_cache[component.id] = texture
	return texture

static func _draw_icon_details(image: Image, component: ComponentData, accent: Color) -> void:
	match component.component_type:
		ComponentData.ComponentType.CPU:
			_fill(image, 34, 34, 60, 60, accent)
			for i: int in range(8):
				var x: int = 38 + i * 7
				_fill(image, x, 38, x + 2, 90, Color(0.05, 0.09, 0.12))
		ComponentData.ComponentType.MOTHERBOARD:
			_fill(image, 20, 18, 108, 110, Color(0.045, 0.16, 0.16))
			_fill(image, 42, 38, 86, 82, accent)
			for i: int in range(5):
				_fill(image, 24 + i * 18, 94, 30 + i * 18, 104, Color(0.75, 0.62, 0.28))
		ComponentData.ComponentType.RAM:
			_fill(image, 26, 38, 102, 88, Color(0.08, 0.10, 0.13))
			for i: int in range(8):
				_fill(image, 32 + i * 9, 44, 38 + i * 9, 74, accent)
		ComponentData.ComponentType.STORAGE:
			_fill(image, 18, 42, 110, 86, Color(0.06, 0.10, 0.13))
			_fill(image, 24, 48, 84, 80, accent)
		ComponentData.ComponentType.GPU:
			_fill(image, 12, 30, 116, 98, Color(0.055, 0.065, 0.10))
			for i: int in range(2):
				_draw_ring(image, 40 + i * 48, 64, 14, accent)
		ComponentData.ComponentType.PSU:
			_fill(image, 22, 20, 106, 108, Color(0.07, 0.09, 0.11))
			_draw_ring(image, 64, 64, 28, accent)
		ComponentData.ComponentType.CHASSIS:
			_fill(image, 18, 16, 110, 112, Color(0.08, 0.12, 0.15))
			for i: int in range(6):
				_fill(image, 25, 28 + i * 13, 103, 31 + i * 13, accent)
		ComponentData.ComponentType.COOLER:
			_draw_ring(image, 64, 64, 34, accent)
			_fill(image, 58, 58, 70, 70, Color(0.08, 0.10, 0.13))
		ComponentData.ComponentType.NIC:
			_fill(image, 24, 38, 104, 90, Color(0.06, 0.09, 0.12))
			_fill(image, 31, 45, 97, 50, accent)
		_:
			_fill(image, 28, 28, 100, 100, accent)

static func _fill(image: Image, x1: int, y1: int, x2: int, y2: int, color: Color) -> void:
	for y: int in range(maxi(0, y1), mini(image.get_height(), y2)):
		for x: int in range(maxi(0, x1), mini(image.get_width(), x2)):
			image.set_pixel(x, y, color)

static func _draw_ring(image: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	for y: int in range(cy - radius, cy + radius):
		for x: int in range(cx - radius, cx + radius):
			var distance: float = Vector2(float(x - cx), float(y - cy)).length()
			if distance >= radius - 4.0 and distance <= radius:
				image.set_pixel(clampi(x, 0, 127), clampi(y, 0, 127), color)

static func visual_bounds(component: ComponentData) -> Vector3:
	match component.component_type:
		ComponentData.ComponentType.CPU: return Vector3(0.38, 0.14, 0.38)
		ComponentData.ComponentType.MOTHERBOARD: return Vector3(0.58, 0.12, 0.48)
		ComponentData.ComponentType.RAM: return Vector3(0.48, 0.12, 0.30)
		ComponentData.ComponentType.STORAGE: return Vector3(0.48, 0.10, 0.12)
		ComponentData.ComponentType.GPU: return Vector3(0.66, 0.20, 0.24)
		ComponentData.ComponentType.PSU: return Vector3(0.34, 0.24, 0.30)
		ComponentData.ComponentType.CHASSIS: return Vector3(0.82, 0.28, 0.62)
		ComponentData.ComponentType.COOLER: return Vector3(0.32, 0.24, 0.32)
		ComponentData.ComponentType.NIC: return Vector3(0.42, 0.10, 0.18)
		_: return Vector3(0.30, 0.14, 0.30)

static func make_model(component: ComponentData) -> Node3D:
	var root: Node3D = Node3D.new()
	var accent: Color = hash_color(component)
	match component.component_type:
		ComponentData.ComponentType.CPU:
			_add_box(root, Vector3(0.38, 0.075, 0.38), Vector3.ZERO, accent, "steel", 0.82, 0.24)
			for fin: int in range(7):
				_add_box(root, Vector3(0.32, 0.018, 0.018), Vector3(0.0, 0.055, -0.13 + float(fin) * 0.043), Color(0.24, 0.34, 0.43), "steel", 0.86, 0.18)
			_add_box(root, Vector3(0.06, 0.012, 0.06), Vector3(0.0, 0.061, 0.0), Color(0.72, 0.68, 0.42), "screen", 0.78, 0.25)
		ComponentData.ComponentType.MOTHERBOARD:
			_add_box(root, Vector3(0.58, 0.055, 0.48), Vector3.ZERO, Color(0.035, 0.18, 0.17), "board", 0.54, 0.31)
			for chip: int in range(6):
				var cx: float = -0.20 + float(chip % 3) * 0.20
				var cz: float = -0.14 + float(chip / 3) * 0.28
				_add_box(root, Vector3(0.085, 0.020, 0.085), Vector3(cx, 0.043, cz), Color(0.055, 0.085, 0.12), "steel", 0.62, 0.28)
			for socket: int in range(4):
				_add_cylinder(root, 0.018, 0.018, 0.008, Vector3(-0.22 + float(socket) * 0.15, 0.052, 0.17), accent)
		ComponentData.ComponentType.RAM:
			for module: int in range(2):
				_add_box(root, Vector3(0.48, 0.055, 0.11), Vector3(0.0, 0.0, -0.075 + float(module) * 0.15), Color(0.055, 0.08, 0.12), "board", 0.50, 0.32)
				for chip: int in range(8):
					_add_box(root, Vector3(0.038, 0.010, 0.060), Vector3(-0.205 + float(chip) * 0.058, 0.038, -0.075 + float(module) * 0.15), accent, "steel", 0.58, 0.28)
		ComponentData.ComponentType.STORAGE:
			_add_box(root, Vector3(0.48, 0.055, 0.12), Vector3.ZERO, Color(0.055, 0.07, 0.09), "steel", 0.72, 0.25)
			for chip: int in range(5):
				_add_box(root, Vector3(0.055, 0.012, 0.055), Vector3(-0.18 + float(chip) * 0.09, 0.040, 0.0), accent, "steel", 0.60, 0.22)
		ComponentData.ComponentType.GPU:
			_add_box(root, Vector3(0.66, 0.16, 0.22), Vector3.ZERO, Color(0.055, 0.070, 0.095), "steel", 0.76, 0.22)
			for fan: int in range(3):
				_add_fan(root, Vector3(-0.22 + float(fan) * 0.22, 0.0, 0.112), 0.072, accent)
			_add_box(root, Vector3(0.55, 0.018, 0.025), Vector3(0.0, -0.085, 0.095), accent, "screen", 0.20, 0.25)
		ComponentData.ComponentType.PSU:
			_add_box(root, Vector3(0.34, 0.24, 0.30), Vector3.ZERO, Color(0.09, 0.12, 0.14), "steel", 0.78, 0.24)
			_add_fan(root, Vector3(0.0, 0.0, 0.152), 0.105, accent)
			_add_box(root, Vector3(0.20, 0.055, 0.012), Vector3(0.0, -0.12, 0.155), Color(0.04, 0.05, 0.06), "rubber", 0.18, 0.48)
		ComponentData.ComponentType.CHASSIS:
			_add_box(root, Vector3(0.82, 0.28, 0.62), Vector3.ZERO, Color(0.10, 0.14, 0.18), "steel", 0.82, 0.20)
			for side: int in [-1, 1]:
				_add_box(root, Vector3(0.018, 0.22, 0.58), Vector3(float(side) * 0.40, 0.0, 0.0), Color(0.24, 0.31, 0.38), "steel", 0.88, 0.16)
			for led: int in range(4):
				_add_box(root, Vector3(0.018, 0.018, 0.012), Vector3(-0.30 + float(led) * 0.12, 0.10, 0.314), accent if led < 3 else Color(0.18, 0.95, 0.72), "screen", 0.10, 0.20)
		ComponentData.ComponentType.COOLER:
			_add_cylinder(root, 0.16, 0.16, 0.10, Vector3.ZERO, Color(0.075, 0.11, 0.14))
			for fan: int in range(2):
				_add_fan(root, Vector3(-0.14 + float(fan) * 0.28, 0.08, 0.0), 0.11, accent)
			_add_cylinder(root, 0.055, 0.055, 0.025, Vector3(0.0, 0.14, 0.0), accent)
		ComponentData.ComponentType.NIC:
			_add_box(root, Vector3(0.42, 0.075, 0.18), Vector3.ZERO, Color(0.055, 0.09, 0.12), "board", 0.56, 0.30)
			for port: int in range(2):
				_add_box(root, Vector3(0.13, 0.045, 0.012), Vector3(-0.12 + float(port) * 0.24, 0.0, 0.094), accent, "rubber", 0.30, 0.28)
		_:
			_add_box(root, Vector3(0.30, 0.14, 0.30), Vector3.ZERO, accent, "steel", 0.68, 0.30)
	return root

static func _add_box(parent: Node3D, size: Vector3, position: Vector3, color: Color, pattern: String, metallic: float, roughness: float) -> void:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = ProceduralMaterials.make_surface(color, pattern, metallic, roughness)
	parent.add_child(mesh_instance)

static func _add_cylinder(parent: Node3D, top_radius: float, bottom_radius: float, height: float, position: Vector3, color: Color) -> void:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = position
	mesh_instance.material_override = ProceduralMaterials.make_surface(color, "steel", 0.68, 0.28)
	parent.add_child(mesh_instance)

static func _add_fan(parent: Node3D, position: Vector3, radius: float, accent: Color) -> void:
	var fan: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.018
	fan.mesh = mesh
	fan.position = position
	fan.rotation.x = deg_to_rad(90.0)
	fan.material_override = ProceduralMaterials.make_surface(Color(0.055, 0.075, 0.09), "rubber", 0.38, 0.30)
	parent.add_child(fan)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = radius * 0.72
	ring_mesh.outer_radius = radius
	ring.mesh = ring_mesh
	ring.position = position + Vector3(0.0, 0.0, 0.012)
	ring.rotation.x = deg_to_rad(90.0)
	ring.material_override = ProceduralMaterials.make_emissive(accent, 1.05)
	parent.add_child(ring)
