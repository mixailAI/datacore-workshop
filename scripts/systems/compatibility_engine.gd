class_name CompatibilityEngine
extends RefCounted

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const ServerBuildScript = preload("res://scripts/data/server_build.gd")

static func validate(build: ServerBuildScript, database: Node) -> Dictionary:
	var errors: Array[String] = []
	if build == null:
		errors.append("No server build was provided")
	if database == null or not database.has_method("get_component"):
		errors.append("Component database is unavailable")
	if not errors.is_empty():
		return {"valid": false, "errors": errors, "estimated_power": 0}

	var expected_types: Dictionary = {
		"chassis": ComponentDataScript.ComponentType.CHASSIS,
		"motherboard": ComponentDataScript.ComponentType.MOTHERBOARD,
		"cpu": ComponentDataScript.ComponentType.CPU,
		"cooler": ComponentDataScript.ComponentType.COOLER,
		"ram": ComponentDataScript.ComponentType.RAM,
		"storage": ComponentDataScript.ComponentType.STORAGE,
		"psu": ComponentDataScript.ComponentType.PSU,
		"nic": ComponentDataScript.ComponentType.NIC
	}
	for slot_name: String in expected_types:
		var part_id: String = build.get_part_id(slot_name)
		if part_id.is_empty():
			errors.append("Missing component: " + slot_name)
			continue
		var part: ComponentDataScript = database.get_component(part_id)
		if part == null:
			errors.append("Unknown component in %s slot: %s" % [slot_name, part_id])
		elif part.component_type != int(expected_types[slot_name]):
			errors.append("Component type does not match %s slot: %s" % [slot_name, part_id])

	var motherboard_id: String = build.get_part_id("motherboard")
	var cpu_id: String = build.get_part_id("cpu")
	var cooler_id: String = build.get_part_id("cooler")
	var psu_id: String = build.get_part_id("psu")
	var chassis_id: String = build.get_part_id("chassis")
	var ram_id: String = build.get_part_id("ram")

	var motherboard: ComponentDataScript = database.get_component(motherboard_id)
	var cpu: ComponentDataScript = database.get_component(cpu_id)
	var cooler: ComponentDataScript = database.get_component(cooler_id)
	var psu: ComponentDataScript = database.get_component(psu_id)
	var chassis: ComponentDataScript = database.get_component(chassis_id)
	var ram: ComponentDataScript = database.get_component(ram_id)
	var accelerator: ComponentDataScript = database.get_component(build.get_part_id("gpu"))

	if motherboard != null and cpu != null:
		if motherboard.socket != cpu.socket:
			errors.append("CPU socket does not match motherboard")
		if cpu.pcie_generation > 0 and motherboard.pcie_generation < cpu.pcie_generation:
			errors.append("Motherboard PCIe generation is below CPU capability")
	if motherboard != null and cooler != null:
		if cooler.socket != "" and cooler.socket != motherboard.socket:
			errors.append("Cooler socket does not match motherboard")
		if cpu != null and cooler.cooling_capacity_watts > 0 and cooler.cooling_capacity_watts < cpu.tdp_watts:
			errors.append("Cooler capacity is below CPU thermal design power")
	if cooler != null and cpu != null and not build.thermal_paste_applied:
		errors.append("Thermal paste has not been applied")
	if build.fasteners_installed < 8:
		errors.append("All 8 chassis fasteners have not been installed")
	if motherboard != null and ram != null:
		if motherboard.ram_type != ram.ram_type:
			errors.append("RAM type does not match motherboard")
		if ram.memory_gb > motherboard.max_memory_gb:
			errors.append("Installed memory exceeds motherboard capacity")
		if ram.ecc_memory and not motherboard.ecc_supported:
			errors.append("ECC memory requires an ECC-capable motherboard")
	if motherboard != null and chassis != null:
		if not chassis.compatibility_tags.has(motherboard.form_factor):
			errors.append("Motherboard form factor does not fit chassis")
	if motherboard != null and accelerator != null and motherboard.pcie_generation < accelerator.pcie_generation:
		errors.append("Motherboard PCIe generation is below accelerator requirement")

	var estimated_power: int = estimate_power(build, database)
	if psu != null and psu.power_watts < estimated_power:
		errors.append("PSU capacity is insufficient: need " + str(estimated_power) + " W")

	return {
		"valid": errors.is_empty(),
		"errors": errors,
		"estimated_power": estimated_power
	}

static func estimate_power(build: ServerBuildScript, database: Node) -> int:
	if build == null or database == null or not database.has_method("get_component"):
		return 0
	var total: int = 45
	for slot_name: String in ["cpu", "motherboard", "ram", "storage", "gpu", "nic", "cooler"]:
		var component: ComponentDataScript = database.get_component(build.get_part_id(slot_name))
		if component != null:
			if slot_name == "cpu":
				total += maxi(component.tdp_watts, component.power_watts)
			else:
				total += component.power_watts
	return total
