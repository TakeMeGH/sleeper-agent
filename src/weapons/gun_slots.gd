class_name GunSlots
extends RefCounted
## The slot rule of the three gun slots (story 025), with no scene or node: slot 0 always holds the pistol and
## is never replaced; a new gun takes the first empty free slot, else replaces the gun in hand, or slot 1 when
## the pistol is in hand. Slots are numbered from 0 here (the player's keys 1, 2, 3 are slots 0, 1, 2).

const PISTOL_SLOT: int = 0

var _ids: Array[StringName] = []


## Creates the slots with the pistol in slot 0 and every other slot empty. slot_count is at least 2.
func _init(slot_count: int, pistol_id: StringName) -> void:
	_ids.resize(maxi(2, slot_count))
	for i: int in _ids.size():
		_ids[i] = &""
	_ids[PISTOL_SLOT] = pistol_id


## Number of slots.
func get_slot_count() -> int:
	return _ids.size()


## Gun id in a slot, or &"" when the slot is empty or out of range.
func get_id(slot: int) -> StringName:
	return _ids[slot] if slot >= 0 and slot < _ids.size() else &""


## True when the slot holds a gun.
func is_filled(slot: int) -> bool:
	return get_id(slot) != &""


## Slot of a carried gun, or -1.
func slot_of(gun_id: StringName) -> int:
	if gun_id == &"":
		return -1
	return _ids.find(gun_id)


## True when the gun is carried in any slot.
func carries(gun_id: StringName) -> bool:
	return slot_of(gun_id) >= 0


## Ids of the carried guns in slot order (pistol first).
func get_carried_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _ids:
		if id != &"":
			out.append(id)
	return out


## True while any gun besides the pistol is carried.
func has_non_pistol() -> bool:
	for i: int in range(1, _ids.size()):
		if _ids[i] != &"":
			return true
	return false


## The slot a new gun goes into, given the slot in hand: the first empty slot of 1.., else the slot in hand,
## or slot 1 when the pistol (or nothing) is in hand. Never slot 0.
func choose_slot(current_slot: int) -> int:
	for i: int in range(1, _ids.size()):
		if _ids[i] == &"":
			return i
	if current_slot >= 1 and current_slot < _ids.size():
		return current_slot
	return 1


## Puts a gun in a slot and returns the id it replaced (&"" when empty). Slot 0 and bad slots are refused:
## nothing changes and &"" is returned.
func assign(slot: int, gun_id: StringName) -> StringName:
	if slot <= PISTOL_SLOT or slot >= _ids.size():
		return &""
	var previous: StringName = _ids[slot]
	_ids[slot] = gun_id
	return previous


## The next filled slot after current in the direction step (+1 or -1), wrapping; current when it is the only
## filled slot (or there is none).
func next_filled(current: int, step: int) -> int:
	var n: int = _ids.size()
	for k: int in range(1, n + 1):
		var slot: int = posmod(current + step * k, n)
		if _ids[slot] != &"":
			return slot
	return current
