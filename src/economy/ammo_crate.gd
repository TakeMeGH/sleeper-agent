class_name AmmoCrate
extends BuyStation
## Ammo crate: fills the spare ammo of the gun in hand to its max. Refuses with the pistol in hand (its spare is
## endless) and with a full gun. The lid opens and closes on a buy (real time). Online (story 052) a teammate's buy
## opens the lid and plays the sounds here too (_on_bought with no context, from show_teammate_buy).

@export var crate_data: AmmoCrateData
@export var lid: Node3D
@export var beacon_anchor: StationBeacon

var _lid_age: float = 1e9
var _clock: RealClock = RealClock.new()


func _ready() -> void:
	collision_layer = LAYER_WORLD | LAYER_INTERACT
	if crate_data != null:
		data = crate_data
	if beacon_anchor != null and crate_data != null:
		beacon_anchor.setup(crate_data.beacon)
	set_process(false)


func _process(delta: float) -> void:
	_lid_age += _clock.step(delta)
	var d: AmmoCrateData = crate_data
	var open_t: float = 0.0
	if _lid_age < d.lid_open_seconds:
		open_t = _lid_age / maxf(d.lid_open_seconds, 0.001)
	elif _lid_age < d.lid_open_seconds + d.lid_hold_seconds:
		open_t = 1.0
	elif _lid_age < d.lid_open_seconds + d.lid_hold_seconds + d.lid_close_seconds:
		open_t = 1.0 - (_lid_age - d.lid_open_seconds - d.lid_hold_seconds) / maxf(d.lid_close_seconds, 0.001)
	else:
		set_process(false)
	if lid != null:
		lid.rotation_degrees.x = d.lid_open_degrees * clampf(open_t, 0.0, 1.0)


## How far open the lid is, in degrees (probes and captures).
func get_lid_degrees() -> float:
	return lid.rotation_degrees.x if lid != null else 0.0


func _check_goods(context: BuyContext) -> Refusal:
	if context == null or context.holder == null:
		return Refusal.UNAVAILABLE
	if context.holder.is_pistol_in_hand():
		return Refusal.PISTOL_IN_HAND
	var gun: Gun = context.holder.get_current_gun()
	if gun == null or gun.data.infinite_spare:
		return Refusal.PISTOL_IN_HAND
	if gun.spare >= gun.get_max_spare():
		return Refusal.AMMO_FULL
	return Refusal.NONE


func _deliver(context: BuyContext) -> void:
	context.holder.fill_spare_in_hand()


## Story 052: online, the host checks every buy (the ammo goes to the buyer's own gun on the buyer's machine).
func is_host_checked() -> bool:
	return true


func _on_bought(context: BuyContext) -> void:
	super._on_bought(context)
	_lid_age = 0.0
	set_process(true)
