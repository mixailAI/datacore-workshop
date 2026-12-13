extends Node

const ComponentDataScript = preload("res://scripts/data/component_data.gd")
const FacilitySimulationScript = preload("res://scripts/systems/facility_simulation.gd")
const DAILY_RENT_CR: int = 90
const ELECTRICITY_RATE_CR_PER_KWH: float = 0.20

func purchase(component_id: String) -> bool:
	var component: ComponentDataScript = ComponentDatabase.get_component(component_id)
	if component == null or component_id.is_empty() or component.price < 0:
		if component != null and component.price < 0:
			push_error("Cannot purchase a component with a negative price: " + component_id)
		return false
	if not LicenseManager.is_component_allowed(component):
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

func purchase_license(license_id: String) -> bool:
	return LicenseManager.purchase(license_id)

func estimate_daily_operating_cost() -> Dictionary:
	var rack_power_watts: int = FacilitySimulationScript.rack_power_watts(GameState.rack_servers)
	var cooling_power_watts: int = FacilitySimulationScript.cooling_power_watts(GameState.cooling_mode)
	var facility_power_watts: int = rack_power_watts + cooling_power_watts
	var energy_kwh: float = float(facility_power_watts) * 24.0 / 1000.0
	var electricity_cost: int = ceili(energy_kwh * ELECTRICITY_RATE_CR_PER_KWH)
	return {
		"rent": DAILY_RENT_CR,
		"electricity": electricity_cost,
		"total": DAILY_RENT_CR + electricity_cost,
		"energy_kwh": energy_kwh,
		"rack_power_watts": rack_power_watts,
		"cooling_power_watts": cooling_power_watts,
		"facility_power_watts": facility_power_watts
	}

func settle_daily_operating_cost() -> Dictionary:
	var costs: Dictionary = estimate_daily_operating_cost()
	var total: int = int(costs["total"])
	if GameState.money < total:
		return {
			"success": false,
			"reason": "Insufficient funds for daily rent and electricity",
			"rent": costs["rent"],
			"electricity": costs["electricity"],
			"total": total
		}
	GameState.money -= total
	GameState.lifetime_operating_costs += total
	GameState.last_daily_expense = total
	GameState.workdays_elapsed += 1
	EventBus.finance_changed.emit()
	return {
		"success": true,
		"rent": costs["rent"],
		"electricity": costs["electricity"],
		"total": total,
		"energy_kwh": costs["energy_kwh"]
	}
