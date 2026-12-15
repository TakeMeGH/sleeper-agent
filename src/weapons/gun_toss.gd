class_name GunToss
extends Node
## Story 037: runs on normal time; a slow-motion zone does not slow the tossed gun (decided 2026-12-12).
## Spawns the physics prop of a gun that was replaced (story 025): a RigidBody3D copy of the viewmodel gun,
## built like story 018's dropped gun (physics layer 8, mask 1, continuous CD, box from the mesh bounds, spawn
## pulled back off any wall). Props lie for toss_lifetime, then fade; at most toss_max_props live at once.

class Prop extends RefCounted:
	var body: RigidBody3D
	var meshes: Array[GeometryInstance3D] = []
	var age: float = 0.0
	var last_speed: float = 0.0
	var clattered: bool = false
	var voice: AudioStreamPlayer3D

@export var holder: WeaponHolder
@export var viewmodel: Viewmodel
@export var camera: Camera3D
## The player body: excluded from the prop's collisions and used to find the world to add props to.
@export var player_body: CollisionObject3D

var _props: Array[Prop] = []


func _ready() -> void:
	if holder != null:
		holder.gun_tossed.connect(_on_gun_tossed)
	# Props live in the Game root, so a level change frees them.
	var rotation: LevelRotation = player_body.get_parent() as LevelRotation if player_body != null else null
	if rotation != null:
		rotation.travel_started.connect(func(_from: StringName) -> void: clear_props())
		rotation.level_loaded.connect(func(_id: StringName, _visit: int) -> void: clear_props())


func _physics_process(_delta: float) -> void:
	# Speed before the next contact: body_entered reports after the impact has already slowed the body.
	for prop: Prop in _props:
		if is_instance_valid(prop.body):
			prop.last_speed = prop.body.linear_velocity.length()


## Frees every tossed prop now.
func clear_props() -> void:
	for prop: Prop in _props:
		if is_instance_valid(prop.body):
			prop.body.queue_free()
	_props.clear()


func _on_prop_contact(_other: Node, prop: Prop) -> void:
	if prop.clattered or not is_instance_valid(prop.voice) or prop.last_speed < _data().toss_clatter_min_speed:
		return
	prop.clattered = true
	prop.voice.play()


func _process(delta: float) -> void:
	var data: GunSlotsData = _data()
	for i: int in range(_props.size() - 1, -1, -1):
		var prop: Prop = _props[i]
		if not is_instance_valid(prop.body):
			_props.remove_at(i)
			continue
		prop.age += delta
		var fade: float = prop.age - data.toss_lifetime
		if fade > 0.0:
			var t: float = 1.0 if data.toss_fade_seconds <= 0.0 else clampf(fade / data.toss_fade_seconds, 0.0, 1.0)
			for mesh: GeometryInstance3D in prop.meshes:
				mesh.transparency = t
			if t >= 1.0:
				prop.body.queue_free()
				_props.remove_at(i)


## Number of tossed props alive.
func get_prop_count() -> int:
	var n: int = 0
	for prop: Prop in _props:
		if is_instance_valid(prop.body) and not prop.body.is_queued_for_deletion():
			n += 1
	return n


## The newest prop's body, or null.
func get_last_body() -> RigidBody3D:
	return null if _props.is_empty() else _props[_props.size() - 1].body


func _data() -> GunSlotsData:
	return holder.slots_data if holder != null and holder.slots_data != null else GunSlotsData.new()


func _on_gun_tossed(gun_data: GunData, _slot: int) -> void:
	toss(gun_data)


## Spawns the prop for a gun now and enforces the cap. Returns the body, or null when there is no model.
func toss(gun_data: GunData) -> RigidBody3D:
	var data: GunSlotsData = _data()
	var model: Node3D = viewmodel.get_gun_model(gun_data.gun_id) if viewmodel != null else null
	if model == null or player_body == null or camera == null:
		return null
	var model_transform: Transform3D = model.global_transform
	var copy: Node3D = model.duplicate() as Node3D
	copy.visible = true
	copy.transform = Transform3D(Basis.from_scale(model_transform.basis.get_scale()), Vector3.ZERO)
	_set_world_layer(copy)
	var body: RigidBody3D = RigidBody3D.new()
	body.name = "TossedGun"
	body.mass = data.toss_mass
	body.continuous_cd = true
	body.linear_damp = data.toss_linear_damp
	body.angular_damp = data.toss_angular_damp
	body.collision_layer = 0
	body.set_collision_layer_value(data.toss_collision_layer, true)
	body.collision_mask = data.toss_collision_mask
	var material: PhysicsMaterial = PhysicsMaterial.new()
	material.bounce = data.toss_bounce
	material.friction = data.toss_friction
	body.physics_material_override = material
	body.add_child(copy)
	var boxes: Array[AABB] = []
	_collect_aabbs(copy, copy.transform, boxes)
	if not boxes.is_empty():
		var merged: AABB = boxes[0]
		for box: AABB in boxes:
			merged = merged.merge(box)
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(maxf(merged.size.x, data.toss_min_size), maxf(merged.size.y, data.toss_min_size),
				maxf(merged.size.z, data.toss_min_size))
		var collision: CollisionShape3D = CollisionShape3D.new()
		collision.shape = shape
		collision.position = merged.get_center()
		body.add_child(collision)
	var parent: Node = player_body.get_parent()
	parent.add_child(body)
	body.global_transform = Transform3D(model_transform.basis.orthonormalized(),
			_safe_origin(model_transform.origin, data))
	body.add_collision_exception_with(player_body)
	var view_basis: Basis = camera.global_transform.basis
	body.linear_velocity = -view_basis.z * data.toss_forward + Vector3.UP * data.toss_up \
			+ view_basis.x * data.toss_side
	body.angular_velocity = -view_basis.z * deg_to_rad(data.toss_spin_degrees)
	var prop: Prop = Prop.new()
	prop.body = body
	_collect_meshes(copy, prop.meshes)
	body.contact_monitor = true
	body.max_contacts_reported = 2
	body.body_entered.connect(_on_prop_contact.bind(prop))
	if data.toss_clatter_sound != null:
		prop.voice = AudioStreamPlayer3D.new()
		prop.voice.stream = data.toss_clatter_sound
		prop.voice.bus = data.toss_clatter_bus
		prop.voice.volume_db = linear_to_db(maxf(data.toss_clatter_volume, 0.0001))
		body.add_child(prop.voice)
	_props.append(prop)
	while _props.size() > data.toss_max_props:
		var oldest: Prop = _props.pop_front()
		if is_instance_valid(oldest.body):
			oldest.body.queue_free()
	return body


func _safe_origin(origin: Vector3, data: GunSlotsData) -> Vector3:
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			camera.global_position, origin, data.toss_collision_mask, [player_body.get_rid()])
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return origin
	return (hit.position as Vector3) + (hit.normal as Vector3) * data.toss_wall_margin


func _set_world_layer(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = 1
	for child: Node in node.get_children():
		_set_world_layer(child)


func _collect_meshes(node: Node, out: Array[GeometryInstance3D]) -> void:
	if node is GeometryInstance3D:
		out.append(node as GeometryInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out)


func _collect_aabbs(node: Node3D, node_transform: Transform3D, boxes: Array[AABB]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		boxes.append(node_transform * (node as MeshInstance3D).mesh.get_aabb())
	for child: Node in node.get_children():
		if child is Node3D:
			_collect_aabbs(child as Node3D, node_transform * (child as Node3D).transform, boxes)
