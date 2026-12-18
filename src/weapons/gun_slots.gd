class_name GunSlots
extends RefCounted
## The slot rule of the gun slots (story 025), with no scene or node. Every run starts with the pistol in slot 0 and
## every other slot empty. A new gun takes the first empty free slot, else replaces the gun in hand, or the first free
## slot when nothing free is in hand. Slots are numbered from 0 here (the player's keys 1, 2, 3 are slots 0, 1, 2).
##
## Pistol fixed (the default, GunSlotsData.pistol_fixed): slot 0 is the pistol's own and is never replaced, so the free
## slots are 1.. and the pistol in hand sends a new gun to slot 1. Pistol loose (a balance test from the debug panel):
## every slot is free, slot 0 included, so the pistol is replaced like any other gun and can be lost for the run.

const PISTOL_SLOT: int = 0

var _ids: Array[StringName] = []
var _pistol_id: StringName = &""
var _pistol_fixed: bool = true


## Creates the slots with the pistol in slot 0 and every other slot empty. With [param pistol_fixed] true slot 0 is
## the pistol's own and slot_count is at least 2 (the pistol and one free slot); false makes slot 0 a free slot too,
## and slot_count is at least 1.
func _init(slot_count: int, pistol_id: StringName, pistol_fixed: bool = true) -> void:
	_pistol_id = pistol_id
	_pistol_fixed = pistol_fixed
	_ids.resize(maxi(2 if pistol_fixed else 1, slot_count))
	for i: int in _ids.size():
		_ids[i] = &""
	_ids[PISTOL_SLOT] = pistol_id


## Number of slots.
func get_slot_count() -> int:
	return _ids.size()


## True when slot 0 is the pistol's own and is never replaced.
func is_pistol_fixed() -> bool:
	return _pistol_fixed


## The first slot a new gun may go into: 1 with the pistol fixed, 0 with it loose.
func get_first_free_slot() -> int:
	return PISTOL_SLOT + 1 if _pistol_fixed else PISTOL_SLOT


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


## Ids of the carried guns in slot order (pistol first while it is carried).
func get_carried_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _ids:
		if id != &"":
			out.append(id)
	return out


## True while any gun besides the pistol is carried.
func has_non_pistol() -> bool:
	for id: StringName in _ids:
		if id != &"" and id != _pistol_id:
			return true
	return false


## The slot a new gun goes into, given the slot in hand: the first empty free slot, else the slot in hand when it is a
## free slot, else the first free slot. With the pistol fixed that is never slot 0.
func choose_slot(current_slot: int) -> int:
	var first: int = get_first_free_slot()
	for i: int in range(first, _ids.size()):
		if _ids[i] == &"":
			return i
	if current_slot >= first and current_slot < _ids.size():
		return current_slot
	return first


## Puts a gun in a slot and returns the id it replaced (&"" when empty). Bad slots, and slot 0 while the pistol is
## fixed, are refused: nothing changes and &"" is returned.
func assign(slot: int, gun_id: StringName) -> StringName:
	if slot < get_first_free_slot() or slot >= _ids.size():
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
