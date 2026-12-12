class_name ServerBuild
extends Resource

@export var parts: Dictionary = {}
@export var thermal_paste_applied: bool = false
@export var fasteners_installed: int = 0
@export var assembly_steps: Array[String] = []

func mark_step(step_name: String) -> void:
	if not assembly_steps.has(step_name):
		assembly_steps.append(step_name)

func add_part(component: ComponentData) -> bool:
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

func _slot_name(component_type: ComponentData.ComponentType) -> String:
	match component_type:
		ComponentData.ComponentType.CPU: return "cpu"
		ComponentData.ComponentType.MOTHERBOARD: return "motherboard"
		ComponentData.ComponentType.RAM: return "ram"
		ComponentData.ComponentType.STORAGE: return "storage"
		ComponentData.ComponentType.GPU: return "gpu"
		ComponentData.ComponentType.NIC: return "nic"
		ComponentData.ComponentType.PSU: return "psu"
		ComponentData.ComponentType.CHASSIS: return "chassis"
		ComponentData.ComponentType.COOLER: return "cooler"
		_: return "other"
