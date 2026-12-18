class_name WeaponHolder
extends Node3D
## Owns the player's guns (three slots, story 025), reads fire/switch/reload input and relays gun signals.
##
## A run starts with the pistol in slot 1 and the other slots empty; they are filled at run time with give_gun(). The
## loadout (how many slots, and whether slot 1 is the pistol's own or a free slot the pistol can be replaced from) is
## GunSlotsData.slot_count and pistol_fixed, read in _ready. GunSlotsData.max_spare_percent scales every gun's max
## spare and is followed while the run goes on.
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
## Emitted when the active gun fires a shot, at the trigger pull (its bullets land later, story 042).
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
## Relays Gun.shot_hit at impact for every hit of a player bullet (see Gun for the arguments; story 042: after
## shot_fired, and also for a bullet whose gun was tossed in flight), and every target a grenade blast reached
## (relay_blast_hit, story 035). While it is emitted, get_hit_gun_data, get_hit_pushback, get_hit_shot_id and
## is_hit_overdose_pierce answer for that bullet or blast.
signal shot_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool, killed: bool, direction: Vector3)
## Emitted when a grenade's blast went off, after its hits were relayed through shot_hit. It closes the blast the way
## shot_landed closes a shot: points pay it, impact sounds release its caps. data is the launcher's data; while it is
## emitted, get_hit_shot_id() is the blast's id (the id its hits carried).
signal blast_landed(data: GunData, position: Vector3)
## Emitted once per trigger pull of a bullet gun, after every bullet of it has ended: stopped on a hit, ran out of
## range, or was removed by the live cap or a clear (story 042). Points pay the shot, impact sounds release its caps.
## data is the gun's data, shot_id the pull's id (get_hit_shot_id() of its hits).
signal shot_landed(data: GunData, shot_id: int)

## Slot 1 gun first (the pistol); any further entries fill slots 2 and 3 silently at the start (test scenes).
@export var gun_definitions: Array[GunData] = []
## Slot rules and tuning; defaults are used when null.
@export var slots_data: GunSlotsData
@export var camera: Camera3D
## Body excluded from the player's bullets (the player).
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
## Set by GunFeel: returns where the held gun's muzzle shows for a GunData, in world space as the main camera sees it
## (story 042: the player's bullet streaks start there). Unset: the camera position (get_muzzle_point).
var muzzle_locator: Callable
## Story 049: set by ShotSync on a client. Every grenade a gun here launches is drawn only (Grenade.drawn): the host's
## copy explodes, and its hits come back through relay_blast_hit and close_blast. False in solo.
var predict_grenades: bool = false
## Story 049: set by ShotSync online. Called as grenade_observer(grenade, from, velocity, camera_origin) for every
## grenade a gun here launches, after it is in the tree and just before Grenade.launch. Unset in solo.
var grenade_observer: Callable

# While a bullet's or a blast's hit is relayed through shot_hit (and while blast_landed is emitted): that hit's gun,
# push, shot id and whether it is an Overdosed pierce. Outside, the getters fall back to the gun in hand.
var _hit_context: bool = false
var _relaying_blast: bool = false
var _hit_gun: GunData
var _hit_pushback: float = 0.0
var _hit_shot_id: int = 0
var _hit_overdose_pierce: bool = false
var _next_shot_id: int = 0
# The id of the blast whose hits are being relayed (0 until its first hit; reset when it closes).
var _blast_shot_id: int = 0


func _ready() -> void:
	if slots_data == null:
		slots_data = GunSlotsData.new()
	for problem: String in slots_data.validate():
		push_warning("GunSlotsData: %s" % problem)
	var run_upgrades: RunUpgrades = RunUpgrades.find_for(self)
	if run_upgrades != null:
		run_upgrades.upgrade_picked.connect(_on_upgrade_picked)
	slots_data.changed.connect(_on_slots_data_changed)
	if gun_definitions.is_empty():
		return
	_slots = GunSlots.new(slots_data.slot_count, gun_definitions[0].gun_id, slots_data.pistol_fixed)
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


## Gives the player a gun (story 027's box calls this). It goes into the first empty free slot (2 and 3 with the pistol
## fixed; 1 too with it loose, see GunSlots); with all full it replaces the gun in hand, or slot 2 when the fixed pistol
## is in hand, and the old gun is tossed. The new gun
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


## True when the gun in hand is the pistol (the first of gun_definitions; slot 1 while it is carried).
func is_pistol_in_hand() -> bool:
	var gun: Gun = get_current_gun()
	return gun != null and not gun_definitions.is_empty() and gun.data.gun_id == gun_definitions[0].gun_id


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
	for slot: int in guns.size():
		var gun: Gun = guns[slot]
		if gun != null and not gun.data.infinite_spare:
			total += _add_ammo_to_slot(slot, maxi(1, roundi(gun.get_max_spare() * slots_data.ammo_share)))
	return total


## Story 034 (Max Ammo): fills the spare of every carried non-pistol gun to its own max (boosted by a grade or
## an upgrade). Magazines are left as they are. Emits ammo_gained for each slot it filled, like add_general_ammo.
## Returns {slot (int): rounds added (int)} for the slots that took any; empty when none could.
func fill_all_spare() -> Dictionary[int, int]:
	var filled: Dictionary[int, int] = {}
	for slot: int in guns.size():
		var gun: Gun = guns[slot]
		if gun != null and not gun.data.infinite_spare:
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


## A new trigger pull id (Gun takes one at each pull of a bullet gun; blasts take one too). Never 0.
func new_shot_id() -> int:
	_next_shot_id += 1
	return _next_shot_id


## Where the held gun's muzzle shows for gun_data, in world space as the main camera sees it (muzzle_locator, set by
## GunFeel): the player's bullet streaks start there. The camera position when no locator is set.
func get_muzzle_point(gun_data: GunData) -> Vector3:
	if muzzle_locator.is_valid():
		var point: Vector3 = muzzle_locator.call(gun_data)
		return point
	return camera.global_position if camera != null else global_position


## Relays one hit of a player bullet as shot_hit (Bullets calls it at impact): through the bullet's Gun.shot_hit while
## that gun is still here, else straight from the holder (the gun was tossed in flight). While it is emitted, the hit
## getters answer for the bullet's gun and trigger pull, not the gun in hand. pierces: the bullet goes on through.
func relay_bullet_hit(shot: Bullets.Shot, pierces: bool, position: Vector3, normal: Vector3, collider: Object,
		damageable: bool, killed: bool, direction: Vector3) -> void:
	_set_hit_context(false, shot.gun_data, shot.pushback, shot.shot_id, pierces and shot.overdosed)
	if is_instance_valid(shot.gun) and shot.gun.get_parent() == self:
		shot.gun.shot_hit.emit(position, normal, collider, damageable, killed, direction)
	else:
		shot_hit.emit(position, normal, collider, damageable, killed, direction)
	_clear_hit_context()


## Closes a trigger pull once every bullet of it has ended (Bullets calls it): emits shot_landed.
func land_shot(gun_data: GunData, shot_id: int) -> void:
	shot_landed.emit(gun_data, shot_id)


## Relays one target a grenade blast reached as shot_hit, so points, hit markers, blood and impact sounds treat it like
## a bullet's hit. While it is relayed, the hit getters answer for the blast, not the gun in hand; every hit of one blast
## shares one shot id.
func relay_blast_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool, killed: bool,
		direction: Vector3, pushback: float, gun_data: GunData) -> void:
	if _blast_shot_id == 0:
		_blast_shot_id = new_shot_id()
	_set_hit_context(true, gun_data, pushback, _blast_shot_id, false)
	shot_hit.emit(position, normal, collider, damageable, killed, direction)
	_clear_hit_context()


## Closes a grenade blast after its relayed hits: emits blast_landed, with get_hit_shot_id() giving the blast's id.
func close_blast(gun_data: GunData, position: Vector3) -> void:
	if _blast_shot_id == 0:
		_blast_shot_id = new_shot_id()
	_set_hit_context(false, gun_data, 0.0, _blast_shot_id, false)
	_blast_shot_id = 0
	blast_landed.emit(gun_data, position)
	_clear_hit_context()


## True while a grenade blast's hit is being relayed through shot_hit.
func is_relaying_blast() -> bool:
	return _relaying_blast


## The gun behind the shot_hit being emitted: the bullet's own gun (even when another is in hand now) or the blast's
## launcher; outside an emission, the gun in hand.
func get_hit_gun_data() -> GunData:
	if _hit_context:
		return _hit_gun
	var gun: Gun = get_current_gun()
	return gun.data if gun != null else null


## Push strength behind the shot_hit being emitted: the bullet gun's pushback at its pull, or the blast's push at that
## target; outside an emission, the pushback of the gun in hand (1 when there is none).
func get_hit_pushback() -> float:
	if _hit_context:
		return _hit_pushback
	var gun: Gun = get_current_gun()
	return gun.data.pushback if gun != null else 1.0


## The trigger pull (or grenade blast) the shot_hit being emitted belongs to, and the blast's id while blast_landed is
## emitted. 0 outside an emission.
func get_hit_shot_id() -> int:
	return _hit_shot_id if _hit_context else 0


## True while the shot_hit being emitted is an Overdosed bullet going on through its target (story 032's far-side
## impact).
func is_hit_overdose_pierce() -> bool:
	return _hit_context and _hit_overdose_pierce


func _set_hit_context(blast: bool, gun_data: GunData, pushback: float, shot_id: int, overdose_pierce: bool) -> void:
	_hit_context = true
	_relaying_blast = blast
	_hit_gun = gun_data
	_hit_pushback = pushback
	_hit_shot_id = shot_id
	_hit_overdose_pierce = overdose_pierce


func _clear_hit_context() -> void:
	_hit_context = false
	_relaying_blast = false
	_hit_gun = null
	_hit_overdose_pierce = false


func _make_gun(gun_data: GunData, grade: Gun.Grade = Gun.Grade.PLAIN) -> Gun:
	var gun: Gun = Gun.new()
	gun.name = String(gun_data.gun_id)
	gun.player_time = player_time
	gun.max_spare_scale = slots_data.get_max_spare_scale()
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


## GunSlotsData changed (max_spare_percent set, e.g. from the debug panel): every carried gun takes the new max spare
## scale at once.
func _on_slots_data_changed() -> void:
	var spare_scale: float = slots_data.get_max_spare_scale()
	for gun: Gun in guns:
		if gun != null and not is_equal_approx(gun.max_spare_scale, spare_scale):
			gun.set_max_spare_scale(spare_scale)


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
