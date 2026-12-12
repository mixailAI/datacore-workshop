extends Node

var money: int = 12000
var xp: int = 0
var level: int = 1
var reputation: int = 0
var inventory: Dictionary = {}
var active_order_id: String = ""
var server_build: ServerBuild = ServerBuild.new()
var rack_capacity_u: int = 24
var rack_used_u: int = 0

func add_inventory(component_id: String, amount: int = 1) -> void:
	inventory[component_id] = int(inventory.get(component_id, 0)) + amount
	EventBus.inventory_changed.emit()

func remove_inventory(component_id: String, amount: int = 1) -> bool:
	var available: int = int(inventory.get(component_id, 0))
	if available < amount:
		return false
	inventory[component_id] = available - amount
	if int(inventory[component_id]) <= 0:
		inventory.erase(component_id)
	EventBus.inventory_changed.emit()
	return true
