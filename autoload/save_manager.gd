extends Node

const SAVE_PATH: String = "user://datacore_save.json"
const SAVE_VERSION: int = 1

func save_game() -> bool:
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"money": GameState.money,
		"xp": GameState.xp,
		"level": GameState.level,
		"reputation": GameState.reputation,
		"inventory": GameState.inventory,
		"active_order_id": GameState.active_order_id,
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
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Cannot open save file")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Cannot open save file")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("Invalid save format")
		return false
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != SAVE_VERSION:
		push_error("Unsupported save version")
		return false
	GameState.money = int(data.get("money", 12000))
	GameState.xp = int(data.get("xp", 0))
	GameState.level = int(data.get("level", 1))
	GameState.reputation = int(data.get("reputation", 0))
	GameState.inventory = data.get("inventory", {}).duplicate(true)
	GameState.active_order_id = str(data.get("active_order_id", ""))
	GameState.server_build.parts = data.get("server_build", {}).duplicate(true)
	GameState.server_build.thermal_paste_applied = bool(data.get("thermal_paste_applied", false))
	GameState.server_build.fasteners_installed = int(data.get("fasteners_installed", 0))
	GameState.server_build.assembly_steps = data.get("assembly_steps", []).duplicate(true)
	GameState.thermal_paste = int(data.get("thermal_paste", 3))
	GameState.game_mode = int(data.get("game_mode", GameState.GameMode.HOME_CLOUD)) as GameState.GameMode
	GameState.sandbox_mode = bool(data.get("sandbox_mode", false))
	GameState.cable_inventory = data.get("cable_inventory", {}).duplicate(true)
	GameState.cable_connections = data.get("cable_connections", []).duplicate(true)
	GameState.rack_used_u = int(data.get("rack_used_u", 0))
	GameState.rack_servers = data.get("rack_servers", []).duplicate(true)
	EventBus.inventory_changed.emit()
	EventBus.build_changed.emit()
	return true
