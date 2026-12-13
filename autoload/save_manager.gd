extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const OrderDataScript = preload("res://scripts/data/order_data.gd")
const SAVE_PATH: String = "user://datacore_save.json"
const TEMP_PATH: String = "user://datacore_save.json.tmp"
const BACKUP_PATH: String = "user://datacore_save.json.bak"
const SAVE_VERSION: int = 5
const SLOT_TYPES: Dictionary = {
	"chassis": ComponentDataScript.ComponentType.CHASSIS,
	"motherboard": ComponentDataScript.ComponentType.MOTHERBOARD,
	"cpu": ComponentDataScript.ComponentType.CPU,
	"cooler": ComponentDataScript.ComponentType.COOLER,
	"ram": ComponentDataScript.ComponentType.RAM,
	"storage": ComponentDataScript.ComponentType.STORAGE,
	"gpu": ComponentDataScript.ComponentType.GPU,
	"psu": ComponentDataScript.ComponentType.PSU,
	"nic": ComponentDataScript.ComponentType.NIC
}

func save_game() -> bool:
	if GameState.server_build == null:
		push_error("Cannot save because the active server build is unavailable")
		return false
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"money": GameState.money,
		"xp": GameState.xp,
		"level": GameState.level,
		"reputation": GameState.reputation,
		"inventory": GameState.inventory,
		"active_order_id": GameState.active_order_id,
		"contract_accepted": GameState.contract_accepted,
		"contract_days_remaining": GameState.contract_days_remaining,
		"contract_budget_spent": GameState.contract_budget_spent,
		"workdays_elapsed": GameState.workdays_elapsed,
		"lifetime_operating_costs": GameState.lifetime_operating_costs,
		"last_daily_expense": GameState.last_daily_expense,
		"cooling_mode": GameState.cooling_mode,
		"owned_licenses": GameState.owned_licenses,
		"server_build": GameState.server_build.parts,
		"thermal_paste_applied": GameState.server_build.thermal_paste_applied,
		"fasteners_installed": GameState.server_build.fasteners_installed,
		"assembly_steps": GameState.server_build.assembly_steps,
		"thermal_paste": GameState.thermal_paste,
		"game_mode": int(GameState.game_mode),
		"sandbox_mode": GameState.sandbox_mode,
		"cable_inventory": GameState.cable_inventory,
		"cable_connections": GameState.cable_connections,
		"rack_used_u": GameState.rack_used_u,
		"rack_servers": GameState.rack_servers
	}
	var validation_error: String = _validate_save(data)
	if not validation_error.is_empty():
		push_error("Cannot save invalid game state: " + validation_error)
		return false
	var serialized: String = JSON.stringify(data, "\t")
	var temp_path: String = ProjectSettings.globalize_path(TEMP_PATH)
	var file: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot open temporary save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(serialized)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		push_error("Cannot write save file: %s" % error_string(write_error))
		_remove_absolute_file(temp_path)
		return false

	var save_path: String = ProjectSettings.globalize_path(SAVE_PATH)
	var backup_path: String = ProjectSettings.globalize_path(BACKUP_PATH)
	if FileAccess.file_exists(BACKUP_PATH) and not _remove_absolute_file(backup_path):
		_remove_absolute_file(temp_path)
		return false
	var had_save: bool = FileAccess.file_exists(SAVE_PATH)
	if had_save:
		var backup_error: Error = DirAccess.rename_absolute(save_path, backup_path)
		if backup_error != OK:
			push_error("Cannot preserve previous save: %s" % error_string(backup_error))
			_remove_absolute_file(temp_path)
			return false
	var replace_error: Error = DirAccess.rename_absolute(temp_path, save_path)
	if replace_error != OK:
		push_error("Cannot replace save file: %s" % error_string(replace_error))
		if had_save:
			var restore_error: Error = DirAccess.rename_absolute(backup_path, save_path)
			if restore_error != OK:
				push_error("Cannot restore previous save: %s" % error_string(restore_error))
		_remove_absolute_file(temp_path)
		return false
	if had_save and not _remove_absolute_file(backup_path):
		return false
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Cannot open save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	var contents: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	var parse_error: Error = parser.parse(contents)
	if parse_error != OK:
		push_error("Cannot parse save file at line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
		return false
	if not parser.data is Dictionary:
		push_error("Invalid save format: root value must be an object")
		return false
	var data: Dictionary = _migrate_save(parser.data)
	var validation_error: String = _validate_save(data)
	if not validation_error.is_empty():
		push_error("Invalid save data: " + validation_error)
		return false

	GameState.money = int(data["money"])
	GameState.xp = int(data["xp"])
	GameState.level = int(data["level"])
	GameState.reputation = int(data["reputation"])
	GameState.inventory = data["inventory"].duplicate(true)
	GameState.active_order_id = str(data["active_order_id"])
	GameState.contract_accepted = data["contract_accepted"]
	GameState.contract_days_remaining = int(data["contract_days_remaining"])
	GameState.contract_budget_spent = int(data["contract_budget_spent"])
	GameState.workdays_elapsed = int(data["workdays_elapsed"])
	GameState.lifetime_operating_costs = int(data["lifetime_operating_costs"])
	GameState.last_daily_expense = int(data["last_daily_expense"])
	GameState.cooling_mode = int(data["cooling_mode"])
	GameState.owned_licenses = _string_array(data["owned_licenses"])
	GameState.server_build.parts = data["server_build"].duplicate(true)
	GameState.server_build.thermal_paste_applied = data["thermal_paste_applied"]
	GameState.server_build.fasteners_installed = int(data["fasteners_installed"])
	GameState.server_build.assembly_steps = _string_array(data["assembly_steps"])
	GameState.thermal_paste = int(data["thermal_paste"])
	GameState.game_mode = int(data["game_mode"]) as GameState.GameMode
	GameState.sandbox_mode = data["sandbox_mode"]
	GameState.cable_inventory = data["cable_inventory"].duplicate(true)
	GameState.cable_connections = _dictionary_array(data["cable_connections"])
	GameState.rack_used_u = int(data["rack_used_u"])
	GameState.rack_servers = _dictionary_array(data["rack_servers"])
	CableManager._rebuild_connection_indices()
	EventBus.inventory_changed.emit()
	EventBus.build_changed.emit()
	return true

func _migrate_save(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	if migrated.get("version") == 1:
		var legacy_order_id: String = str(migrated.get("active_order_id", ""))
		var legacy_order: OrderDataScript = OrderManager.get_order(legacy_order_id)
		migrated["contract_accepted"] = not legacy_order_id.is_empty() and legacy_order != null
		migrated["contract_days_remaining"] = legacy_order.deadline_days if migrated["contract_accepted"] else 0
		migrated["contract_budget_spent"] = 0
		migrated["version"] = 2
	if migrated.get("version") == 2:
		migrated["workdays_elapsed"] = 0
		migrated["lifetime_operating_costs"] = 0
		migrated["last_daily_expense"] = 0
		migrated["version"] = 3
	if migrated.get("version") == 3:
		migrated["cooling_mode"] = 1
		migrated["version"] = 4
	if migrated.get("version") == 4:
		migrated["owned_licenses"] = []
		migrated["version"] = SAVE_VERSION
	return migrated

func _validate_save(data: Dictionary) -> String:
	var required_keys: Array[String] = [
		"version", "money", "xp", "level", "reputation", "inventory", "active_order_id",
		"contract_accepted", "contract_days_remaining", "contract_budget_spent",
		"workdays_elapsed", "lifetime_operating_costs", "last_daily_expense", "cooling_mode", "owned_licenses",
		"server_build", "thermal_paste_applied", "fasteners_installed", "assembly_steps",
		"thermal_paste", "game_mode", "sandbox_mode", "cable_inventory",
		"cable_connections", "rack_used_u", "rack_servers"
	]
	for key: String in required_keys:
		if not data.has(key):
			return "missing field '%s'" % key
	if not _is_int_in_range(data["version"], SAVE_VERSION, SAVE_VERSION):
		return "unsupported save version"
	for key: String in ["money", "xp", "reputation", "fasteners_installed", "thermal_paste", "rack_used_u"]:
		if not _is_int_in_range(data[key], 0, 2147483647):
			return "field '%s' must be a non-negative integer" % key
	for key: String in ["contract_days_remaining", "contract_budget_spent"]:
		if not _is_int_in_range(data[key], 0, 2147483647):
			return "field '%s' must be a non-negative integer" % key
	for key: String in ["workdays_elapsed", "lifetime_operating_costs", "last_daily_expense"]:
		if not _is_int_in_range(data[key], 0, 2147483647):
			return "field '%s' must be a non-negative integer" % key
	if not _is_int_in_range(data["cooling_mode"], 0, 2):
		return "cooling_mode is out of range"
	if not data["owned_licenses"] is Array:
		return "owned_licenses must be an array"
	var seen_licenses: Dictionary = {}
	for license_id: Variant in data["owned_licenses"]:
		if not license_id is String or license_id.is_empty():
			return "owned_licenses contains an invalid entry"
		if seen_licenses.has(license_id):
			return "owned_licenses contains a duplicate entry"
		if LicenseManager.get_license(license_id) == null:
			return "owned_licenses references an unknown license"
		seen_licenses[license_id] = true
	if int(data["last_daily_expense"]) > int(data["lifetime_operating_costs"]):
		return "last_daily_expense exceeds lifetime operating costs"
	if not _is_int_in_range(data["level"], 1, 2147483647):
		return "level must be a positive integer"
	if not _is_int_in_range(data["game_mode"], GameState.GameMode.FREE_NETWORK, GameState.GameMode.SANDBOX):
		return "game_mode is out of range"
	if not data["thermal_paste_applied"] is bool or not data["sandbox_mode"] is bool or not data["contract_accepted"] is bool:
		return "boolean fields have invalid types"
	if data["fasteners_installed"] > 8:
		return "fasteners_installed exceeds the supported limit"
	if data["thermal_paste"] > 999:
		return "thermal_paste exceeds the supported limit"
	if data["rack_used_u"] > GameState.rack_capacity_u:
		return "rack_used_u exceeds rack capacity"
	if not data["active_order_id"] is String:
		return "active_order_id must be a string"
	var active_order_id: String = data["active_order_id"]
	if not active_order_id.is_empty() and OrderManager.get_order(active_order_id) == null:
		return "active_order_id references an unknown order"
	if data["contract_accepted"]:
		var active_order: OrderDataScript = OrderManager.get_order(active_order_id)
		if active_order == null:
			return "accepted contract references no valid order"
		if int(data["contract_days_remaining"]) < 1 or int(data["contract_days_remaining"]) > active_order.deadline_days:
			return "contract_days_remaining is outside the active order deadline"
		if int(data["contract_budget_spent"]) > active_order.budget:
			return "contract_budget_spent exceeds the active order budget"
	elif int(data["contract_days_remaining"]) != 0 or int(data["contract_budget_spent"]) != 0:
		return "inactive contract must not retain deadline or budget usage"
	var inventory_error: String = _validate_counts(data["inventory"], false)
	if not inventory_error.is_empty():
		return inventory_error
	var cable_inventory_error: String = _validate_counts(data["cable_inventory"], true)
	if not cable_inventory_error.is_empty():
		return cable_inventory_error
	var build_error: String = _validate_parts(data["server_build"])
	if not build_error.is_empty():
		return "server_build: " + build_error
	if not data["assembly_steps"] is Array:
		return "assembly_steps must be an array"
	for step: Variant in data["assembly_steps"]:
		if not step is String or step.strip_edges().is_empty():
			return "assembly_steps contains an invalid entry"
	if not data["cable_connections"] is Array:
		return "cable_connections must be an array"
	for connection: Variant in data["cable_connections"]:
		var connection_error: String = _validate_connection(connection)
		if not connection_error.is_empty():
			return "cable_connections: " + connection_error
	if not data["rack_servers"] is Array:
		return "rack_servers must be an array"
	var calculated_rack_u: int = 0
	for server: Variant in data["rack_servers"]:
		var server_error: String = _validate_rack_server(server)
		if not server_error.is_empty():
			return "rack_servers: " + server_error
		calculated_rack_u += int(server["u"])
	if calculated_rack_u != int(data["rack_used_u"]):
		return "rack_used_u does not match installed rack servers"
	return ""

func _validate_counts(value: Variant, cables_only: bool) -> String:
	if not value is Dictionary:
		return "inventory fields must be objects"
	for component_id: Variant in value:
		if not component_id is String or component_id.strip_edges().is_empty():
			return "inventory contains an invalid component ID"
		var count: Variant = value[component_id]
		if not _is_int_in_range(count, 1, 2147483647):
			return "inventory quantity for '%s' must be a positive integer" % component_id
		var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
		if component == null:
			return "inventory references unknown component '%s'" % component_id
		if cables_only != (component.component_type == ComponentDataScript.ComponentType.CABLE):
			return "inventory component '%s' has the wrong category" % component_id
	return ""

func _validate_parts(value: Variant) -> String:
	if not value is Dictionary:
		return "parts must be an object"
	for slot: Variant in value:
		if not slot is String or not SLOT_TYPES.has(slot):
			return "unknown server slot '%s'" % str(slot)
		var component_id: Variant = value[slot]
		if not component_id is String or component_id.is_empty():
			return "slot '%s' has an invalid component ID" % slot
		var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
		if component == null:
			return "slot '%s' references unknown component '%s'" % [slot, component_id]
		if component.component_type != int(SLOT_TYPES[slot]):
			return "component '%s' has the wrong type for slot '%s'" % [component_id, slot]
	return ""

func _validate_connection(value: Variant) -> String:
	if not value is Dictionary:
		return "connection entry must be an object"
	var connection: Dictionary = value
	for key: String in ["id", "source", "destination", "type", "length_m"]:
		if not connection.has(key):
			return "connection is missing '%s'" % key
	for key: String in ["id", "source", "destination", "type"]:
		if not connection[key] is String or connection[key].strip_edges().is_empty():
			return "connection field '%s' is invalid" % key
	if connection["source"] == connection["destination"]:
		return "connection endpoints must be distinct"
	if not (connection["length_m"] is float or connection["length_m"] is int):
		return "connection length must be numeric"
	var length_m: float = float(connection["length_m"])
	if not is_finite(length_m) or length_m <= 0.0:
		return "connection length must be positive"
	var cable: ComponentDataScript = ComponentDatabase.get_component(connection["id"])
	if cable == null or cable.component_type != ComponentDataScript.ComponentType.CABLE:
		return "connection references an unknown cable"
	if connection["type"] != cable.cable_type or absf(length_m - cable.cable_length_m) > 0.001:
		return "connection properties do not match its cable resource"
	return ""

func _validate_rack_server(value: Variant) -> String:
	if not value is Dictionary:
		return "server entry must be an object"
	var server: Dictionary = value
	for key: String in ["name", "build", "power_watts", "u", "online"]:
		if not server.has(key):
			return "server entry is missing '%s'" % key
	if not server["name"] is String or server["name"].strip_edges().is_empty():
		return "server name is invalid"
	if not _is_int_in_range(server["power_watts"], 0, 2147483647):
		return "server power_watts must be a non-negative integer"
	if not _is_int_in_range(server["u"], 1, GameState.rack_capacity_u):
		return "server U size is out of range"
	if not server["online"] is bool:
		return "server online flag must be boolean"
	var build_error: String = _validate_parts(server["build"])
	if not build_error.is_empty():
		return "server build: " + build_error
	return ""

func _is_int_in_range(value: Variant, minimum: int, maximum: int) -> bool:
	if typeof(value) == TYPE_INT:
		return int(value) >= minimum and int(value) <= maximum
	if typeof(value) == TYPE_FLOAT:
		var number: float = float(value)
		return is_finite(number) and floorf(number) == number and number >= minimum and number <= maximum
	return false

func _string_array(value: Array) -> Array[String]:
	var result: Array[String] = []
	for item: Variant in value:
		result.append(item)
	return result

func _dictionary_array(value: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Variant in value:
		result.append(item.duplicate(true))
	return result

func _remove_absolute_file(path: String) -> bool:
	var error: Error = DirAccess.remove_absolute(path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("Cannot remove file '%s': %s" % [path, error_string(error)])
		return false
	return true
