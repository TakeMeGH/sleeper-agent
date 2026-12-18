class_name Gun
extends Node
## One gun's runtime state (magazine, spare ammo, cooldown, reload) and its firing: bullets (story 042: they fly, and
## Bullets owns them in flight), or grenades for a projectile gun (story 035: GunData.projectile; the grenade launcher).
## A gun also carries the grade it was won with at the slot machine (story 030): the boost belongs to this
## instance, never to the shared GunData, and ends when the instance is freed (the gun is tossed).

## How well the slot machine pull went, best last. Each grade boosts the won gun (GunSlotsData has the numbers).
enum Grade { PLAIN, PAIR, LINE, JACKPOT }

## Emitted whenever magazine or spare changes. spare is -1 for infinite spare ammo.
signal ammo_changed(magazine: int, spare: int)
## Emitted when a reload completes (a shell reload: when it filled the magazine or ran out of spare;
## a shot that interrupts a shell reload emits none).
signal reloaded
## Emitted for each shell a shell-by-shell reload loads.
signal shell_loaded
## Emitted for each shot that fires, at the trigger pull (its bullets land later, story 042).
signal shot_fired
## Emitted when the trigger is pulled on an empty gun that cannot reload (dry click; sound is story 012).
signal dry_fired
## Emitted at impact for every hit of this gun's bullets (story 042: after shot_fired; the WeaponHolder emits it
## through here while this gun exists). damageable: the collider (or parent) has take_hit() and was alive.
## killed: that hit took the target's health to zero. direction is the unit direction of the bullet.
signal shot_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool, killed: bool, direction: Vector3)
## Emitted for each grenade a projectile gun launches, after it is in the tree and on its way (story 035).
signal grenade_launched(grenade: Grenade)

## Upgrade stat keys this gun reads (story 038).
const STAT_DAMAGE: StringName = &"gun.damage"
const STAT_MAX_SPARE: StringName = &"gun.max_spare"
const STAT_HANDLING_SPEED: StringName = &"gun.handling_speed"

var data: GunData
var magazine: int = 0
var spare: int = 0
## Grade this gun was won with, and the multipliers it gives on this instance's damage and on its spare ammo
## (the spare it arrives with and its max spare).
var grade: Grade = Grade.PLAIN
var damage_multiplier: float = 1.0
var spare_multiplier: float = 1.0
## Multiplier on the magazine size (rounded up), how many more enemies a bullet goes on through after the first
## (0 = no piercing), the damage multiplier of each enemy after the first, and the rounding epsilon (see GunSlotsData).
var magazine_multiplier: float = 1.0
var pierce_count: int = 0
var pierce_damage_multiplier: float = 1.0
var round_epsilon: float = 0.0001

## Multiplier on this gun's max spare on top of its grade and the upgrade cards (GunSlotsData.max_spare_percent / 100,
## set by the WeaponHolder before setup and through set_max_spare_scale). 1 = unchanged.
var max_spare_scale: float = 1.0

## Multiplier on the data's spread (set each frame by the player from heart rate).
var spread_multiplier: float = 1.0
## Aim tremor offset (yaw, pitch) in degrees added to every shot direction.
var tremor_degrees: Vector2 = Vector2.ZERO

## Player time source (set by WeaponHolder, or found by group). Null = world time.
var player_time: PlayerTime

var _cooldown: float = 0.0
var _last_delta: float = 0.0
var _reload_left: float = 0.0
var _reloading: bool = false
# Shell reload: shells this reload will load in total, and shells loaded so far.
var _shells_total: int = 0
var _shells_loaded: int = 0
# Max spare as of the last grade change or collect_max_spare_growth call.
var _max_spare_seen: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Sets up the gun from its data with a full magazine and starting spare ammo. A grade boosts the damage and
## the spare it arrives with (rounded up, never above the boosted max spare); the default is plain, no boost.
func setup(gun_data: GunData, gun_grade: Grade = Grade.PLAIN, damage_mult: float = 1.0, spare_mult: float = 1.0,
		magazine_mult: float = 1.0, pierces: int = 0, pierce_damage_mult: float = 1.0, rounding_epsilon: float = 0.0001) -> void:
	data = gun_data
	set_grade(gun_grade, damage_mult, spare_mult, magazine_mult, pierces, pierce_damage_mult, rounding_epsilon)
	magazine = get_magazine_size()
	spare = 0 if data.infinite_spare else mini(_round_up(data.starting_spare * spare_multiplier), get_max_spare())
	_rng.randomize()


## Sets the grade of this gun instance and its multipliers. Does not touch the ammo (see refill).
func set_grade(new_grade: Grade, damage_mult: float, spare_mult: float, magazine_mult: float = 1.0,
		pierces: int = 0, pierce_damage_mult: float = 1.0, rounding_epsilon: float = 0.0001) -> void:
	grade = new_grade
	damage_multiplier = damage_mult
	spare_multiplier = spare_mult
	magazine_multiplier = magazine_mult
	pierce_count = pierces
	pierce_damage_multiplier = pierce_damage_mult
	round_epsilon = rounding_epsilon
	_max_spare_seen = get_max_spare()


## True when this gun is Overdosed (story 032: the jackpot grade). Part B's look and sound read this.
func is_overdosed() -> bool:
	return grade == Grade.JACKPOT


## Magazine size of this gun: the data's size times this gun's magazine multiplier, rounded up (an exact product stays exact).
func get_magazine_size() -> int:
	return _round_up(data.magazine_size * magazine_multiplier)


## Damage of one pellet: the data's damage times this gun's grade multiplier.
func get_damage() -> float:
	return RunUpgrades.apply_to(self, STAT_DAMAGE, data.damage * damage_multiplier)


## Blast radius multiplier of this gun's grenades: the Overdose factor when Overdosed (story 035), else 1.
func get_blast_radius_scale() -> float:
	if data == null or data.projectile == null or not is_overdosed():
		return 1.0
	return data.projectile.overdose_radius_multiplier


## Max spare ammo of this gun: the data's max spare times this gun's spare multiplier, after the upgrade cards, times
## max_spare_scale, rounded up.
func get_max_spare() -> int:
	var boosted: float = data.max_spare * spare_multiplier
	if not data.infinite_spare:
		boosted = RunUpgrades.apply_to(self, STAT_MAX_SPARE, boosted) * max_spare_scale
	return _round_up(boosted)


## Sets max_spare_scale while the gun is carried: a spare above the new max drops to it (ammo_changed is emitted
## then), and the new max counts as seen, so a later Bandolier pick pays out no ammo for this change.
func set_max_spare_scale(scale: float) -> void:
	max_spare_scale = maxf(scale, 0.0)
	_max_spare_seen = get_max_spare()
	if data.infinite_spare or spare <= _max_spare_seen:
		return
	spare = _max_spare_seen
	ammo_changed.emit(magazine, get_spare_display())


## Spare the max has grown by since it was last read here (a grade boost or an upgrade), at least 0, and
## remembers the new max. The weapon holder pays it out as ammo when Bandolier is picked.
func collect_max_spare_growth() -> int:
	var current: int = get_max_spare()
	var grown: int = maxi(current - _max_spare_seen, 0)
	_max_spare_seen = current
	return grown


## Seconds of a magazine reload: the data's reload_time divided by the run's handling speed.
func get_reload_time() -> float:
	return data.reload_time / _handling_scale()


## Seconds per shell of a shell-by-shell reload: the data's shell_load_time divided by the run's handling speed.
func get_shell_load_time() -> float:
	return data.shell_load_time / _handling_scale()


## Fills the magazine and the spare to the max (the slot machine's upgrade of a carried gun). Cancels a reload.
func refill() -> void:
	_reloading = false
	magazine = get_magazine_size()
	spare = 0 if data.infinite_spare else get_max_spare()
	ammo_changed.emit(magazine, get_spare_display())


func _physics_process(delta: float) -> void:
	if player_time == null:
		player_time = PlayerTime.find_for(self)
	if player_time != null:
		delta = player_time.scale_delta(delta)
	# The overshoot past zero is kept (negative cooldown) so the fire rate is exact; set in try_fire.
	_cooldown -= delta
	_last_delta = delta
	if _cooldown < -_last_delta:
		_cooldown = -_last_delta
	if _reloading:
		_reload_left -= delta
		if is_shell_reload():
			while _reloading and _reload_left <= 0.0:
				_load_shell()
		elif _reload_left <= 0.0:
			_finish_reload()


## True when this gun reloads shell by shell.
func is_shell_reload() -> bool:
	return data != null and data.shell_load_time > 0.0


## True while a reload is in progress.
func is_reloading() -> bool:
	return _reloading


## Player-time seconds until the next shot is allowed (0.0 when ready).
func get_cooldown_left() -> float:
	return maxf(_cooldown, 0.0)


## Player-time seconds until the running reload finishes (0.0 when not reloading).
func get_reload_left() -> float:
	if not _reloading:
		return 0.0
	if is_shell_reload():
		return maxf(_reload_left, 0.0) + float(_shells_total - _shells_loaded - 1) * get_shell_load_time()
	return maxf(_reload_left, 0.0)


## Reload progress 0-1 (0 = just started); -1 when not reloading. Read by the audio for reload sound points.
func get_reload_progress() -> float:
	if not _reloading:
		return -1.0
	if is_shell_reload():
		var total: float = float(maxi(_shells_total, 1)) * get_shell_load_time()
		return clampf(1.0 - get_reload_left() / total, 0.0, 1.0)
	return clampf(1.0 - _reload_left / maxf(get_reload_time(), 0.001), 0.0, 1.0)


## Spare ammo for display; -1 means infinite.
func get_spare_display() -> int:
	return -1 if data.infinite_spare else spare


## Fires from the camera. Returns true if a shot was fired. An empty gun starts a reload instead.
func try_fire(camera: Camera3D, exclude: Array[RID]) -> bool:
	if _cooldown > 0.0:
		return false
	if _reloading:
		# A shot interrupts a shell reload once a shell is in (Unity); a magazine reload cannot be interrupted.
		if not is_shell_reload() or magazine <= 0:
			return false
		_reloading = false
	if magazine <= 0:
		start_reload()
		if not _reloading:
			# Nothing to reload with: dry click, rate limited by the fire rate.
			_cooldown = 1.0 / data.fire_rate
			dry_fired.emit()
		return false
	magazine -= 1
	# Keep at most one tick of leftover so the rate is exact but never banks an extra shot.
	_cooldown = 1.0 / data.fire_rate + maxf(_cooldown, -_last_delta)
	if data.projectile != null:
		for i: int in data.pellets:
			_launch_grenade(camera)
	else:
		_fire_bullets(camera, exclude)
	shot_fired.emit()
	ammo_changed.emit(magazine, get_spare_display())
	if magazine <= 0:
		start_reload()
	return true


## Starts a reload if the magazine is not full and spare ammo is available.
func start_reload() -> void:
	if _reloading or magazine >= get_magazine_size():
		return
	if not data.infinite_spare and spare <= 0:
		return
	_reloading = true
	if is_shell_reload():
		var needed: int = get_magazine_size() - magazine
		_shells_total = needed if data.infinite_spare else mini(needed, spare)
		_shells_loaded = 0
		_reload_left = get_shell_load_time()
	else:
		_reload_left = get_reload_time()


## Cancels an in-progress reload (used when switching away).
func cancel_reload() -> void:
	_reloading = false


## Adds spare ammo (no effect on infinite-ammo guns). Returns the amount actually added.
func add_spare_ammo(amount: int) -> int:
	if data.infinite_spare or amount <= 0:
		return 0
	var added: int = mini(amount, get_max_spare() - spare)
	if added <= 0:
		return 0
	spare += added
	ammo_changed.emit(magazine, spare)
	return added


func _load_shell() -> void:
	magazine += 1
	if not data.infinite_spare:
		spare -= 1
	_shells_loaded += 1
	shell_loaded.emit()
	ammo_changed.emit(magazine, get_spare_display())
	if magazine >= get_magazine_size() or (not data.infinite_spare and spare <= 0):
		_reloading = false
		reloaded.emit()
	else:
		_reload_left += get_shell_load_time()


func _finish_reload() -> void:
	_reloading = false
	var needed: int = get_magazine_size() - magazine
	var taken: int = needed if data.infinite_spare else mini(needed, spare)
	magazine += taken
	if not data.infinite_spare:
		spare -= taken
	reloaded.emit()
	ammo_changed.emit(magazine, get_spare_display())


## The aimed direction of one bullet or grenade: the camera's forward, turned by the aim tremor and scattered in the
## spread cone (both from the heart rate, set by the player each frame).
func _shot_direction(basis: Basis) -> Vector3:
	if tremor_degrees != Vector2.ZERO:
		basis = basis * Basis.from_euler(Vector3(deg_to_rad(tremor_degrees.y), deg_to_rad(tremor_degrees.x), 0.0))
	var direction: Vector3 = -basis.z
	if data.spread_degrees > 0.0:
		var spread: float = deg_to_rad(data.spread_degrees * spread_multiplier)
		var angle: float = _rng.randf() * TAU
		var radius: float = sqrt(_rng.randf()) * spread
		direction = (basis * Vector3(cos(angle) * sin(radius), sin(angle) * sin(radius), -cos(radius))).normalized()
	return direction


## Launches one grenade along the aimed direction from GrenadeData.spawn_offset (camera space). The grenade carries
## this gun's damage, pushback and blast scale at launch, relays its blast through the WeaponHolder, and outlives this
## gun (it is added to the holder's grenade parent, not under the gun). Piercing does not apply to grenades.
func _launch_grenade(camera: Camera3D) -> void:
	var g: GrenadeData = data.projectile
	if g.grenade_scene == null:
		push_warning("Gun %s: its GrenadeData has no grenade_scene." % data.gun_id)
		return
	var grenade: Grenade = g.grenade_scene.instantiate() as Grenade
	if grenade == null:
		push_warning("Gun %s: grenade_scene's root is not a Grenade." % data.gun_id)
		return
	var holder: WeaponHolder = get_parent() as WeaponHolder
	var shooter: CollisionObject3D = holder.exclude_body if holder != null else null
	var tint: Color = Color(0.0, 0.0, 0.0, 0.0)
	if is_overdosed() and holder != null and holder.slots_data != null and holder.slots_data.overdose_feel != null:
		tint = holder.slots_data.overdose_feel.color
	grenade.setup(g, get_damage(), data.pushback, get_blast_radius_scale(), holder, data, shooter, tint)
	# Story 049: online, a client's grenade is drawn only (its prediction; the host's copy is the one that explodes).
	if holder != null and holder.predict_grenades:
		grenade.drawn = true
	var parent: Node = holder.get_grenade_parent() if holder != null else null
	if parent == null:
		parent = camera.get_tree().current_scene if camera.get_tree().current_scene != null else camera.get_tree().root
	parent.add_child(grenade)
	var direction: Vector3 = _shot_direction(camera.global_transform.basis)
	var from: Vector3 = camera.global_transform * g.spawn_offset
	var velocity: Vector3 = direction * g.launch_speed
	# Story 049: ShotSync hears of the launch before it leaves the muzzle (a blast at the muzzle is seen too).
	if holder != null and holder.grenade_observer.is_valid():
		holder.grenade_observer.call(grenade, from, velocity, camera.global_position)
	grenade.launch(from, velocity, camera.global_position)
	grenade_launched.emit(grenade)


## Fires one bullet per pellet from the camera along the crosshair line (story 042). The shot's rules are taken at the
## pull (damage, pierce, pushback, mask, excludes, and the Overdose tint); Bullets resolves each hit when it lands and
## the WeaponHolder relays it. The streaks start at the muzzle as the player sees it (WeaponHolder.get_muzzle_point).
func _fire_bullets(camera: Camera3D, exclude: Array[RID]) -> void:
	var holder: WeaponHolder = get_parent() as WeaponHolder
	var shot: Bullets.Shot = Bullets.Shot.new()
	shot.rules = Bullets.Rules.PLAYER
	shot.damage = get_damage()
	shot.pushback = data.pushback
	shot.pierce_count = pierce_count
	shot.pierce_damage_multiplier = pierce_damage_multiplier
	shot.collision_mask = bullet_mask()
	shot.exclude = exclude.duplicate()
	shot.speed = data.bullet_speed
	shot.max_range = data.max_range
	shot.color = data.bullet_color
	shot.width = data.bullet_width
	shot.overdosed = is_overdosed()
	if shot.overdosed and holder != null and holder.slots_data != null and holder.slots_data.overdose_feel != null:
		shot.color = holder.slots_data.overdose_feel.color
	shot.gun = self
	shot.gun_data = data
	shot.holder = holder
	shot.shot_id = holder.new_shot_id() if holder != null else 0
	var directions: Array[Vector3] = []
	for i: int in data.pellets:
		directions.append(_shot_direction(camera.global_transform.basis))
	var origin: Vector3 = camera.global_position
	var muzzle: Vector3 = holder.get_muzzle_point(data) if holder != null else origin
	Bullets.find_or_create(self).fire(shot, origin, directions, muzzle)


## The collision mask of a player bullet's sweep: everything but the interact and barrier layers (story 049: the host
## sweeps a teammate's requested shot with the same mask).
static func bullet_mask() -> int:
	return 0xFFFFFFFF & ~BuyStation.LAYER_INTERACT & ~LevelBase.LAYER_PEOPLE_BARRIER & ~LevelBase.LAYER_PLAYER_BARRIER \
			& ~LevelBase.LAYER_TEAMMATE_BODY


func _handling_scale() -> float:
	return maxf(RunUpgrades.apply_to(self, STAT_HANDLING_SPEED, 1.0), 0.01)


## Rounds up, keeping an exact product exact (30 x 1.5 is 45, not 46).
func _round_up(value: float) -> int:
	return ceili(value - round_epsilon)
