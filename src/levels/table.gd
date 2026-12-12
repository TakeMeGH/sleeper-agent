class_name PushableProp
extends CharacterBody3D
## A table or loose prop that enemies push. A kinematic body that integrates its own planar rigid-body
## motion: mass, moment of inertia, Coulomb floor friction, and contact impulses solved at the contact point
## (so an off-centre push swings it about the contact). Enemies push it through apply_push() (EnemyBase);
## nothing else moves it, so the player is blocked by it but never pushes it. It moves itself with
## move_and_collide, stays on physics layer 1 like the static prop it replaces, bumps other pushable props
## (impulse exchange), and is stopped by walls, benches, the player and enemies. Never moves vertically, so it is
## also stopped at a ledge (a balcony edge): a ray under each support point of its footprint must find ground.
## A grenade blast throws it away through blast_shove() (story 036).
## The level builder (LevelBase) wraps the imported prop scene in one of these.

## Emitted when a push impulse is applied (push_velocity = prop velocity right after the push).
signal pushed(push_velocity: Vector3)

## Group every pushable prop is in.
const GROUP: StringName = &"pushable_prop"
## Halvings of a move's length the ledge check makes to find how far the prop can go (2^-6 of a step, about 3 mm).
const LEDGE_SEARCH_STEPS: int = 6
## Directions around a hanging support point in which the ledge check looks for ground to find which way the ledge faces.
const LEDGE_PROBES: int = 8
## Physics priority: props integrate before the enemies (priority 0) step, so an enemy pushing one walks
## into the space the prop has just made this frame instead of the space it will make next frame.
const PHYSICS_PRIORITY: int = -10

@export var data: PushablePropData

var _size: Vector3 = Vector3.ONE
var _box_center_y: float = 0.0
var _velocity: Vector3 = Vector3.ZERO
## Angular velocity about +Y, radians per second.
var _spin: float = 0.0
var _inertia: float = 1.0
var _push_frame: int = -1000
var _blocked: bool = false
var _rotation_blocked: bool = false
var _resting: bool = true
var _last_pusher: Node3D
var _turn_shape: BoxShape3D
var _knocked: bool = false
var _last_knock_frame: int = -100000
var _knock_rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Where the ledge check looks for ground: the footprint's corners and side middles, in the prop's own axes at floor
## height, pushed out by data.ledge_margin.
var _support_points: PackedVector3Array = PackedVector3Array()


## Sets the data and builds the box collider. `local_box` is the visual's bounds with the pivot at its
## horizontal centre (x/z centred on 0); the box spans floor to top, ground_clearance above the floor.
func configure(prop_data: PushablePropData, local_box: AABB) -> void:
	data = prop_data
	collision_layer = data.collision_layer
	collision_mask = data.collision_mask
	safe_margin = data.skin
	_size = Vector3(local_box.size.x, maxf(local_box.size.y - data.ground_clearance, 0.05), local_box.size.z)
	_box_center_y = local_box.position.y + data.ground_clearance + _size.y * 0.5
	# Solid box about its vertical axis: I = m (w^2 + d^2) / 12.
	_inertia = maxf(data.mass * (_size.x * _size.x + _size.z * _size.z) / 12.0, 0.001)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = _size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, _box_center_y, 0.0)
	add_child(collision)
	var shrink: float = data.rotate_shrink * 2.0
	_turn_shape = BoxShape3D.new()
	_turn_shape.size = Vector3(maxf(_size.x - shrink, 0.01), maxf(_size.y - shrink, 0.01), maxf(_size.z - shrink, 0.01))
	var reach: Vector2 = Vector2(_size.x, _size.z) * 0.5 + Vector2.ONE * data.ledge_margin
	for side_x: float in [-1.0, 0.0, 1.0]:
		for side_z: float in [-1.0, 0.0, 1.0]:
			if side_x != 0.0 or side_z != 0.0:
				_support_points.append(Vector3(side_x * reach.x, 0.0, side_z * reach.y))
	add_to_group(GROUP)
	process_physics_priority = PHYSICS_PRIORITY
	set_physics_process(false)


## A pusher drives the contact point at `contact_point` along the horizontal unit `normal` (pointing into
## the prop) toward `target_speed` m/s. Solves the contact impulse (mass and turning both resist it), never
## pulls, and is capped by `max_impulse` (N s; the pusher's force x delta). Several pushers each call this in
## the same frame; each only tops its own contact up to its target, so they share the effort, not add speeds.
## Returns the impulse applied.
func apply_push(contact_point: Vector3, normal: Vector3, target_speed: float, max_impulse: float, pusher: Node3D) -> float:
	if data == null or max_impulse <= 0.0:
		return 0.0
	var n: Vector3 = Vector3(normal.x, 0.0, normal.z)
	if n.length_squared() < 0.000001:
		return 0.0
	n = n.normalized()
	var r: Vector3 = _arm(contact_point)
	var c: float = r.z * n.x - r.x * n.z
	var current: float = get_point_velocity(contact_point).dot(n)
	var k: float = 1.0 / data.mass + c * c / _inertia
	var j: float = clampf((target_speed - current) / k, 0.0, max_impulse)
	_push_frame = Engine.get_physics_frames()
	_last_pusher = pusher
	if j <= 0.0:
		return 0.0
	_add_impulse(n * j, c * j)
	pushed.emit(_velocity)
	return j


## True when this prop's data enables the first-touch knock.
func can_knock() -> bool:
	return data != null and data.knock_speed > 0.0


## Shoots the prop away along the horizontal unit `normal` (pointing into the prop) at `speed` m/s (capped at
## data.knock_max_speed) and spins it (data.knock_spin_degrees, direction from the side of `contact_point`
## off the centre). Returns false, doing nothing, when knocking is off or the prop was knocked within
## data.knock_cooldown_seconds. The prop stays on the floor and slides to a stop under its friction.
func knock(contact_point: Vector3, normal: Vector3, speed: float, pusher: Node3D) -> bool:
	if not can_knock():
		return false
	var frame: int = Engine.get_physics_frames()
	var cooldown_frames: int = int(ceil(data.knock_cooldown_seconds * Engine.physics_ticks_per_second))
	if frame - _last_knock_frame < cooldown_frames:
		return false
	var n: Vector3 = Vector3(normal.x, 0.0, normal.z)
	if n.length_squared() < 0.000001:
		return false
	n = n.normalized()
	var r: Vector3 = _arm(contact_point)
	var torque: float = r.z * n.x - r.x * n.z
	var sign_spin: float = signf(torque)
	if absf(torque) < 0.02:
		_knock_rng.seed = data.knock_seed + _knock_count_seed()
		sign_spin = 1.0 if _knock_rng.randf() < 0.5 else -1.0
	_last_knock_frame = frame
	_last_pusher = pusher
	_push_frame = frame
	var knock_speed: float = minf(speed, data.knock_max_speed)
	var along: float = _velocity.dot(n)
	if along < knock_speed:
		_velocity += n * (knock_speed - along)
	_spin = sign_spin * deg_to_rad(data.knock_spin_degrees)
	_knocked = _velocity.length() > data.max_speed
	_resting = false
	set_physics_process(true)
	pushed.emit(_velocity)
	return true


## Throws the prop away from a grenade blast (story 036). `world_point` is the point of the prop nearest the blast
## centre, `direction` the unit vector from the centre out to the prop (its vertical part is dropped) and `falloff` the
## blast's 0..1 share at that distance. Adds data.blast_shove_speed x falloff to the velocity along the direction (so
## a prop already sliding takes the shove on top, up to data.blast_speed_cap) and spins it by the side of the blast
## centre it is on: data.blast_spin_degrees x falloff, from data.blast_spin_centre_share of it for a blast at the
## centre up to all of it for one far off the centre (a dead-centre blast takes the sign from data.knock_seed, as a
## knock does). Raises the speed cap while it slides, as a knock does, and ignores the knock cooldown. The prop stays
## on the floor and upright. Returns false, doing nothing, when this kind is not moved by blasts or the direction is
## straight up or down.
func blast_shove(world_point: Vector3, direction: Vector3, falloff: float) -> bool:
	if data == null or data.blast_shove_speed <= 0.0 or falloff <= 0.0:
		return false
	var n: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if n.length_squared() < 0.000001:
		return false
	n = n.normalized()
	var r: Vector3 = _arm(world_point)
	var torque: float = r.z * n.x - r.x * n.z
	var sign_spin: float = signf(torque)
	if absf(torque) < 0.02:
		_knock_rng.seed = data.knock_seed + _knock_count_seed()
		sign_spin = 1.0 if _knock_rng.randf() < 0.5 else -1.0
	var off_centre: float = clampf(absf(torque) / maxf(get_footprint_extents().length(), 0.001), 0.0, 1.0)
	var spin_cap: float = deg_to_rad(data.blast_spin_degrees)
	var spin_share: float = lerpf(data.blast_spin_centre_share, 1.0, off_centre) * falloff
	_velocity += n * data.blast_shove_speed * falloff
	if _velocity.length() > data.blast_speed_cap:
		_velocity = _velocity.normalized() * data.blast_speed_cap
	_spin = clampf(_spin + sign_spin * spin_cap * spin_share, -spin_cap, spin_cap)
	_knocked = _velocity.length() > data.max_speed
	_resting = false
	set_physics_process(true)
	pushed.emit(_velocity)
	return true


## Seed offset that varies between knocks of one prop yet is reproducible.
func _knock_count_seed() -> int:
	return int(absf(global_position.x) * 100.0) + int(absf(global_position.z) * 100.0)


## Applies a horizontal impulse (N s) at a world point (used for prop-to-prop knocks).
func apply_impulse_at(world_point: Vector3, impulse: Vector3) -> void:
	if data == null:
		return
	var flat: Vector3 = Vector3(impulse.x, 0.0, impulse.z)
	var r: Vector3 = _arm(world_point)
	_add_impulse(flat, r.z * flat.x - r.x * flat.z)


## Horizontal velocity of the prop's material at a world point (translation + spin).
func get_point_velocity(world_point: Vector3) -> Vector3:
	var r: Vector3 = _arm(world_point)
	return _velocity + Vector3(_spin * r.z, 0.0, -_spin * r.x)


## Current horizontal velocity of the prop's centre.
func get_push_velocity() -> Vector3:
	return _velocity


## Current turn rate in degrees per second (positive = counter-clockwise seen from above).
func get_yaw_rate() -> float:
	return rad_to_deg(_spin)


## Mass in kg (from data).
func get_mass() -> float:
	return data.mass if data != null else 0.0


## True when the prop is not moving and not being pushed.
func is_resting() -> bool:
	return _resting


## True when the last move while pushed was stopped (wall, bench, other prop, player, enemy).
func was_blocked_last_push() -> bool:
	return _blocked


## True when the last wanted turn was refused because the turned box would overlap something.
func was_rotation_blocked() -> bool:
	return _rotation_blocked


## The node that pushed last (may be null or freed).
func get_last_pusher() -> Node3D:
	return _last_pusher


## Half extents (x, z) of the collider footprint in the prop's own axes.
func get_footprint_extents() -> Vector2:
	return Vector2(_size.x, _size.z) * 0.5


## Full size of the collider box in the prop's own axes.
func get_box_size() -> Vector3:
	return _size


## World-axis bounds of the oriented collider box.
func get_box_aabb_world() -> AABB:
	var local: AABB = AABB(Vector3(-_size.x * 0.5, _box_center_y - _size.y * 0.5, -_size.z * 0.5), _size)
	return global_transform * local


## The four footprint corners in world space, at the prop's floor height.
func get_corner_points() -> PackedVector3Array:
	var half: Vector2 = get_footprint_extents()
	var points: PackedVector3Array = PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			points.append(global_transform * Vector3(sx * half.x, 0.0, sz * half.y))
	return points


## Closest point of the footprint rectangle to a world point (at the point's height). A point inside the
## footprint returns itself.
func closest_footprint_point(point: Vector3) -> Vector3:
	var local: Vector3 = global_transform.affine_inverse() * point
	var half: Vector2 = get_footprint_extents()
	local.x = clampf(local.x, -half.x, half.x)
	local.z = clampf(local.z, -half.y, half.y)
	var world: Vector3 = global_transform * local
	world.y = point.y
	return world


## True when a world point lies inside the footprint (extended by margin metres).
func footprint_contains(point: Vector3, margin: float = 0.0) -> bool:
	var local: Vector3 = global_transform.affine_inverse() * point
	var half: Vector2 = get_footprint_extents()
	return absf(local.x) <= half.x + margin and absf(local.z) <= half.y + margin


## All pushable props in the tree.
static func get_all(tree: SceneTree) -> Array[PushableProp]:
	var result: Array[PushableProp] = []
	for node: Node in tree.get_nodes_in_group(GROUP):
		result.append(node as PushableProp)
	return result


func _physics_process(delta: float) -> void:
	if data == null:
		set_physics_process(false)
		return
	var pushed_recently: bool = Engine.get_physics_frames() - _push_frame <= 1
	_apply_friction(delta)
	if _knocked and _velocity.length() <= data.max_speed:
		_knocked = false
	if not pushed_recently and _velocity.length() < data.rest_speed and absf(rad_to_deg(_spin)) < data.rest_turn_rate:
		_velocity = Vector3.ZERO
		_spin = 0.0
		_blocked = false
		_resting = true
		set_physics_process(false)
		return
	_rotation_blocked = false
	if absf(_spin) > 0.00001:
		_try_rotate(_spin * delta)
	_blocked = false
	var wanted: Vector3 = _velocity * delta
	if wanted.length_squared() > 0.0000001:
		_move(wanted, pushed_recently, delta)


func _arm(world_point: Vector3) -> Vector3:
	return Vector3(world_point.x - global_position.x, 0.0, world_point.z - global_position.z)


func _add_impulse(linear: Vector3, angular: float) -> void:
	_velocity += linear / data.mass
	_spin += angular / _inertia
	var speed: float = _velocity.length()
	var speed_cap: float = data.max_speed
	var cap: float = deg_to_rad(data.max_turn_rate)
	if _knocked:
		speed_cap = maxf(data.max_speed, maxf(data.knock_max_speed, data.blast_speed_cap))
		cap = deg_to_rad(maxf(data.max_turn_rate, maxf(data.knock_spin_degrees, data.blast_spin_degrees)))
	if speed > speed_cap:
		_velocity *= speed_cap / speed
	_spin = clampf(_spin, -cap, cap)
	if _resting or not is_physics_processing():
		_resting = false
		set_physics_process(true)


## Coulomb floor friction (constant deceleration mu*g) plus light viscous damping, for both slide and spin.
func _apply_friction(delta: float) -> void:
	var g: float = get_gravity().length()
	var speed: float = _velocity.length()
	if speed > 0.0:
		var drop: float = (data.friction * g + data.linear_damping * speed) * delta
		_velocity = _velocity * (maxf(speed - drop, 0.0) / speed)
	var spin_abs: float = absf(_spin)
	if spin_abs > 0.0:
		# Friction torque of a sliding box ~ mu * m * g * spin_friction_radius.
		var spin_drop: float = (data.friction * g * data.mass * data.spin_friction_radius / _inertia
			+ data.angular_damping * spin_abs) * delta
		_spin = signf(_spin) * maxf(spin_abs - spin_drop, 0.0)


func _move(wanted: Vector3, pushed_recently: bool, delta: float) -> void:
	var start: Vector3 = global_position
	var motion: Vector3 = wanted
	for _i: int in data.max_slides:
		# A ledge is a wall that only the ground ray can see: go as far as the footprint stays on ground, then slide.
		var share: float = 1.0
		var ledge_normal: Vector3 = Vector3.ZERO
		if not _missing_points(global_position + motion, global_basis).is_empty():
			var already: PackedInt32Array = _missing_points(global_position, global_basis)
			if _would_hang(global_position + motion, global_basis, already):
				share = _ledge_share(motion, already)
				ledge_normal = _ledge_normal(motion, share, already)
		var hit: KinematicCollision3D = move_and_collide(motion * share, false, data.skin)
		if hit != null:
			_resolve_hit(hit)
			var n: Vector3 = Vector3(hit.get_normal().x, 0.0, hit.get_normal().z)
			if n.length_squared() < 0.000001:
				break
			motion = hit.get_remainder().slide(n.normalized())
		elif share < 1.0:
			var approach: float = _velocity.dot(ledge_normal)
			if approach < 0.0:
				_velocity -= ledge_normal * approach
			motion = (motion * (1.0 - share)).slide(ledge_normal)
		else:
			break
		motion.y = 0.0
		if motion.length_squared() < 0.00000001:
			break
	global_position.y = start.y
	var moved: Vector3 = global_position - start
	if moved.dot(wanted.normalized()) < wanted.length() * data.blocked_fraction:
		# Hemmed in: keep only the motion it really made, so pushers see a stopped prop (and give up).
		_velocity = Vector3(moved.x, 0.0, moved.z) / delta
		_blocked = pushed_recently


## A ground ray that never counts a pushable prop as ground (props are on the same physics layer as the floor, and
## railings stand side by side at a balcony edge), and ignores a start inside a collider.
func _ground_query() -> PhysicsRayQueryParameters3D:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	query.collision_mask = data.ledge_ground_mask
	query.hit_from_inside = false
	query.hit_back_faces = false
	var skip: Array[RID] = []
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		skip.append((node as PushableProp).get_rid())
	query.exclude = skip
	return query


## Indices (into the support points) of the points that have no ground when the prop stands at `origin` facing
## `facing`: a ray from data.ledge_drop above to data.ledge_drop below the floor height finds nothing on
## data.ledge_ground_mask. Empty = the whole footprint is on ground.
func _missing_points(origin: Vector3, facing: Basis) -> PackedInt32Array:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = _ground_query()
	var missing: PackedInt32Array = PackedInt32Array()
	for i: int in _support_points.size():
		var spot: Vector3 = origin + facing * _support_points[i]
		query.from = spot + Vector3.UP * data.ledge_drop
		query.to = spot + Vector3.DOWN * data.ledge_drop
		if space.intersect_ray(query).is_empty():
			missing.append(i)
	return missing


## True when the prop at `origin` facing `facing` would have a support point without ground that `already` (the
## points without ground where it stands now) does not list. A prop that a push or a recovery step left a few
## millimetres over its margin can still move, but never further over.
func _would_hang(origin: Vector3, facing: Basis, already: PackedInt32Array) -> bool:
	for i: int in _missing_points(origin, facing):
		if not already.has(i):
			return true
	return false


## True when turning to `facing` in place would put a support point over a ledge it is not over now.
func _turn_hangs(facing: Basis) -> bool:
	if _missing_points(global_position, facing).is_empty():
		return false
	return _would_hang(global_position, facing, _missing_points(global_position, global_basis))


## The share (0..1) of `motion` the footprint can travel from here before a support point goes over a ledge, found
## by halving.
func _ledge_share(motion: Vector3, already: PackedInt32Array) -> float:
	var low: float = 0.0
	var high: float = 1.0
	for _i: int in LEDGE_SEARCH_STEPS:
		var middle: float = (low + high) * 0.5
		if _would_hang(global_position + motion * middle, global_basis, already):
			high = middle
		else:
			low = middle
	return low


## Horizontal unit normal of the ledge, pointing back onto the ground. It is found from the ground itself, not from
## the prop's shape (a turned railing touches the edge with one corner): at the first support point that goes over
## the edge, ground is looked for on a ring of data.ledge_probe_radius around it and the normal points to the side
## the ground is on. With no ground in reach it points against `motion`.
func _ledge_normal(motion: Vector3, share: float, already: PackedInt32Array) -> Vector3:
	var over: Vector3 = global_position + motion * minf(share + pow(0.5, LEDGE_SEARCH_STEPS), 1.0)
	var point: Vector3 = over
	for i: int in _missing_points(over, global_basis):
		if not already.has(i):
			point = over + global_basis * _support_points[i]
			break
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = _ground_query()
	var toward: Vector3 = Vector3.ZERO
	for i: int in LEDGE_PROBES:
		var direction: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / float(LEDGE_PROBES))
		var spot: Vector3 = point + direction * data.ledge_probe_radius
		query.from = spot + Vector3.UP * data.ledge_drop
		query.to = spot + Vector3.DOWN * data.ledge_drop
		if not space.intersect_ray(query).is_empty():
			toward += direction
	if toward.length_squared() < 0.000001:
		return -Vector3(motion.x, 0.0, motion.z).normalized()
	return toward.normalized()


## Contact impulse against what the prop ran into: another pushable prop shares the impulse (by mass and
## lever arm), anything else (walls, benches, player, enemies) is immovable. Restitution from data.
func _resolve_hit(hit: KinematicCollision3D) -> void:
	var n: Vector3 = Vector3(hit.get_normal().x, 0.0, hit.get_normal().z)
	if n.length_squared() < 0.000001:
		return
	n = n.normalized()
	var p: Vector3 = hit.get_position()
	var other: PushableProp = hit.get_collider() as PushableProp
	var relative: Vector3 = get_point_velocity(p)
	if other != null:
		relative -= other.get_point_velocity(p)
	var approach: float = relative.dot(n)
	if approach >= 0.0:
		return
	var r: Vector3 = _arm(p)
	var c: float = r.z * n.x - r.x * n.z
	var k: float = 1.0 / data.mass + c * c / _inertia
	if other != null and other.data != null:
		var r2: Vector3 = other._arm(p)
		var c2: float = r2.z * n.x - r2.x * n.z
		k += 1.0 / other.data.mass + c2 * c2 / other._inertia
	var bounce: float = data.restitution if -approach >= data.bounce_min_speed else 0.0
	var j: float = -(1.0 + bounce) * approach / k
	_velocity += n * (j / data.mass)
	_spin += c * j / _inertia
	if other != null:
		other.apply_impulse_at(p, -n * j)


func _try_rotate(angle: float) -> void:
	var new_basis: Basis = (Basis(Vector3.UP, angle) * global_basis).orthonormalized()
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _turn_shape
	query.transform = Transform3D(new_basis, global_position) * Transform3D(Basis.IDENTITY, Vector3(0.0, _box_center_y, 0.0))
	query.collision_mask = data.collision_mask
	query.exclude = [get_rid()]
	# A turn that swings part of the footprint over a ledge is refused like one into a wall.
	if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() and not _turn_hangs(new_basis):
		global_basis = new_basis
	else:
		_rotation_blocked = true
		_spin = 0.0
