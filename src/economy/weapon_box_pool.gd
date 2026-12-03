class_name WeaponBoxPool
extends RefCounted
## The guns the weapon box can land on (stories 027 and 030), plain so it can be unit tested: which entries are
## eligible, and a weighted pick of one gun inside a tier. Never the pistol; carried guns are NOT excluded (they
## can win and are upgraded). The random source is injected.

var _entries: Array[WeaponBoxEntry] = []
var _rng: RandomNumberGenerator


## entries is the pool; rng is the random source (null makes a freshly seeded one).
func _init(entries: Array[WeaponBoxEntry] = [], rng: RandomNumberGenerator = null) -> void:
	_entries = entries
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()


## Entries that can land: not the pistol (infinite spare) and weight above 0, in pool order.
func get_eligible() -> Array[WeaponBoxEntry]:
	var out: Array[WeaponBoxEntry] = []
	for e: WeaponBoxEntry in _entries:
		if e == null or e.gun == null or e.weight <= 0.0 or e.gun.infinite_spare:
			continue
		out.append(e)
	return out


## The eligible entries of one tier, in pool order.
func get_tier_entries(tier: int) -> Array[WeaponBoxEntry]:
	var out: Array[WeaponBoxEntry] = []
	for e: WeaponBoxEntry in get_eligible():
		if e.tier == tier:
			out.append(e)
	return out


## Draws one gun of the tier by weight, or null when the tier has no eligible gun.
func draw_in_tier(tier: int) -> WeaponBoxEntry:
	var candidates: Array[WeaponBoxEntry] = get_tier_entries(tier)
	if candidates.is_empty():
		return null
	var total: float = 0.0
	for e: WeaponBoxEntry in candidates:
		total += e.weight
	var pick: float = _rng.randf() * total
	for e: WeaponBoxEntry in candidates:
		pick -= e.weight
		if pick < 0.0:
			return e
	return candidates[candidates.size() - 1]
