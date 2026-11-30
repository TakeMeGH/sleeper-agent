class_name VendingMachineData
extends Resource
## The vending machine (story 026): two buttons (coffee, cigarette), the lit front and hum, the dropping item.

## What each button sells (BuyStationData with item_name, price, texts, sounds; VendingItemData adds the kind).
@export var coffee_item: VendingItemData
@export var cigarette_item: VendingItemData
@export_group("Beacon")
@export var beacon: StationBeaconData
@export_group("Drop")
## The item starts at the slot (drop_height above the tray), falls in drop_seconds, stays drop_hold_seconds, hides.
@export var drop_height: float = 0.55
@export var drop_seconds: float = 0.22
@export var drop_hold_seconds: float = 1.2
@export_group("Button")
## Metres the pressed button sinks and seconds it stays down.
@export var press_depth: float = 0.03
@export var press_seconds: float = 0.2
