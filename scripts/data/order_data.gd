class_name OrderData
extends Resource

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var client_name: String = ""
@export var reward: int = 0
@export var reputation_reward: int = 0
@export var xp_reward: int = 0
@export var deadline_days: int = 1
@export var budget: int = 0
@export var difficulty: int = 1
@export var min_reputation: int = 0
@export var min_cpu_score: int = 0
@export var min_ram_gb: int = 0
@export var min_storage_gb: int = 0
@export var min_network_mbps: int = 0
@export var max_temperature_c: int = 85
@export var max_power_watts: int = 500
@export var min_memory_bandwidth_gbps: int = 0
@export var min_accelerator_memory_gb: int = 0
@export var min_tensor_tflops: int = 0
@export var requires_accelerator: bool = false
