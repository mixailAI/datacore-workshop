extends Node

const ServerBuildScript = preload("res://scripts/data/server_build.gd")

var money: int = 12000
var xp: int = 0
var level: int = 1
var reputation: int = 0
var inventory: Dictionary = {}
var owned_licenses: Array[String] = []
var active_order_id: String = ""
var contract_accepted: bool = false
var contract_days_remaining: int = 0
var contract_budget_spent: int = 0
var workdays_elapsed: int = 0
var lifetime_operating_costs: int = 0
var last_daily_expense: int = 0
var cooling_mode: int = 1
var server_build: ServerBuildScript = ServerBuildScript.new()
var rack_capacity_u: int = 24
var rack_used_u: int = 0
var rack_servers: Array[Dictionary] = []
enum GameMode {
	FREE_NETWORK,
	SUPPLY_COMMAND,
	HOME_CLOUD,
	SANDBOX
}
var game_mode: GameMode = GameMode.HOME_CLOUD
var sandbox_mode: bool = false
var cable_inventory: Dictionary = {}
var cable_connections: Array[Dictionary] = []
var thermal_paste: int = 3

func _mode_name() -> String:
	match game_mode:
		GameMode.FREE_NETWORK: return "Свободная сеть"
		GameMode.SUPPLY_COMMAND: return "Центральный склад"
		GameMode.HOME_CLOUD: return "Домашняя фабрика"
		_: return "Тихая мастерская"

func add_inventory(component_id: String, amount: int = 1) -> bool:
	if component_id.is_empty() or amount <= 0:
		push_error("Inventory additions require a component ID and positive quantity")
		return false
	inventory[component_id] = int(inventory.get(component_id, 0)) + amount
	EventBus.inventory_changed.emit()
	return true

func remove_inventory(component_id: String, amount: int = 1) -> bool:
	if component_id.is_empty() or amount <= 0:
		push_error("Inventory removals require a component ID and positive quantity")
		return false
	var available: int = int(inventory.get(component_id, 0))
	if available < amount:
		return false
	inventory[component_id] = available - amount
	if int(inventory[component_id]) <= 0:
		inventory.erase(component_id)
	EventBus.inventory_changed.emit()
	return true
