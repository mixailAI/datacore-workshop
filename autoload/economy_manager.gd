extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")

func purchase(component_id: String) -> bool:
	var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
	if component == null or component_id.is_empty() or component.price < 0:
		if component != null and component.price < 0:
			push_error("Cannot purchase a component with a negative price: " + component_id)
		return false
	if GameState.money < component.price:
		return false
	if not OrderManager.can_purchase(component.price):
		return false
	if component.component_type == ComponentDataScript.ComponentType.CABLE:
		CableManager.add_cable(component_id)
	elif not GameState.add_inventory(component_id):
		return false
	if not OrderManager.record_purchase(component.price):
		if component.component_type == ComponentDataScript.ComponentType.CABLE:
			CableManager.remove_cable(component_id)
		else:
			GameState.remove_inventory(component_id)
		return false
	GameState.money -= component.price
	EventBus.component_purchased.emit(component_id)
	return true
