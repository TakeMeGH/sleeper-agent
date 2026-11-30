class_name DropRoller
extends RefCounted
## Pure drop rolls. Every method takes the roll values (0-1) so tests can fix them.

## The single general ammo pickup (story 025): adds a share of max spare to every carried non-pistol gun.
const AMMO_KIND: StringName = &"ammo"
const AMMO_KINDS: Array[StringName] = [AMMO_KIND]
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
## A chance roll below the drop chance means "drop". Ammo is one general pickup (the pick roll is unused, kept so
## the roll order stays the same); the guaranteed_ammo counts add up to that many general pickups. ammo_allowed
## false (the player carries only the pistol) drops no ammo at all.
static func roll_drops(data: EnemyData, ammo_chance_roll: float, _ammo_pick_roll: float,
		dose_chance_roll: float, dose_pick_roll: float, ammo_allowed: bool = true) -> Array[StringName]:
	var out: Array[StringName] = []
	if ammo_allowed:
		for count: int in data.guaranteed_ammo:
			for n: int in count:
				out.append(AMMO_KIND)
	for i: int in mini(data.guaranteed_doses.size(), DOSE_KINDS.size()):
		for n: int in data.guaranteed_doses[i]:
			out.append(DOSE_KINDS[i])
	if ammo_allowed and ammo_chance_roll < data.ammo_drop_chance:
		out.append(AMMO_KIND)
	if dose_chance_roll < data.dose_drop_chance:
		var d: int = pick_weighted(data.dose_weights, dose_pick_roll)
		if d >= 0 and d < DOSE_KINDS.size():
			out.append(DOSE_KINDS[d])
	return out


## Same as roll_drops with the four rolls taken from rng.
static func roll_drops_rng(data: EnemyData, rng: RandomNumberGenerator, ammo_allowed: bool = true) -> Array[StringName]:
	var a: float = rng.randf()
	var b: float = rng.randf()
	var c: float = rng.randf()
	var d: float = rng.randf()
	return roll_drops(data, a, b, c, d, ammo_allowed)
