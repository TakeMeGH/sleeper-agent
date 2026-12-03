class_name DropRoller
extends RefCounted
## Pure drop rolls. Every method takes the roll values (0-1) so tests can fix them.

## The single general ammo pickup (story 025): adds a share of max spare to every carried non-pistol gun.
const AMMO_KIND: StringName = &"ammo"
const AMMO_KINDS: Array[StringName] = [AMMO_KIND]
## Story 034: the Max Ammo power-up, the only ammo an enemy drops. It fills every carried non-pistol gun's spare.
const MAX_AMMO_KIND: StringName = &"max_ammo"
const DOSE_KINDS: Array[StringName] = [&"coffee", &"cigarette"]


## Returns the weighted index chosen by roll (0 <= roll < 1), or -1 if all weights are zero.
static func pick_weighted(weights: PackedFloat32Array, roll: float) -> int:
	var total: float = 0.0
	for w: float in weights:
		total += maxf(w, 0.0)
	if total <= 0.0:
		return -1
	var target: float = clampf(roll, 0.0, 0.999999) * total
	var acc: float = 0.0
	for i: int in weights.size():
		acc += maxf(weights[i], 0.0)
		if target < acc:
			return i
	return weights.size() - 1


## Returns the pickup kinds a dying enemy drops for the given roll values.
## A chance roll below the drop chance means "drop". The general ammo pickup is no longer dropped (story 034; the
## first two rolls are unused, kept so the roll order stays the same). A Max Ammo drops when max_ammo_roll is below
## data.max_ammo_drop_chance and max_ammo_slot_free (the wave has not dropped one yet), or always when
## data.guaranteed_max_ammo (the boss; it ignores the wave's one). ammo_allowed false (the player carries only the
## pistol) drops no Max Ammo at all.
static func roll_drops(data: EnemyData, _ammo_chance_roll: float, _ammo_pick_roll: float,
		dose_chance_roll: float, dose_pick_roll: float, ammo_allowed: bool = true,
		max_ammo_roll: float = 1.0, max_ammo_slot_free: bool = true) -> Array[StringName]:
	var out: Array[StringName] = []
	for i: int in mini(data.guaranteed_doses.size(), DOSE_KINDS.size()):
		for n: int in data.guaranteed_doses[i]:
			out.append(DOSE_KINDS[i])
	if ammo_allowed and data.guaranteed_max_ammo:
		out.append(MAX_AMMO_KIND)
	if dose_chance_roll < data.dose_drop_chance:
		var d: int = pick_weighted(data.dose_weights, dose_pick_roll)
		if d >= 0 and d < DOSE_KINDS.size():
			out.append(DOSE_KINDS[d])
	if ammo_allowed and max_ammo_slot_free and max_ammo_roll < data.max_ammo_drop_chance:
		out.append(MAX_AMMO_KIND)
	return out


## Same as roll_drops with the five rolls taken from rng (the fifth is the Max Ammo roll).
static func roll_drops_rng(data: EnemyData, rng: RandomNumberGenerator, ammo_allowed: bool = true,
		max_ammo_slot_free: bool = true) -> Array[StringName]:
	var a: float = rng.randf()
	var b: float = rng.randf()
	var c: float = rng.randf()
	var d: float = rng.randf()
	var e: float = rng.randf()
	return roll_drops(data, a, b, c, d, ammo_allowed, e, max_ammo_slot_free)
