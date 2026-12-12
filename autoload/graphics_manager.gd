extends Node

enum Quality { LOW, MEDIUM, HIGH, ULTRA }
var quality: Quality = Quality.HIGH

func _ready() -> void:
	if DisplayServer.is_touchscreen_available():
		quality = Quality.MEDIUM
	apply_quality()

func apply_quality() -> void:
	var environment_nodes: Array = get_tree().get_nodes_in_group("world_environment")
	for node: Node in environment_nodes:
		if node is WorldEnvironment and node.environment != null:
			var env: Environment = node.environment
			env.ssao_enabled = quality >= Quality.MEDIUM
			env.ssr_enabled = quality >= Quality.HIGH
			env.glow_enabled = quality >= Quality.MEDIUM
			env.volumetric_fog_enabled = quality >= Quality.ULTRA
	match quality:
		Quality.LOW:
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		Quality.MEDIUM:
			get_viewport().msaa_3d = Viewport.MSAA_2X
		Quality.HIGH:
			get_viewport().msaa_3d = Viewport.MSAA_4X
		Quality.ULTRA:
			get_viewport().msaa_3d = Viewport.MSAA_8X

func set_quality(value: Quality) -> void:
	quality = value
	apply_quality()
