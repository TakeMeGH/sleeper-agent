class_name BuyStation
extends StaticBody3D
## Base of everything the player buys by looking at it and holding interact (story 026; the weapon box 027 and
## the doors 029 subclass it). The Interactor finds it with a look ray, asks get_prompt_text / get_price /
## can_buy for the prompt, and calls buy when the hold completes.
##
## Subclass contract: override _check_goods(context) (a Refusal other than NONE when the goods cannot be given),
## _deliver(context) (gives the goods; only called after the check passed and the points were taken) and
## optionally _on_bought(context) / _on_refused(reason) for the station's own feel. The points are taken
## through PointsWallet.try_spend, all or nothing; the cash sound and the roll-down come from the wallet's signals.
## Story 037: every station is in TimeZones.EXEMPT_GROUP, so a slow-motion zone never re-pitches its sounds (a player
## using a station is never slowed, and the station runs on normal time).
## Front of a station is its local -Z.

## Physics layer of every station collider, so the look ray can find it (the world is layer 1).
const LAYER_INTERACT: int = 16
const LAYER_WORLD: int = 1

enum Refusal { NONE, CANNOT_AFFORD, PISTOL_IN_HAND, AMMO_FULL, ITEM_FULL, UNAVAILABLE }

## Emitted after a successful buy.
signal bought(station: BuyStation)
## Emitted when a buy was refused; nothing was charged.
signal refused(station: BuyStation, reason: Refusal)

@export var data: BuyStationData


## Story 037: every station is exempt from slow-motion zones (normal time; its sounds are never re-pitched).
func _init() -> void:
	add_to_group(TimeZones.EXEMPT_GROUP)


## First prompt line: what the station sells.
func get_prompt_text() -> String:
	return data.item_name if data != null else ""


## Second prompt line: what the buy does.
func get_description() -> String:
	return data.description if data != null else ""


## False when the prompt should not show a price line (a free take).
func shows_price() -> bool:
	return true


## Price in points.
func get_price() -> int:
	return data.price if data != null else 0


## Wording of a refusal reason (empty for NONE).
func get_refusal_text(reason: Refusal) -> String:
	if data == null:
		return ""
	match reason:
		Refusal.CANNOT_AFFORD:
			return data.refuse_poor_text
		Refusal.PISTOL_IN_HAND:
			return data.refuse_pistol_text
		Refusal.AMMO_FULL:
			return data.refuse_full_ammo_text
		Refusal.ITEM_FULL:
			return data.refuse_full_item_text
		Refusal.UNAVAILABLE:
			return data.refuse_unavailable_text
	return ""


## NONE when context can buy now, else why not. Goods problems come before the price (a full gun is refused
## even when the player is broke). Pure: changes nothing.
func can_buy(context: BuyContext) -> Refusal:
	var goods: Refusal = _check_goods(context)
	if goods != Refusal.NONE:
		return goods
	if context == null or context.wallet == null or not context.wallet.can_afford(get_price()):
		return Refusal.CANNOT_AFFORD
	return Refusal.NONE


## Buys: all or nothing. Returns true when the goods were given and the points taken; otherwise nothing changed
## (the refusal feel is played and refused is emitted).
func buy(context: BuyContext) -> bool:
	var reason: Refusal = _check_goods(context)
	if reason == Refusal.NONE:
		# try_spend (not can_afford) so the wallet's spend_refused signal fires for a poor player too.
		if context == null or context.wallet == null or not context.wallet.try_spend(get_price()):
			reason = Refusal.CANNOT_AFFORD
	if reason != Refusal.NONE:
		refuse(reason)
		return false
	_deliver(context)
	_on_bought(context)
	bought.emit(self)
	return true


## Plays the refusal feel (a low buzz at the station) and emits refused. The interactor calls this for a press
## on a station that cannot be bought; buy calls it for a failed buy.
func refuse(reason: Refusal) -> void:
	if data != null and data.refuse_clip != null:
		StationFx.play_sound(self, data.refuse_clip, data.refuse_volume, 0.0, 0.03, data)
	_on_refused(reason)
	refused.emit(self, reason)


## Override: NONE when the goods can be given, else the reason. Must not change anything.
func _check_goods(_context: BuyContext) -> Refusal:
	return Refusal.NONE


## Override: gives the goods (the points are already taken).
func _deliver(_context: BuyContext) -> void:
	pass


## Override: the station's own feel after a buy (animation). Buy sounds are played here by default.
func _on_bought(_context: BuyContext) -> void:
	if data != null:
		for s: StationSoundData in data.buy_sounds:
			StationFx.play_sound(self, s.clip, s.volume, s.delay_seconds, s.pitch_variation, data)


## Override: the station's own feel after a refusal.
func _on_refused(_reason: Refusal) -> void:
	pass
