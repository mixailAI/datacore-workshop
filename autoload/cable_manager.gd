extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")

const POWER_TYPES: Array[String] = ["C13", "C19", "CPU8", "GPU16"]
const NETWORK_TYPES: Array[String] = ["RJ45", "SFP+", "SFP28", "QSFP28"]

var connected_power: Dictionary = {}
var connected_network: Dictionary = {}

func add_cable(component_id: String, quantity: int = 1) -> void:
	if component_id.is_empty() or quantity <= 0:
		push_error("Cable additions require a component ID and positive quantity")
		return
	GameState.cable_inventory[component_id] = int(GameState.cable_inventory.get(component_id, 0)) + quantity

func remove_cable(component_id: String, quantity: int = 1) -> bool:
	if component_id.is_empty() or quantity <= 0:
		push_error("Cable removals require a component ID and positive quantity")
		return false
	var count: int = int(GameState.cable_inventory.get(component_id, 0))
	if count < quantity:
		return false
	count -= quantity
	if count <= 0:
		GameState.cable_inventory.erase(component_id)
	else:
		GameState.cable_inventory[component_id] = count
	return true

func route_cable(source: String, destination: String, cable_id: String) -> Dictionary:
	if source.strip_edges().is_empty() or destination.strip_edges().is_empty() or source == destination:
		return {"success": false, "reason": "Cable endpoints must be distinct and non-empty"}
	var cable: ComponentDataScript = ComponentDatabase.get_component(cable_id)
	if cable == null:
		return {"success": false, "reason": "Unknown cable"}
	if cable.component_type != ComponentDataScript.ComponentType.CABLE:
		return {"success": false, "reason": "Selected component is not a cable"}
	if cable.cable_type not in POWER_TYPES and cable.cable_type not in NETWORK_TYPES:
		return {"success": false, "reason": "Unsupported cable type: " + cable.cable_type}
	if not _valid_endpoints(cable.cable_type, source, destination):
		return {"success": false, "reason": "Cable type does not match these endpoints"}
	if cable.cable_length_m <= 0.0:
		return {"success": false, "reason": "Cable has an invalid length"}
	if not remove_cable(cable_id):
		return {"success": false, "reason": "Cable is not in inventory"}
	var connection: Dictionary = {
		"id": cable_id,
		"source": source,
		"destination": destination,
		"type": cable.cable_type,
		"length_m": cable.cable_length_m
	}
	GameState.cable_connections.append(connection)
	if cable.cable_type in NETWORK_TYPES:
		connected_network[source + ":" + destination] = cable_id
	elif cable.cable_type in POWER_TYPES:
		connected_power[source + ":" + destination] = cable_id
	return {"success": true, "reason": "Cable routed", "connection": connection}

func remove_connection(connection_index: int) -> bool:
	if connection_index < 0 or connection_index >= GameState.cable_connections.size():
		return false
	var connection: Dictionary = GameState.cable_connections[connection_index]
	var component_id: String = str(connection.get("id", ""))
	if component_id.is_empty():
		push_error("Cannot remove cable connection without a component ID")
		return false
	add_cable(component_id)
	GameState.cable_connections.remove_at(connection_index)
	_rebuild_connection_indices()
	return true

func _rebuild_connection_indices() -> void:
	connected_power.clear()
	connected_network.clear()
	for connection: Dictionary in GameState.cable_connections:
		var key: String = str(connection.get("source", "")) + ":" + str(connection.get("destination", ""))
		var cable_id: String = str(connection.get("id", ""))
		var cable_type: String = str(connection.get("type", ""))
		if cable_type in NETWORK_TYPES:
			connected_network[key] = cable_id
		elif cable_type in POWER_TYPES:
			connected_power[key] = cable_id

func power_connected() -> bool:
	for connection: Dictionary in GameState.cable_connections:
		if str(connection.get("type", "")) in POWER_TYPES and _valid_endpoints(
			str(connection.get("type", "")),
			str(connection.get("source", "")),
			str(connection.get("destination", ""))
		):
			return true
	return false

func network_connected() -> bool:
	for connection: Dictionary in GameState.cable_connections:
		if str(connection.get("type", "")) in NETWORK_TYPES and _valid_endpoints(
			str(connection.get("type", "")),
			str(connection.get("source", "")),
			str(connection.get("destination", ""))
		):
			return true
	return false

func network_bandwidth_mbps() -> int:
	var total_bandwidth: int = 0
	for connection: Dictionary in GameState.cable_connections:
		var cable_type: String = str(connection.get("type", ""))
		if cable_type not in NETWORK_TYPES or not _valid_endpoints(
			cable_type,
			str(connection.get("source", "")),
			str(connection.get("destination", ""))
		):
			continue
		var cable: ComponentDataScript = ComponentDatabase.get_component(str(connection.get("id", "")))
		if cable != null:
			total_bandwidth += maxi(0, cable.cable_bandwidth_gbps)
	return total_bandwidth

func _valid_endpoints(cable_type: String, source: String, destination: String) -> bool:
	if source == destination:
		return false
	var endpoints: Array[String] = [source, destination]
	endpoints.sort()
	if cable_type in POWER_TYPES:
		return endpoints == ["PDU", "Server PSU"]
	if cable_type in NETWORK_TYPES:
		return endpoints == ["Fabric Switch", "Server NIC"]
	return false
