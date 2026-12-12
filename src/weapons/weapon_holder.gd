class_name WeaponHolder
extends Node3D
## Owns the player's guns (three slots, story 025), reads fire/switch/reload input and relays gun signals.
##
## Slot 1 is always the pistol. Slots 2 and 3 start empty and are filled at run time with give_gun().
## Public API for the ammo crate and the weapon box: give_gun, upgrade_gun, carries, get_carried_ids,
## is_pistol_in_hand, fill_spare_in_hand, add_general_ammo, fill_all_spare, has_non_pistol, get_slot_data, get_slot_grade.
## A gun won at the slot machine (story 030) has a grade: the boost lives on that carried Gun instance.

## Card id whose pick tops up every carried gun's spare by the growth of its max (story 038).
const CARD_BANDOLIER: StringName = &"bandolier"

## Emitted when the magazine or spare ammo of a gun changes. spare is -1 for infinite.
signal ammo_changed(gun_id: StringName, magazine: int, spare: int)
## Emitted when the active gun changes (also once at start).
signal gun_switched(data: GunData)
## Emitted when a gun finishes reloading.
signal reloaded(gun_id: StringName)
## Emitted for each shell a shell-by-shell reload loads (the shotgun).
signal shell_loaded(gun_id: StringName)
## Emitted when the active gun fires a shot.
signal shot_fired(data: GunData)
## Emitted when the trigger is pulled on an empty gun that cannot reload (dry click hook).
signal dry_fired(data: GunData)
## Emitted when a gun is given to the player, before the switch to it. slot is 0-based.
signal gun_acquired(data: GunData, slot: int)
## Emitted when a gun is replaced and leaves the hand (GunToss spawns the prop).
signal gun_tossed(data: GunData, slot: int)
## Emitted when the guns in the slots change (a gun was added or replaced).
signal slots_changed
## Emitted for each carried gun an ammo pickup filled: amount rounds added to the spare of the gun in slot.
signal ammo_gained(gun_id: StringName, slot: int, amount: int)
## Emitted when the gun in a slot gets a grade: a gun was given with one (after slots_changed), or a carried
## gun was upgraded to a higher one. The HUD reads get_slot_grade(slot).
signal grade_changed(slot: int, grade: Gun.Grade)
## Relays Gun.shot_hit for every ray that hit something (see Gun for the arguments), and every target a grenade blast
## reached (relay_blast_hit, story 035).
signal shot_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool, killed: bool, direction: Vector3)
## Emitted when a grenade's blast went off, after its hits were relayed through shot_hit. It closes the blast the way
## shot_fired closes a shot: points pay it, impact sounds reset their per-shot caps. data is the launcher's data.
signal blast_landed(data: GunData, position: Vector3)

## Slot 1 gun first (the pistol); any further entries fill slots 2 and 3 silently at the start (test scenes).
@export var gun_definitions: Array[GunData] = []
## Slot rules and tuning; defaults are used when null.
@export var slots_data: GunSlotsData
@export var camera: Camera3D
## Body excluded from hitscan rays (the player).
@export var exclude_body: CollisionObject3D
## Real seconds a fire press waits for a shot to become possible (hitstop cap 0.12 s plus a margin).
@export var fire_buffer_seconds: float = 0.25
## Player time source handed to every gun (optional; guns find the scene's PlayerTime when null).
@export var player_time: PlayerTime
## Where launched grenades are added (null = the current scene). Grenades outlive the gun that fired them; a level
## change frees them through Grenade.GROUP.
@export var grenade_parent: Node

## One entry per slot; null for an empty slot.
var guns: Array[Gun] = []
## Slot of the gun in hand, or -1.
var current_index: int = -1

## Aim modifiers pushed in by the player (heart rate); copied to the active gun just before each shot.
var aim_spread_multiplier: float = 1.0
var aim_tremor_degrees: Vector2 = Vector2.ZERO

var _slots: GunSlots
var _skip_fire: bool = false
## Fire presses seen by _unhandled_input that have not produced a shot yet. During hitstop the physics
## rate is very low, so a press polled with is_action_just_pressed could be missed. A press is kept until
## a shot fires or fire_buffer_seconds of real time pass.
var _fire_buffered: int = 0
var _fire_buffer_expiry_usec: int = 0
# While a grenade blast's hit is relayed through shot_hit: the launcher's data and the push at that target.
var _relaying_blast: bool = false
var _relay_gun: GunData
var _relay_pushback: float = 0.0


func _ready() -> void:
	if slots_data == null:
		slots_data = GunSlotsData.new()
	for problem: String in slots_data.validate():
		push_warning("GunSlotsData: %s" % problem)
	var run_upgrades: RunUpgrades = RunUpgrades.find_for(self)
	if run_upgrades != null:
		run_upgrades.upgrade_picked.connect(_on_upgrade_picked)
	if gun_definitions.is_empty():
		return
	_slots = GunSlots.new(slots_data.slot_count, gun_definitions[0].gun_id)
	guns.resize(_slots.get_slot_count())
	guns[GunSlots.PISTOL_SLOT] = _make_gun(gun_definitions[0])
	for i: int in range(1, gun_definitions.size()):
		give_gun(gun_definitions[i], false)
	for extra: GunData in slots_data.starting_guns:
		give_gun(extra, false)
	switch_to(GunSlots.PISTOL_SLOT)


func _physics_process(_delta: float) -> void:
	if current_index < 0:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_skip_fire = true
		_fire_buffered = 0
		return
	if _skip_fire:
		# The click that recaptured the mouse must not fire a shot.
		_skip_fire = false
		_fire_buffered = 0
		return
	var gun: Gun = guns[current_index]
	if _fire_buffered > 0 and Time.get_ticks_usec() > _fire_buffer_expiry_usec:
		_fire_buffered = 0
	var buffered: bool = _fire_buffered > 0
	var wants_fire: bool = buffered or Input.is_action_just_pressed(&"fire") \
		or (gun.data.automatic and Input.is_action_pressed(&"fire"))
	if wants_fire:
		var exclude: Array[RID] = []
		if exclude_body != null:
			exclude.append(exclude_body.get_rid())
		gun.spread_multiplier = aim_spread_multiplier
		gun.tremor_degrees = aim_tremor_degrees
		var fired: bool = gun.try_fire(camera, exclude)
		# Keep a buffered press while the gun is busy (cooldown, reload); drop it once it shot or ran dry.
		if fired or gun.magazine <= 0:
			_fire_buffered = 0


func _unhandled_input(event: InputEvent) -> void:
	if _slots == null:
		return
	if event.is_action_pressed(&"fire") and not event.is_echo():
		buffer_fire_press()
	if event.is_action_pressed(&"weapon_1"):
		switch_to(0)
	elif event.is_action_pressed(&"weapon_2"):
		switch_to(1)
	elif event.is_action_pressed(&"weapon_3"):
		switch_to(2)
	elif event.is_action_pressed(&"weapon_next"):
		switch_to(_slots.next_filled(current_index, 1))
	elif event.is_action_pressed(&"weapon_prev"):
		switch_to(_slots.next_filled(current_index, -1))
	elif event.is_action_pressed(&"reload") and current_index >= 0:
		guns[current_index].start_reload()


## Remembers one fire press until a shot fires or fire_buffer_seconds of real time pass
## (called for every fire press event).
func buffer_fire_press() -> void:
	_fire_buffered += 1
	_fire_buffer_expiry_usec = Time.get_ticks_usec() + int(fire_buffer_seconds * 1000000.0)


## Number of fire presses still waiting for a shot.
func get_buffered_input_count() -> int:
	return _fire_buffered


## Makes the gun in a slot (0-based) active. Ignored for an empty or out-of-range slot or the slot in hand.
func switch_to(index: int) -> void:
	if index < 0 or index >= guns.size() or guns[index] == null or index == current_index:
		return
	if current_index >= 0 and guns[current_index] != null:
		guns[current_index].cancel_reload()
	current_index = index
	var gun: Gun = guns[current_index]
	gun_switched.emit(gun.data)
	ammo_changed.emit(gun.data.gun_id, gun.magazine, gun.get_spare_display())
	if gun.magazine <= 0:
		gun.start_reload()


## Returns the active gun, or null if there are none.
func get_current_gun() -> Gun:
	return null if current_index < 0 else guns[current_index]


## Adds spare ammo to the carried gun with the given id. Returns the amount added.
func add_spare_ammo(gun_id: StringName, amount: int) -> int:
	for gun: Gun in guns:
		if gun != null and gun.data.gun_id == gun_id:
			var added: int = gun.add_spare_ammo(amount)
			if gun == get_current_gun() and gun.magazine <= 0:
				gun.start_reload()
			return added
	return 0


## Gives the player a gun (story 027's box calls this). It goes into the first empty slot of 2 and 3; with both
## full it replaces the gun in hand, or slot 2 when the pistol is in hand, and the old gun is tossed. The new gun
## has a full magazine and its starting spare, and (when announce is true) the player switches to it. A gun that is
## already carried is not added again: its spare is topped up by its starting_spare instead (the slot machine
## uses upgrade_gun for that case). grade is the slot machine grade the gun was won with (default plain): it boosts
## this one new Gun instance's damage and its spare (the spare it arrives with and its max), and ends when the gun
## is replaced.
## Returns the slot (0-based) the gun is in, or -1 when data is null. announce false is for silent set-up.
func give_gun(data: GunData, announce: bool = true, grade: Gun.Grade = Gun.Grade.PLAIN) -> int:
	if data == null or _slots == null:
		return -1
	var existing: int = _slots.slot_of(data.gun_id)
	if existing >= 0:
		_add_ammo_to_slot(existing, data.starting_spare)
		return existing
	var slot: int = _slots.choose_slot(current_index)
	var old: Gun = guns[slot]
	var replaced_in_hand: bool = slot == current_index
	if old != null:
		# A reload under way on the replaced gun is cancelled; the viewmodel blends away as for any switch.
		old.cancel_reload()
		if announce:
			gun_tossed.emit(old.data, slot)
		if slot == current_index:
			current_index = -1
		guns[slot] = null
		old.queue_free()
	_slots.assign(slot, data.gun_id)
	guns[slot] = _make_gun(data, grade)
	slots_changed.emit()
	grade_changed.emit(slot, grade)
	if announce:
		gun_acquired.emit(data, slot)
		switch_to(slot)
	elif replaced_in_hand:
		# Never leave the hand empty: a silent replacement of the gun in hand still switches to the new gun.
		switch_to(slot)
	return slot


## Wins a carried gun again at the slot machine: no slot changes. The gun's magazine and spare are refilled (to the
## max of its resulting grade), its grade rises to the pulled one only when that is higher (never lower), and the
## player switches to it. Returns the slot of the gun, or -1 when it is not carried.
func upgrade_gun(gun_id: StringName, grade: Gun.Grade) -> int:
	var slot: int = _slots.slot_of(gun_id) if _slots != null else -1
	if slot < 0:
		return -1
	var gun: Gun = guns[slot]
	var raised: bool = grade > gun.grade
	if raised:
		slots_data.apply_grade(gun, grade)
	if raised:
		# Before the refill: the HUD redraws the slot on ammo_changed and would take the new grade as already shown.
		grade_changed.emit(slot, grade)
	gun.refill()
	switch_to(slot)
	return slot


## True when the gun id is carried in any slot.
func carries(gun_id: StringName) -> bool:
	return _slots != null and _slots.carries(gun_id)


## Ids of the carried guns in slot order (the pistol first).
func get_carried_ids() -> Array[StringName]:
	if _slots == null:
		var none: Array[StringName] = []
		return none
	return _slots.get_carried_ids()


## True when the gun in hand is the pistol (slot 1).
func is_pistol_in_hand() -> bool:
	return current_index == GunSlots.PISTOL_SLOT


## True while any gun besides the pistol is carried (enemies drop ammo only then).
func has_non_pistol() -> bool:
	return _slots != null and _slots.has_non_pistol()


## Number of slots.
func get_slot_count() -> int:
	return guns.size()


## The gun data in a 0-based slot, or null when the slot is empty.
func get_slot_data(slot: int) -> GunData:
	return guns[slot].data if slot >= 0 and slot < guns.size() and guns[slot] != null else null


## The grade of the gun in a 0-based slot (plain for an empty or out-of-range slot).
func get_slot_grade(slot: int) -> Gun.Grade:
	return guns[slot].grade if slot >= 0 and slot < guns.size() and guns[slot] != null else Gun.Grade.PLAIN


## Fills the spare ammo of the gun in hand to its max (the ammo crate, story 026). Returns the rounds added
## (0 for the pistol, whose spare is endless, or when already full).
func fill_spare_in_hand() -> int:
	var gun: Gun = get_current_gun()
	if gun == null or gun.data.infinite_spare:
		return 0
	return _add_ammo_to_slot(current_index, gun.get_max_spare() - gun.spare)


## The general ammo pickup: adds ammo_share (25%) of max spare to every carried non-pistol gun. Returns the total
## rounds added over all guns (0 when nothing could take any).
func add_general_ammo() -> int:
	var total: int = 0
	for slot: int in range(1, guns.size()):
		var gun: Gun = guns[slot]
		if gun != null:
			total += _add_ammo_to_slot(slot, maxi(1, roundi(gun.get_max_spare() * slots_data.ammo_share)))
	return total


## Story 034 (Max Ammo): fills the spare of every carried non-pistol gun to its own max (boosted by a grade or
## an upgrade). Magazines are left as they are. Emits ammo_gained for each slot it filled, like add_general_ammo.
## Returns {slot (int): rounds added (int)} for the slots that took any; empty when none could.
func fill_all_spare() -> Dictionary[int, int]:
	var filled: Dictionary[int, int] = {}
	for slot: int in range(1, guns.size()):
		var gun: Gun = guns[slot]
		if gun != null:
			var added: int = _add_ammo_to_slot(slot, gun.get_max_spare() - gun.spare)
			if added > 0:
				filled[slot] = added
	return filled


func _add_ammo_to_slot(slot: int, amount: int) -> int:
	var gun: Gun = guns[slot]
	if gun == null:
		return 0
	var added: int = add_spare_ammo(gun.data.gun_id, amount)
	if added > 0:
		ammo_gained.emit(gun.data.gun_id, slot, added)
	return added


## The node launched grenades are added to: grenade_parent, else the current scene, else the tree root.
func get_grenade_parent() -> Node:
	if grenade_parent != null and is_instance_valid(grenade_parent):
		return grenade_parent
	if not is_inside_tree():
		return null
	return get_tree().current_scene if get_tree().current_scene != null else get_tree().root


## Relays one target a grenade blast reached as shot_hit, so points, hit markers, blood and impact sounds treat it like
## a ray's hit. While it is relayed, get_hit_gun_data() and get_hit_pushback() answer for the blast, not the gun in hand.
func relay_blast_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool, killed: bool,
		direction: Vector3, pushback: float, gun_data: GunData) -> void:
	_relaying_blast = true
	_relay_gun = gun_data
	_relay_pushback = pushback
	shot_hit.emit(position, normal, collider, damageable, killed, direction)
	_relaying_blast = false
	_relay_gun = null


## Closes a grenade blast after its relayed hits: emits blast_landed.
func close_blast(gun_data: GunData, position: Vector3) -> void:
	blast_landed.emit(gun_data, position)


## True while a grenade blast's hit is being relayed through shot_hit.
func is_relaying_blast() -> bool:
	return _relaying_blast


## The gun behind the shot_hit being emitted: the launcher while a blast hit is relayed, else the gun in hand.
func get_hit_gun_data() -> GunData:
	if _relaying_blast:
		return _relay_gun
	var gun: Gun = get_current_gun()
	return gun.data if gun != null else null


## Push strength behind the shot_hit being emitted: the blast's push at that target while relayed, else the pushback of
## the gun in hand (1 when there is none).
func get_hit_pushback() -> float:
	if _relaying_blast:
		return _relay_pushback
	var gun: Gun = get_current_gun()
	return gun.data.pushback if gun != null else 1.0


func _make_gun(gun_data: GunData, grade: Gun.Grade = Gun.Grade.PLAIN) -> Gun:
	var gun: Gun = Gun.new()
	gun.name = String(gun_data.gun_id)
	gun.player_time = player_time
	add_child(gun)
	gun.setup(gun_data, grade, slots_data.get_damage_multiplier(grade), slots_data.get_spare_multiplier(grade),
		slots_data.get_magazine_multiplier(grade), slots_data.get_pierce_count(grade),
		slots_data.pierce_damage_multiplier, slots_data.rounding_epsilon)
	if slots_data.arrives_full(grade):
		gun.refill()
	gun.ammo_changed.connect(_on_gun_ammo_changed.bind(gun))
	gun.reloaded.connect(_on_gun_reloaded.bind(gun))
	gun.shell_loaded.connect(func() -> void: shell_loaded.emit(gun.data.gun_id))
	gun.shot_fired.connect(_on_gun_shot_fired.bind(gun))
	gun.dry_fired.connect(_on_gun_dry_fired.bind(gun))
	gun.shot_hit.connect(_on_gun_shot_hit)
	return gun


func _on_gun_ammo_changed(magazine: int, spare: int, gun: Gun) -> void:
	ammo_changed.emit(gun.data.gun_id, magazine, spare)


func _on_gun_reloaded(gun: Gun) -> void:
	reloaded.emit(gun.data.gun_id)


func _on_gun_shot_fired(gun: Gun) -> void:
	shot_fired.emit(gun.data)


func _on_gun_dry_fired(gun: Gun) -> void:
	dry_fired.emit(gun.data)


func _on_gun_shot_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool,
		killed: bool, direction: Vector3) -> void:
	shot_hit.emit(position, normal, collider, damageable, killed, direction)


## Bandolier: every carried gun with limited spare gets the spare its max just grew by.
func _on_upgrade_picked(card: UpgradeCardData, _level: int) -> void:
	if card.id != CARD_BANDOLIER:
		return
	for gun: Gun in guns:
		if gun == null:
			continue
		var grown: int = gun.collect_max_spare_growth()
		if grown > 0 and not gun.data.infinite_spare:
			_add_ammo_to_slot(guns.find(gun), grown)
