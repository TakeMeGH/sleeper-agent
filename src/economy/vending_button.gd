class_name VendingButton
extends BuyStation
## One button of a vending machine: sells units of a substance. Refuses when the carried count is at its cap.

@export var item_data: VendingItemData


func _ready() -> void:
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	if item_data != null:
		data = item_data


func _check_goods(context: BuyContext) -> Refusal:
	if context == null or context.inventory == null or item_data == null:
		return Refusal.UNAVAILABLE
	var substance: SubstanceData = context.inventory.get_substance_data(item_data.kind)
	if substance == null:
		return Refusal.UNAVAILABLE
	if context.inventory.get_count(item_data.kind) >= context.inventory.get_max_count(item_data.kind):
		return Refusal.ITEM_FULL
	return Refusal.NONE


func _deliver(context: BuyContext) -> void:
	context.inventory.add_substance(item_data.kind, item_data.units)


## Story 052: online, the host checks every buy (the substance goes to the buyer's own inventory on their machine).
func is_host_checked() -> bool:
	return true
