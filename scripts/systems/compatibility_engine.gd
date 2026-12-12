class_name CompatibilityEngine
extends RefCounted

static func validate(build: ServerBuild, database: Node) -> Dictionary:
	var errors: Array[String] = []
	var required: Array[String] = ["chassis", "motherboard", "cpu", "cooler", "ram", "storage", "psu", "nic"]
	for slot_name: String in required:
		if build.get_part_id(slot_name) == "":
			errors.append("Missing component: " + slot_name)

	var motherboard_id: String = build.get_part_id("motherboard")
	var cpu_id: String = build.get_part_id("cpu")
	var cooler_id: String = build.get_part_id("cooler")
	var psu_id: String = build.get_part_id("psu")
	var chassis_id: String = build.get_part_id("chassis")
	var ram_id: String = build.get_part_id("ram")

	var motherboard: ComponentData = database.get_component(motherboard_id)
	var cpu: ComponentData = database.get_component(cpu_id)
	var cooler: ComponentData = database.get_component(cooler_id)
	var psu: ComponentData = database.get_component(psu_id)
	var chassis: ComponentData = database.get_component(chassis_id)
	var ram: ComponentData = database.get_component(ram_id)

	if motherboard != null and cpu != null:
		if motherboard.socket != cpu.socket:
			errors.append("CPU socket does not match motherboard")
	if motherboard != null and cooler != null:
		if cooler.socket != "" and cooler.socket != motherboard.socket:
			errors.append("Cooler socket does not match motherboard")
	if motherboard != null and ram != null:
		if motherboard.ram_type != ram.ram_type:
			errors.append("RAM type does not match motherboard")
	if motherboard != null and chassis != null:
		if not chassis.compatibility_tags.has(motherboard.form_factor):
			errors.append("Motherboard form factor does not fit chassis")

	var estimated_power: int = estimate_power(build, database)
	if psu != null and psu.power_watts < estimated_power:
		errors.append("PSU capacity is insufficient: need " + str(estimated_power) + " W")

	return {
		"valid": errors.is_empty(),
		"errors": errors,
		"estimated_power": estimated_power
	}

static func estimate_power(build: ServerBuild, database: Node) -> int:
	var total: int = 45
	for slot_name: String in ["cpu", "motherboard", "ram", "storage", "gpu", "nic", "cooler"]:
		var component: ComponentData = database.get_component(build.get_part_id(slot_name))
		if component != null:
			total += component.power_watts
			if slot_name == "cpu":
				total += component.tdp_watts
	return total
