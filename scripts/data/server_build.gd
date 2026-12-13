class_name ServerBuild
extends Resource

const ComponentDataScript = preload("res://scripts/data/component_data.gd")

@export var parts: Dictionary = {}
@export var thermal_paste_applied: bool = false
@export var fasteners_installed: int = 0
@export var assembly_steps: Array[String] = []

func mark_step(step_name: String) -> void:
	if not assembly_steps.has(step_name):
		assembly_steps.append(step_name)

func add_part(component: ComponentDataScript) -> bool:
	if component == null:
		return false
	var key: String = _slot_name(component.component_type)
	parts[key] = component.id
	return true

func remove_part(slot_name: String) -> void:
	parts.erase(slot_name)

func get_part_id(slot_name: String) -> String:
	return str(parts.get(slot_name, ""))

func clear() -> void:
	parts.clear()

func _slot_name(component_type: ComponentDataScript.ComponentType) -> String:
	match component_type:
		ComponentDataScript.ComponentType.CPU: return "cpu"
		ComponentDataScript.ComponentType.MOTHERBOARD: return "motherboard"
		ComponentDataScript.ComponentType.RAM: return "ram"
		ComponentDataScript.ComponentType.STORAGE: return "storage"
		ComponentDataScript.ComponentType.GPU: return "gpu"
		ComponentDataScript.ComponentType.NIC: return "nic"
		ComponentDataScript.ComponentType.PSU: return "psu"
		ComponentDataScript.ComponentType.CHASSIS: return "chassis"
		ComponentDataScript.ComponentType.COOLER: return "cooler"
		_: return "other"
