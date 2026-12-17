class_name EnemyBase
extends CharacterBody3D
## Shared enemy body: placeholder capsule, navigation, take_hit, knockback, death and drops.
## Subclasses (MeleeEnemy, RangedEnemy, BossEnemy) implement _think().
## Story 043: a fall net. A body more than data.fall_rescue_depth below its level's lowest floor (LevelBase) has fallen
## out of the level: a living enemy is put back on the navigation mesh nearest its spawn, a dead body is removed.
## Story 037: an enemy runs on its zone's time. Once per physics frame it asks TimeZones for the time scale at its
## position and scales its own delta by it (movement, turning, aim, fire rate, reload, swings, timers, the dead body
## and its fade), and hands it to its EnemyVisual (animations). Its velocity stays in its own time units: move_and_slide
## gets velocity x scale and the velocity is divided back after, so crossing a zone's edge changes only how fast it
## moves, never its velocity (no snap).

signal damaged(amount: float, health_left: float)
signal died(enemy: EnemyBase)
## Emitted for every bullet fired, at the trigger pull (story 042: the bullet lands later, so there is no hit result).
signal shot_fired()
## Story 048 part B: on the host, a melee swing landed on a teammate's body (a RemotePlayer, which has no take_hit).
## EnemySync sends it to that player's machine, where their own player takes it. direction is flat; origin is this enemy.
signal hit_teammate(target: Node3D, damage: float, direction: Vector3, origin: Vector3)

const LAYER_WORLD: int = 1
const LAYER_ENEMY: int = 2
const FLASH_SECONDS: float = 0.12
const VISUAL_SCENE: PackedScene = preload("res://src/ai/enemy_visual.tscn")
## Push and detour numbers used when EnemyData.push is not set.
const DEFAULT_PUSH: EnemyPushData = preload("res://assets/data/enemies/enemy_push.tres")
## Seconds after a blast throws a body before landing is checked (it starts on the floor).
const AIR_GRACE_SECONDS: float = 0.1
## Story 048 part B: targeting numbers (re-check interval, re-pick delays, reach tolerance, switch margin, chest height).
const COOP_DEFAULT: CoopScalingData = preload("res://assets/data/net/coop_scaling.tres")
## Golden-ratio step that spreads successive enemies' re-check phases evenly over the interval (not a tuning value).
const STAGGER_STEP: float = 0.6180339887

## Dead bodies still lying around, oldest first (capped by EnemyVisualData.live_corpse_cap).
static var _corpses: Array[EnemyBase] = []

@export var data: EnemyData
@export var drop_data: DropData
## Print AI state transitions (debug).
@export var log_transitions: bool = false
## Set before add_child (the spawner does this from the wave scaling).
var health_multiplier: float = 1.0
var speed_multiplier: float = 1.0
var damage_multiplier: float = 1.0
## Drop rolls come from this generator; tests may seed or replace it.
var drop_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Gun/shot spread noise.
var aim_rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _health: float = 1.0
var _max_health: float = 1.0
var _dead: bool = false
var _state: StringName = &"idle"
var _knockback: Vector3 = Vector3.ZERO
var _desired_velocity: Vector3 = Vector3.ZERO
## Story 048: what this enemy aims at, chases and swings at. Picked by _choose_target(), the one place a target is
## chosen (on the host and in solo; a client's puppet has none).
var _target: Node3D
var _agent: NavigationAgent3D
var _repath_timer: float = 0.0
var _material: StandardMaterial3D
var _flash: float = 0.0
var _dying_left: float = 0.0
## A killed body thrown by a blast is in the air (story 035); _air_grace keeps the floor check off just after the throw.
var _airborne: bool = false
var _air_grace: float = 0.0

var _push: EnemyPushData
var _stuck_time: float = 0.0
var _window_time: float = 0.0
var _window_dist: float = 0.0
var _window_blocked: bool = false
var _wall_normal: Vector3 = Vector3.ZERO
var _detour_left: float = 0.0
var _detour_point: Vector3 = Vector3.ZERO
var _detour_points: Array[Vector3] = []
var _detour_index: int = 0
var _detour_attempt: int = 0
var _last_nav_target: Vector3 = Vector3.ZERO
var _last_pushed_prop: PushableProp
var _blocking_prop: PushableProp
var _blocking_age: float = 999.0
var _blocking_normal: Vector3 = Vector3.ZERO
var _detour_prop: PushableProp
## Exit of the navigation link being crossed (valid while _link_left > 0), and seconds left to cross it.
var _link_exit: Vector3 = Vector3.ZERO
var _link_left: float = 0.0
## Velocity the AI asked for this frame, before the push limit (used by the stuck check).
var _wanted_velocity: Vector3 = Vector3.ZERO
## Props this enemy is pushing (kept while its body stays within push_keep_gap of them).
var _push_contacts: Array[PushableProp] = []
var _pushing_now: bool = false

var _body_root: Node3D
var _visual: EnemyVisual
var _collision: CollisionShape3D
## Height of the standing collision capsule (data.body_height x body_scale); _fit_doorway() cuts it while in a doorway.
var _full_height: float = 0.0
var _last_hit_direction: Vector3 = Vector3.ZERO
var _corpse_age: float = 0.0
var _corpse_fading: bool = false
var _shot_player: AudioStreamPlayer3D
var _shot_sounds_played: int = 0

## Debug/capture only: skips the AI step so the enemy stands where it was spawned.
var debug_freeze_ai: bool = false

## Story 037: time scale at this body's position, latched once per physics frame (1.0 outside every zone).
var _time_scale: float = 1.0
var _time_zones: TimeZones

## Story 043: world y below which this body has fallen out of its level (the level's lowest floor minus
## data.fall_rescue_depth). INF until the first physics frame (which sets the net up), -INF when there is no level.
var _fall_limit_y: float = INF
var _fall_ready: bool = false
## Where the body stood on its first physics frame in the tree: the spawner sets global_position after add_child.
var _spawn_position: Vector3 = Vector3.ZERO
var _fall_level: LevelBase
var _fall_rescues: int = 0

## Story 048: true for a client's copy of a host enemy (make_puppet): EnemySync moves it; no _think, no navigation.
var _puppet: bool = false
## Story 048 part B: targeting numbers; tests may hand in their own.
var coop_scaling: CoopScalingData = COOP_DEFAULT
## Enemies that have started targeting so far; gives each its re-check phase.
static var _stagger_counter: int = 0
## Seconds to this enemy's next re-check (-1 before its first frame). Can go below 0 while a re-check is deferred.
var _retarget_left: float = -1.0
## This enemy's phase (0-1): where its re-checks and its lost-target re-pick fall in their windows.
var _target_phase: float = 0.0
## True while _target holds a chosen player (tracked apart from _target, which may point at a freed node).
var _has_target: bool = false
## True from losing a target until the next one is chosen (so that pick counts as a switch for _on_target_changed).
var _target_lost: bool = false
var _target_checks: int = 0
var _target_switches: int = 0
var _roster: PlayerRoster
var _path_query: NavigationPathQueryParameters3D
var _path_result: NavigationPathQueryResult3D
## Story 048: _think() calls so far (probes check that a client's puppets never think).
var _think_calls: int = 0
## Story 048: the walking speed handed to the visual on the last physics frame (EnemySync sends it).
var _loco_speed: float = 0.0


func _ready() -> void:
	collision_layer = LAYER_ENEMY
	# Enemies collide with the world and each other so spawn groups spread out.
	# Story 039: the balcony walls stop a living enemy where a railing is gone (a corpse may still go over).
	collision_mask = LAYER_WORLD | LAYER_ENEMY | LevelBase.LAYER_PEOPLE_BARRIER
	if data == null:
		push_error("EnemyBase %s has no EnemyData" % name)
		set_physics_process(false)
		return
	add_to_group(&"enemies")
	floor_max_angle = deg_to_rad(data.floor_max_angle_degrees)
	_push = data.push if data.push != null else DEFAULT_PUSH
	_max_health = data.health * health_multiplier
	_health = _max_health
	drop_rng.randomize()
	aim_rng.randomize()
	_build_body()
	_build_shot_sound()
	if _puppet:
		# Story 048: a client's copy of a host enemy: no navigation agent, collides with nothing itself, hidden and
		# not hittable until EnemySync draws it (puppet_show).
		collision_mask = 0
		collision_layer = 0
		visible = false
		return
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.5
	_agent.target_desired_distance = 0.4
	_agent.path_height_offset = data.nav_path_height_offset
	_agent.radius = data.body_radius * data.body_scale
	add_child(_agent)
	_agent.link_reached.connect(_on_link_reached)


func _physics_process(engine_delta: float) -> void:
	if _puppet:
		_puppet_physics(engine_delta)
		return
	# Story 043: one comparison per frame (also true on the first frame, which sets the fall net up).
	if global_position.y < _fall_limit_y and _check_fall():
		return
	# Story 037: this enemy's own time step (its zone's scale x the engine step).
	var delta: float = engine_delta * _latch_time_scale()
	if _dead:
		_slide_dead_body(delta)
		return
	_update_target(engine_delta)
	_desired_velocity = Vector3.ZERO
	if not debug_freeze_ai:
		_think_calls += 1
		_think(delta)
	_wanted_velocity = _desired_velocity
	_fit_doorway()
	_drive_push_contacts(delta)
	_knockback *= exp(-data.knockback_decay * delta)
	var horizontal: Vector3 = _desired_velocity + _knockback
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	var before: Vector3 = global_position
	_move_scaled()
	_push_props(delta)
	_update_stuck(delta, before)
	_loco_speed = 0.0 if debug_freeze_ai else Vector2(velocity.x - _knockback.x, velocity.z - _knockback.z).length()
	if _visual != null and not debug_freeze_ai:
		_visual.update_locomotion(_loco_speed)
	if _visual != null:
		_visual.set_push_lean(_push.push_lean_degrees if _pushing_now else 0.0, _push.push_lean_blend_seconds)
	if _visual != null and _target != null and is_instance_valid(_target):
		_visual.set_aim_point(_player_chest(), _is_aiming())
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		if _visual != null:
			_visual.set_flash(_flash / FLASH_SECONDS)
		else:
			_material.albedo_color = data.body_color.lerp(Color(1, 1, 1), _flash / FLASH_SECONDS * 0.7)


## Pushes a killed body: horizontal velocity along the shot (decays, capped). Ignored while alive, and while a blast
## has the body in the air (launch_corpse owns that motion).
func apply_death_push(push_velocity: Vector3) -> void:
	if _puppet or not _dead or data == null or _airborne:
		return
	var flat: Vector3 = Vector3(push_velocity.x, 0.0, push_velocity.z)
	_knockback += flat
	if _knockback.length() > data.max_knockback_speed * 2.0:
		_knockback = _knockback.normalized() * data.max_knockback_speed * 2.0
	if _visual != null:
		_dying_left = maxf(_dying_left, data.death_slide_seconds)


## Throws a body a grenade blast just killed (story 035): `launch_velocity` m/s, its upward part kept (unlike
## apply_death_push), scaled by data.blast_launch_scale. The body flies with gravity, tumbles `turns` times, lands
## and lies as a normal corpse. Ignored while alive, for a scale of 0 (too heavy to fly) and with no upward speed.
func launch_corpse(launch_velocity: Vector3, turns: float) -> void:
	if _puppet or not _dead or data == null or data.blast_launch_scale <= 0.0:
		return
	var throw: Vector3 = launch_velocity * data.blast_launch_scale
	if throw.y <= 0.0:
		return
	_knockback = Vector3(throw.x, 0.0, throw.z)
	velocity = Vector3(throw.x, throw.y, throw.z)
	_airborne = true
	_air_grace = AIR_GRACE_SECONDS
	_dying_left = maxf(_dying_left, data.death_slide_seconds)
	set_physics_process(true)
	if _visual != null:
		var fall: Vector3 = _knockback.normalized() if _knockback.length() > 0.001 else global_basis.z
		var flight: float = 2.0 * throw.y / maxf(get_gravity().length(), 0.1)
		_visual.play_launch(fall, flight, turns, data.body_height * data.body_scale * 0.5)


## True while a blast has this killed body in the air.
func is_airborne() -> bool:
	return _airborne


## A shot into a dead body: pushes it (a fraction of the kill push). Does nothing while alive.
func corpse_hit(direction: Vector3, strength: float) -> void:
	if _puppet or not _dead or _visual == null:
		return
	apply_death_push(direction.normalized() * strength * data.visual.corpse_hit_push_scale)


func _slide_dead_body(delta: float) -> void:
	if _airborne:
		_fly_dead_body(delta)
	elif _dying_left > 0.0:
		_dying_left -= delta
		_knockback *= exp(-data.knockback_decay * delta)
		velocity.x = _knockback.x
		velocity.z = _knockback.z
		if not is_on_floor():
			velocity += get_gravity() * delta
		else:
			velocity.y = 0.0
		_move_scaled()
		if _dying_left <= 0.0 and _visual == null:
			queue_free()
	if _visual != null:
		_corpse_step(delta)


## A thrown body in the air: gravity, a light air drag, and the world only (corpses collide with nothing else). On
## landing it slides the rest of the way like any killed body.
func _fly_dead_body(delta: float) -> void:
	_air_grace = maxf(_air_grace - delta, 0.0)
	_knockback *= exp(-data.air_drag * delta)
	velocity.x = _knockback.x
	velocity.z = _knockback.z
	velocity += get_gravity() * delta
	_move_scaled()
	if _air_grace <= 0.0 and is_on_floor():
		_airborne = false
		velocity.y = 0.0
		_dying_left = maxf(_dying_left, data.death_slide_seconds)


## Corpse timeline: lingers corpse_linger, fades corpse_fade, then is removed.
func _corpse_step(delta: float) -> void:
	_corpse_age += delta
	var look: EnemyVisualData = data.visual
	if not _corpse_fading and _corpse_age >= look.corpse_linger:
		_corpse_fading = true
		_visual.fade_out(look.corpse_fade)
	if _corpse_age >= look.corpse_linger + look.corpse_fade:
		queue_free()


func _exit_tree() -> void:
	_corpses.erase(self)


## Story 043: where this enemy stood on its first physics frame in the tree (its spawn position).
func get_spawn_position() -> Vector3:
	return _spawn_position


## Story 043: world y below which this body counts as fallen out of its level (the level's lowest floor minus
## data.fall_rescue_depth). INF before the first physics frame, -INF when there is no limit (no level was found).
func get_fall_limit_y() -> float:
	return _fall_limit_y


## Story 043: times this enemy was put back on the navigation mesh after falling out of the level.
func get_fall_rescue_count() -> int:
	return _fall_rescues


## Story 043: puts this living enemy back on the navigation mesh at the reachable point nearest its spawn
## (NavigationServer3D.map_get_closest_point), still: velocity, knockback and the AI's wanted velocity zeroed and the
## stuck, detour, push and navigation-link state reset, so it walks on as from a fresh spawn. Health, armour, groups and
## signals are untouched (the same node, counted once by its wave). Logs a warning. The physics step calls it when the
## body is below get_fall_limit_y(); probes may call it directly. Does nothing to a dead body, nor to a puppet (story
## 048: the host rescues its own enemy and the puppet follows the stream).
func rescue_from_fall() -> void:
	if _puppet or _dead:
		return
	var fell_at: Vector3 = global_position
	var back: Vector3 = _spawn_position
	var map: RID = _agent.get_navigation_map() if _agent != null else RID()
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0:
		# The baked mesh rests on the floor's surface (a few cm up to a cell height above it), so its nearest point is
		# a spot the body settles down onto, never one inside the floor: no lift is needed.
		back = NavigationServer3D.map_get_closest_point(map, _spawn_position)
	global_position = back
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	_desired_velocity = Vector3.ZERO
	_wanted_velocity = Vector3.ZERO
	_reset_motion_state()
	_fall_rescues += 1
	push_warning("EnemyBase %s fell out of the level at %s (below y %.2f); put back on the navigation mesh at %s, nearest its spawn %s" % [
		name, fell_at, _fall_limit_y, back, _spawn_position])


## Runs when the body is below _fall_limit_y. The first call (first physics frame, the limit still INF) records the spawn
## position and sets the limit from the level. After that a living enemy is put back (rescue_from_fall) and a dead body
## is removed. Returns true when the physics step should end here.
func _check_fall() -> bool:
	if not _fall_ready:
		_setup_fall_net()
		return false
	if not is_instance_valid(_fall_level) or not _fall_level.is_inside_tree() or _fall_level.is_queued_for_deletion():
		# The level is gone (a level change frees it): nothing to measure against, so no net.
		_fall_limit_y = -INF
		return false
	if _dead:
		# The wave counted the death on `died`; _exit_tree takes the body off the corpse list.
		push_warning("EnemyBase %s: dead body fell out of the level at %s (below y %.2f); removed" % [
			name, global_position, _fall_limit_y])
		set_physics_process(false)
		queue_free()
		return true
	rescue_from_fall()
	return true


func _setup_fall_net() -> void:
	_fall_ready = true
	_spawn_position = global_position
	var map: RID = _agent.get_navigation_map() if _agent != null else RID()
	_fall_level = LevelBase.find_current(get_tree(), map)
	var lowest: float = _fall_level.get_lowest_floor_y() if _fall_level != null else -INF
	_fall_limit_y = lowest - data.fall_rescue_depth if is_finite(lowest) else -INF


## Clears the stuck, detour, push and navigation-link state; the next AI step asks for a new path.
func _reset_motion_state() -> void:
	_link_left = 0.0
	_link_exit = Vector3.ZERO
	_end_detour(false)
	_detour_points.clear()
	_detour_index = 0
	_detour_attempt = 0
	_detour_prop = null
	_window_time = 0.0
	_window_dist = 0.0
	_window_blocked = false
	_wall_normal = Vector3.ZERO
	_blocking_prop = null
	_blocking_normal = Vector3.ZERO
	_push_contacts.clear()
	_pushing_now = false


## Time scale this enemy runs at (its zone's, latched this physics frame; 1.0 outside every zone). Story 037.
func get_time_scale() -> float:
	return _time_scale


## Asks TimeZones for the scale at this body's centre, keeps it for the frame and hands it to the visual.
func _latch_time_scale() -> float:
	if _time_zones == null or not is_instance_valid(_time_zones):
		_time_zones = TimeZones.find_for(self)
	# The body's centre (the collision capsule's middle, standing or lying), as the brief defines "in the zone".
	var center: Vector3 = _collision.global_position if _collision != null else global_position
	_time_scale = 1.0 if _time_zones == null else _time_zones.time_scale_at(center)
	if _visual != null:
		_visual.set_time_scale(_time_scale)
	return _time_scale


## move_and_slide on this enemy's time: the move uses velocity x the time scale, then the velocity (changed by the
## slide) is divided back, so it stays in the enemy's own time units and never compounds between frames.
func _move_scaled() -> void:
	var m: float = maxf(_time_scale, TimeZones.MIN_SCALE)
	velocity *= m
	move_and_slide()
	velocity /= m


## Number of dead bodies currently kept (for probes).
static func get_live_corpse_count() -> int:
	var live: Array[EnemyBase] = []
	for body: EnemyBase in _corpses:
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			live.append(body)
	_corpses = live
	return _corpses.size()


## The rigged visual, or null for the capsule fallback.
func get_visual() -> EnemyVisual:
	return _visual


## Shot sounds started so far (one per trigger pull or fired shot; for probes).
func get_shot_sound_count() -> int:
	return _shot_sounds_played


## The positional shot-sound player built from data.gun, or null when the enemy has no shot sound.
func get_shot_player() -> AudioStreamPlayer3D:
	return _shot_player


## Seconds the body has been dead (0 while alive).
func get_corpse_age() -> float:
	return _corpse_age


## World position of the gun muzzle (the eyes when there is no prop).
func get_muzzle_position() -> Vector3:
	if _visual != null and _visual.has_muzzle():
		return _visual.get_muzzle_position()
	return _eye_position()


## Attack clip this enemy's visual should use; ranged kinds override with their gun's clip.
func _get_attack_clip() -> StringName:
	return &""


## Seconds this enemy has wanted to move but made no real progress against a prop.
func get_stuck_time() -> float:
	return _stuck_time


## True while walking to a detour point around a pinned prop.
func is_detouring() -> bool:
	return _detour_left > 0.0


## The current (or last) detour point.
func get_detour_point() -> Vector3:
	return _detour_point


## The prop this enemy pushed last (null if none or freed).
func get_last_pushed_prop() -> PushableProp:
	return _last_pushed_prop if is_instance_valid(_last_pushed_prop) else null


## Before the move: keeps pushing every prop this enemy is in contact with (body within push_keep_gap of
## its footprint) toward push_speed_factor x the wanted speed along the contact normal, at the contact point,
## then limits this enemy's own speed along that normal to the contact's speed plus a small closing speed,
## so it leans into the prop and walks at its pace instead of slamming into it and stopping (no stop-go).
func _drive_push_contacts(delta: float) -> void:
	_pushing_now = false
	var wanted: Vector3 = Vector3(_desired_velocity.x, 0.0, _desired_velocity.z)
	var radius: float = (_collision.shape as CapsuleShape3D).radius if _collision != null and _collision.shape is CapsuleShape3D 		else data.body_radius * data.body_scale
	var kept: Array[PushableProp] = []
	for prop: PushableProp in _push_contacts:
		if not is_instance_valid(prop):
			continue
		var point: Vector3 = prop.closest_footprint_point(global_position)
		var offset: Vector3 = Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
		var distance: float = offset.length()
		if distance < 0.0001:
			continue
		var gap: float = distance - radius
		var n: Vector3 = offset / distance
		var along: float = wanted.dot(n)
		if gap > _push.push_keep_gap or along < maxf(_push.min_push_speed, wanted.length() * _push.push_hold_alignment):
			continue
		kept.append(prop)
		prop.apply_push(point, n, along * _push.push_speed_factor, _push_force() * delta, self)
		_last_pushed_prop = prop
		_pushing_now = true
		var closing: float = clampf((gap - _push.push_hold_gap) * _push.push_close_gain, -_push.push_close_speed, _push.push_close_speed)
		var allowed: float = maxf(prop.get_point_velocity(point).dot(n), 0.0) + closing
		if along > allowed:
			_desired_velocity -= n * (along - allowed)
			wanted = Vector3(_desired_velocity.x, 0.0, _desired_velocity.z)
	_push_contacts = kept


## After the move: records the props this frame's slide touched (normal, contact point in prop space) and
## gives each newly touched prop the first-contact shove (a share of this enemy's momentum along the normal).
func _push_props(delta: float) -> void:
	_blocking_age += delta
	var seen: Array[PushableProp] = []
	var wanted: Vector3 = Vector3(_wanted_velocity.x, 0.0, _wanted_velocity.z)
	for i: int in get_slide_collision_count():
		var hit: KinematicCollision3D = get_slide_collision(i)
		var prop: PushableProp = hit.get_collider() as PushableProp
		if prop == null:
			var flat_normal: Vector3 = Vector3(hit.get_normal().x, 0.0, hit.get_normal().z)
			if flat_normal.length_squared() > 0.01:
				_wall_normal = flat_normal.normalized()
		if prop == null or seen.has(prop):
			continue
		seen.append(prop)
		var dir: Vector3 = -hit.get_normal()
		dir.y = 0.0
		if dir.length_squared() < 0.000001:
			continue
		dir = dir.normalized()
		# Any contact counts as "the blocker" (also a slanted one); contacts while walking a detour do not.
		if _detour_left <= 0.0:
			_blocking_prop = prop
			_blocking_age = 0.0
			_blocking_normal = _face_normal(prop, -dir)
		var along: float = wanted.dot(dir)
		if along < maxf(_push.min_push_speed, wanted.length() * _push.push_min_alignment):
			continue
		if _push_contacts.has(prop):
			continue
		if prop.can_knock():
			var share: float = _push.knock_enemy_speed_share * (_push.boss_push_factor if data.kind == EnemyData.Kind.BOSS else 1.0)
			if prop.knock(hit.get_position(), dir, prop.data.knock_speed + share * along, self):
				_last_pushed_prop = prop
				continue
		_push_contacts.append(prop)
		# First touch: the shove. Momentum along the normal (enemy minus contact speed) x impact_fraction.
		var closing: float = along - prop.get_point_velocity(hit.get_position()).dot(dir)
		if closing > 0.0:
			prop.apply_push(hit.get_position(), dir, along * _push.push_speed_factor,
				_push_mass() * closing * _push.impact_fraction, self)
		_last_pushed_prop = prop


func _push_force() -> float:
	return _push.push_force * (_push.boss_push_factor if data.kind == EnemyData.Kind.BOSS else 1.0)


func _push_mass() -> float:
	return _push.body_mass * (_push.boss_push_factor if data.kind == EnemyData.Kind.BOSS else 1.0)


## Tracks real progress; blocked by a prop for stuck_seconds -> walk around it by a two-waypoint detour.
func _update_stuck(delta: float, before: Vector3) -> void:
	if _link_left > 0.0:
		# Crossing a navigation link (escalator): never stuck, never a detour.
		_stuck_time = 0.0
		_window_time = 0.0
		_window_dist = 0.0
		_window_blocked = false
		return
	var moved: Vector2 = Vector2(global_position.x - before.x, global_position.z - before.z)
	var progress: float = moved.length() / maxf(delta, 0.0001)
	var wants: bool = Vector2(_wanted_velocity.x, _wanted_velocity.z).length() >= _push.wants_move_speed
	# Verdict over a window of stuck_window_seconds (average speed), so creeping or jittering counts as blocked.
	_window_time += delta
	_window_dist += progress * delta
	if not wants:
		_window_time = 0.0
		_window_dist = 0.0
		_window_blocked = false
	elif _window_time >= _push.stuck_window_seconds:
		_window_blocked = _window_dist / _window_time < _push.stuck_min_progress
		_window_time = 0.0
		_window_dist = 0.0
	var blocked_now: bool = wants and _window_blocked
	if _detour_left > 0.0:
		_detour_left -= delta
		if _flat_distance_to(_detour_point) < _push.detour_arrive_distance:
			_detour_index += 1
			_stuck_time = 0.0
			_repath_timer = 0.0
			if _detour_index >= _detour_points.size():
				_end_detour(true)
			else:
				_detour_point = _detour_points[_detour_index]
			return
		_stuck_time = _stuck_time + delta if blocked_now else 0.0
		if _detour_left <= 0.0 or _stuck_time >= _push.stuck_seconds:
			_fail_detour()
		return
	_stuck_time = _stuck_time + delta if blocked_now else 0.0
	if _stuck_time >= _push.stuck_seconds:
		if _blocking_age <= _push.blocker_memory_seconds and is_instance_valid(_blocking_prop):
			_begin_detour(_blocking_prop)
		else:
			_begin_detour_near_prop()


## Stuck without a recent prop contact (wedged in the gap beside a prop, as the navmesh runs through prop
## spots): detour around the nearest prop within detour_near_prop_range, if any. Stuck against plain
## level geometry with no prop near is left as it was.
func _begin_detour_near_prop() -> void:
	var nearest: PushableProp
	var best: float = INF
	for prop: PushableProp in PushableProp.get_all(get_tree()):
		if not prop.footprint_contains(global_position, _push.detour_near_prop_range):
			continue
		var d: float = prop.global_position.distance_to(global_position)
		if d < best:
			best = d
			nearest = prop
	if nearest == null:
		_begin_backoff()
		return
	_blocking_normal = _face_normal(nearest, global_position - nearest.global_position)
	_begin_detour(nearest)


## Stuck against plain geometry: walks back along the last contact normal, then the normal path is re-asked.
func _begin_backoff() -> void:
	_stuck_time = 0.0
	if _wall_normal.length_squared() < 0.01:
		return
	var raw: Vector3 = global_position + _wall_normal * _push.detour_backoff_distance
	var snapped_point: Vector3 = NavigationServer3D.map_get_closest_point(
		_agent.get_navigation_map(), Vector3(raw.x, global_position.y, raw.z))
	if not _detour_point_valid(snapped_point):
		return
	_detour_prop = null
	_detour_points = [snapped_point]
	_detour_index = 0
	_detour_point = snapped_point
	_detour_left = _push.detour_timeout_seconds
	_repath_timer = 0.0


## Gives the current detour up and starts the next attempt (other side, then a back-off).
func _fail_detour() -> void:
	var prop: PushableProp = _detour_prop
	_end_detour(false)
	if is_instance_valid(prop):
		_detour_attempt += 1
		_begin_detour(prop)


func _end_detour(succeeded: bool) -> void:
	_detour_left = 0.0
	_stuck_time = 0.0
	_repath_timer = 0.0
	if succeeded:
		_detour_attempt = 0


## The prop's own axis (x or z, either sign) closest to the given world normal.
func _face_normal(prop: PushableProp, normal: Vector3) -> Vector3:
	var ax: Vector3 = Vector3(prop.global_basis.x.x, 0.0, prop.global_basis.x.z).normalized()
	var az: Vector3 = Vector3(prop.global_basis.z.x, 0.0, prop.global_basis.z.z).normalized()
	var flat: Vector3 = Vector3(normal.x, 0.0, normal.z)
	if absf(flat.dot(ax)) >= absf(flat.dot(az)):
		return ax if flat.dot(ax) >= 0.0 else -ax
	return az if flat.dot(az) >= 0.0 else -az


## Detour attempt k: 0 = nearer side, 1 = other side, 2 = back off along the contact normal, then repeat.
## A side is two waypoints: past the near corner (sideways, clear of the prop), then past the far corner.
func _begin_detour(prop: PushableProp) -> void:
	_detour_prop = prop
	var n: Vector3 = _blocking_normal
	if n.length_squared() < 0.01:
		n = _face_normal(prop, global_position - prop.global_position)
	var half: Vector2 = prop.get_footprint_extents()
	var n_is_x: bool = absf(n.dot(prop.global_basis.x)) > absf(n.dot(prop.global_basis.z))
	var half_n: float = half.x if n_is_x else half.y
	var half_t: float = half.y if n_is_x else half.x
	var axis: Vector3 = prop.global_basis.z if n_is_x else prop.global_basis.x
	var t: Vector3 = Vector3(axis.x, 0.0, axis.z).normalized()
	var radius: float = data.body_radius * data.body_scale
	var lateral: float = half_t + radius + _push.detour_clearance
	var c: Vector3 = prop.global_position
	var routes: Array[PackedVector3Array] = []
	for side: float in [1.0, -1.0]:
		var route: PackedVector3Array = PackedVector3Array()
		route.append(c + n * (half_n + radius) + t * side * lateral)
		route.append(c - n * (half_n + _push.detour_pass_distance) + t * side * lateral)
		routes.append(route)
	var target: Vector3 = _last_nav_target
	routes.sort_custom(func(a: PackedVector3Array, b: PackedVector3Array) -> bool:
		return a[0].distance_to(global_position) + a[1].distance_to(target) \
			< b[0].distance_to(global_position) + b[1].distance_to(target))
	var back: PackedVector3Array = PackedVector3Array()
	back.append(global_position + n * _push.detour_backoff_distance)
	routes.append(back)
	for k: int in routes.size():
		var route: PackedVector3Array = routes[(_detour_attempt + k) % routes.size()]
		var points: Array[Vector3] = []
		var ok: bool = true
		for raw: Vector3 in route:
			var flat: Vector3 = Vector3(raw.x, global_position.y, raw.z)
			var snapped_point: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), flat)
			if not _detour_point_valid(snapped_point):
				# A route whose first waypoint is fine but whose second is blocked is walked as far as it goes.
				ok = not points.is_empty()
				break
			points.append(snapped_point)
		if not ok:
			continue
		_detour_points = points
		_detour_index = 0
		_detour_point = points[0]
		_detour_left = _push.detour_timeout_seconds
		_stuck_time = 0.0
		_repath_timer = 0.0
		if log_transitions:
			print("%s: detour around %s via %s" % [name, prop.name, points])
		return
	_stuck_time = 0.0


## A detour point must be at about the enemy height and not inside a world body.
func _detour_point_valid(point: Vector3) -> bool:
	# The navmesh floats above the visual floor, so compare against the navmesh height under the enemy.
	var reference: Vector3 = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), global_position)
	if absf(point.y - reference.y) > _push.detour_max_height_error:
		return false
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = Vector3(point.x, global_position.y + _push.detour_clear_height, point.z)
	query.collision_mask = LAYER_WORLD
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


## Hit contract used by the player's guns: direction.length() is the pushback strength.
func take_hit(damage: float, direction: Vector3) -> void:
	# Story 048: a client's puppet is not hit here; the host decides (story 049 sends the hit there).
	if _puppet or _dead or data == null:
		return
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length() > 0.001:
		_knockback += flat.normalized() * direction.length() * data.knockback_scale
		if _knockback.length() > data.max_knockback_speed:
			_knockback = _knockback.normalized() * data.max_knockback_speed
	if flat.length() > 0.001:
		_last_hit_direction = flat.normalized()
	var applied: float = _mitigate_damage(damage)
	_health -= applied
	_flash = FLASH_SECONDS
	damaged.emit(applied, maxf(_health, 0.0))
	if _health <= 0.0:
		_die()
	elif _visual != null:
		_visual.play_stagger()


## Current health.
func get_health() -> float:
	return _health


## Maximum health after wave scaling.
func get_max_health() -> float:
	return _max_health


## True once the enemy has died.
func is_dead() -> bool:
	return _dead


## Current AI state name (&"chase", &"move_to_spot", &"orbit", ...) for probes.
func get_state() -> StringName:
	return _state


## Current knockback velocity (decays over time).
func get_knockback_velocity() -> Vector3:
	return _knockback


## Move speed after wave scaling.
func get_move_speed() -> float:
	return data.move_speed * speed_multiplier


## Damage per hit/bullet after wave scaling.
func get_damage() -> float:
	return data.damage * damage_multiplier


## True when a ray from this enemy's eyes to the player's chest is not blocked by the world.
func has_line_of_fire() -> bool:
	return _has_clear_line(_eye_position())


## Story 040: an enemy taller than a doorway's clearance (the boss, 2.34 m, under 2.15 m lintels) keeps a capsule of
## SpawnDoorData.enemy_clearance while its body is in the doorway zone, so it can walk out; full height once out.
func _fit_doorway() -> void:
	if _collision == null or not (_collision.shape is CapsuleShape3D):
		return
	# Enemies no taller than every doorway's clearance never need the per-frame zone lookup.
	if _full_height <= SpawnDoorway.get_lowest_clearance():
		return
	var shape: CapsuleShape3D = _collision.shape as CapsuleShape3D
	var height: float = minf(_full_height, SpawnDoorway.get_clearance(get_tree(), self))
	height = maxf(height, shape.radius * 2.0)
	if not is_equal_approx(shape.height, height):
		shape.height = height
		_collision.position.y = height * 0.5


## Height of the collision capsule now (shorter than the body while it is cut for a doorway).
func get_collision_height() -> float:
	if _collision != null and _collision.shape is CapsuleShape3D:
		return (_collision.shape as CapsuleShape3D).height
	return 0.0


## True while this enemy's body is in an enemy door's doorway zone (SpawnDoorway, story 040). Ranged enemies and the boss
## do not stop to shoot from a doorway: they walk out first, so none is left behind a door that closes.
func is_in_doorway() -> bool:
	return is_inside_tree() and SpawnDoorway.contains_body(get_tree(), self)


## Eyes / muzzle position in world space.
func get_eye_position() -> Vector3:
	return _eye_position()


## Applies armour or other mitigation; returns the damage that reaches health. Subclasses override.
func _mitigate_damage(damage: float) -> float:
	return damage


## AI step; sets _desired_velocity (horizontal) and _state.
func _think(_delta: float) -> void:
	pass


func _eye_position() -> Vector3:
	return global_position + Vector3.UP * data.eye_height * data.body_scale


## True while the enemy aims its gun at the player (the visual turns the upper body onto the target). Overridden.
func _is_aiming() -> bool:
	return false


func _player_chest() -> Vector3:
	return _target_position() + Vector3.UP * coop_scaling.target_chest_height


func _has_clear_line(from: Vector3) -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, _player_chest(), LAYER_WORLD)
	var excluded: Array[RID] = [get_rid()]
	if _target is CollisionObject3D:
		excluded.append((_target as CollisionObject3D).get_rid())
	query.exclude = excluded
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _flat_distance_to(point: Vector3) -> float:
	var d: Vector3 = point - global_position
	return Vector2(d.x, d.z).length()


## True while crossing a navigation link (escalator): steering straight to its exit, no repathing.
func is_crossing_link() -> bool:
	return _link_left > 0.0


## The agent reached a navigation link: commit to walking to its exit (details["link_exit_position"]).
func _on_link_reached(details: Dictionary) -> void:
	if _dead or not details.has("link_exit_position"):
		return
	_link_exit = details["link_exit_position"] as Vector3
	_link_left = data.link_timeout_seconds
	if log_transitions:
		print("%s: link reached, exit %s" % [name, _link_exit])


## Steers toward target using the navigation agent; falls back to a straight line if no path.
func _nav_velocity(wanted_target: Vector3, speed: float, delta: float) -> Vector3:
	_last_nav_target = wanted_target
	if _link_left > 0.0:
		_link_left -= delta
		var to_exit: Vector3 = _link_exit - global_position
		var flat_exit: Vector3 = Vector3(to_exit.x, 0.0, to_exit.z)
		var arrived: bool = flat_exit.length() < data.link_arrive_distance and absf(to_exit.y) < data.link_arrive_height
		if arrived or _link_left <= 0.0:
			_link_left = 0.0
			_repath_timer = 0.0
		elif flat_exit.length() >= 0.01:
			return flat_exit.normalized() * speed
	var target: Vector3 = _detour_point if _detour_left > 0.0 else wanted_target
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = data.repath_interval
		_agent.target_position = target
	var next: Vector3 = _agent.get_next_path_position()
	var dir: Vector3 = next - global_position
	dir.y = 0.0
	if dir.length() < 0.05 and _flat_distance_to(target) > _agent.target_desired_distance:
		dir = target - global_position
		dir.y = 0.0
	if dir.length() < 0.01:
		return Vector3.ZERO
	return dir.normalized() * speed


## Turns toward a world point at data.turn_rate.
func _face(point: Vector3, delta: float) -> void:
	_face_direction(point - global_position, delta)


## Turns toward a horizontal direction at data.turn_rate.
func _face_direction(direction: Vector3, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), clampf(data.turn_rate * delta, 0.0, 1.0))


## Call after _desired_velocity is set. Walking (wanted speed above face_move_min_speed): faces the walking
## direction, or the point when within player_distance of it (0 = never). Standing: faces the point.
## Knockback is not part of _desired_velocity, so it never turns the body.
func _face_walking(point: Vector3, player_distance: float, delta: float) -> void:
	var flat: Vector3 = Vector3(_desired_velocity.x, 0.0, _desired_velocity.z)
	if flat.length() > data.face_move_min_speed and (player_distance <= 0.0 or _flat_distance_to(point) > player_distance):
		_face_direction(flat, delta)
	else:
		_face(point, delta)


## Fires one bullet at where the player is now (never ahead of them), with random spread. Story 042: the bullet flies;
## it hits the player only if they are still in its path when it arrives.
func _fire_shot(bullet_damage: float, spread_degrees: float, max_range: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var dir: Vector3 = (_player_chest() - _eye_position()).normalized()
	if spread_degrees > 0.0:
		dir = spread_direction(dir, spread_degrees, aim_rng.randf() * TAU, sqrt(aim_rng.randf()))
	_fire_bullet(dir, bullet_damage, max_range)
	_play_shot_sound()


## Rotates dir by an angle off-axis: radius_fraction (0-1) of max_degrees, around the axis at angle_radians.
static func spread_direction(dir: Vector3, max_degrees: float, angle_radians: float, radius_fraction: float) -> Vector3:
	var basis: Basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
	var radius: float = radius_fraction * deg_to_rad(max_degrees)
	return (basis * Vector3(cos(angle_radians) * sin(radius), sin(angle_radians) * sin(radius), -cos(radius))).normalized()


## Fires one bullet (story 042) along dir from the eyes, or from the muzzle when the visual has one, aimed so it crosses
## the eye ray at the player's distance; the attack clip and the muzzle flash play now. The bullet is Bullets' from
## here: it flies at data.gun's bullet speed (BulletLookData's enemy fallback without a gun), sweeps LAYER_WORLD only
## (so it passes through enemies), and calls the player's take_hit(damage, dir, this enemy's position at the pull) only
## if the player is in its path when it arrives. It keeps flying after this enemy dies.
func _fire_bullet(dir: Vector3, bullet_damage: float, max_range: float) -> void:
	var origin: Vector3 = _eye_position()
	var ray_dir: Vector3 = dir
	if _visual != null and _visual.has_muzzle():
		# Shoot from the muzzle, aimed so the bullet crosses the eye ray at the player's distance.
		var converge: float = 20.0
		if _target != null and is_instance_valid(_target):
			converge = maxf(origin.distance_to(_player_chest()), 1.0)
		var muzzle: Vector3 = _visual.get_muzzle_position()
		ray_dir = (origin + dir * converge - muzzle).normalized()
		origin = muzzle
		_visual.play_attack()
		_visual.show_muzzle_flash()
	var bullets: Bullets = Bullets.find_or_create(self)
	var gun: RangedGunData = data.gun
	var shot: Bullets.Shot = Bullets.Shot.new()
	shot.rules = Bullets.Rules.ENEMY
	shot.damage = bullet_damage
	shot.collision_mask = LAYER_WORLD
	var exclude: Array[RID] = [get_rid()]
	shot.exclude = exclude
	shot.max_range = max_range
	shot.source_position = global_position
	shot.speed = gun.bullet_speed if gun != null else bullets.look.enemy_speed
	shot.color = gun.bullet_color if gun != null else bullets.look.enemy_color
	shot.width = gun.bullet_width if gun != null else bullets.look.enemy_width
	var directions: Array[Vector3] = [ray_dir]
	bullets.fire(shot, origin, directions, origin)
	shot_fired.emit()


## Builds the shot-sound player from data.gun (RangedGunData): the clip, level, distance falloff and bus come
## from data. With shot_pitch_variation above 0 the clip is wrapped in an AudioStreamRandomizer, which picks a
## random pitch for every play() call, so tails still playing are not bent (unlike changing pitch_scale).
func _build_shot_sound() -> void:
	var gun: RangedGunData = data.gun
	if gun == null or gun.shot_sound == null:
		return
	var stream: AudioStream = gun.shot_sound
	if gun.shot_pitch_variation > 0.0:
		var randomizer: AudioStreamRandomizer = AudioStreamRandomizer.new()
		randomizer.add_stream(0, gun.shot_sound)
		randomizer.random_pitch = 1.0 + gun.shot_pitch_variation
		stream = randomizer
	_shot_player = AudioStreamPlayer3D.new()
	_shot_player.stream = stream
	_shot_player.volume_db = gun.shot_volume_db
	_shot_player.pitch_scale = gun.shot_pitch
	_shot_player.max_distance = gun.sound_max_distance
	_shot_player.unit_size = gun.sound_unit_size
	_shot_player.bus = gun.sound_bus
	_shot_player.max_polyphony = maxi(gun.shot_polyphony, 1)
	_shot_player.position = Vector3(0.0, data.eye_height * data.body_scale, 0.0)
	add_child(_shot_player)


## Plays the shot sound once (a shotgun blast or a boss bullet is one sound).
func _play_shot_sound() -> void:
	if _shot_player != null and _shot_player.is_inside_tree():
		_shot_player.play()
		_shot_sounds_played += 1


func _build_body() -> void:
	var s: float = data.body_scale
	_body_root = Node3D.new()
	add_child(_body_root)
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = data.body_radius * s
	shape.height = data.body_height * s
	_full_height = shape.height
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = data.body_height * s * 0.5
	add_child(collision)
	_collision = collision
	if data.visual != null:
		_visual = VISUAL_SCENE.instantiate() as EnemyVisual
		add_child(_visual)
		_visual.setup(data.visual, data.body_height * s, _get_attack_clip())
		return
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = shape.radius
	capsule.height = shape.height
	_material = StandardMaterial3D.new()
	_material.albedo_color = data.body_color
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.mesh = capsule
	mesh_instance.material_override = _material
	mesh_instance.position.y = collision.position.y
	_body_root.add_child(mesh_instance)
	# A light box on the front (-Z) so the facing direction is readable.
	_add_box(_body_root, Vector3(0.0, data.eye_height * s, -data.body_radius * s),
		Vector3(0.3, 0.12, 0.2) * s, Color(0.95, 0.85, 0.7))


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _die() -> void:
	if _dead:
		return
	_dead = true
	collision_layer = 0
	# The dying body keeps colliding with the world only, so it slides along the floor.
	collision_mask = LAYER_WORLD
	remove_from_group(&"enemies")
	_on_died()
	if _visual != null:
		_become_corpse()
	died.emit(self)
	_spawn_drops()
	_dying_left = data.death_slide_seconds
	if _visual == null and _dying_left <= 0.0:
		set_physics_process(false)
		queue_free()


## Turns the body into a shootable corpse: own layer (not the player's or enemies'), a lying capsule,
## the fall animation along the last shot, and the live-body cap.
func _become_corpse() -> void:
	var look: EnemyVisualData = data.visual
	collision_layer = look.corpse_collision_layer
	var fall: Vector3 = _last_hit_direction if _last_hit_direction.length() > 0.001 else global_basis.z
	fall.y = 0.0
	fall = fall.normalized()
	var local_fall: Vector3 = global_basis.orthonormalized().inverse() * fall
	var s: float = data.body_scale
	var axis: Vector3 = Vector3.UP.cross(local_fall).normalized()
	# A body that dies in a doorway (its capsule cut by _fit_doorway) lies with its full length.
	if _collision.shape is CapsuleShape3D:
		(_collision.shape as CapsuleShape3D).height = _full_height
	_collision.basis = Basis(axis, PI * 0.5)
	_collision.position = local_fall * data.body_height * s * 0.5 + Vector3.UP * data.body_radius * s
	_visual.set_reloading(false)
	_visual.set_flash(0.0)
	_visual.play_death(fall)
	_corpses.append(self)
	var live: Array[EnemyBase] = []
	for body: EnemyBase in _corpses:
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			live.append(body)
	while live.size() > maxi(look.live_corpse_cap, 1):
		var oldest: EnemyBase = live.pop_front()
		if oldest != self:
			oldest.queue_free()
	_corpses = live


## Changes the AI state and logs the transition when log_transitions is on.
func _set_state(new_state: StringName) -> void:
	if new_state == _state:
		return
	if log_transitions:
		print("%s: %s -> %s" % [name, _state, new_state])
	_state = new_state


## Hook for subclasses (release firing spot, etc.).
func _on_died() -> void:
	pass


func _spawn_drops() -> void:
	var parent: Node = get_parent()
	if drop_data == null or parent == null:
		return
	var carrier: Node = get_tree().get_first_node_in_group(&"player")
	var player_holder: WeaponHolder = carrier.get("weapon_holder") as WeaponHolder if carrier != null else null
	# Story 025: no ammo drops while only the pistol is carried (no holder found = allowed, as in old test scenes).
	# Story 051: online the host's PickupSync answers for every player (any one carrying a gun besides the pistol) and
	# decides who takes each drop; solo has none, so this is today's path.
	var pickup_sync: PickupSync = PickupSync.find_host_stream(get_tree())
	var ammo_allowed: bool = pickup_sync.is_ammo_allowed() if pickup_sync != null \
			else (player_holder == null or player_holder.has_non_pistol())
	# Story 034: at most one chance Max Ammo per wave; the spawner holds that wave state (none found = free).
	var spawner: WaveSpawner = get_tree().get_first_node_in_group(WaveSpawner.GROUP) as WaveSpawner
	var slot_free: bool = spawner == null or spawner.can_drop_max_ammo()
	var kinds: Array[StringName] = DropRoller.roll_drops_rng(data, drop_rng, ammo_allowed, slot_free)
	var by_chance: int = kinds.count(DropRoller.MAX_AMMO_KIND) - (1 if ammo_allowed and data.guaranteed_max_ammo else 0)
	if by_chance > 0 and spawner != null:
		spawner.note_max_ammo_dropped()
	# Unity placement: a dose lands at the death point (DoseDrops), an ammo box drop_offset metres to the side,
	# world +X (AmmoDrops). Extra drops of the same family (the boss) spread around that point.
	var placed: Dictionary = {}
	for kind: StringName in kinds:
		var is_ammo_kind: bool = DropRoller.AMMO_KINDS.has(kind) or kind == DropRoller.MAX_AMMO_KIND
		var base: Vector3 = global_position + (Vector3.RIGHT * drop_data.drop_offset if is_ammo_kind else Vector3.ZERO)
		var family: StringName = &"ammo" if is_ammo_kind else &"dose"
		var index: int = placed.get(family, 0) as int
		placed[family] = index + 1
		var pos: Vector3 = base
		if index > 0:
			var angle: float = TAU * float(index) / 6.0 + drop_rng.randf() * 0.5
			pos += Vector3(cos(angle), 0.0, sin(angle)) * drop_data.drop_spread_radius
		var pickup: DropPickup = DropPickup.spawn(parent, kind, pos, drop_data)
		if pickup_sync != null:
			pickup_sync.track_host_pickup(pickup)


# ---- story 048: target and the host's stream ---------------------------------------------------------------------

## Story 048 part B: keeps _target current (host and solo; a puppet never gets here).
## - First frame: the target is chosen at once, and this enemy's phase (0-1) is fixed from a golden-ratio sequence.
## - Every coop_scaling.target_recheck_seconds, at that phase, the nearest reachable player is chosen again, so the
##   checks of a wave do not fall on one frame. A check due while _can_recheck_target() is false (a melee swing under
##   way) waits for it.
## - A target that is gone (freed, or out of the tree: a teammate who left) or no longer targetable (D4) is dropped at
##   once (_target null: the enemy holds still, and a swing aimed at them misses), and the next one is chosen after
##   lost_target_repick_min..max_seconds at this enemy's phase, so a wave that loses a player spreads its path queries.
## - While no player can be targeted, a new try comes every no_target_retry_seconds, not every frame.
func _update_target(engine_delta: float) -> void:
	var cfg: CoopScalingData = coop_scaling
	if _target_checks == 0:
		_target_phase = fposmod(float(_stagger_counter) * STAGGER_STEP, 1.0)
		_stagger_counter += 1
		_set_target(_choose_target())
		_retarget_left = cfg.target_recheck_seconds * _target_phase if _has_target else cfg.no_target_retry_seconds
		return
	if _has_target and not is_valid_target(_target):
		_target = null
		_has_target = false
		_target_lost = true
		_retarget_left = minf(_retarget_left, lerpf(cfg.lost_target_repick_min_seconds,
				cfg.lost_target_repick_max_seconds, _target_phase))
	_retarget_left -= engine_delta
	if _retarget_left > 0.0 or (_has_target and not _can_recheck_target()):
		return
	_set_target(_choose_target())
	if not _has_target:
		_retarget_left = cfg.no_target_retry_seconds
		return
	_retarget_left += cfg.target_recheck_seconds
	if _retarget_left <= 0.0:
		_retarget_left = cfg.target_recheck_seconds


## The one place a target is chosen: the nearest player this enemy can reach, by navigation path length; when none is
## reachable, the nearest in a straight line. Candidates: get_target_candidates(). With one candidate (solo) it is
## that player, with no path query, as before story 048.
## Pruning: candidates are tried nearest first in a straight line. A path ends within target_reach_tolerance of the
## player and is never shorter than the straight line between its own ends, so a candidate whose straight line, less
## that tolerance and less the current target's switch margin, is not below the best cost so far cannot win and is
## not queried.
func _choose_target() -> Node3D:
	_target_checks += 1
	var candidates: Array[Node3D] = get_target_candidates()
	if candidates.size() <= 1:
		return candidates[0] if not candidates.is_empty() else null
	# [straight-line distance, candidate, floor position], nearest first.
	var order: Array[Array] = []
	for candidate: Node3D in candidates:
		var at: Vector3 = target_floor_position(candidate)
		order.append([global_position.distance_to(at), candidate, at])
	order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var best: Node3D = null
	var best_cost: float = INF
	for entry: Array in order:
		var candidate: Node3D = entry[1] as Node3D
		var margin: float = 0.0
		if _has_target and is_instance_valid(_target) and candidate == _target:
			margin = coop_scaling.target_switch_margin
		if float(entry[0]) - coop_scaling.target_reach_tolerance - margin >= best_cost:
			continue
		var cost: float = _reach_cost(entry[2] as Vector3)
		if cost == INF:
			continue
		cost -= margin
		if cost < best_cost:
			best_cost = cost
			best = candidate
	return best if best != null else order[0][1] as Node3D


## The players this enemy may target now: this machine's player (the first node in the "player" group) and every
## teammate body under the game's Players node (PlayerRoster) that has a state, each only if is_valid_target().
func get_target_candidates() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var own: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if is_valid_target(own):
		out.append(own)
	var roster: PlayerRoster = _find_roster()
	if roster != null:
		for remote: RemotePlayer in roster.get_remote_players():
			if remote.has_state() and is_valid_target(remote):
				out.append(remote)
	return out


## True for a node that can be a target: alive (not freed), in the tree, and targetable (is_targetable(), where the
## node has it: the player and RemotePlayer; story 053's downed players answer false).
static func is_valid_target(node: Variant) -> bool:
	if not is_instance_valid(node):
		return false
	var n: Node3D = node as Node3D
	if n == null or not n.is_inside_tree():
		return false
	return not n.has_method(&"is_targetable") or bool(n.call(&"is_targetable"))


## A target's floor position as this machine knows it best: a teammate's newest received position (their drawn body
## is behind it), else the node's own position.
static func target_floor_position(node: Node3D) -> Vector3:
	var remote: RemotePlayer = node as RemotePlayer
	if remote != null:
		return remote.get_latest_position()
	return node.global_position


## The current target's floor position (target_floor_position). Only valid while _target is.
func _target_position() -> Vector3:
	return target_floor_position(_target)


## Length of the navigation path from this enemy towards [param at], or INF when the path ends further than
## coop_scaling.target_reach_tolerance from it (another floor, an area the mesh does not join, no mesh yet).
func _reach_cost(at: Vector3) -> float:
	if _agent == null or not is_inside_tree():
		return global_position.distance_to(at)
	if _path_query == null:
		_path_query = NavigationPathQueryParameters3D.new()
		_path_result = NavigationPathQueryResult3D.new()
	_path_query.map = _agent.get_navigation_map()
	_path_query.start_position = global_position
	_path_query.target_position = at
	_path_query.navigation_layers = _agent.navigation_layers
	NavigationServer3D.query_path(_path_query, _path_result)
	var path: PackedVector3Array = _path_result.path
	if path.is_empty() or path[path.size() - 1].distance_to(at) > coop_scaling.target_reach_tolerance:
		return INF
	var length: float = 0.0
	for i: int in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## Sets the target. A pick after a lost target counts as a switch (previous is then null), so subclasses re-plan.
func _set_target(node: Node3D) -> void:
	if _has_target and is_instance_valid(_target) and is_instance_valid(node) and node == _target:
		return
	var previous: Node3D = _target if _has_target and is_instance_valid(_target) else null
	var switched: bool = node != null and (previous != null or _target_lost)
	_target = node
	_has_target = node != null
	if _has_target:
		_target_lost = false
	if switched:
		_target_switches += 1
		_on_target_changed(previous)


## Called when the target changes from one player to another, or when a new one is chosen after a lost target
## (previous is then null); not on the first pick. Subclasses re-plan here.
func _on_target_changed(_previous: Node3D) -> void:
	pass


## False while the periodic re-check must wait (MeleeEnemy: a swing under way keeps the player it was aimed at).
func _can_recheck_target() -> bool:
	return true


func _find_roster() -> PlayerRoster:
	if is_instance_valid(_roster) and _roster.is_inside_tree():
		return _roster
	_roster = null
	var game: Node = get_tree().get_first_node_in_group(&"game")
	if game == null:
		game = get_tree().current_scene
	if game != null:
		_roster = game.get_node_or_null(^"Players") as PlayerRoster
	return _roster


## Target choices made so far (diagnostics, probes).
func get_target_check_count() -> int:
	return _target_checks


## Times the target changed from one player to another (diagnostics, probes).
func get_target_switch_count() -> int:
	return _target_switches


## The node this enemy aims at, chases and swings at now (null before the first physics frame).
func get_target() -> Node3D:
	return _target if _target != null and is_instance_valid(_target) else null


## True while the enemy aims its gun (the visual turns the upper body onto the target).
func is_aiming() -> bool:
	return _is_aiming()


## True while the body is pushing a prop (the visual leans into it).
func is_pushing_prop() -> bool:
	return _pushing_now


## The walking speed handed to the visual on the last physics frame (m/s, knockback excluded).
func get_locomotion_speed() -> float:
	return _loco_speed


## Horizontal direction of the last hit that pushed the body (the death fall follows it); zero before any.
func get_last_hit_direction() -> Vector3:
	return _last_hit_direction


## _think() calls so far (a client's puppet: always 0).
func get_think_count() -> int:
	return _think_calls


# ---- story 048: a client's puppet ----------------------------------------------------------------------------

## Makes this enemy a puppet of a host enemy. Call before adding it to the tree (WaveSpawner.spawn_puppet does).
func make_puppet() -> void:
	_puppet = true


## True for a client's copy of a host enemy.
func is_puppet() -> bool:
	return _puppet


## Shows the puppet once its spawn is drawn, and makes it collide as a living enemy.
func puppet_show() -> void:
	if not _puppet:
		return
	visible = true
	if not _dead:
		collision_layer = LAYER_ENEMY


## Places the puppet at the drawn state.
func puppet_set_pose(world_position: Vector3, yaw: float) -> void:
	if not _puppet:
		return
	global_position = world_position
	rotation = Vector3(0.0, yaw, 0.0)


## The drawn state's look: walk speed, aim point, reload pose and push lean, as the host's enemy shows them.
func puppet_apply_look(speed: float, aim_point: Vector3, has_aim_point: bool, aiming: bool, reloading: bool,
		pushing: bool) -> void:
	if not _puppet or _dead or _visual == null:
		return
	_visual.update_locomotion(speed)
	_visual.set_push_lean(_push.push_lean_degrees if pushing else 0.0, _push.push_lean_blend_seconds)
	_visual.set_reloading(reloading)
	if has_aim_point:
		_visual.set_aim_point(aim_point, aiming)


## The host's enemy was hit and lived: the stagger and the white flash.
func puppet_stagger() -> void:
	if not _puppet or _dead:
		return
	_flash = FLASH_SECONDS
	if _visual != null:
		_visual.play_stagger()


## The host's enemy died: the tip-over along [param fall_direction] and the corpse timeline (linger, fade, removed),
## as in solo. No drops: the host rolls them.
func puppet_die(fall_direction: Vector3) -> void:
	if not _puppet or _dead:
		return
	var flat: Vector3 = Vector3(fall_direction.x, 0.0, fall_direction.z)
	if flat.length() > 0.001:
		_last_hit_direction = flat.normalized()
	_dead = true
	collision_layer = 0
	collision_mask = 0
	remove_from_group(&"enemies")
	_on_died()
	if _visual != null:
		_become_corpse()
	died.emit(self)
	if _visual == null:
		queue_free()


## A puppet's physics frame: its zone's time scale, the hit flash, and the corpse timeline. Nothing else.
func _puppet_physics(engine_delta: float) -> void:
	var delta: float = engine_delta * _latch_time_scale()
	if _dead:
		if _visual != null:
			_corpse_step(delta)
		return
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		if _visual != null:
			_visual.set_flash(_flash / FLASH_SECONDS)
