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

const CONDITIONS: Array[String] = ["new", "refurbished", "used"]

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
@export var core_count: int = 0
@export var process_node_nm: int = 0
@export var chiplet_count: int = 0
@export var pcie_generation: int = 0
@export var memory_bandwidth_gbps: int = 0
@export var accelerator_memory_gb: int = 0
@export var tensor_tflops: int = 0
@export var cooling_capacity_watts: int = 0
@export var max_memory_gb: int = 128
@export var ecc_memory: bool = false
@export var ecc_supported: bool = false
@export var technology: String = ""
@export var temperature_limit_c: int = 85
@export var weight_kg: float = 0.0
@export var compatibility_tags: Array[String] = []
@export var cable_type: String = ""
@export var cable_length_m: float = 0.0
@export var connector_a: String = ""
@export var connector_b: String = ""
@export var cable_bandwidth_gbps: int = 0

func model_asset_path() -> String:
	return "res://assets/components/%s/model.obj" % id

func texture_asset_path() -> String:
	return "res://assets/shared/component_type_%s.png" % component_type
