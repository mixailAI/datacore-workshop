class_name ProceduralMaterials
extends RefCounted

static var _textures: Dictionary = {}
static var _normal_textures: Dictionary = {}

static func make_surface(color: Color, pattern: String, metallic: float = 0.0, roughness: float = 0.65) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = _get_texture(pattern)
	material.metallic = metallic
	material.roughness = roughness
	material.normal_enabled = true
	material.normal_texture = _get_normal_texture(pattern)
	material.normal_scale = 0.28
	material.uv1_scale = Vector3(3.0, 3.0, 1.0) if pattern == "floor" else Vector3(1.0, 1.0, 1.0)
	return material

static func make_emissive(color: Color, energy: float = 1.4) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

static func _get_texture(pattern: String) -> Texture2D:
	if _textures.has(pattern):
		return _textures[pattern] as Texture2D
	const size: int = 256
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 713
	noise.frequency = 0.09 if pattern == "floor" else 0.035
	for y: int in range(size):
		for x: int in range(size):
			var grain: float = noise.get_noise_2d(float(x), float(y)) * 0.08
			var shade: float = 0.86 + grain
			match pattern:
				"floor":
					if x % 64 < 2 or y % 64 < 2:
						shade = 0.42 + grain
					elif x % 64 < 3 or y % 64 < 3:
						shade = 0.62 + grain
				"steel":
					shade += sin(float(y) * 0.42) * 0.025
					if x % 128 < 2 or y % 128 < 2:
						shade = 0.46 + grain
				"rubber":
					shade = 0.76 + grain * 0.5
					if (x + y) % 12 < 2:
						shade -= 0.07
				"screen":
					shade = 0.88 + sin(float(y) * 0.7) * 0.025
			shade = clampf(shade, 0.0, 1.0)
			image.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_textures[pattern] = texture
	return texture

static func _get_normal_texture(pattern: String) -> Texture2D:
	if _normal_textures.has(pattern):
		return _normal_textures[pattern] as Texture2D
	const size: int = 256
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 713
	noise.frequency = 0.09 if pattern == "floor" else 0.035
	for y: int in range(size):
		for x: int in range(size):
			var left: float = _surface_height(noise, pattern, x - 1, y)
			var right: float = _surface_height(noise, pattern, x + 1, y)
			var up: float = _surface_height(noise, pattern, x, y - 1)
			var down: float = _surface_height(noise, pattern, x, y + 1)
			var normal: Vector3 = Vector3(-(right - left) * 2.8, -(down - up) * 2.8, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_normal_textures[pattern] = texture
	return texture

static func _surface_height(noise: FastNoiseLite, pattern: String, x: int, y: int) -> float:
	var height: float = noise.get_noise_2d(float(x), float(y)) * 0.12
	if pattern == "floor" and (x % 64 < 2 or y % 64 < 2):
		height -= 0.22
	elif pattern == "steel":
		height += sin(float(y) * 0.42) * 0.035
	elif pattern == "rubber" and (x + y) % 12 < 2:
		height -= 0.08
	return height
