class_name SpawnDoorway
extends Node3D
## The doorway of an enemy door (story 040), placed under its SpawnDoor in the level scene (item scene
## spawn_doorway.tscn): origin on the floor at the middle of the threshold (the closed leaves' plane), +Z toward the level.
## - Zone (Area3D, mask = living enemies only; a corpse is on another layer): from behind the door, past the spawn point,
##   to data.zone_depth_past_threshold into the level. SpawnDoor closes only once it has held no living enemy for
##   data.close_delay, and an enemy in it does not stop to shoot (EnemyBase.is_in_doorway).
## - Barrier (StaticBody3D on LevelBase.LAYER_PLAYER_BARRIER): an invisible wall across the threshold that only the
##   player's mask includes, so enemies walk through it and bullets, grenades and the navigation bake ignore it.
## Sizes come from data (SpawnDoorData); the scene's shapes are only the editor preview and are replaced at _ready.

const GROUP: StringName = &"spawn_doorway"

## Sizes of the zone and barrier. Empty = the parent SpawnDoor's data (the item scene leaves it empty).
@export var data: SpawnDoorData
## The doorway zone: an Area3D whose first CollisionShape3D child is given a box from data at _ready; it watches
## living enemies only (mask EnemyBase.LAYER_ENEMY) and is not seen by anything (layer 0, not monitorable).
@export var zone: Area3D
## The player-only barrier: a StaticBody3D whose first CollisionShape3D child is given data.barrier_size at _ready, on
## LevelBase.LAYER_PLAYER_BARRIER with mask 0.
@export var barrier: StaticBody3D

## Lowest data.enemy_clearance of any doorway made so far (INF before the first); see get_lowest_clearance().
static var _lowest_clearance: float = INF


func _ready() -> void:
	add_to_group(GROUP)
	if data == null and get_parent() is SpawnDoor:
		data = (get_parent() as SpawnDoor).data
	if data == null:
		push_warning("SpawnDoorway %s: no SpawnDoorData" % get_path())
		return
	_lowest_clearance = minf(_lowest_clearance, data.enemy_clearance)
	_build_zone()
	_build_barrier()


## Lowest enemy clearance of any doorway made so far, INF before the first. An enemy no taller than this never needs
## its capsule cut, so EnemyBase skips the per-frame zone lookup for it.
static func get_lowest_clearance() -> float:
	return _lowest_clearance


## True when the body overlaps the zone of any doorway in the tree (EnemyBase.is_in_doorway).
static func contains_body(tree: SceneTree, body: PhysicsBody3D) -> bool:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var doorway: SpawnDoorway = node as SpawnDoorway
		if doorway != null and doorway.has_body(body):
			return true
	return false


## Lowest data.enemy_clearance of the doorway zones the body overlaps, or INF when it is in none (EnemyBase caps its
## collision capsule to it while in a doorway).
static func get_clearance(tree: SceneTree, body: PhysicsBody3D) -> float:
	var clearance: float = INF
	for node: Node in tree.get_nodes_in_group(GROUP):
		var doorway: SpawnDoorway = node as SpawnDoorway
		if doorway != null and doorway.data != null and doorway.has_body(body):
			clearance = minf(clearance, doorway.data.enemy_clearance)
	return clearance


## True when the body overlaps this doorway's zone (as of the last physics step).
func has_body(body: PhysicsBody3D) -> bool:
	return zone != null and zone.is_inside_tree() and zone.overlaps_body(body)


## Living enemies whose bodies overlap the zone now (as of the last physics step). Dying bodies are not counted.
func get_living_enemies() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	if zone == null or not zone.is_inside_tree():
		return out
	for body: Node3D in zone.get_overlapping_bodies():
		var enemy: EnemyBase = body as EnemyBase
		if enemy != null and not enemy.is_dead() and not enemy.is_queued_for_deletion():
			out.append(enemy)
	return out


## Number of living enemies in the zone now.
func count_living_enemies() -> int:
	return get_living_enemies().size()


## Turns the barrier's collision on or off (probes compare the player with and without it).
func set_barrier_enabled(enabled: bool) -> void:
	if barrier != null:
		barrier.collision_layer = LevelBase.LAYER_PLAYER_BARRIER if enabled else 0


func _build_zone() -> void:
	if zone == null:
		return
	zone.collision_layer = 0
	zone.collision_mask = EnemyBase.LAYER_ENEMY
	zone.monitorable = false
	zone.monitoring = true
	var shape: CollisionShape3D = _first_shape(zone)
	if shape == null:
		return
	var box: BoxShape3D = BoxShape3D.new()
	var depth: float = data.zone_depth_behind_threshold + data.zone_depth_past_threshold
	box.size = Vector3(data.zone_width, data.zone_height, depth)
	shape.shape = box
	shape.position = Vector3(0.0, data.zone_height * 0.5,
			(data.zone_depth_past_threshold - data.zone_depth_behind_threshold) * 0.5)


func _build_barrier() -> void:
	if barrier == null:
		return
	barrier.collision_layer = LevelBase.LAYER_PLAYER_BARRIER
	barrier.collision_mask = 0
	var shape: CollisionShape3D = _first_shape(barrier)
	if shape == null:
		return
	var box: BoxShape3D = BoxShape3D.new()
	box.size = data.barrier_size
	shape.shape = box
	shape.position = Vector3(0.0, data.barrier_size.y * 0.5, 0.0)


func _first_shape(owner_node: Node) -> CollisionShape3D:
	for child: Node in owner_node.get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	push_warning("SpawnDoorway %s: %s has no CollisionShape3D" % [get_path(), owner_node.name])
	return null
