class_name PushableProp
extends CharacterBody3D
## A table or loose prop that enemies push. A kinematic body that integrates its own planar rigid-body
## motion: mass, moment of inertia, Coulomb floor friction, and contact impulses solved at the contact point
## (so an off-centre push swings it about the contact). Enemies push it through apply_push() (EnemyBase);
## nothing else moves it, so the player is blocked by it but never pushes it. It moves itself with
## move_and_collide, stays on physics layer 1 like the static prop it replaces, bumps other pushable props
## (impulse exchange), and is stopped by walls, benches, the player and enemies. Never moves vertically, so it is
## also stopped at a ledge (a balcony edge): a ray under each support point of its footprint must find ground.
##
## A grenade blast throws it as a real 3D body through blast_throw() (story 039, replacing story 036's flat shove): the
## prop hands itself to Jolt (a RigidBody3D child, "Tumble") that lifts, tips, flips and rolls it, and may carry it off
## a balcony; the prop node, its visual and its riders follow that body. Once the body is at rest and held by something
## under it, the prop becomes the kinematic pushable again in the pose it landed in. Its own frame always stays upright
## (it turns only about the world's up axis, and its origin sits under the middle of its footprint at floor height); the
## visual and the riders live under the "Pose" child, which carries the tilt. The footprint is then the box's outline
## seen from above. A tumbling prop thuds when it lands (contact monitoring, louder for a harder impact), and hands its
## momentum on to a prop it strikes that is not tumbling (that one tumbles too, or takes a flat knock when the strike is
## slow). A paused tree stops Jolt, and the kill hitstop (Engine.time_scale) slows it.
## Story 037: inside a slow-motion zone the prop runs on the zone's time (TimeZones, asked once per physics frame at the
## box's centre). The kinematic push scales its own step; its velocity stays in its own time units. Jolt has no
## per-body time scale, so a tumbling body is slowed from outside by a TimeZoneBody (velocity x new/old scale, gravity x
## scale^2, damping x scale; frozen kinematic in a zone of scale ~0), so it follows the same arc, only slower, and gets
## its speed back on leaving. Its timers (rest, settle, unstick) count its own time; the rest, thud and chain checks,
## get_point_velocity, get_push_velocity and get_yaw_rate use its own time units.
## The level builder (LevelBase) wraps the imported prop scene in one of these.

## Emitted when a push impulse is applied, and when a blast throws it (push_velocity = prop velocity right after).
signal pushed(push_velocity: Vector3)
## Emitted when a tumbling prop has come to rest and is a pushable prop again (story 039).
signal settled
## Emitted when its riders (bottles, bowls) fall off because it tipped past data.rider_drop_degrees.
signal riders_dropped(count: int)
## Emitted when a tumbling prop thuds (impact_speed in m/s).
signal thudded(impact_speed: float)

## Group every pushable prop is in.
const GROUP: StringName = &"pushable_prop"
## Halvings of a move's length the ledge check makes to find how far the prop can go (2^-6 of a step, about 3 mm).
const LEDGE_SEARCH_STEPS: int = 6
## Directions around a hanging support point in which the ledge check looks for ground to find which way the ledge faces.
const LEDGE_PROBES: int = 8
## Physics priority: props integrate before the enemies (priority 0) step, so an enemy pushing one walks
## into the space the prop has just made this frame instead of the space it will make next frame.
const PHYSICS_PRIORITY: int = -10
## Group of the player body. The player shares physics layer 1 with the world, so the rest checks skip it: a prop lying
## on the player is not held.
const PLAYER_GROUP: StringName = &"player"

## The bodies the ledge rays skip (every prop's), shared by all props and rebuilt once per physics frame.
static var _ground_skip: Array[RID] = []
static var _ground_skip_frame: int = -1
## World seconds (the sum of the scaled physics steps) counted while props tumble; the chain pair window uses it.
static var _world_clock: float = 0.0
static var _world_clock_frame: int = -1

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
## The full collider box (the visual's bounds) in the pose frame: the prop's original own axes, which tilt with it.
var _box: AABB = AABB()
## Holds the visual and the riders. Identity until the first tumble; afterwards the pose it landed in, relative to the
## prop's upright frame.
var _pose: Node3D
## The pushable (kinematic) collider, a direct child.
var _shape_node: CollisionShape3D
## The Jolt body while a blast tumbles the prop (null otherwise).
var _tumble: RigidBody3D
var _tumble_box: BoxShape3D
var _tumble_age: float = 0.0
var _tumble_still: float = 0.0
var _tumble_damped: bool = false
## Pose (world) where the current tumble started, for the out-of-level guard.
var _tumble_start: Transform3D = Transform3D.IDENTITY
## Bottles and bowls riding on this prop (children of _pose).
var _riders: Array[Node3D] = []
## The tumble body's velocity and spin at the end of the last step (before this step's contacts).
var _tumble_prev_velocity: Vector3 = Vector3.ZERO
var _tumble_prev_spin: Vector3 = Vector3.ZERO
var _last_thud_age: float = -INF
var _thud: AudioStreamPlayer3D
## Other prop's instance id -> world-clock second of the last chain hand-on between the two.
var _chain_times: Dictionary = {}
## While true the rested body is sliding out of geometry it poked into (data.settle_unstick_speed); _unstick_time is
## how long it has (world seconds), _unstick_gave_up stops further tries this tumble, _stuck_reason says what it hit.
var _unsticking: bool = false
var _unstick_time: float = 0.0
var _unstick_gave_up: bool = false
var _stuck_reason: String = ""
## Group of the fallen riders (FallenRider bodies); tumble bodies pass through them.
const FALLEN_RIDER_GROUP: StringName = &"fallen_rider"
var _ground_ray: PhysicsRayQueryParameters3D
var _ground_ray_frame: int = -1
## Story 037: the zone's time scale this physics frame, and the one the tumble body's velocities are scaled by now.
var _time_scale: float = 1.0
## Story 037: puts the tumble body on its zone's time (null while not tumbling).
var _tumble_time: TimeZoneBody
var _time_zones: TimeZones
## Story 050: extra physics layers this prop collides with online, OR'd onto data.collision_mask for the kinematic move,
## the turn check and the tumble body (PropSync sets the teammate bodies' layer on the host; 0 in solo).
var _net_mask: int = 0
## Story 050: true once a tumble has landed it (its pushable collider is then the box as it lies).
var _lying: bool = false
## Story 050: true for a client's copy of a host prop (make_copy): PropSync moves it; it never simulates.
var _copy: bool = false
## Story 050, a copy: the upright pushable collider and footprint as configured (restored when the host's prop is upright).
var _copy_upright_shape: Transform3D = Transform3D.IDENTITY
var _copy_upright_box: Vector3 = Vector3.ONE
var _copy_upright_size: Vector3 = Vector3.ONE
var _copy_upright_center_y: float = 0.0
## Story 050, a copy: which collider it has now (0 upright, 1 lying, 2 tumbling; -1 none yet) and for which Pose.
var _copy_shape_state: int = -1
var _copy_shape_pose: Transform3D = Transform3D.IDENTITY
## Story 050, a copy: the drawn velocity (m/s), given to riders that fall off it.
var _copy_velocity: Vector3 = Vector3.ZERO


## Sets the data and builds the box collider. `local_box` is the visual's bounds with the pivot at its
## horizontal centre (x/z centred on 0); the box spans floor to top, ground_clearance above the floor. The children the
## prop already has (the visual) move under the "Pose" child.
func configure(prop_data: PushablePropData, local_box: AABB) -> void:
	data = prop_data
	collision_layer = data.collision_layer
	collision_mask = data.collision_mask
	safe_margin = data.skin
	_box = local_box
	_pose = Node3D.new()
	_pose.name = "Pose"
	for child: Node in get_children():
		remove_child(child)
		_pose.add_child(child)
	add_child(_pose)
	_size = Vector3(local_box.size.x, maxf(local_box.size.y - data.ground_clearance, 0.05), local_box.size.z)
	_box_center_y = local_box.position.y + data.ground_clearance + _size.y * 0.5
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = _size
	_shape_node = CollisionShape3D.new()
	_shape_node.shape = shape
	_shape_node.position = Vector3(0.0, _box_center_y, 0.0)
	add_child(_shape_node)
	_turn_shape = BoxShape3D.new()
	_fit_footprint()
	if data.thud_stream != null:
		_thud = AudioStreamPlayer3D.new()
		_thud.name = "Thud"
		_thud.stream = data.thud_stream
		_thud.bus = data.thud_bus
		_thud.unit_size = data.thud_unit_size
		_thud.max_distance = data.thud_max_distance
		_thud.pitch_scale = data.thud_pitch
		_thud.max_polyphony = maxi(data.thud_max_polyphony, 1)
		add_child(_thud)
	add_to_group(GROUP)
	process_physics_priority = PHYSICS_PRIORITY
	set_physics_process(false)


## Sizes the turn check, the yaw inertia and the ledge support points from _size and the pushable collider.
func _fit_footprint() -> void:
	# Solid box about its vertical axis: I = m (w^2 + d^2) / 12.
	_inertia = maxf(data.mass * (_size.x * _size.x + _size.z * _size.z) / 12.0, 0.001)
	var shrink: float = data.rotate_shrink * 2.0
	var collider: Vector3 = (_shape_node.shape as BoxShape3D).size
	_turn_shape.size = Vector3(maxf(collider.x - shrink, 0.01), maxf(collider.y - shrink, 0.01), maxf(collider.z - shrink, 0.01))
	_support_points = PackedVector3Array()
	var reach: Vector2 = Vector2(_size.x, _size.z) * 0.5 + Vector2.ONE * data.ledge_margin
	for side_x: float in [-1.0, 0.0, 1.0]:
		for side_z: float in [-1.0, 0.0, 1.0]:
			if side_x != 0.0 or side_z != 0.0:
				_support_points.append(Vector3(side_x * reach.x, 0.0, side_z * reach.y))


## A pusher drives the contact point at `contact_point` along the horizontal unit `normal` (pointing into
## the prop) toward `target_speed` m/s. Solves the contact impulse (mass and turning both resist it), never
## pulls, and is capped by `max_impulse` (N s; the pusher's force x delta). Several pushers each call this in
## the same frame; each only tops its own contact up to its target, so they share the effort, not add speeds.
## Returns the impulse applied.
## While a blast tumbles the prop it takes no push (returns 0).
func apply_push(contact_point: Vector3, normal: Vector3, target_speed: float, max_impulse: float, pusher: Node3D) -> float:
	if data == null or max_impulse <= 0.0 or _tumble != null or _copy:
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


## True when this prop's data enables the first-touch knock and it stands (near) upright: a prop a blast left lying on
## its side or upside down (tilted past data.knock_max_tilt_degrees) and a tumbling one are never knocked.
func can_knock() -> bool:
	return data != null and data.knock_speed > 0.0 and _tumble == null and not _copy \
			and get_up_tilt_degrees() <= data.knock_max_tilt_degrees


## Shoots the prop away along the horizontal unit `normal` (pointing into the prop) at `speed` m/s (capped at
## data.knock_max_speed) and spins it (data.knock_spin_degrees, direction from the side of `contact_point`
## off the centre). Returns false, doing nothing, when knocking is off or the prop was knocked within
## data.knock_cooldown_seconds, or while a blast tumbles it. The prop stays on the floor and slides to a stop under its
## friction.
func knock(contact_point: Vector3, normal: Vector3, speed: float, pusher: Node3D) -> bool:
	if not can_knock() or _tumble != null:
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


## Throws the prop from a grenade blast as a real 3D body (story 039; replaces story 036's flat shove). `world_point` is
## the prop's point nearest the blast centre, `direction` the unit vector from the centre out to that point and `falloff`
## the blast's 0..1 share there. The first throw hands the prop to Jolt (a RigidBody3D in its pose, keeping its slide
## and turn); a prop still tumbling takes the throw on top. The throw is (data.blast_throw_speed along `direction` plus
## data.blast_lift_speed straight up) x falloff, put in at `world_point` as one impulse: a low or off-centre blast also
## tips and spins it (the spin scaled by data.blast_spin_factor), the near side lifting when the lift is strong against
## the throw, the foot kicked out when it is weak. The result is capped
## at data.blast_speed_cap and data.blast_spin_cap. It comes to rest on its own and becomes a pushable prop again in the
## pose it landed in (settled). Returns false, doing nothing, when this kind is not moved by blasts or falloff is 0.
func blast_throw(world_point: Vector3, direction: Vector3, falloff: float) -> bool:
	if data == null or _copy or falloff <= 0.0 or (data.blast_throw_speed <= 0.0 and data.blast_lift_speed <= 0.0):
		return false
	if _tumble == null:
		_begin_tumble()
	var pose: Transform3D = _tumble.global_transform
	var center: Vector3 = pose * _box.get_center()
	var out: Vector3 = direction
	if out.length_squared() < 0.000001:
		out = Vector3(center.x - world_point.x, 0.0, center.z - world_point.z)
	out = out.normalized() if out.length_squared() > 0.000001 else Vector3.ZERO
	var throw: Vector3 = (out * data.blast_throw_speed + Vector3.UP * data.blast_lift_speed) * falloff * data.mass
	_add_tumble_impulse(world_point, throw)
	pushed.emit(get_push_velocity())
	return true


## True when this kind can tumble (blasts move it).
func can_tumble() -> bool:
	return data != null and (data.blast_throw_speed > 0.0 or data.blast_lift_speed > 0.0)


## A strike by another tumbling prop (story 039 chain hit): `impulse` (N s) at `world_point` starts a tumble or adds to
## one, its spin scaled by data.blast_spin_factor and capped like a blast throw. A kind that cannot tumble takes it as
## the flat knock (apply_impulse_at).
func strike(world_point: Vector3, impulse: Vector3) -> void:
	if data == null or _copy or impulse.length_squared() < 0.0000001:
		return
	if not can_tumble():
		apply_impulse_at(world_point, impulse)
		return
	if _tumble == null:
		_begin_tumble()
	_add_tumble_impulse(world_point, impulse)
	pushed.emit(get_push_velocity())


## Closest point of the prop's pushable collider box to a world point (the point itself when inside the box).
func closest_box_point(point: Vector3) -> Vector3:
	var xf: Transform3D = _shape_node.global_transform
	var half: Vector3 = (_shape_node.shape as BoxShape3D).size * 0.5
	return xf * (xf.affine_inverse() * point).clamp(-half, half)


## True while a blast tumbles the prop (it is a Jolt rigid body and takes no push).
func is_tumbling() -> bool:
	return _tumble != null


## The Jolt body of the current tumble (null when not tumbling).
func get_tumble_body() -> RigidBody3D:
	return _tumble


## The physics bodies of this prop: its own and, while tumbling, the tumble body (for ray and shape exclusions).
func get_body_rids() -> Array[RID]:
	var rids: Array[RID] = [get_rid()]
	if _tumble != null:
		rids.append(_tumble.get_rid())
	return rids


## The pushable prop a collision body belongs to: the prop itself, or the prop whose tumble body it is; else null.
static func from_body(body: Object) -> PushableProp:
	if body is PushableProp:
		return body as PushableProp
	var rigid: RigidBody3D = body as RigidBody3D
	if rigid == null:
		return null
	var prop: PushableProp = rigid.get_parent() as PushableProp
	if prop != null and prop._tumble == rigid:
		return prop
	return null


## Makes `rider` (a visual-only bottle or bowl, LevelBase's table_decor) ride on this prop, keeping its world transform:
## it moves with the prop, and falls off as a small rigid body when a tumble tips the prop past data.rider_drop_degrees.
func add_rider(rider: Node3D) -> void:
	if rider == null or _pose == null:
		return
	rider.reparent(_pose, true)
	_riders.append(rider)


## The riders still on this prop.
func get_riders() -> Array[Node3D]:
	return _riders.duplicate()


## Degrees between the prop's original up axis (where it now points) and the world's up: 0 upright, 180 upside down.
func get_up_tilt_degrees() -> float:
	if _pose == null:
		return 0.0
	var up: Vector3 = _pose.global_basis.y.normalized()
	return rad_to_deg(acos(clampf(up.dot(Vector3.UP), -1.0, 1.0)))


## Seed offset that varies between knocks of one prop yet is reproducible.
func _knock_count_seed() -> int:
	return int(absf(global_position.x) * 100.0) + int(absf(global_position.z) * 100.0)


## Applies a horizontal impulse (N s) at a world point (used for prop-to-prop knocks). Ignored while tumbling.
func apply_impulse_at(world_point: Vector3, impulse: Vector3) -> void:
	if data == null or _copy or _tumble != null:
		return
	var flat: Vector3 = Vector3(impulse.x, 0.0, impulse.z)
	var r: Vector3 = _arm(world_point)
	_add_impulse(flat, r.z * flat.x - r.x * flat.z)


## Horizontal velocity of the prop's material at a world point (translation + spin; the tumble body's while tumbling).
func get_point_velocity(world_point: Vector3) -> Vector3:
	if _tumble != null:
		# Story 037: in the prop's own time units, like the kinematic _velocity.
		var lever: Vector3 = world_point - _tumble.global_transform * _box.get_center()
		var moving: Vector3 = _tumble_time.own_linear_velocity() + _tumble_time.own_angular_velocity().cross(lever)
		return Vector3(moving.x, 0.0, moving.z)
	var r: Vector3 = _arm(world_point)
	return _velocity + Vector3(_spin * r.z, 0.0, -_spin * r.x)


## Current horizontal velocity of the prop's centre.
func get_push_velocity() -> Vector3:
	if _tumble != null:
		var own: Vector3 = _tumble_time.own_linear_velocity()
		return Vector3(own.x, 0.0, own.z)
	return _velocity


## Current turn rate in degrees per second (positive = counter-clockwise seen from above).
func get_yaw_rate() -> float:
	if _tumble != null:
		return rad_to_deg(_tumble_time.own_angular_velocity().y)
	return rad_to_deg(_spin)


## Mass in kg (from data).
func get_mass() -> float:
	return data.mass if data != null else 0.0


## True when the prop is not moving, not being pushed and not tumbling.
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


## Half extents (x, z) of the collider footprint in the prop's own (upright) axes; after a tumble, the box's outline
## seen from above.
func get_footprint_extents() -> Vector2:
	return Vector2(_size.x, _size.z) * 0.5


## Full size of the collider box in the prop's own (upright) axes; after a tumble, the bounds of the box as it lies.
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


func _physics_process(engine_delta: float) -> void:
	if data == null or _copy:
		set_physics_process(false)
		return
	# Story 037: the prop's own time step (its zone's scale x the engine step).
	var delta: float = engine_delta * _latch_time_scale()
	if _tumble != null:
		_scale_tumble_body(_time_scale)
		_tumble_step(delta)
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


## Time scale the prop runs at (its zone's this physics frame; 1.0 outside every zone). Story 037.
func get_time_scale() -> float:
	return _time_scale


## Asks TimeZones for the scale at the box's centre (the tumble body's while it tumbles) and keeps it for the frame.
func _latch_time_scale() -> float:
	if _time_zones == null or not is_instance_valid(_time_zones):
		_time_zones = TimeZones.find_for(self)
	var center: Vector3 = (_tumble.global_transform * _box.get_center()) if _tumble != null \
			else global_position + Vector3.UP * _box_center_y
	_time_scale = 1.0 if _time_zones == null else _time_zones.time_scale_at(center)
	return _time_scale


## Story 037: puts the tumble body on time_scale (TimeZoneBody). The last step's velocity and spin (world units, for the
## contact impact and the chain hand-on) follow the same change; they are cleared while frozen.
func _scale_tumble_body(time_scale: float) -> void:
	var old: float = _tumble_time.time_scale
	if not _tumble_time.update(time_scale):
		return
	var now: float = _tumble_time.time_scale
	if now <= 0.0:
		_tumble_prev_velocity = Vector3.ZERO
		_tumble_prev_spin = Vector3.ZERO
	elif old <= 0.0:
		_tumble_prev_velocity = _tumble.linear_velocity
		_tumble_prev_spin = _tumble.angular_velocity
	else:
		_tumble_prev_velocity *= now / old
		_tumble_prev_spin *= now / old


## Normal-time damping of the tumble body (the settle damping once damped), applied at its zone's scale.
func _apply_tumble_time() -> void:
	var linear: float = data.tumble_settle_damp if _tumble_damped else data.tumble_linear_damp
	var angular: float = data.tumble_settle_damp if _tumble_damped else data.tumble_angular_damp
	_tumble_time.set_damping(linear, angular)


## The scale the tumble body's velocities are in now (1.0 while not tumbling; 0 while frozen).
func _tumble_s() -> float:
	return 1.0 if _tumble_time == null else _tumble_time.time_scale


## Linear speed of the tumble body in its own time units (m/s of its zone's time; kept while frozen).
func get_tumble_local_speed() -> float:
	return 0.0 if _tumble_time == null else _tumble_time.own_linear_velocity().length()


## The tumble body's time driver (null while not tumbling), for probes.
func get_tumble_time() -> TimeZoneBody:
	return _tumble_time


func _arm(world_point: Vector3) -> Vector3:
	return Vector3(world_point.x - global_position.x, 0.0, world_point.z - global_position.z)


func _add_impulse(linear: Vector3, angular: float) -> void:
	_velocity += linear / data.mass
	_spin += angular / _inertia
	var speed: float = _velocity.length()
	var speed_cap: float = data.max_speed
	var cap: float = deg_to_rad(data.max_turn_rate)
	if _knocked:
		speed_cap = maxf(data.max_speed, data.knock_max_speed)
		cap = deg_to_rad(maxf(data.max_turn_rate, data.knock_spin_degrees))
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
## One query object per prop, its exclusion list built once per physics frame for all props.
func _ground_query() -> PhysicsRayQueryParameters3D:
	var frame: int = Engine.get_physics_frames()
	if frame != _ground_skip_frame:
		_ground_skip_frame = frame
		var skip: Array[RID] = []
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			skip.append_array((node as PushableProp).get_body_rids())
		_ground_skip = skip
	if _ground_ray == null:
		_ground_ray = PhysicsRayQueryParameters3D.new()
		_ground_ray.collision_mask = data.ledge_ground_mask
		_ground_ray.hit_from_inside = false
		_ground_ray.hit_back_faces = false
	if _ground_ray_frame != frame:
		_ground_ray_frame = frame
		_ground_ray.exclude = _ground_skip
	return _ground_ray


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
	query.transform = Transform3D(new_basis, global_position) * _shape_node.transform
	query.collision_mask = data.collision_mask | _net_mask
	query.exclude = [get_rid()]
	# A turn that swings part of the footprint over a ledge is refused like one into a wall.
	if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() and not _turn_hangs(new_basis):
		global_basis = new_basis
	else:
		_rotation_blocked = true
		_spin = 0.0


# ---------------------------------------------------------------------------------------------------------------
# Blast tumble (story 039)
# ---------------------------------------------------------------------------------------------------------------

## Hands the prop to Jolt: a RigidBody3D in the pose it stands in, the full box of the visual, this kind's mass and
## surface, and the slide and turn it has now. The prop's own collider leaves every layer until it settles.
func _begin_tumble() -> void:
	var pose: Transform3D = (global_transform * _pose.transform).orthonormalized()
	_tumble = RigidBody3D.new()
	_tumble.name = "Tumble"
	_tumble.top_level = true
	_tumble.mass = data.mass
	# A railing falling 16.8 m moves ~0.3 m a step: sweep it so it cannot pass through a thin floor or wall.
	_tumble.continuous_cd = true
	# Never asleep: one resting on a person who walks off falls; the rest check below ends the tumble instead.
	_tumble.can_sleep = false
	_tumble.linear_damp = data.tumble_linear_damp
	_tumble.angular_damp = data.tumble_angular_damp
	_tumble.collision_layer = data.collision_layer
	_tumble.collision_mask = data.collision_mask | _net_mask
	var material: PhysicsMaterial = PhysicsMaterial.new()
	material.friction = data.tumble_friction
	material.bounce = data.tumble_bounce
	_tumble.physics_material_override = material
	_tumble.contact_monitor = true
	_tumble.max_contacts_reported = data.tumble_max_contacts
	_tumble_box = BoxShape3D.new()
	_tumble_box.size = _box.size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = _tumble_box
	collision.position = _box.get_center()
	_tumble.add_child(collision)
	add_child(_tumble)
	_tumble.global_transform = pose
	# A heavy tumbling prop landing on a fallen bottle could squeeze it through the one-sided floor: they pass instead.
	for fallen: Node in get_tree().get_nodes_in_group(FALLEN_RIDER_GROUP):
		_tumble.add_collision_exception_with(fallen)
	# Story 037: the body starts on its zone's time (the kinematic slide and spin are in the prop's own time units).
	_tumble_time = TimeZoneBody.new(_tumble, data.blast_speed_cap, deg_to_rad(data.blast_spin_cap))
	_latch_time_scale()
	_tumble_time.adopt(_time_scale, _velocity, Vector3(0.0, _spin, 0.0))
	_tumble_prev_velocity = _tumble.linear_velocity
	_tumble_prev_spin = _tumble.angular_velocity
	_last_thud_age = -INF
	_tumble_start = pose
	_tumble_age = 0.0
	_tumble_still = 0.0
	_tumble_damped = false
	_unsticking = false
	_unstick_time = 0.0
	_unstick_gave_up = false
	collision_layer = 0
	collision_mask = 0
	_velocity = Vector3.ZERO
	_spin = 0.0
	_knocked = false
	_blocked = false
	_rotation_blocked = false
	_resting = false
	set_physics_process(true)


## One physics step of a tumble (world time): follow the body, drop the riders once tipped, guard against leaving the
## level, damp a long tumble down, and settle once it has been still and held for data.tumble_rest_seconds.
func _tumble_step(delta: float) -> void:
	var frame: int = Engine.get_physics_frames()
	if frame != _world_clock_frame:
		_world_clock_frame = frame
		_world_clock += delta
	_follow_tumble()
	_tumble_age += delta
	if not _riders.is_empty() and (get_up_tilt_degrees() > data.rider_drop_degrees or _riders_blocked()):
		_drop_riders()
	if _tumble.global_position.y < _tumble_start.origin.y - data.tumble_fall_limit:
		push_warning("PushableProp %s fell out of the level; put back where its tumble started" % name)
		_tumble.global_transform = _tumble_start
		_tumble.linear_velocity = Vector3.ZERO
		_tumble.angular_velocity = Vector3.ZERO
		_settle()
		return
	if not _tumble_damped and _tumble_age >= data.tumble_settle_after_seconds:
		_tumble_damped = true
		_apply_tumble_time()
	if _unsticking:
		_unstick_step(delta)
		return
	_tumble_contacts(delta)
	_tumble_prev_velocity = _tumble.linear_velocity
	_tumble_prev_spin = _tumble.angular_velocity
	# Story 037: compared in the body's own time units (a slowed body is not "still" just for being slow).
	var still: bool = _tumble_time.own_linear_velocity().length() < data.tumble_rest_speed \
			and rad_to_deg(_tumble_time.own_angular_velocity().length()) < data.tumble_rest_turn_rate
	_tumble_still = _tumble_still + delta if still else 0.0
	if _tumble_still >= data.tumble_rest_seconds and _is_held():
		if not _unstick_gave_up and _stuck_escape() != Vector3.ZERO:
			_unsticking = true
			_unstick_time = 0.0
			return
		_settle()


## One step of sliding a rested tumble body out of geometry it pokes into: while _stuck_escape() still finds some, it
## moves at data.settle_unstick_speed that way (Jolt moves it, so it slides and never passes through anything), for at
## most data.settle_unstick_max_seconds. Then it stops and has to rest again; if it is still stuck it gives up for this
## tumble with a warning naming what it hit, and settles where it rests.
func _unstick_step(delta: float) -> void:
	var escape: Vector3 = _stuck_escape()
	if escape != Vector3.ZERO and _unstick_time < data.settle_unstick_max_seconds:
		_unstick_time += delta
		_tumble.linear_velocity = escape * data.settle_unstick_speed * _tumble_s()
		_tumble.angular_velocity = Vector3.ZERO
		_tumble_still = 0.0
		_tumble_prev_velocity = _tumble.linear_velocity
		_tumble_prev_spin = Vector3.ZERO
		return
	if escape != Vector3.ZERO:
		_unstick_gave_up = true
		push_warning("PushableProp %s still pokes into geometry after %.2f s (%s); settling where it rests" % [name,
				_unstick_time, _stuck_reason])
	_unsticking = false
	_tumble.linear_velocity = Vector3.ZERO
	_tumble_prev_velocity = Vector3.ZERO
	_tumble_still = 0.0


## Puts the prop node (and so the visual and the riders) where the Jolt body is.
func _follow_tumble() -> void:
	global_transform = _tumble.global_transform * _pose.transform.affine_inverse()


## True when something on data.ledge_ground_mask (floor, bench, wall, another prop; not a person) is right under the
## tumble body: a ray from data.tumble_support_probe above to as far below one of the box's four lowest corners, or from
## its centre to that far under its lowest point, finds it. Rays rather than a lowered copy of the box, so a thin
## railing lying flat on a one-sided floor is held too.
func _is_held() -> bool:
	var pose: Transform3D = _tumble.global_transform
	var corners: Array[Vector3] = _box_corners(pose)
	corners.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = data.ledge_ground_mask
	ray.exclude = _settle_exclude()
	ray.hit_from_inside = false
	for i: int in 4:
		ray.from = corners[i] + Vector3.UP * data.tumble_support_probe
		ray.to = corners[i] + Vector3.DOWN * data.tumble_support_probe
		if not space.intersect_ray(ray).is_empty():
			return true
	var center: Vector3 = pose * _box.get_center()
	ray.from = center
	ray.to = Vector3(center.x, corners[0].y - data.tumble_support_probe, center.z)
	return not space.intersect_ray(ray).is_empty()


## Ends the tumble: the prop becomes the kinematic pushable in the pose the body rests in. Its frame turns upright again
## (world up, facing the most level of the box's own axes), its origin goes under the middle of the box's outline seen
## from above at the box's lowest point, and the Pose child keeps the tilt. The pushable collider is the box as it lies,
## data.ground_clearance smaller and data.settle_lift higher. The pose is first raised (up to data.settle_floor_snap)
## so the box's lowest corners sit on the surface under them: Jolt lets a resting body sink up to 0.02 m. Jolt never
## moves a kinematic body out of an overlap, so _unstick() has already moved the body out of any geometry it poked into.
func _settle() -> void:
	var pose: Transform3D = _tumble.global_transform.orthonormalized()
	pose.origin.y += _floor_snap(pose)
	_tumble.free()
	_tumble = null
	_tumble_time = null
	_tumble_box = null
	var axes: Array[Vector3] = [pose.basis.x, pose.basis.y, pose.basis.z]
	var up_index: int = 0
	for i: int in axes.size():
		if absf(axes[i].y) > absf(axes[up_index].y):
			up_index = i
	var side: Vector3 = Vector3.ZERO
	for i: int in axes.size():
		var flat: Vector3 = Vector3(axes[i].x, 0.0, axes[i].z)
		if i != up_index and flat.length_squared() > side.length_squared():
			side = flat
	side = side.normalized() if side.length_squared() > 0.000001 else Vector3.RIGHT
	var frame: Basis = Basis(side, Vector3.UP, side.cross(Vector3.UP))
	var to_frame: Basis = frame.transposed()
	var bounds: AABB = AABB(to_frame * (pose * _box.get_endpoint(0)), Vector3.ZERO)
	for i: int in range(1, 8):
		bounds = bounds.expand(to_frame * (pose * _box.get_endpoint(i)))
	var middle: Vector3 = bounds.get_center()
	global_transform = Transform3D(frame, frame * Vector3(middle.x, bounds.position.y, middle.z))
	_pose.transform = global_transform.affine_inverse() * pose
	_fit_lying_collider()
	_lying = true
	_size = bounds.size
	_box_center_y = bounds.size.y * 0.5
	_fit_footprint()
	collision_layer = data.collision_layer
	collision_mask = data.collision_mask | _net_mask
	_velocity = Vector3.ZERO
	_spin = 0.0
	_knocked = false
	_blocked = false
	_rotation_blocked = false
	_resting = true
	set_physics_process(false)
	settled.emit()


## The pushable collider of a prop lying in its Pose after a tumble: the box as it lies, data.ground_clearance smaller and
## data.settle_lift higher.
func _fit_lying_collider() -> void:
	var collider: BoxShape3D = _shape_node.shape as BoxShape3D
	var shrunk: Vector3 = _box.size - Vector3.ONE * data.ground_clearance
	collider.size = Vector3(maxf(shrunk.x, 0.05), maxf(shrunk.y, 0.05), maxf(shrunk.z, 0.05))
	_shape_node.transform = Transform3D(Basis.IDENTITY, Vector3.UP * data.settle_lift) * _pose.transform \
			* Transform3D(Basis.IDENTITY, _box.get_center())


## World-space angular velocity change from an angular impulse (N m s) on the solid box of this prop's mass whose
## axes are `axes`: R I^-1 R^T, with the box's principal moments m (b^2 + c^2) / 12.
func _world_inverse_inertia(axes: Basis, angular_impulse: Vector3) -> Vector3:
	var size: Vector3 = _box.size
	var moments: Vector3 = Vector3(size.y * size.y + size.z * size.z, size.x * size.x + size.z * size.z,
			size.x * size.x + size.y * size.y) * (data.mass / 12.0)
	var local: Vector3 = axes.transposed() * angular_impulse
	local = Vector3(local.x / maxf(moments.x, 0.0001), local.y / maxf(moments.y, 0.0001), local.z / maxf(moments.z, 0.0001))
	return axes * local


## Drops every rider: each becomes a FallenRider (a small rigid body, a box around its mesh, data.rider_mass) under the
## prop's parent, moving as the prop's surface moved where it sat, on no physics layer and colliding with
## data.rider_collision_mask (so the player, on layer 1, can kick it; enemies, blasts and bullets never see it). One
## that would start on the far side of a wall, floor or ceiling from the prop's centre starts on the near side.
func _drop_riders() -> void:
	var parent: Node = get_parent()
	var count: int = 0
	for rider: Node3D in _riders:
		if not is_instance_valid(rider) or parent == null:
			continue
		var frame: Transform3D = rider.global_transform.orthonormalized()
		var bounds: AABB = _rider_bounds(rider, frame)
		var body: FallenRider = FallenRider.new()
		body.name = "Fallen_%s" % rider.name
		body.add_to_group(FALLEN_RIDER_GROUP)
		body.mass = data.rider_mass
		body.continuous_cd = true
		body.collision_layer = 0
		body.collision_mask = data.rider_collision_mask
		var material: PhysicsMaterial = PhysicsMaterial.new()
		material.friction = data.rider_friction
		material.bounce = data.rider_bounce
		body.physics_material_override = material
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(maxf(bounds.size.x, data.rider_min_size), maxf(bounds.size.y, data.rider_min_size),
				maxf(bounds.size.z, data.rider_min_size))
		var collision: CollisionShape3D = CollisionShape3D.new()
		collision.shape = box
		body.add_child(collision)
		parent.add_child(body)
		var place: Transform3D = frame * Transform3D(Basis.IDENTITY, bounds.get_center())
		var radius: float = maxf(box.size.x, maxf(box.size.y, box.size.z)) * 0.5
		place.origin = _clear_of_walls(place.origin, radius)
		body.global_transform = place
		body.rest_lift = radius
		for node: Node in get_tree().get_nodes_in_group(GROUP):
			var prop: PushableProp = node as PushableProp
			if prop._tumble != null:
				body.add_collision_exception_with(prop._tumble)
		var floor_ray: PhysicsRayQueryParameters3D = _ground_query()
		floor_ray.from = place.origin
		floor_ray.to = place.origin + Vector3.DOWN * data.tumble_fall_limit
		var floor_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(floor_ray)
		if floor_hit.is_empty():
			body.out_y = place.origin.y - data.tumble_fall_limit
		else:
			body.floor_point = floor_hit["position"]
			body.has_floor = true
			body.out_y = body.floor_point.y - data.rider_fall_limit
		if _tumble != null:
			# Story 037: the rider leaves on the prop's time, capped in own units (not slowed a second time).
			var lever: Vector3 = body.global_position - _tumble.global_transform * _box.get_center()
			var own_spin: Vector3 = _tumble_time.own_angular_velocity()
			var own: Vector3 = (_tumble_time.own_linear_velocity() + own_spin.cross(lever)).limit_length(data.rider_max_speed)
			body.adopt_time(_tumble_time.time_scale, own, own_spin, data.rider_max_speed)
		elif _copy:
			# Story 050: a client's copy drops its riders itself (cosmetic), at the copy's drawn velocity.
			body.linear_velocity = _copy_velocity.limit_length(data.rider_max_speed)
		rider.reparent(body, true)
		count += 1
	_riders.clear()
	if count > 0:
		riders_dropped.emit(count)


## Bounds of a rider's meshes in `frame` (its own orthonormal frame, so its scale is in the size).
func _rider_bounds(rider: Node3D, frame: Transform3D) -> AABB:
	var inverse: Transform3D = frame.affine_inverse()
	var meshes: Array[Node] = rider.find_children("*", "MeshInstance3D", true, false)
	if rider is MeshInstance3D:
		meshes.append(rider)
	var bounds: AABB = AABB()
	var first: bool = true
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var part: AABB = (inverse * mesh.global_transform) * mesh.mesh.get_aabb()
		bounds = part if first else bounds.merge(part)
		first = false
	return bounds


## Adds an impulse (N s) at a world point to the tumble body: linear and (scaled by data.blast_spin_factor) angular,
## capped at data.blast_speed_cap and data.blast_spin_cap.
func _add_tumble_impulse(world_point: Vector3, impulse: Vector3) -> void:
	var pose: Transform3D = _tumble.global_transform
	var center: Vector3 = pose * _box.get_center()
	var turn: Vector3 = _world_inverse_inertia(pose.basis, (world_point - center).cross(impulse)) * data.blast_spin_factor
	# Story 037: the impulse and the caps act in the body's own time units (stored while frozen).
	_tumble_time.add_own_velocity(impulse / data.mass, turn, data.blast_speed_cap, deg_to_rad(data.blast_spin_cap))
	_tumble_still = 0.0
	_tumble_prev_velocity = _tumble.linear_velocity
	_tumble_prev_spin = _tumble.angular_velocity


## This step's contacts of the tumble body: the landing thud, and the momentum handed on to a prop it strikes.
func _tumble_contacts(delta: float) -> void:
	# Story 037: a body frozen by a zone of scale ~0 makes no impacts, thuds or hand-ons.
	if _tumble_time.is_frozen() or _tumble.get_contact_count() == 0:
		return
	# The velocity change of this step that gravity did not make came from the contacts: that is the impact.
	# Story 037: in the body's own time units (gravity's world share this step is g x scale x its own delta).
	var s: float = _tumble_s()
	var impact: float = (_tumble.linear_velocity - _tumble_prev_velocity - get_gravity() * s * delta).length() / s
	_try_thud(impact)
	for body: Node3D in _tumble.get_colliding_bodies():
		var other: PushableProp = body as PushableProp
		if other != null and other != self and other.data != null and other._tumble == null:
			_hand_on(other)


## Plays the thud for an impact of `impact` m/s: none below data.thud_min_speed or within data.thud_cooldown_seconds of
## the last one; the volume rises from data.thud_min_volume_db to data.thud_max_volume_db at data.thud_full_speed.
## Positional, on data.thud_bus, at the box's centre.
func _try_thud(impact: float) -> void:
	if _thud == null or impact < data.thud_min_speed:
		return
	if _tumble_age - _last_thud_age < data.thud_cooldown_seconds:
		return
	_last_thud_age = _tumble_age
	var full: float = maxf(data.thud_full_speed, data.thud_min_speed + 0.01)
	var share: float = clampf(inverse_lerp(data.thud_min_speed, full, impact), 0.0, 1.0)
	_thud.volume_db = lerpf(data.thud_min_volume_db, data.thud_max_volume_db, share)
	_thud.global_position = _tumble.global_transform * _box.get_center()
	_thud.play()
	thudded.emit(impact)


## Hands this tumbling prop's momentum on to `other`, a prop it strikes that is not tumbling (story 039 chain hit). The
## approach speed along the line from this prop's centre to the contact point (taken before this step's collision, spin
## included, less the struck prop's own speed there) gives the exchange impulse
## j = (1 + data.chain_bounce) v / (1/m1 + 1/m2) at the contact. From data.chain_tumble_speed the struck prop tumbles
## (strike); from data.chain_knock_min_speed it only takes the flat knock; slower contacts (leaning, resting) do
## nothing. Jolt stopped this prop as if the struck one were a wall, so it gets back the speed along the line that the
## exchange leaves it. One hand-on per pair within data.chain_pair_window_seconds, either way round (no ping-pong).
func _hand_on(other: PushableProp) -> void:
	if _chained_recently(other) or other._chained_recently(self):
		return
	var center: Vector3 = _tumble.global_transform * _box.get_center()
	var point: Vector3 = other.closest_box_point(center)
	var line: Vector3 = point - center
	if line.length_squared() < 0.000001:
		line = other._shape_node.global_position - center
	if line.length_squared() < 0.000001:
		return
	line = line.normalized()
	# Story 037: both props in their own time units (this one's last step is in world units at its scale; the struck,
	# kinematic one's point velocity is in its own units already), so a chain inside a zone behaves as outside.
	var s: float = maxf(_tumble_s(), TimeZoneBody.FREEZE_BELOW)
	var mine: float = (_tumble_prev_velocity + _tumble_prev_spin.cross(point - center)).dot(line) / s
	var approach: float = mine - other.get_point_velocity(point).dot(line)
	if approach < data.chain_knock_min_speed:
		return
	_mark_chain(other)
	var j: float = (1.0 + data.chain_bounce) * approach / (1.0 / data.mass + 1.0 / other.data.mass)
	if approach >= data.chain_tumble_speed:
		other.strike(point, line * j)
	else:
		other.apply_impulse_at(point, line * j)
	var after: float = _tumble_prev_velocity.dot(line) / s - j / data.mass
	_tumble.linear_velocity += line * (after * s - _tumble.linear_velocity.dot(line))


## True when this prop handed on to (or took from) `other` within data.chain_pair_window_seconds of world time.
func _chained_recently(other: PushableProp) -> bool:
	if data == null or not _chain_times.has(other.get_instance_id()):
		return false
	return _world_clock - float(_chain_times[other.get_instance_id()]) < data.chain_pair_window_seconds


func _mark_chain(other: PushableProp) -> void:
	_chain_times[other.get_instance_id()] = _world_clock
	other._chain_times[get_instance_id()] = _world_clock


## The eight corners of the full box at `pose` (the tumble body's transform), in world space.
func _box_corners(pose: Transform3D) -> Array[Vector3]:
	var corners: Array[Vector3] = []
	for i: int in 8:
		corners.append(pose * _box.get_endpoint(i))
	return corners


## Bodies the rest checks ignore: this prop's own and the player's.
func _settle_exclude() -> Array[RID]:
	var skip: Array[RID] = get_body_rids()
	for node: Node in get_tree().get_nodes_in_group(PLAYER_GROUP):
		var body: CollisionObject3D = node as CollisionObject3D
		if body != null:
			skip.append(body.get_rid())
	return skip


## Metres to raise the rested box at `pose` so its four lowest corners sit on the surface under them (rays from
## data.settle_floor_snap above each corner down to it, on data.settle_clear_mask), at most data.settle_floor_snap.
func _floor_snap(pose: Transform3D) -> float:
	var corners: Array[Vector3] = _box_corners(pose)
	corners.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = data.settle_clear_mask
	ray.exclude = _settle_exclude()
	ray.hit_from_inside = false
	ray.hit_back_faces = false
	var lift: float = 0.0
	for i: int in 4:
		ray.from = corners[i] + Vector3.UP * data.settle_floor_snap
		ray.to = corners[i]
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty():
			lift = maxf(lift, (hit["position"] as Vector3).y - corners[i].y)
	return minf(lift, data.settle_floor_snap)


## The direction (unit) in which the rested tumble body must slide to stop poking into geometry on
## data.settle_clear_mask; ZERO when it pokes into nothing. Records what it found in _stuck_reason. Two tests, both
## allowing data.settle_inside_tolerance of touching or sinking (Jolt lets a resting body sink up to 0.02 m):
## - a ray from the box's centre to each corner pulled in by the tolerance along every box axis, with back faces (a
##   corner pushed up through a one-sided bench seat from below counts): slide sideways, away from where it hit;
## - the box shrunk by the tolerance on every side overlapping anything: slide along the contact's normal.
func _stuck_escape() -> Vector3:
	var pose: Transform3D = _tumble.global_transform
	var middle: Vector3 = _box.get_center()
	var center: Vector3 = pose * middle
	var half: Vector3 = _box.size * 0.5 - Vector3.ONE * data.settle_inside_tolerance
	half = Vector3(maxf(half.x, 0.0), maxf(half.y, 0.0), maxf(half.z, 0.0))
	var skip: Array[RID] = _settle_exclude()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = data.settle_clear_mask
	ray.exclude = skip
	ray.hit_back_faces = true
	ray.hit_from_inside = false
	ray.from = center
	for i: int in 8:
		var side: Vector3 = (_box.get_endpoint(i) - middle).sign()
		ray.to = pose * (middle + side * half)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			continue
		_stuck_reason = "corner ray hit %s at %s, normal %s" % [hit["collider"], hit["position"], hit["normal"]]
		var away: Vector3 = center - (hit["position"] as Vector3)
		away.y = 0.0
		if away.length_squared() < 0.000001:
			away = Vector3(center.x - ray.to.x, 0.0, center.z - ray.to.z)
		return away.normalized() if away.length_squared() > 0.000001 else Vector3.UP
	var shrunk: BoxShape3D = BoxShape3D.new()
	shrunk.size = Vector3(maxf(half.x * 2.0, 0.01), maxf(half.y * 2.0, 0.01), maxf(half.z * 2.0, 0.01))
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shrunk
	query.transform = Transform3D(pose.basis, center)
	query.collision_mask = data.settle_clear_mask
	query.exclude = skip
	var rest: Dictionary = space.get_rest_info(query)
	if rest.is_empty():
		return Vector3.ZERO
	var normal: Vector3 = rest["normal"]
	_stuck_reason = "shrunk box overlaps %s at %s, normal %s" % [instance_from_id(int(rest["collider_id"])), rest["point"], normal]
	return normal.normalized() if normal.length_squared() > 0.000001 else Vector3.UP


## True when geometry (data.rider_collision_mask, back faces too) lies between the tumble box's centre and one of the
## riders: the table carried it into a wall or ceiling, so the riders fall off now, on the near side.
func _riders_blocked() -> bool:
	var center: Vector3 = _tumble.global_transform * _box.get_center()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = data.rider_collision_mask
	ray.exclude = _settle_exclude()
	ray.hit_back_faces = true
	ray.from = center
	for rider: Node3D in _riders:
		if not is_instance_valid(rider):
			continue
		ray.to = rider.global_position
		if not space.intersect_ray(ray).is_empty():
			return true
	return false


## `point` (where a dropped rider would start) pulled back toward the prop's box centre, to `radius` short of the first
## geometry (data.rider_collision_mask, back faces too) between them, so it never starts beyond a wall, floor or ceiling.
func _clear_of_walls(point: Vector3, radius: float) -> Vector3:
	var pose: Transform3D = _tumble.global_transform if _tumble != null else global_transform * _pose.transform
	var center: Vector3 = pose * _box.get_center()
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(center, point, data.rider_collision_mask,
			_settle_exclude())
	ray.hit_back_faces = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return point
	return (hit["position"] as Vector3) + (center - point).normalized() * radius


# ---------------------------------------------------------------------------------------------------------------
# Online (story 050): the host's net mask, and a client's copy
# ---------------------------------------------------------------------------------------------------------------

## Story 050 (host, PropSync): extra physics layers this prop collides with, OR'd onto data.collision_mask for the
## kinematic move, the turn check and the tumble body (the teammate bodies' layer). Never called in solo.
func set_net_collision_mask(mask: int) -> void:
	_net_mask = mask
	if data == null:
		return
	if _tumble != null:
		_tumble.collision_mask = data.collision_mask | _net_mask
	else:
		collision_mask = data.collision_mask | _net_mask


## True once a tumble has landed the prop (its pushable collider is the box as it lies, not the upright box).
func is_lying() -> bool:
	return _lying


## The drawn pose: the "Pose" child's world transform (the visual and the riders; while tumbling, the tumble body's
## transform as of the last physics step).
func get_drawn_transform() -> Transform3D:
	return _pose.global_transform if _pose != null else global_transform


## The "Pose" child's transform under the prop (identity until the first tumble lands it).
func get_pose_transform() -> Transform3D:
	return _pose.transform if _pose != null else Transform3D.IDENTITY


## Story 050 (probes): the collider standing for the prop now, {transform (world, at the box centre), size, layer}: the
## tumble body's box while tumbling, else the pushable collider.
func get_collider_box() -> Dictionary:
	if _tumble != null:
		return {&"transform": _tumble.global_transform * Transform3D(Basis.IDENTITY, _box.get_center()), &"size": _box.size,
				&"layer": _tumble.collision_layer}
	if _shape_node == null:
		return {}
	return {&"transform": _shape_node.global_transform, &"size": (_shape_node.shape as BoxShape3D).size,
			&"layer": collision_layer}


## Story 050 (a client, PropSync): makes this prop a copy of the host's. It never simulates again: no physics step, no
## push, knock, blast throw or strike (they return at once), no Jolt tumble body, no ledge check, no TimeZoneBody. It
## stays on its layer and collides where copy_set_pose puts it. Call once the level is built, before anything moved it.
func make_copy() -> void:
	if _copy or data == null or _shape_node == null:
		return
	_copy = true
	set_physics_process(false)
	_velocity = Vector3.ZERO
	_spin = 0.0
	_knocked = false
	_resting = true
	_copy_upright_shape = _shape_node.transform
	_copy_upright_box = (_shape_node.shape as BoxShape3D).size
	_copy_upright_size = _size
	_copy_upright_center_y = _box_center_y
	_copy_shape_state = 0
	_copy_shape_pose = _pose.transform


## True for a client's copy of a host prop.
func is_copy() -> bool:
	return _copy


## Story 050 (a copy): puts the visual at [param drawn] (the host's Pose world transform) with the Pose child at
## [param pose_local], so the prop's frame is drawn x pose_local^-1. The collider follows as on the host: the full box at
## the Pose while [param tumbling] (the tumble body's), the lying box once a tumble has landed it ([param lying]), else the
## upright box. [param velocity] (m/s) is what riders falling off it now leave with.
func copy_set_pose(drawn: Transform3D, pose_local: Transform3D, tumbling: bool, lying: bool, velocity: Vector3) -> void:
	if not _copy:
		return
	_copy_velocity = velocity
	_pose.transform = pose_local
	global_transform = drawn * pose_local.affine_inverse()
	var state: int = 2 if tumbling else (1 if lying else 0)
	if state == _copy_shape_state and (state == 0 or pose_local.is_equal_approx(_copy_shape_pose)):
		return
	_copy_shape_state = state
	_copy_shape_pose = pose_local
	var collider: BoxShape3D = _shape_node.shape as BoxShape3D
	if state == 2:
		collider.size = _box.size
		_shape_node.transform = pose_local * Transform3D(Basis.IDENTITY, _box.get_center())
		return
	if state == 1:
		_fit_lying_collider()
		var bounds: AABB = AABB(pose_local * _box.get_endpoint(0), Vector3.ZERO)
		for i: int in range(1, 8):
			bounds = bounds.expand(pose_local * _box.get_endpoint(i))
		_size = bounds.size
		_box_center_y = bounds.size.y * 0.5
		_lying = true
	else:
		collider.size = _copy_upright_box
		_shape_node.transform = _copy_upright_shape
		_size = _copy_upright_size
		_box_center_y = _copy_upright_center_y
		_lying = false
	_fit_footprint()


## Story 050 (a copy): drops its riders here (the host's dropped theirs): a local, cosmetic drop as FallenRider bodies
## leaving at the copy's drawn velocity. Returns how many fell (0 when it has none, or is not a copy).
func copy_drop_riders() -> int:
	if not _copy or _riders.is_empty():
		return 0
	var count: int = _riders.size()
	_drop_riders()
	return count


## A bottle or bowl that fell off its table (story 039): a small rigid body. If it ever drops below out_y (set from
## PushablePropData.rider_fall_limit under the floor beneath where it fell off) it is put back on that floor, or removed
## when there was no floor, with a warning. It stops checking while asleep.
class FallenRider extends RigidBody3D:
	## The floor under the point where it fell off (valid when has_floor).
	var floor_point: Vector3 = Vector3.ZERO
	var has_floor: bool = false
	## Height below which it counts as out of the level.
	var out_y: float = -INF
	## Metres above floor_point it is put back at (half its largest side).
	var rest_lift: float = 0.0
	## Story 037: puts the rider on its zone's time (its damping and can_sleep at normal time are read in _ready).
	var _time: TimeZoneBody
	var _zones: TimeZones

	func _ready() -> void:
		_time = TimeZoneBody.new(self)
		sleeping_state_changed.connect(_on_sleeping_state_changed)

	## Story 037: starts on the time of the prop it fell off (velocities in own units; frozen below the threshold).
	func adopt_time(time_scale_now: float, own_linear: Vector3, own_angular: Vector3, own_speed_cap: float) -> void:
		_time.speed_cap = own_speed_cap
		_time.adopt(time_scale_now, own_linear, own_angular)
		set_physics_process(true)

	## The scale its velocities are in now (1.0 at normal time, 0 while frozen).
	func get_time_scale() -> float:
		return 1.0 if _time == null else _time.time_scale

	func _on_sleeping_state_changed() -> void:
		# Story 037: keeps checking while on a zone's time, so the zone's end puts it back on normal time.
		set_physics_process(not sleeping or not is_equal_approx(get_time_scale(), 1.0))

	func _physics_process(_delta: float) -> void:
		# Story 037: a rider falling off a prop that tumbles in a zone falls on the zone's time too.
		if _zones == null or not is_instance_valid(_zones):
			_zones = TimeZones.find_for(self)
		_time.update(1.0 if _zones == null else _zones.time_scale_at(global_position))
		if sleeping and is_equal_approx(get_time_scale(), 1.0):
			set_physics_process(false)
		if global_position.y >= out_y:
			return
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		if not has_floor:
			push_warning("Fallen rider %s left the level at %s; removed" % [name, global_position])
			queue_free()
			return
		push_warning("Fallen rider %s left the level at %s; put back on the floor at %s" % [name, global_position, floor_point])
		global_position = floor_point + Vector3.UP * rest_lift

