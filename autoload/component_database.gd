extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")

var _components: Dictionary = {}
var load_error_count: int = 0

func _ready() -> void:
	load_components("res://resources/components")
	if _components.is_empty():
		push_error("Component catalog is empty; check resources/components and its Resources")

func load_components(path: String) -> void:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		load_error_count += 1
		push_error("Cannot open component directory '%s': %s" % [path, error_string(DirAccess.get_open_error())])
		return
	var begin_error: Error = directory.list_dir_begin()
	if begin_error != OK:
		load_error_count += 1
		push_error("Cannot list component directory '%s': %s" % [path, error_string(begin_error)])
		return
	var name: String = directory.get_next()
	while name != "":
		if directory.current_is_dir() and name != "." and name != "..":
			load_components(path + "/" + name)
		elif name.ends_with(".tres") or name.ends_with(".res"):
			_load_component(path + "/" + name)
		name = directory.get_next()
	directory.list_dir_end()

func _load_component(resource_path: String) -> void:
	var resource: Resource = load(resource_path)
	if not resource is ComponentDataScript:
		load_error_count += 1
		push_error("Component Resource failed to load or has the wrong type: " + resource_path)
		return
	var component: ComponentDataScript = resource as ComponentDataScript
	if component.id.strip_edges().is_empty() or component.display_name.strip_edges().is_empty():
		load_error_count += 1
		push_error("Component Resource has an empty ID or display name: " + resource_path)
		return
	if component.price < 0:
		load_error_count += 1
		push_error("Component Resource has a negative price: " + resource_path)
		return
	if component.condition not in ComponentDataScript.CONDITIONS:
		load_error_count += 1
		push_error("Component Resource has an unsupported condition: " + resource_path)
		return
	if component.component_type < 0 or component.component_type >= ComponentDataScript.ComponentType.size():
		load_error_count += 1
		push_error("Component Resource has an invalid type: " + resource_path)
		return
	if not FileAccess.file_exists(component.model_asset_path()) or not FileAccess.file_exists(component.texture_asset_path()):
		load_error_count += 1
		push_error("Component Resource is missing its model or catalog texture: " + component.id)
		return
	if _components.has(component.id):
		load_error_count += 1
		push_error("Duplicate component ID '%s' in %s" % [component.id, resource_path])
		return
	_components[component.id] = component

func get_component(component_id: String) -> ComponentDataScript:
	return _components.get(component_id) as ComponentDataScript

func get_all_components() -> Array[ComponentDataScript]:
	var result: Array[ComponentDataScript] = []
	for component: ComponentDataScript in _components.values():
		result.append(component)
	return result
