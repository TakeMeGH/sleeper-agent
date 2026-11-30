class_name VendingItemData
extends BuyStationData
## One button of the vending machine: which substance it sells and how many units a buy gives.

## SubstanceInventory kind (&"coffee" or &"cigarette").
@export var kind: StringName = &"coffee"
@export var units: int = 1
