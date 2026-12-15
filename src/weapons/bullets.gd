class_name Bullets
extends Node3D
## Story 042 (brief MVP feature 42): the one owner of every bullet in flight, the player's and the enemies'. A shooter
## fills a Shot (one trigger pull) and calls fire() with one direction per bullet. Each physics tick every bullet moves
## speed x engine step x TimeZones.time_scale_at(its position) (story 037, no owner exclusion: a shooter's bullets slow
## in their own zone too), clamped to its remaining range, and sweeps an intersect_ray from where it was to where it is
## with the shot's mask and excludes, so it never passes through anything at any speed or frame rate. Its speed and
## remaining range are kept across a zone's edge: range is measured in its own travel. The engine step carries the kill
## hitstop (Engine.time_scale), and the default process mode holds every bullet while the tree is paused.
##
## A PLAYER shot resolves its hits with the gun's rules (pierce, armour, dead bodies) and reports them through its
## WeaponHolder: relay_bullet_hit for each hit, land_shot once every bullet of the pull has ended (a hit that stops it,
## the end of its range, or removal by the live cap or a clear). An ENEMY shot stops on the first thing it hits.
## clear() (run end, level change, leaving the tree) removes every bullet without a hit, which closes every open shot.
##
## Every bullet is drawn as a short bright streak by one MultiMeshInstance3D on the world render layer. A node in the
## game scene, found by group (no autoload); a scene without one gets one from find_or_create.

## Group the owner joins (see find_for).
const GROUP: StringName = &"bullets"
## The look used when none is set (a Bullets made by find_or_create).
const DEFAULT_LOOK_PATH: String = "res://assets/data/weapons/bullet_look.tres"
## Metres of range left under which a bullet has flown its whole range. Its travelled distance is a sum of float steps,
## and every gun's range is a whole number of ticks at 60 Hz (200 m at 2 m a tick), so the sum can land a hair past the
## range on the tick that should end it; without this the bullet stopped there with nothing left to move and was never
## ended (a streak left hanging in the air). A float tolerance, not a tuning value.
const RANGE_EPSILON: float = 0.001

## How a hit resolves. PLAYER: the player's gun rules, reported through Shot.holder. ENEMY: the first thing hit stops
## the bullet, and a collider in the "player" group gets take_hit(damage, direction, source_position).
enum Rules { PLAYER, ENEMY }

## Streak look, live cap and enemy fallback (DEFAULT_LOOK_PATH when unset).
@export var look: BulletLookData
## Optional: the run's heart rate; its run_ended clears every bullet.
@export var heart: HeartRate
## Optional: the level rotation; a level change (travel_started, level_loaded) clears every bullet.
@export var level_rotation: LevelRotation


## One trigger pull, shared by its bullets. The shooter fills it at the pull and hands it to fire().
class Shot:
	extends RefCounted
	## How a hit resolves (Bullets.Rules).
	var rules: int = Bullets.Rules.PLAYER
	## Damage per bullet, and the push strength (PLAYER: take_hit gets the unit direction x pushback).
	var damage: float = 0.0
	var pushback: float = 1.0
	## PLAYER: how many more enemies a bullet goes on through after the first (0 = none), and the damage multiplier of
	## each enemy after the first.
	var pierce_count: int = 0
	var pierce_damage_multiplier: float = 1.0
	## Collision mask of the sweep, and the RIDs it never hits (the shooter).
	var collision_mask: int = 0xFFFFFFFF
	var exclude: Array[RID] = []
	## Speed (m/s of the bullet's own time) and range (m of its own travel).
	var speed: float = 1.0
	var max_range: float = 1.0
	## Streak colour and width (m).
	var color: Color = Color.WHITE
	var width: float = 0.025
	## ENEMY: where the shot came from, handed to the player's take_hit (the hit arc).
	var source_position: Vector3 = Vector3.ZERO
	## PLAYER: the gun (may be freed in flight), its data, the holder that relays the hits and closes the shot, the
	## trigger pull's id, and whether the gun was Overdosed at the pull.
	var gun: Gun
	var gun_data: GunData
	var holder: WeaponHolder
	var shot_id: int = 0
	var overdosed: bool = false
	## Bullets of this shot still in flight (kept by Bullets).
	var live: int = 0


## One bullet in flight (pooled).
class Bullet:
	extends RefCounted
	var shot: Bullets.Shot
	var origin: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3.FORWARD
	var position: Vector3 = Vector3.ZERO
	var travelled: float = 0.0
	## Where the streak starts, relative to origin, at travel 0 (the muzzle as the player sees it).
	var muzzle_offset: Vector3 = Vector3.ZERO
	var time_scale: float = 1.0
	var hits: int = 0
	var skip: Array[RID] = []
	var done: bool = false


var _live: Array[Bullet] = []
var _pool: Array[Bullet] = []
var _live_count: int = 0
var _peak_live: int = 0
var _stepping: bool = false
var _time_zones: TimeZones
var _multimesh: MultiMesh


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if look == null:
		look = load(DEFAULT_LOOK_PATH) as BulletLookData
	if heart != null:
		heart.run_ended.connect(_on_run_ended)
	if level_rotation != null:
		level_rotation.travel_started.connect(_on_level_changing)
		level_rotation.level_loaded.connect(_on_level_loaded)
	_build_streaks()


func _exit_tree() -> void:
	clear()


## The Bullets of the running scene as seen from from_node, or null when there is none.
static func find_for(from_node: Node) -> Bullets:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as Bullets


## The Bullets of the running scene, added to the current scene (else the root) when it has none (test ranges and
## arenas that do not instance game.tscn). Null when from_node is not in the tree.
static func find_or_create(from_node: Node) -> Bullets:
	var found: Bullets = find_for(from_node)
	if found != null or from_node == null or not from_node.is_inside_tree():
		return found
	var tree: SceneTree = from_node.get_tree()
	found = Bullets.new()
	found.name = "Bullets"
	(tree.current_scene if tree.current_scene != null else tree.root).add_child(found)
	return found


## Fires one bullet of shot per unit direction from origin. drawn_from is where the streaks start (the player's muzzle as
## seen on screen; origin for a shooter without a viewmodel): the drawn start blends onto the logical line over
## look.muzzle_join_distance metres of travel. At the live cap the oldest bullet is removed first.
func fire(shot: Shot, origin: Vector3, directions: Array[Vector3], drawn_from: Vector3) -> void:
	# Counted up front, so a removal by the cap while the pellets spawn cannot land the shot early.
	shot.live += directions.size()
	var start_scale: float = _scale_at(origin)
	for direction: Vector3 in directions:
		if _live_count >= look.live_cap:
			_remove_oldest()
		var bullet: Bullet
		if _pool.is_empty():
			bullet = Bullet.new()
		else:
			bullet = _pool.pop_back()
		bullet.shot = shot
		bullet.origin = origin
		bullet.direction = direction
		bullet.position = origin
		bullet.travelled = 0.0
		bullet.muzzle_offset = drawn_from - origin
		bullet.time_scale = start_scale
		bullet.hits = 0
		bullet.skip = shot.exclude.duplicate()
		bullet.done = false
		_live.append(bullet)
		_live_count += 1
	_peak_live = maxi(_peak_live, _live_count)


## Removes every bullet in flight without a hit, closing every open shot (run end, level change, restart).
func clear() -> void:
	for bullet: Bullet in _live.duplicate():
		if not bullet.done:
			_end(bullet)
	if not _stepping:
		_release_done()
	if _multimesh != null:
		_multimesh.visible_instance_count = 0


## Bullets in flight now.
func get_live_count() -> int:
	return _live_count


## Most bullets in flight at once since this node started.
func get_peak_live_count() -> int:
	return _peak_live


func _physics_process(engine_delta: float) -> void:
	if _live_count == 0:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_stepping = true
	# A copy: a hit can fire, clear or land shots while the bullets are stepped.
	for bullet: Bullet in _live.duplicate():
		if not bullet.done:
			_step(bullet, engine_delta, space)
	_stepping = false
	_release_done()


func _process(_delta: float) -> void:
	if _multimesh == null:
		return
	var shown: int = 0
	for bullet: Bullet in _live:
		if bullet.done:
			continue
		var shot: Shot = bullet.shot
		var length: float = minf(clampf(shot.speed * bullet.time_scale * look.streak_seconds,
				look.min_streak_length, look.max_streak_length), bullet.travelled)
		var head: Vector3 = _drawn_point(bullet, bullet.travelled)
		var tail: Vector3 = _drawn_point(bullet, bullet.travelled - length)
		var axis: Vector3 = head - tail
		var span: float = axis.length()
		if span <= 0.0:
			continue
		var forward: Vector3 = axis / span
		var up: Vector3 = Vector3.UP if absf(forward.y) < 0.99 else Vector3.RIGHT
		_multimesh.set_instance_transform(shown, Transform3D(
				Basis.looking_at(forward, up) * Basis.from_scale(Vector3(shot.width, shot.width, span)), (head + tail) * 0.5))
		_multimesh.set_instance_color(shown, shot.color)
		shown += 1
	_multimesh.visible_instance_count = shown


## Moves one bullet by this tick's share of its own time and resolves what its sweep hits.
func _step(bullet: Bullet, engine_delta: float, space: PhysicsDirectSpaceState3D) -> void:
	var shot: Shot = bullet.shot
	bullet.time_scale = _scale_at(bullet.position)
	var remaining: float = shot.max_range - bullet.travelled
	if remaining <= RANGE_EPSILON:
		_end(bullet)
		return
	var move: float = minf(shot.speed * engine_delta * bullet.time_scale, remaining)
	if move <= 0.0:
		# A zone at time scale 0 holds the bullet where it is.
		return
	var from: Vector3 = bullet.position
	var to: Vector3 = from + bullet.direction * move
	while true:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, shot.collision_mask, bullet.skip)
		# A body that moved onto the bullet's last point between ticks holds the sweep's start: hit it from inside too.
		query.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break
		if (hit["normal"] as Vector3).is_zero_approx():
			# A hit from inside has no normal: the impact faces back along the bullet.
			hit["normal"] = -bullet.direction
		var at: Vector3 = hit["position"]
		bullet.travelled += from.distance_to(at)
		bullet.position = at
		var goes_on: bool = _resolve(bullet, hit)
		if bullet.done:
			return
		if not goes_on:
			_end(bullet)
			return
		from = at
	bullet.travelled += from.distance_to(to)
	bullet.position = to
	if move >= remaining or bullet.travelled >= shot.max_range - RANGE_EPSILON:
		_end(bullet)


## Applies one hit of the bullet. Returns true when the bullet goes on through (a pierce).
func _resolve(bullet: Bullet, hit: Dictionary) -> bool:
	var shot: Shot = bullet.shot
	var collider: Object = hit["collider"]
	if shot.rules == Rules.ENEMY:
		if collider is Node and (collider as Node).is_in_group(&"player") and collider.has_method("take_hit"):
			collider.call("take_hit", shot.damage, bullet.direction, shot.source_position)
		return false
	var target: Object = null
	if collider.has_method("take_hit"):
		target = collider
	elif collider is Node and (collider as Node).get_parent() != null \
			and (collider as Node).get_parent().has_method("take_hit"):
		target = (collider as Node).get_parent()
	var killed: bool = false
	var damageable: bool = false
	var armoured: bool = false
	if target != null:
		var was_dead: bool = target.has_method("is_dead") and bool(target.call("is_dead"))
		if not was_dead:
			# A bullet that reaches an already dead body is not a damageable hit.
			damageable = true
			armoured = target.has_method("is_armour_broken") and not bool(target.call("is_armour_broken"))
			var damage: float = shot.damage * (shot.pierce_damage_multiplier if bullet.hits > 0 else 1.0)
			target.call("take_hit", damage, bullet.direction * shot.pushback)
			killed = target.has_method("is_dead") and bool(target.call("is_dead"))
	bullet.hits += 1
	# A piercing bullet goes on only after a damageable hit on an enemy without armour, up to the cap.
	var pierces: bool = damageable and not armoured and shot.pierce_count > 0 and bullet.hits <= shot.pierce_count
	if is_instance_valid(shot.holder):
		shot.holder.relay_bullet_hit(shot, pierces, hit["position"], hit["normal"], collider, damageable, killed,
				bullet.direction)
	elif is_instance_valid(shot.gun):
		shot.gun.shot_hit.emit(hit["position"], hit["normal"], collider, damageable, killed, bullet.direction)
	if not pierces:
		return false
	# Every collision object of this enemy is excluded, so it counts once however many colliders the bullet crosses.
	_collect_bodies(target as Node, bullet.skip)
	if collider is CollisionObject3D:
		bullet.skip.append((collider as CollisionObject3D).get_rid())
	return true


## Ends a bullet (hit, range, cap or clear) and lands its shot when it was the shot's last bullet in flight.
func _end(bullet: Bullet) -> void:
	bullet.done = true
	_live_count -= 1
	var shot: Shot = bullet.shot
	shot.live -= 1
	if shot.live == 0 and is_instance_valid(shot.holder):
		shot.holder.land_shot(shot.gun_data, shot.shot_id)


func _remove_oldest() -> void:
	for bullet: Bullet in _live:
		if not bullet.done:
			_end(bullet)
			return


## Returns ended bullets to the pool (never while stepping, so a bullet is not reused inside the tick that ended it).
func _release_done() -> void:
	var kept: Array[Bullet] = []
	for bullet: Bullet in _live:
		if bullet.done:
			bullet.shot = null
			_pool.append(bullet)
		else:
			kept.append(bullet)
	_live = kept


func _scale_at(position: Vector3) -> float:
	if _time_zones == null or not is_instance_valid(_time_zones):
		_time_zones = TimeZones.find_for(self)
	return 1.0 if _time_zones == null else _time_zones.time_scale_at(position)


## The drawn point at a travel distance: on the logical line, offset toward the muzzle at the start and blended onto
## the line over muzzle_join_distance metres.
func _drawn_point(bullet: Bullet, travel: float) -> Vector3:
	var join: float = clampf(travel / look.muzzle_join_distance, 0.0, 1.0)
	return bullet.origin + bullet.direction * travel + bullet.muzzle_offset * (1.0 - join)


func _build_streaks() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	box.material = material
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = box
	_multimesh.instance_count = look.live_cap
	_multimesh.visible_instance_count = 0
	var streaks: MultiMeshInstance3D = MultiMeshInstance3D.new()
	streaks.name = "Streaks"
	streaks.multimesh = _multimesh
	streaks.top_level = true
	streaks.layers = 1
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streaks)


func _collect_bodies(node: Node, into: Array[RID]) -> void:
	if node is CollisionObject3D:
		into.append((node as CollisionObject3D).get_rid())
	for child: Node in node.get_children():
		_collect_bodies(child, into)


func _on_run_ended(_reason: StringName) -> void:
	clear()


func _on_level_changing(_from_level_id: StringName) -> void:
	clear()


func _on_level_loaded(_level_id: StringName, _visit_index: int) -> void:
	clear()
