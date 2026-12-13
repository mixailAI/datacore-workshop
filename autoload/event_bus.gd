extends Node

signal inventory_changed
signal station_interacted(station_id: String)
signal component_picked_up(component_id: String)
signal component_dropped(component_id: String, position: Vector3)
signal component_purchased(component_id: String)
signal order_selected(order_id: String)
signal order_accepted(order_id: String)
signal order_completed(reward: int)
signal order_expired(order_id: String)
signal finance_changed
signal build_changed
signal diagnostics_started
signal diagnostics_finished(result: Dictionary)
signal save_requested
signal load_requested
