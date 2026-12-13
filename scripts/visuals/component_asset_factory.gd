class_name ComponentAssetFactory
extends RefCounted

const ComponentDataScript = preload("res://scripts/data/component_data.gd")

static func make_icon(component: ComponentDataScript) -> Texture2D:
	var texture: Resource = load(component.texture_asset_path())
	if texture is Texture2D:
		return texture as Texture2D
	push_error("Missing authored texture for component: " + component.id)
	return null

static func visual_bounds(component: ComponentDataScript) -> Vector3:
	match component.component_type:
		ComponentDataScript.ComponentType.CPU: return Vector3(0.42, 0.14, 0.42)
		ComponentDataScript.ComponentType.MOTHERBOARD: return Vector3(0.62, 0.12, 0.52)
		ComponentDataScript.ComponentType.RAM: return Vector3(0.52, 0.12, 0.32)
		ComponentDataScript.ComponentType.STORAGE: return Vector3(0.52, 0.10, 0.14)
		ComponentDataScript.ComponentType.GPU: return Vector3(0.72, 0.22, 0.28)
		ComponentDataScript.ComponentType.PSU: return Vector3(0.38, 0.28, 0.34)
		ComponentDataScript.ComponentType.CHASSIS: return Vector3(0.88, 0.32, 0.68)
		ComponentDataScript.ComponentType.COOLER: return Vector3(0.38, 0.26, 0.38)
		ComponentDataScript.ComponentType.NIC: return Vector3(0.46, 0.12, 0.22)
		ComponentDataScript.ComponentType.CABLE: return Vector3(0.90, 0.16, 0.16)
		_: return Vector3(0.58, 0.26, 0.46)

static func make_model(component: ComponentDataScript) -> Node3D:
	var asset_path: String = component.model_asset_path()
	var asset: Resource = load(asset_path)
	if asset is PackedScene:
		var instance: Node = (asset as PackedScene).instantiate()
		if instance is Node3D:
			return instance as Node3D
		instance.free()
	elif asset is Mesh:
		var mesh_instance: MeshInstance3D = MeshInstance3D.new()
		mesh_instance.mesh = asset as Mesh
		return mesh_instance
	push_error("Missing or unsupported authored OBJ asset: " + asset_path)
	return Node3D.new()
