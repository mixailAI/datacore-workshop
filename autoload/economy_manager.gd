extends Node

func purchase(component_id: String) -> bool:
	var component: ComponentData = ComponentDatabase.get_component(component_id)
	if component == null:
		return false
	if GameState.money < component.price:
		return false
	GameState.money -= component.price
	if component.component_type == ComponentData.ComponentType.CABLE:
		CableManager.add_cable(component_id)
	else:
		GameState.add_inventory(component_id)
	EventBus.component_purchased.emit(component_id)
	return true
