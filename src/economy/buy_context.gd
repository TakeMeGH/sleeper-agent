class_name BuyContext
extends RefCounted
## What a buy needs from the player, handed to BuyStation.can_buy and buy so stations never look anything up
## themselves and can be driven with fakes in tests.

## The run's points.
var wallet: PointsWallet
## The player's guns.
var holder: WeaponHolder
## The player's coffee and cigarettes.
var inventory: SubstanceInventory


func _init(wallet_in: PointsWallet = null, holder_in: WeaponHolder = null, inventory_in: SubstanceInventory = null) -> void:
	wallet = wallet_in
	holder = holder_in
	inventory = inventory_in
