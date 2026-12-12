extends Node

func purchase(component_id: String) -> bool:
	var component: ComponentData = ComponentDatabase.get_component(component_id)
	if component == null:
		return false
	if GameState.money < component.price:
		return false
	GameState.money -= component.price
	GameState.add_inventory(component_id)
	EventBus.component_purchased.emit(component_id)
	return true
