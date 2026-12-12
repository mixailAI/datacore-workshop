class_name ComponentData
extends Resource

enum ComponentType {
	CPU,
	MOTHERBOARD,
	RAM,
	STORAGE,
	GPU,
	NIC,
	PSU,
	CHASSIS,
	COOLER,
	FAN,
	CABLE,
	SWITCH,
	UPS,
	PDU,
	RACK
}

@export var id: String = ""
@export var display_name: String = ""
@export var component_type: ComponentType = ComponentType.CPU
@export var brand_stub: String = ""
@export var price: int = 0
@export var condition: String = "new"
@export var rarity: int = 1
@export var socket: String = ""
@export var form_factor: String = ""
@export var ram_type: String = ""
@export var tdp_watts: int = 0
@export var power_watts: int = 0
@export var performance_score: int = 0
@export var memory_gb: int = 0
@export var storage_gb: int = 0
@export var slot_count: int = 1
@export var network_mbps: int = 0
@export var temperature_limit_c: int = 85
@export var weight_kg: float = 0.0
@export var compatibility_tags: Array[String] = []
