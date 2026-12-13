extends RefCounted

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const ServerBuildScript = preload("res://scripts/data/server_build.gd")
const CompatibilityEngineScript = preload("res://scripts/systems/compatibility_engine.gd")

const RACK_POWER_CAPACITY_WATTS: int = 18000
const ROOM_AMBIENT_TEMPERATURE_C: float = 24.0
const COOLING_MODE_ECO: int = 0
const COOLING_MODE_BALANCED: int = 1
const COOLING_MODE_BOOST: int = 2

static func rack_power_watts(rack_servers: Array[Dictionary]) -> int:
	var total_power: int = 0
	for server: Dictionary in rack_servers:
		total_power += maxi(0, int(server.get("power_watts", 0)))
	return total_power

static func estimate_temperature(
	build: ServerBuildScript,
	database: Node,
	rack_power: int,
	airflow_bonus_c: float = 0.0,
	cooling_bonus_c: float = 0.0
) -> float:
	if build == null or database == null or not database.has_method("get_component"):
		return 110.0
	var cpu: ComponentDataScript = database.get_component(build.get_part_id("cpu"))
	var cooler: ComponentDataScript = database.get_component(build.get_part_id("cooler"))
	if cpu == null or cooler == null or cooler.cooling_capacity_watts <= 0:
		return 110.0
	var accelerator: ComponentDataScript = database.get_component(build.get_part_id("gpu"))
	var cpu_heat: float = 30.0 * float(cpu.tdp_watts) / float(cooler.cooling_capacity_watts)
	var accelerator_heat: float = float(accelerator.power_watts) * 0.018 if accelerator != null else 0.0
	var rack_heat: float = float(maxi(0, rack_power)) / 2000.0
	return maxf(
		ROOM_AMBIENT_TEMPERATURE_C,
		ROOM_AMBIENT_TEMPERATURE_C + cpu_heat + accelerator_heat + rack_heat - airflow_bonus_c - cooling_bonus_c
	)

static func estimate_airflow_bonus(room_layout: String) -> float:
	match room_layout:
		"operations_hall": return 4.0
		"clean_lab": return 2.0
		_: return 0.0

static func cooling_airflow_bonus(cooling_mode: int) -> float:
	match cooling_mode:
		COOLING_MODE_ECO: return 0.0
		COOLING_MODE_BALANCED: return 3.0
		COOLING_MODE_BOOST: return 7.0
		_:
			push_error("Unsupported cooling mode: %s" % cooling_mode)
			return 0.0

static func cooling_power_watts(cooling_mode: int) -> int:
	match cooling_mode:
		COOLING_MODE_ECO: return 0
		COOLING_MODE_BALANCED: return 250
		COOLING_MODE_BOOST: return 800
		_:
			push_error("Unsupported cooling mode: %s" % cooling_mode)
			return 0

static func estimate_total_power(build: ServerBuildScript, database: Node, rack_servers: Array[Dictionary]) -> int:
	var rack_power: int = rack_power_watts(rack_servers)
	if _build_is_mounted(build, rack_servers):
		return rack_power
	return rack_power + CompatibilityEngineScript.estimate_power(build, database)

static func _build_is_mounted(build: ServerBuildScript, rack_servers: Array[Dictionary]) -> bool:
	if build == null:
		return false
	for server: Dictionary in rack_servers:
		if bool(server.get("online", false)) and server.get("build", {}) == build.parts:
			return true
	return false
