extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")

var _components: Dictionary = {}

func _ready() -> void:
	load_components("res://resources/components")

func load_components(path: String) -> void:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		push_error("Cannot open component directory: " + path)
		return
	directory.list_dir_begin()
	var name: String = directory.get_next()
	while name != "":
		if directory.current_is_dir() and name != "." and name != "..":
			load_components(path + "/" + name)
		elif name.ends_with(".tres") or name.ends_with(".res"):
			var resource: Resource = load(path + "/" + name)
			if resource is ComponentDataScript:
				_components[resource.id] = resource
		name = directory.get_next()
	directory.list_dir_end()

func get_component(component_id: String) -> ComponentDataScript:
	return _components.get(component_id) as ComponentDataScript

func get_all_components() -> Array[ComponentDataScript]:
	var result: Array[ComponentDataScript] = []
	for component: ComponentDataScript in _components.values():
		result.append(component)
	return result
