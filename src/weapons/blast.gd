class_name Blast
extends RefCounted
## Who a grenade blast reaches and how hard (story 035). A plain class: the grenade calls reach() at its blast and
## applies the hits; a probe can drive it with a few bodies in a physics world.
##
## Rules:
## - Every body with take_hit() (an enemy, the player, a test dummy) inside the blast radius is reached once, however
##   many of its colliders overlap the blast. A body whose collider's parent has take_hit() counts as that parent.
## - A target is reached only if a line from the blast centre (lifted off the surface it hit) gets to it. Walls and
##   props block it; other targets never do. Up to three points on the target are tried (nearest axis point, centre,
##   top), so a low table in between does not hide a standing enemy's head.
## - Distance is measured to the target's surface, so a blast at an enemy's feet or on its chest is at distance 0.
## - Damage and push fall off linearly from 1 inside the inner radius to edge_fraction at the blast radius.
## - Pushable props (story 021) in the radius and in line of the centre are reported apart, for the push only.

## Most overlap queries one blast makes (each reads GrenadeData.max_overlap_results colliders).
const MAX_BATCHES: int = 16

## One body the blast reached.
class Hit:
	## The node that takes the hit (has take_hit()), or the PushableProp for a prop.
	var target: Node3D
	## The collision object reported as the hit's collider (the target's first body in the overlap).
	var collider: CollisionObject3D
	## Closest point of the target's shapes to the centre (on its surface; the centre itself when inside).
	var point: Vector3
	## The matching point inside the target (on its shape's axis), aimed at first by the line-of-sight ray.
	var axis_point: Vector3
	## Unit direction from the centre out to the target (the push direction).
	var direction: Vector3
	## Metres from the centre to the target's surface (0 when the centre is inside it).
	var distance: float
	## 0..1 share of the full damage and push at that distance.
	var falloff: float


## What one blast reached: damageable targets nearest first, and pushable props nearest first.
class Result:
	var hits: Array[Hit] = []
	var props: Array[Hit] = []


## Share of the full damage at `distance`: 1 inside inner_radius, then linear down to edge_fraction at radius, and 0
## beyond radius.
static func falloff(distance: float, inner_radius: float, radius: float, edge_fraction: float) -> float:
	if distance > radius:
		return 0.0
	if distance <= inner_radius:
		return 1.0
	var t: float = (distance - inner_radius) / maxf(radius - inner_radius, 0.0001)
	return lerpf(1.0, edge_fraction, clampf(t, 0.0, 1.0))


## Finds every target and prop the blast at `center` reaches. `normal` is the surface normal where it went off
## (Vector3.UP in the air); `radius_scale` grows both radii (an Overdosed launcher, GrenadeData.overdose_radius_multiplier).
static func reach(space: PhysicsDirectSpaceState3D, center: Vector3, normal: Vector3, data: GrenadeData,
		radius_scale: float = 1.0) -> Result:
	var result: Result = Result.new()
	if space == null or data == null:
		return result
	var radius: float = data.blast_radius * radius_scale
	var inner: float = data.inner_radius * radius_scale
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = radius
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, center)
	# Story 039: the balcony walls stop people only; a blast reaches and sees through them.
	query.collision_mask = data.collision_mask & ~BuyStation.LAYER_INTERACT & ~LevelBase.LAYER_PEOPLE_BARRIER \
			& ~LevelBase.LAYER_PLAYER_BARRIER & ~LevelBase.LAYER_TEAMMATE_BODY
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var overlaps: Array[Dictionary] = _overlaps(space, query, maxi(data.max_overlap_results, 1))
	# Group the overlapping bodies by the node that takes the hit (instance id -> bodies), keeping first-seen order.
	var targets: Dictionary[int, Node3D] = {}
	var target_bodies: Dictionary[int, Array] = {}
	var props: Dictionary[int, PushableProp] = {}
	var target_rids: Array[RID] = []
	for overlap: Dictionary in overlaps:
		var body: CollisionObject3D = overlap.get("collider") as CollisionObject3D
		if body == null:
			continue
		# A prop, or the Jolt body of a prop a blast is tumbling (story 039): both are the prop.
		var as_prop: PushableProp = PushableProp.from_body(body)
		if as_prop != null:
			props[as_prop.get_instance_id()] = as_prop
			continue
		var target: Node3D = _target_of(body)
		if target == null:
			continue
		var id: int = target.get_instance_id()
		if not targets.has(id):
			targets[id] = target
			target_bodies[id] = []
		if not (target_bodies[id] as Array).has(body):
			(target_bodies[id] as Array).append(body)
			target_rids.append(body.get_rid())
	var lifted: Vector3 = center + normal.normalized() * data.center_lift if normal != Vector3.ZERO else center
	for id: int in targets:
		var hit: Hit = _measure(center, target_bodies[id] as Array, targets[id])
		hit.falloff = falloff(hit.distance, inner, radius, data.edge_fraction)
		if hit.falloff <= 0.0:
			continue
		if not _in_line(space, lifted, _sight_points(target_bodies[id] as Array, hit), target_rids, data.collision_mask & ~LevelBase.LAYER_PEOPLE_BARRIER & ~LevelBase.LAYER_PLAYER_BARRIER
				& ~LevelBase.LAYER_TEAMMATE_BODY):
			continue
		result.hits.append(hit)
	for id: int in props:
		var prop: PushableProp = props[id]
		var bodies: Array = [prop]
		var hit: Hit = _measure(center, bodies, prop)
		hit.falloff = falloff(hit.distance, inner, radius, data.edge_fraction)
		if hit.falloff <= 0.0:
			continue
		var skip: Array[RID] = target_rids.duplicate()
		skip.append_array(prop.get_body_rids())
		if not _in_line(space, lifted, _sight_points(bodies, hit), skip, data.collision_mask & ~LevelBase.LAYER_PEOPLE_BARRIER & ~LevelBase.LAYER_PLAYER_BARRIER
				& ~LevelBase.LAYER_TEAMMATE_BODY):
			continue
		result.props.append(hit)
	result.hits.sort_custom(func(a: Hit, b: Hit) -> bool: return a.distance < b.distance)
	result.props.sort_custom(func(a: Hit, b: Hit) -> bool: return a.distance < b.distance)
	return result


## The node that takes the hit for this body: the body itself or its parent when either has take_hit(); else null.
## Every body overlapping the query. One query returns at most `batch` shapes, and a level's geometry alone can fill
## that (the plaza has 130+ shapes within 5 m), dropping enemies at random; so the query is repeated with the bodies
## already seen excluded, until a batch comes back short. MAX_BATCHES bounds it.
static func _overlaps(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, batch: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var seen: Array[RID] = []
	for i: int in MAX_BATCHES:
		query.exclude = seen
		var found: Array[Dictionary] = space.intersect_shape(query, batch)
		for overlap: Dictionary in found:
			all.append(overlap)
			var rid: RID = overlap.get("rid", RID())
			if rid.is_valid() and not seen.has(rid):
				seen.append(rid)
		if found.size() < batch:
			break
	return all


static func _target_of(body: CollisionObject3D) -> Node3D:
	if body.has_method("take_hit"):
		return body
	var parent: Node = body.get_parent()
	if parent is Node3D and parent.has_method("take_hit"):
		return parent as Node3D
	return null


## Measures the target's nearest surface point to the centre over all its bodies' shapes.
static func _measure(center: Vector3, bodies: Array, target: Node3D) -> Hit:
	var hit: Hit = Hit.new()
	hit.target = target
	hit.collider = bodies[0] as CollisionObject3D
	hit.distance = INF
	var axis_point: Vector3 = target.global_position
	for body: CollisionObject3D in bodies:
		var shapes: Array[CollisionShape3D] = _shapes_of(body)
		if shapes.is_empty():
			var d: float = center.distance_to(body.global_position)
			if d < hit.distance:
				hit.distance = d
				hit.point = body.global_position
				axis_point = body.global_position
			continue
		for shape_node: CollisionShape3D in shapes:
			var m: Array = _closest_on_shape(shape_node, center)
			if float(m[2]) < hit.distance:
				hit.point = m[0]
				axis_point = m[1]
				hit.distance = m[2]
	if hit.distance == INF:
		hit.distance = center.distance_to(target.global_position)
		hit.point = target.global_position
	hit.axis_point = axis_point
	var out: Vector3 = axis_point - center
	if out.length() < 0.001:
		out = target.global_position - center
	hit.direction = out.normalized() if out.length() >= 0.001 else Vector3.UP
	return hit


## The enabled CollisionShape3D children of a body.
static func _shapes_of(body: CollisionObject3D) -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	for child: Node in body.get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node != null and shape_node.shape != null and not shape_node.disabled:
			shapes.append(shape_node)
	return shapes


## [surface point, inner point, distance] of a shape to `p`. Capsules, cylinders and spheres measure to their axis
## minus the radius; boxes clamp into their extents; other shapes measure to their origin.
static func _closest_on_shape(shape_node: CollisionShape3D, p: Vector3) -> Array:
	var xf: Transform3D = shape_node.global_transform
	var shape: Shape3D = shape_node.shape
	if shape is BoxShape3D:
		var extents: Vector3 = (shape as BoxShape3D).size * 0.5
		var local: Vector3 = xf.affine_inverse() * p
		var surface: Vector3 = xf * local.clamp(-extents, extents)
		return [surface, xf.origin, p.distance_to(surface)]
	var half: float = 0.0
	var radius: float = 0.0
	if shape is CapsuleShape3D:
		radius = (shape as CapsuleShape3D).radius
		half = maxf((shape as CapsuleShape3D).height * 0.5 - radius, 0.0)
	elif shape is CylinderShape3D:
		radius = (shape as CylinderShape3D).radius
		half = (shape as CylinderShape3D).height * 0.5
	elif shape is SphereShape3D:
		radius = (shape as SphereShape3D).radius
	else:
		return [xf.origin, xf.origin, p.distance_to(xf.origin)]
	var axis: Vector3 = Geometry3D.get_closest_point_to_segment(p, xf * Vector3(0.0, half, 0.0), xf * Vector3(0.0, -half, 0.0))
	var to_p: Vector3 = p - axis
	var d: float = to_p.length()
	var surface: Vector3 = axis + to_p.normalized() * minf(radius, d) if d > 0.0001 else axis
	return [surface, axis, maxf(d - radius, 0.0)]


## Points on the target a line from the centre may reach: its nearest axis point, then each shape's centre and top.
static func _sight_points(bodies: Array, hit: Hit) -> Array[Vector3]:
	var points: Array[Vector3] = [hit.axis_point]
	for body: CollisionObject3D in bodies:
		for shape_node: CollisionShape3D in _shapes_of(body):
			var xf: Transform3D = shape_node.global_transform
			points.append(xf.origin)
			var top: float = 0.0
			if shape_node.shape is CapsuleShape3D:
				top = (shape_node.shape as CapsuleShape3D).height * 0.4
			elif shape_node.shape is BoxShape3D:
				top = (shape_node.shape as BoxShape3D).size.y * 0.4
			if top > 0.0:
				points.append(xf * Vector3(0.0, top, 0.0))
	if points.size() == 1:
		points.append(hit.target.global_position)
	return points


## True when a ray from `from` reaches any of the points without touching anything but the skipped bodies.
static func _in_line(space: PhysicsDirectSpaceState3D, from: Vector3, points: Array[Vector3], skip: Array[RID],
		mask: int) -> bool:
	for point: Vector3 in points:
		if from.distance_to(point) < 0.01:
			return true
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, point,
				mask & ~BuyStation.LAYER_INTERACT, skip)
		if space.intersect_ray(query).is_empty():
			return true
	return false
