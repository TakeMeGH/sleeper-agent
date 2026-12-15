class_name LevelCheck
extends RefCounted
## The level's load check (story 067). LevelBase runs it once its navigation is ready and pushes one warning per
## problem, naming the node by its path in the level. It reports and never fixes. It checks:
## - every spawn point (LevelArea.GROUP_SPAWN or the spawner's own group) and firing spot: a floor within
##   floor_max_drop below it, and the navmesh within nav_tolerance;
## - on a level with areas: every spawn point inside a LevelArea, and every area with at least one spawn point;
## - every BuyGate: an area to open; with open_animation set, an AnimationPlayer in its model holding that clip;
## - every MachineSpot, and every machine placed outside a spot (an instance of a machine kit scene): a floor
##   machine_floor_ahead in front of it (else it faces a drop) and nothing within machine_wall_ahead in front (a wall).
## Rays see the world layer (BuyStation.LAYER_WORLD) and only colliders inside the level (not the player).


## Every problem found in level, one line each. data holds the distances.
static func run(level: LevelBase, data: LevelCheckData) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var map: RID = level.nav_region.get_navigation_map()
	var areas: Array[LevelArea] = level.get_areas()
	var up: Vector3 = Vector3.UP
	for node: Node in level.find_children("*", "Marker3D", true, false):
		var spawn: bool = node.is_in_group(LevelArea.GROUP_SPAWN) or node.is_in_group(WaveSpawner.GROUP_SPAWN)
		if not spawn and not node.is_in_group(RangedEnemy.GROUP_SPOT):
			continue
		var what: String = "spawn point %s" % level.get_path_to(node) if spawn else "firing spot %s" % level.get_path_to(node)
		var at: Vector3 = (node as Node3D).global_position
		if _ray(level, space, at + up * data.floor_probe_up, at - up * data.floor_max_drop, []).is_empty():
			out.append("%s has no floor under it (none within %.1f m below)" % [what, data.floor_max_drop])
		var off: float = NavigationServer3D.map_get_closest_point(map, at).distance_to(at)
		if off > data.nav_tolerance:
			out.append("%s is off the navmesh (the nearest walkable point is %.1f m away; limit %.1f m)" % [what, off, data.nav_tolerance])
		var parent: Node = node.get_parent()
		while parent != null and parent != level and not (parent is LevelArea):
			parent = parent.get_parent()
		if spawn and not areas.is_empty() and not (parent is LevelArea):
			out.append("%s is in no area: put it under a LevelArea" % what)
	for area: LevelArea in areas:
		if area.get_spawn_points().is_empty():
			out.append("area %s has no spawn points" % level.get_path_to(area))
	for node: Node in level.find_children("*", "BuyGate", true, false):
		var gate: BuyGate = node as BuyGate
		var path: NodePath = level.get_path_to(gate)
		if gate.area == null:
			out.append("gate %s opens no area: set its Area" % path)
		if gate.open_animation == &"":
			continue
		var players: Array[Node] = gate.find_children("*", "AnimationPlayer", true, false)
		if players.is_empty():
			out.append("gate %s has Open Animation '%s' but no AnimationPlayer in its model" % [path, gate.open_animation])
		elif not (players[0] as AnimationPlayer).has_animation(gate.open_animation):
			out.append("gate %s: its model's AnimationPlayer has no clip '%s'" % [path, gate.open_animation])
	var machine_paths: PackedStringArray = PackedStringArray()
	if data.machines != null:
		for scene: PackedScene in data.machines.scenes:
			if scene != null:
				machine_paths.append(scene.resource_path)
	for node: Node in level.find_children("*", "Node3D", true, false):
		var spot: bool = node is MachineSpot
		if not spot and (not machine_paths.has(node.scene_file_path) or node.get_parent() is MachineSpot):
			continue
		var what: String = "%s %s" % ["machine spot" if spot else "machine", level.get_path_to(node)]
		var exclude: Array[RID] = []
		for body: Node in node.find_children("*", "CollisionObject3D", true, false):
			exclude.append((body as CollisionObject3D).get_rid())
		if node is CollisionObject3D:
			exclude.append((node as CollisionObject3D).get_rid())
		var base: Vector3 = (node as Node3D).global_position
		var front: Vector3 = -(node as Node3D).global_basis.z
		front = Vector3(front.x, 0.0, front.z).normalized()
		var ahead: Vector3 = base + front * data.machine_floor_ahead
		if _ray(level, space, ahead + up * data.floor_probe_up, ahead - up * data.floor_max_drop, exclude).is_empty():
			out.append("%s faces a drop: no floor %.1f m in front of it" % [what, data.machine_floor_ahead])
		var eye: Vector3 = base + up * data.machine_wall_height
		var wall: Dictionary = _ray(level, space, eye, eye + front * data.machine_wall_ahead, exclude)
		if not wall.is_empty():
			out.append("%s faces a wall: %s is %.1f m in front of it" % [what, level.get_path_to(wall["collider"] as Node),
					(wall["position"] as Vector3).distance_to(eye)])
	return out


## First hit of a world-layer ray from `from` to `to` on a collider inside level (others, like the player, are skipped);
## empty when none.
static func _ray(level: LevelBase, space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, BuyStation.LAYER_WORLD, exclude.duplicate())
	var hit: Dictionary = space.intersect_ray(query)
	while not hit.is_empty() and not level.is_ancestor_of(hit["collider"] as Node):
		var skipped: Array[RID] = query.exclude
		skipped.append(hit["rid"] as RID)
		query.exclude = skipped
		hit = space.intersect_ray(query)
	return hit
