class_name WeaponBoxPool
extends RefCounted
## The weapon box draw (story 027), plain so it can be unit tested: weighted pick over the pool, never the
## pistol or a carried gun, the weights of the rest renormalised. The random source is injected.

var _entries: Array[WeaponBoxEntry] = []
var _rng: RandomNumberGenerator


## entries is the pool; rng is the random source (null makes a freshly seeded one).
func _init(entries: Array[WeaponBoxEntry] = [], rng: RandomNumberGenerator = null) -> void:
	_entries = entries
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()


## Entries that can land now: not the pistol (infinite spare), not carried, weight above 0.
func get_eligible(carried_ids: Array[StringName]) -> Array[WeaponBoxEntry]:
	var out: Array[WeaponBoxEntry] = []
	for e: WeaponBoxEntry in _entries:
		if e == null or e.gun == null or e.weight <= 0.0:
			continue
		if e.gun.infinite_spare or carried_ids.has(e.gun.gun_id):
			continue
		out.append(e)
	return out


## Chance (0..1) of each eligible entry, in the order of get_eligible. Sums to 1.
func get_probabilities(carried_ids: Array[StringName]) -> Array[float]:
	var eligible: Array[WeaponBoxEntry] = get_eligible(carried_ids)
	var total: float = 0.0
	for e: WeaponBoxEntry in eligible:
		total += e.weight
	var out: Array[float] = []
	for e: WeaponBoxEntry in eligible:
		out.append(e.weight / total if total > 0.0 else 0.0)
	return out


## Draws one entry, or null when nothing is eligible.
func draw(carried_ids: Array[StringName]) -> WeaponBoxEntry:
	var eligible: Array[WeaponBoxEntry] = get_eligible(carried_ids)
	if eligible.is_empty():
		return null
	var total: float = 0.0
	for e: WeaponBoxEntry in eligible:
		total += e.weight
	var pick: float = _rng.randf() * total
	for e: WeaponBoxEntry in eligible:
		pick -= e.weight
		if pick < 0.0:
			return e
	return eligible[eligible.size() - 1]
