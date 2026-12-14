class_name Grenade
extends Node3D
## A launched grenade (story 035). It flies on world time under gravity, casting the whole path it moves each physics
## step (so it cannot tunnel through a thin wall or an enemy at speed), and explodes on the first thing it touches or at
## the end of its flight time. Its blast is Blast.reach(): the grenade applies the damage and push, relays each enemy
## hit through the WeaponHolder (points, hit markers, blood, impact sounds) and spawns the explosion scene.
##
## It never touches the player who fired it in flight, but its blast reaches them (self-damage through the player's
## take_hit, so the heart rate and the hit arc react). A grenade outlives its gun: a switch, toss or swap does not
## stop it. Level changes free it through GROUP without a blast (LevelRotation._free_dynamic_nodes).
## Story 037: it flies on its zone's time. Each physics step it asks TimeZones for the scale at its position and
## steps by delta x scale; its velocity (m/s of its own time) is kept, so it slows the moment its centre crosses a
## zone's edge and speeds up when it leaves, on the same path, with no snap. The caster's own grenades slow too.
## Story 049 (online, ShotSync; solo never sets any of this): a DRAWN grenade (drawn = true) is this machine's prediction
## of its own launch, or a teammate's or the host's grenade as the host runs it. It flies and draws as any other but
## applies nothing: at the first thing it touches, or the end of its flight, it holds there until the host's blast
## arrives (finish_drawn), or is taken back (cancel_drawn). On the host, spare() keeps a teammate's grenade off the
## host's own player (D12), and target_hit reports each target the blast reached.

## Every grenade in flight is in this group.
const GROUP: StringName = &"grenades"

## Emitted when it goes off, after the hits were applied: the centre and what the blast reached.
signal exploded(center: Vector3, result: Blast.Result)
## Story 049: one target the blast reached, after its hit was applied (the owner's own share and a spared body are not
## reported). damageable: it was alive; push: the blast's push at that target. Emitted during explode(), before exploded.
signal target_hit(point: Vector3, direction: Vector3, collider: Object, damageable: bool, killed: bool, push: float)
## Story 049: a drawn grenade ended at the host's blast centre; drawn_at is where it was drawn at that moment.
signal drawn_ended(drawn_at: Vector3, center: Vector3)

## Story 049: float tolerance on a drawn grenade's age against the host's (a sum of float steps), not a tuning value.
const AGE_EPSILON: float = 0.0001

## The grenade's body (spun in flight).
@export var body: Node3D
## The blinking light.
@export var blink_light: OmniLight3D
## The smoke trail, left behind to fade when the grenade goes off.
@export var trail: CPUParticles3D
## The puff of smoke at the muzzle, emitted once at launch.
@export var launch_puff: CPUParticles3D
## Seconds of one blink of the light (on, then off).
@export var blink_seconds: float = 0.2
## Spin of the body around its flight axis, in degrees per second.
@export var spin_degrees_per_second: float = 900.0
## Seconds of flight before the trail starts, so its first puffs are not right in front of the camera (0.07 s at
## 35 m/s is about 2.5 m).
@export var trail_delay_seconds: float = 0.07

## The grenade's data (set by setup).
var data: GrenadeData
## Full damage at the centre and the full push (the gun's damage and pushback at launch).
var damage: float = 0.0
var pushback: float = 1.0
## Blast radius multiplier (an Overdosed launcher).
var radius_scale: float = 1.0
## Relays the blast's enemy hits for points and feedback; may be gone by the time it lands.
var holder: WeaponHolder
## The gun's data, reported with the relayed hits.
var gun_data: GunData
## The player who fired: skipped in flight, takes the self-damage share of the blast.
var owner_body: CollisionObject3D
## Colour of the trail and light when alpha > 0 (the Overdose colour).
var tint: Color = Color(0.0, 0.0, 0.0, 0.0)
## Story 049: drawn only (see the class doc). Set before it is added to the tree.
var drawn: bool = false
## The surface normal where it went off (Vector3.UP in the air), set when it explodes or a drawn one finishes.
var blast_normal: Vector3 = Vector3.UP

var _velocity: Vector3 = Vector3.ZERO
var _holding: bool = false
var _spared: Array[Node] = []
var _finish_pending: bool = false
var _finish_age: float = 0.0
var _finish_center: Vector3 = Vector3.ZERO
var _finish_normal: Vector3 = Vector3.UP
var _age: float = 0.0
var _done: bool = false
var _exclude: Array[RID] = []
## Story 037: the scale at its position this physics step, and the authority (found by group).
var _time_scale: float = 1.0
var _time_zones: TimeZones


## Sets the grenade up before it is added to the tree. damage and push are the full values at the centre.
func setup(grenade_data: GrenadeData, full_damage: float, full_pushback: float, blast_scale: float,
		relay: WeaponHolder, gun: GunData, shooter: CollisionObject3D, tint_color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	data = grenade_data
	damage = full_damage
	pushback = full_pushback
	radius_scale = blast_scale
	holder = relay
	gun_data = gun
	owner_body = shooter
	tint = tint_color
	_exclude.clear()
	if owner_body != null:
		_collect_bodies(owner_body, _exclude)


## Story 049 (D12, after setup): [param body], a teammate of the shooter, is passed through in flight and never hurt
## by the blast.
func spare(body: CollisionObject3D) -> void:
	if body == null:
		return
	_collect_bodies(body, _exclude)
	_spared.append(body)


func _ready() -> void:
	add_to_group(GROUP)
	if trail != null:
		_use_alpha_texture(trail)
		if tint.a > 0.0:
			trail.color = tint
		trail.emitting = trail_delay_seconds <= 0.0
	if launch_puff != null:
		_use_alpha_texture(launch_puff)
	if blink_light != null and tint.a > 0.0:
		blink_light.light_color = tint


## Launches from `from` with `velocity` (m/s). `camera_origin` is where the aim starts: when the muzzle sits past a
## wall the player stands against, the grenade goes off where the camera-to-muzzle line meets it.
func launch(from: Vector3, velocity: Vector3, camera_origin: Vector3) -> void:
	global_position = from
	_velocity = velocity
	_face_velocity()
	if launch_puff != null:
		launch_puff.global_position = from
		launch_puff.restart()
	var hit: Dictionary = _cast(camera_origin, from)
	if not hit.is_empty():
		if drawn:
			_hold(hit["position"])
		else:
			explode(hit["position"], hit["normal"])


func _physics_process(engine_delta: float) -> void:
	if _done or data == null or _holding:
		return
	# Story 037: its own time step, the engine step (hitstop) x the time scale of the zone it is in.
	if _time_zones == null or not is_instance_valid(_time_zones):
		_time_zones = TimeZones.find_for(self)
	_time_scale = 1.0 if _time_zones == null else _time_zones.time_scale_at(global_position)
	var delta: float = engine_delta * _time_scale
	if trail != null:
		trail.speed_scale = _time_scale
	_age += delta
	var start: Vector3 = global_position
	var before: Vector3 = _velocity
	_velocity.y -= data.gravity * delta
	var end: Vector3 = start + (before + _velocity) * 0.5 * delta
	var hit: Dictionary = _cast(start, end)
	if not hit.is_empty():
		global_position = hit["position"]
		if drawn:
			_hold(hit["position"])
		else:
			explode(hit["position"], hit["normal"])
		return
	global_position = end
	if trail != null and not trail.emitting and _age >= trail_delay_seconds:
		trail.emitting = true
	_face_velocity()
	if body != null:
		body.rotate_object_local(Vector3.FORWARD, deg_to_rad(spin_degrees_per_second) * delta)
	if blink_light != null:
		blink_light.visible = fmod(_age, blink_seconds) < blink_seconds * 0.5
	if _age >= data.max_flight_seconds:
		if drawn:
			_hold(global_position)
		else:
			explode(global_position, Vector3.UP)
	elif _finish_pending and _age >= _finish_age - AGE_EPSILON:
		finish_drawn(_finish_center, _finish_normal)


## Story 049: a drawn grenade stops where it touched something (or ran out of flight) and waits for the host's blast
## (or ends now, when the blast already came).
func _hold(at: Vector3) -> void:
	global_position = at
	_holding = true
	if _finish_pending:
		finish_drawn(_finish_center, _finish_normal)


## Story 049: ends a drawn grenade at the host's blast once its own flight reaches [param age] (the host's grenade's
## age at its blast): at once when it is there already or holds where it touched something (the shooter's own, which
## flies ahead of the host's), else on the step it gets there (a grenade drawn from GRENADE, a frame or two behind).
func finish_drawn_at(age: float, center: Vector3, normal: Vector3) -> void:
	if _done:
		return
	if _holding or _age >= age - AGE_EPSILON:
		finish_drawn(center, normal)
		return
	_finish_pending = true
	_finish_age = age
	_finish_center = center
	_finish_normal = normal


## Story 049: true while a drawn grenade waits where it stopped.
func is_holding() -> bool:
	return _holding


## Story 049: ends a drawn grenade where the host's blast went off. It moves to [param center], and when this machine's
## player fired it (owner_body, set only on the shooter's own machine) that player takes their own share of the blast
## as in solo (heart rate, hit arc at the blast; D12: never anyone else). Then it plays the explosion (look, sound and
## this machine's own shake by distance), leaves its trail to fade and frees itself. Ignored once done.
func finish_drawn(center: Vector3, normal: Vector3) -> void:
	if _done:
		return
	_done = true
	_holding = false
	_finish_pending = false
	blast_normal = normal
	drawn_ended.emit(global_position, center)
	global_position = center
	if owner_body != null and is_instance_valid(owner_body) and is_inside_tree():
		var result: Blast.Result = Blast.reach(get_world_3d().direct_space_state, center, normal, data, radius_scale)
		for hit: Blast.Hit in result.hits:
			if hit.target == owner_body:
				var hit_damage: float = damage * hit.falloff
				var push: Vector3 = hit.direction * pushback * hit.falloff
				hit.target.call("take_hit", hit_damage * data.self_damage_factor, push, center)
	_spawn_explosion(center, normal)
	_release_trail()
	queue_free()


## Story 049: takes back a drawn grenade with no blast (the host refused the launch, or never answered).
func cancel_drawn() -> void:
	if _done:
		return
	_done = true
	_release_trail()
	queue_free()


## The time scale it flew at this physics step (1.0 outside every zone). Story 037.
func get_time_scale() -> float:
	return _time_scale


## Seconds since launch (its own time).
func get_age() -> float:
	return _age


## Current velocity in m/s.
func get_velocity() -> Vector3:
	return _velocity


## True once it went off.
func has_exploded() -> bool:
	return _done


## Goes off at `center` (on a surface with `normal`): applies the blast, relays the enemy hits, spawns the explosion,
## then frees itself. Public so a probe can set a blast off anywhere. Returns what the blast reached.
func explode(center: Vector3, normal: Vector3 = Vector3.UP) -> Blast.Result:
	if _done:
		return Blast.Result.new()
	_done = true
	blast_normal = normal
	var result: Blast.Result = Blast.reach(get_world_3d().direct_space_state, center, normal, data, radius_scale)
	_apply(result, center)
	_spawn_explosion(center, normal)
	_release_trail()
	exploded.emit(center, result)
	queue_free()
	return result


func _apply(result: Blast.Result, center: Vector3) -> void:
	var relay: bool = holder != null and is_instance_valid(holder)
	for hit: Blast.Hit in result.hits:
		var target: Node3D = hit.target
		if target == null or not is_instance_valid(target):
			continue
		var hit_damage: float = damage * hit.falloff
		var push: Vector3 = hit.direction * pushback * hit.falloff
		if target == owner_body:
			# The player's own blast: the hit path lowers the heart rate and points the hit arc at the blast.
			target.call("take_hit", hit_damage * data.self_damage_factor, push, center)
			continue
		if _spared.has(target):
			# Story 049 (D12): a teammate's blast never hurts this machine's player.
			continue
		var was_dead: bool = target.has_method("is_dead") and bool(target.call("is_dead"))
		var killed: bool = false
		if not was_dead:
			target.call("take_hit", hit_damage, push)
			killed = target.has_method("is_dead") and bool(target.call("is_dead"))
		if relay:
			holder.relay_blast_hit(hit.point, -hit.direction, hit.collider, not was_dead, killed, hit.direction,
					pushback * hit.falloff, gun_data)
		target_hit.emit(hit.point, hit.direction, hit.collider, not was_dead, killed, pushback * hit.falloff)
		if killed and target.has_method("launch_corpse"):
			# After the relay, so the throw replaces the kill push GunFeel just gave the body.
			target.call("launch_corpse", _throw_velocity(hit), data.launch_turns)
	for prop_hit: Blast.Hit in result.props:
		var prop: PushableProp = prop_hit.target as PushableProp
		if prop != null and is_instance_valid(prop):
			# Story 039: the prop tumbles as a real 3D body (a prop still tumbling takes the throw on top).
			prop.blast_throw(prop_hit.point, prop_hit.direction, prop_hit.falloff)
	if relay:
		holder.close_blast(gun_data, center)


## Velocity a kill is thrown with: out along the blast's horizontal direction and up, from launch_min_fraction of
## the full throw at the edge to all of it at the centre.
func _throw_velocity(hit: Blast.Hit) -> Vector3:
	var out: Vector3 = Vector3(hit.direction.x, 0.0, hit.direction.z)
	out = out.normalized() if out.length() > 0.001 else Vector3.ZERO
	var share: float = lerpf(data.launch_min_fraction, 1.0, clampf(hit.falloff, 0.0, 1.0))
	return (out * data.launch_out_speed + Vector3.UP * data.launch_up_speed) * share


func _spawn_explosion(center: Vector3, normal: Vector3) -> void:
	if data.explosion_scene == null or get_parent() == null:
		return
	var explosion: Explosion = data.explosion_scene.instantiate() as Explosion
	if explosion == null:
		return
	get_parent().add_child(explosion)
	explosion.play(center, normal, radius_scale, tint, data)


## Leaves the trail behind to fade out instead of vanishing with the grenade.
func _release_trail() -> void:
	if trail == null or get_parent() == null:
		return
	var keep: Transform3D = trail.global_transform
	trail.emitting = false
	remove_child(trail)
	get_parent().add_child(trail)
	trail.global_transform = keep
	trail.add_to_group(GROUP)
	# Story 037: the trail left behind fades on the time of the zone it hangs in (ReleasedTrail frees it).
	var fade: ReleasedTrail = ReleasedTrail.new()
	fade.name = "ReleasedTrail"
	fade.particles = trail
	fade.zones = _time_zones if _time_zones != null and is_instance_valid(_time_zones) else TimeZones.find_for(self)
	var zone_left: float = 0.0 if fade.zones == null else fade.zones.get_time_left_at(trail.global_position)
	fade.wall_cap = zone_left + trail.lifetime + 0.1
	trail.add_child(fade)
	trail = null


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to,
			data.collision_mask & ~BuyStation.LAYER_INTERACT & ~LevelBase.LAYER_PEOPLE_BARRIER
			& ~LevelBase.LAYER_PLAYER_BARRIER & ~LevelBase.LAYER_TEAMMATE_BODY, _exclude)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _face_velocity() -> void:
	if _velocity.length() < 0.01:
		return
	var forward: Vector3 = _velocity.normalized()
	var up: Vector3 = Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	global_basis = Basis.looking_at(forward, up)


func _collect_bodies(node: Node, into: Array[RID]) -> void:
	if node is CollisionObject3D:
		into.append((node as CollisionObject3D).get_rid())
	for child: Node in node.get_children():
		_collect_bodies(child, into)


## The Kenney sprites are grey on black with no alpha: blended smoke takes a white copy whose alpha is the brightness.
static func _use_alpha_texture(particles: CPUParticles3D) -> void:
	var quad: QuadMesh = particles.mesh as QuadMesh
	if quad == null or not (quad.material is StandardMaterial3D):
		return
	var material: StandardMaterial3D = quad.material as StandardMaterial3D
	if material.albedo_texture == null or material.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
		return
	material.albedo_texture = AlphaTextureCache.get_alpha(material.albedo_texture)


## Story 037: a grenade's trail left behind. Every physics frame it takes the time scale of the zone at the trail's
## position (speed_scale) and ages in that time; the trail is freed once its particles have lived out their lifetime
## in it, or at the latest wall_cap seconds after release (the zone's time left there + the lifetime), so a trail left
## in a frozen zone never hangs on after the zone has gone.
class ReleasedTrail extends Node:
	## The released trail (this node's parent).
	var particles: CPUParticles3D
	var zones: TimeZones
	## Seconds of engine time after which the trail is freed whatever its zone.
	var wall_cap: float = 0.0
	var _own_age: float = 0.0
	var _wall_age: float = 0.0

	func _physics_process(delta: float) -> void:
		if particles == null or not is_instance_valid(particles):
			queue_free()
			return
		var scale: float = 1.0
		if zones != null and is_instance_valid(zones):
			scale = zones.time_scale_at(particles.global_position)
		particles.speed_scale = scale
		_own_age += delta * scale
		_wall_age += delta
		if _own_age >= particles.lifetime + 0.1 or _wall_age >= wall_cap:
			particles.queue_free()
