class_name LevelBase
extends Node3D
## One level: geometry with generated trimesh collision, a runtime-baked navigation mesh, a player
## start, `spawn_point` / `firing_spot` markers and a LevelExit. Loaded into the Game scene by LevelRotation.
## Opened on its own (for example from the editor) it wraps itself in the game scene at this level.

const GAME_SCENE_PATH: String = "res://src/run/game.tscn"
## Game scene with the canteen/plaza rotation (story 062): used when GAME_SCENE_PATH's data does not list this level.
const CLASSIC_GAME_SCENE_PATH: String = "res://src/run/game_classic.tscn"
const GROUP_COLLISION: StringName = &"generated_collision"
## Push data per prop kind (matched by PushablePropData.scene_token against the prop scene path).
const PUSH_DATA_PATHS: Array[String] = [
	"res://assets/data/levels/table_push.tres",
	"res://assets/data/levels/loose_prop_push.tres",
	"res://assets/data/levels/railing_push.tres",
]
## Visual-only props (bottles, bowls) in this group ride on the nearest PushableProp table once the level is built.
const GROUP_TABLE_DECOR: StringName = &"table_decor"
## Physics layer 9 ("people_barrier", project.godot): the invisible walls along the plaza's balcony edges (story 039).
## The player and living enemies collide with it; props, tumble bodies, fallen bottles, corpses, grenades, blasts and
## bullet rays leave it out, and the navigation bake does not parse it.
const LAYER_PEOPLE_BARRIER: int = 256
## Physics layer 10 ("player_barrier", project.godot): the invisible walls across the enemy doorways (SpawnDoorway,
## story 040). Only the player's mask includes it: enemies, props, tumble bodies, corpses, grenades, blasts and bullet
## rays leave it out, and the navigation bake does not parse it.
const LAYER_PLAYER_BARRIER: int = 512
## Physics layer 11 ("teammate_body", project.godot; story 050): online, on the host only, the kinematic capsule standing
## for each teammate (PropSync). Only pushable props collide with it (their kinematic move, turn check and tumble body);
## enemies, the player, bullets, blasts and grenades leave it out, and the props' rest checks and the navigation bake
## never see it.
const LAYER_TEAMMATE_BODY: int = 1024
## Group of the level loaded in the game (story 043). EnemyBase finds its level, and the level's lowest floor, through it.
const GROUP: StringName = &"level"
## Distances of the load check (story 067, LevelCheck).
const CHECK_DATA_PATH: String = "res://assets/data/levels/level_check.tres"

## Emitted once the load check has run (story 067), with its warnings (empty = none).
signal checked(warnings: PackedStringArray)

## Start markers of colour slots 2-4 (story 047): Marker3D children of the level root named PlayerStart2 ... PlayerStart4.
## Slot 1 is `player_start`.
const START_NAME_FORMAT: String = "PlayerStart%d"

## Id used by LevelRotation (matches `level_ids` in levels.tres).
@export var level_id: StringName = &""
@export var nav_region: NavigationRegion3D
@export var player_start: Marker3D
## Metres between starts when a level lacks a slot's marker (a warning is printed): slot N stands (N - 1) x this to the
## right of player_start.
@export var start_fallback_spacing: float = 1.5
@export var level_exit: LevelExit
## The level FBX meshes have inverted winding (story 009 made their materials double-sided). The Compatibility
## renderer (web) still culls those faces in the shadow pass, so roofs and walls leak light and cast blocky
## shadows; casting double-sided shadows from every level mesh fixes it on all renderers.
@export var double_sided_shadows: bool = true
@export_group("Navigation around props")
## Seconds a pushed or blasted prop (one whose data carves the navigation mesh) must have been still before the re-bake.
## Every carving prop must be at rest (none pushed or tumbling), so one blast throwing several railings re-bakes once.
@export var nav_rebake_delay: float = 1.0
## Metres a carving prop's footprint corner must have moved since the last bake for a re-bake to run (in 3D, so a
## railing that fell straight off a balcony to the floor below counts).
@export var nav_rebake_min_move: float = 0.3

## Carving prop -> its NavigationObstacle3D (under nav_region), and the footprint outline it was last baked with.
var _prop_obstacles: Dictionary = {}
var _baked_outlines: Dictionary = {}
var _rebake_wait: float = -1.0
var _baking: bool = false
var _rebake_pending: bool = false
## World y of the lowest navigation mesh vertex, read once after the load bake (story 043). -INF = no polygons.
var _lowest_floor_y: float = -INF
## Story 067: the load check's warnings, whether it has run, and the microseconds _ready took (for its timing line).
var _check_warnings: PackedStringArray = PackedStringArray()
var _checked: bool = false
var _load_usec: int = 0
## The load check's data and the physics frames it has waited for the navigation so far.
var _check_data: LevelCheckData
var _check_waited: int = 0


func _ready() -> void:
	if get_tree().get_first_node_in_group(&"game") == null:
		_launch_in_game.call_deferred()
		return
	var load_start: int = Time.get_ticks_usec()
	MachineSpot.fill_all(self)
	_convert_pushables()
	_attach_table_decor()
	if double_sided_shadows:
		for mesh: Node in find_children("*", "MeshInstance3D", true, false):
			var instance: MeshInstance3D = mesh as MeshInstance3D
			if instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	# Owned nodes only (story 068): the level's and its models' meshes have an owner; a level-kit piece's look (KitLook,
	# internal meshes with no owner) and other runtime-built nodes do not, so they never get a collider, wherever they sit.
	for node: Node in nav_region.get_children():
		if node.is_in_group(GROUP_COLLISION):
			for mesh: Node in node.find_children("*", "MeshInstance3D", true, true):
				if (mesh as MeshInstance3D).mesh == null:
					continue
				if not _is_under_pushable(mesh):
					(mesh as MeshInstance3D).create_trimesh_collision()
	_build_prop_obstacles()
	_sync_prop_obstacles()
	nav_region.bake_navigation_mesh(false)
	_record_baked_outlines()
	_lowest_floor_y = _navmesh_lowest_y()
	add_to_group(GROUP)
	nav_region.bake_finished.connect(_on_bake_finished)
	set_physics_process(false)
	var polygons: int = nav_region.navigation_mesh.get_polygon_count()
	print("LEVEL %s nav polygons=%d" % [level_id, polygons])
	if polygons == 0:
		push_error("LevelBase %s: navigation bake produced no polygons" % level_id)
	_load_usec = Time.get_ticks_usec() - load_start
	_start_check()


## Story 067: starts the load check's wait. Each physics frame _on_check_frame looks whether the navigation map answers
## with this level's own region; a level freed meanwhile (a restart) drops its one-shot connection by itself.
func _start_check() -> void:
	_check_data = load(CHECK_DATA_PATH) as LevelCheckData
	_check_waited = 0
	get_tree().physics_frame.connect(_on_check_frame, CONNECT_ONE_SHOT)


## Runs the load check (LevelCheck) once the navigation map's closest point to the player start belongs to this level's
## region (not a previous level's still on the map), or after the data's nav_wait_frames physics frames. Pushes one
## warning per problem and prints a timing line. Reports, never fixes.
func _on_check_frame() -> void:
	if not is_inside_tree():
		return
	var map: RID = nav_region.get_navigation_map()
	var answers: bool = NavigationServer3D.map_get_iteration_id(map) > 0 \
			and NavigationServer3D.map_get_closest_point_owner(map, player_start.global_position) == nav_region.get_rid()
	if not answers and _check_waited < _check_data.nav_wait_frames:
		_check_waited += 1
		get_tree().physics_frame.connect(_on_check_frame, CONNECT_ONE_SHOT)
		return
	var start: int = Time.get_ticks_usec()
	_check_warnings = LevelCheck.run(self, _check_data)
	var usec: int = Time.get_ticks_usec() - start
	for warning: String in _check_warnings:
		push_warning("LEVEL CHECK %s: %s" % [level_id, warning])
	print("LEVEL CHECK %s: %d warnings; check %.2f ms (level load %.1f ms; waited %d physics frames for the navigation)" % [
			level_id, _check_warnings.size(), usec / 1000.0, _load_usec / 1000.0, _check_waited + 1])
	_checked = true
	checked.emit(_check_warnings)


## True once the load check has run (story 067).
func is_checked() -> bool:
	return _checked


## The load check's warnings (story 067), empty before it ran or when it found nothing.
func get_check_warnings() -> PackedStringArray:
	return _check_warnings


func _physics_process(delta: float) -> void:
	for prop: PushableProp in _prop_obstacles:
		if is_instance_valid(prop) and not prop.is_resting():
			_rebake_wait = nav_rebake_delay
			return
	_rebake_wait -= delta
	if _rebake_wait > 0.0:
		return
	set_physics_process(false)
	if _props_moved_since_bake():
		request_navigation_rebake()


## Rebuilds the navigation mesh from the current colliders and carving props (synchronous, as at load).
func rebake_navigation() -> void:
	_sync_prop_obstacles()
	nav_region.bake_navigation_mesh(false)
	_record_baked_outlines()


## Lowest floor of the level, in world y (story 043). Navmesh-derived: the lowest vertex of the navigation mesh baked at
## load, so it is the lowest floor anything walks on (the baked mesh rests on the floor's surface, from a few centimetres
## up to about one cell_height above it). Re-bakes after props move are not re-read: they never change the floors. -INF
## when the bake produced no polygons (no limit). EnemyBase puts a living enemy back on the mesh, and removes a dead
## body, once it is EnemyData.fall_rescue_depth below this.
func get_lowest_floor_y() -> float:
	return _lowest_floor_y


## The level loaded in the game (story 043): a LevelBase in GROUP that is in the tree and not queued for deletion (during
## a level change the old one can still be listed), preferring one whose navigation region is on `map`. Null when none.
static func find_current(tree: SceneTree, map: RID = RID()) -> LevelBase:
	var fallback: LevelBase = null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var level: LevelBase = node as LevelBase
		if level == null or not level.is_inside_tree() or level.is_queued_for_deletion():
			continue
		if not map.is_valid() or (level.nav_region != null and level.nav_region.get_navigation_map() == map):
			return level
		if fallback == null:
			fallback = level
	return fallback


## World y of the lowest vertex of the baked navigation mesh, -INF when it has no polygons.
func _navmesh_lowest_y() -> float:
	var mesh: NavigationMesh = nav_region.navigation_mesh
	if mesh == null or mesh.get_polygon_count() == 0:
		return -INF
	var xf: Transform3D = nav_region.global_transform
	var lowest: float = INF
	for vertex: Vector3 in mesh.get_vertices():
		lowest = minf(lowest, (xf * vertex).y)
	return lowest


## True while a background navigation re-bake (after a prop was pushed) is running.
func is_nav_rebaking() -> bool:
	return _baking


## The NavigationObstacle3D that cuts a carving prop out of the navigation mesh (null for other props).
func get_prop_obstacle(prop: PushableProp) -> NavigationObstacle3D:
	return _prop_obstacles.get(prop) as NavigationObstacle3D


## One obstacle per carving prop, under the navigation region so the bake parses it. The obstacle is not a
## child of the prop: it keeps an identity rotation and a world-aligned outline, refreshed before every bake.
func _build_prop_obstacles() -> void:
	for node: Node in nav_region.find_children("*", "PushableProp", true, false):
		var prop: PushableProp = node as PushableProp
		if prop.data == null or not prop.data.carve_navigation:
			continue
		var obstacle: NavigationObstacle3D = NavigationObstacle3D.new()
		obstacle.name = "NavBlock_%s" % prop.name
		obstacle.avoidance_enabled = false
		obstacle.affect_navigation_mesh = true
		obstacle.carve_navigation_mesh = false
		obstacle.height = prop.get_box_aabb_world().end.y - prop.global_position.y
		nav_region.add_child(obstacle)
		_prop_obstacles[prop] = obstacle
		prop.pushed.connect(_on_prop_pushed.unbind(1))


func _sync_prop_obstacles() -> void:
	for prop: PushableProp in _prop_obstacles:
		if not is_instance_valid(prop):
			continue
		var obstacle: NavigationObstacle3D = _prop_obstacles[prop]
		var outline: PackedVector3Array = _footprint_outline(prop)
		var origin: Vector3 = prop.global_position
		obstacle.global_transform = Transform3D(Basis.IDENTITY, origin)
		# A tumbled prop lies lower or higher than it stood (story 039).
		obstacle.height = prop.get_box_aabb_world().end.y - origin.y
		var local: PackedVector3Array = PackedVector3Array()
		for p: Vector3 in outline:
			local.append(Vector3(p.x - origin.x, 0.0, p.z - origin.z))
		obstacle.vertices = local


## The prop's footprint corners in world space, in order around the rectangle.
func _footprint_outline(prop: PushableProp) -> PackedVector3Array:
	var half: Vector2 = prop.get_footprint_extents()
	var xf: Transform3D = prop.global_transform
	return PackedVector3Array([xf * Vector3(-half.x, 0.0, -half.y), xf * Vector3(half.x, 0.0, -half.y),
			xf * Vector3(half.x, 0.0, half.y), xf * Vector3(-half.x, 0.0, half.y)])


func _record_baked_outlines() -> void:
	_baked_outlines.clear()
	for prop: PushableProp in _prop_obstacles:
		if is_instance_valid(prop):
			_baked_outlines[prop] = _footprint_outline(prop)


func _props_moved_since_bake() -> bool:
	for prop: PushableProp in _prop_obstacles:
		if not is_instance_valid(prop) or not _baked_outlines.has(prop):
			continue
		var now: PackedVector3Array = _footprint_outline(prop)
		var then: PackedVector3Array = _baked_outlines[prop]
		for i: int in now.size():
			if now[i].distance_to(then[i]) >= nav_rebake_min_move:
				return true
	return false


func _on_prop_pushed() -> void:
	_rebake_wait = nav_rebake_delay
	set_physics_process(true)


## Starts a background bake of the navigation mesh from the current colliders, with the props where they are now, or
## queues one if a bake is already running (a pushed prop, story 039; a bought gate, story 066). is_nav_rebaking() stays
## true until the last queued bake is in.
func request_navigation_rebake() -> void:
	if _baking:
		_rebake_pending = true
		return
	_sync_prop_obstacles()
	_record_baked_outlines()
	_baking = true
	nav_region.bake_navigation_mesh(true)


func _on_bake_finished() -> void:
	_baking = false
	if _rebake_pending:
		_rebake_pending = false
		request_navigation_rebake()


## The level's buyable doors (story 029), sorted by door id.
func get_doors() -> Array[BuyDoor]:
	var doors: Array[BuyDoor] = []
	for node: Node in find_children("*", "BuyDoor", true, false):
		doors.append(node as BuyDoor)
	doors.sort_custom(func(a: BuyDoor, b: BuyDoor) -> bool: return String(a.door_id) < String(b.door_id))
	return doors


## The level's areas (story 065), in tree order. Empty for a level built without areas (canteen, plaza): the spawner
## then keeps story 019's fixed rotation.
func get_areas() -> Array[LevelArea]:
	var areas: Array[LevelArea] = []
	for node: Node in find_children("*", "LevelArea", true, false):
		areas.append(node as LevelArea)
	return areas


## World transform the player of colour [param slot] (1-4) is placed at when the level loads (position + yaw). Slot 1
## is player_start; slots 2-4 are the PlayerStart2-4 markers (story 047), so nobody overlaps online.
func get_player_start_transform(slot: int = 1) -> Transform3D:
	if slot <= 1:
		return player_start.global_transform
	var marker: Marker3D = get_node_or_null(START_NAME_FORMAT % slot) as Marker3D
	if marker != null:
		return marker.global_transform
	push_warning("LevelBase %s: no %s marker; slot %d starts beside player_start" % [level_id, START_NAME_FORMAT % slot, slot])
	var xf: Transform3D = player_start.global_transform
	return Transform3D(xf.basis, xf.origin + xf.basis.x.normalized() * start_fallback_spacing * float(slot - 1))


## The level's exit trigger.
func get_exit() -> LevelExit:
	return level_exit


## The level's pushable props (tables, bins).
func get_pushable_props() -> Array[PushableProp]:
	var result: Array[PushableProp] = []
	for prop: PushableProp in PushableProp.get_all(get_tree()):
		if is_ancestor_of(prop):
			result.append(prop)
	return result


func _is_under_pushable(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent != null and parent != self:
		if parent is PushableProp:
			return true
		parent = parent.get_parent()
	return false


## Wraps every imported prop scene whose path matches a PushablePropData token in a PushableProp
## (kinematic box collider from the mesh bounds). They are not static colliders, so the navmesh bake skips them.
func _convert_pushables() -> void:
	var specs: Array[PushablePropData] = []
	for path: String in PUSH_DATA_PATHS:
		var spec: PushablePropData = load(path) as PushablePropData
		if spec == null:
			push_error("LevelBase %s: push data %s did not load" % [level_id, path])
			continue
		specs.append(spec)
	var found: Array[Node3D] = []
	for node: Node in nav_region.find_children("*", "Node3D", true, false):
		if node.scene_file_path != "":
			found.append(node as Node3D)
	for source: Node3D in found:
		if _is_under_pushable(source):
			continue
		for spec: PushablePropData in specs:
			if source.scene_file_path.contains(spec.scene_token):
				_wrap_pushable(source, spec)
				break


func _wrap_pushable(source: Node3D, spec: PushablePropData) -> void:
	var world: Transform3D = source.global_transform
	var inverse: Transform3D = world.affine_inverse()
	var box: AABB
	var first: bool = true
	var meshes: Array[Node] = source.find_children("*", "MeshInstance3D", true, false)
	if source is MeshInstance3D:
		meshes.append(source)
	for mesh: Node in meshes:
		if (mesh as MeshInstance3D).mesh == null:
			continue
		var part: AABB = (inverse * (mesh as MeshInstance3D).global_transform) * (mesh as MeshInstance3D).mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if first:
		return
	var center: Vector3 = box.get_center()
	var pivot: Vector3 = Vector3(center.x, 0.0, center.z)
	var parent: Node = source.get_parent()
	var prop: PushableProp = PushableProp.new()
	prop.name = source.name
	if not world.basis.is_equal_approx(world.basis.orthonormalized()):
		# Story 050: online, PropSync sends a prop's rotation only, so a client's copy would lose this scale or skew.
		push_warning("LevelBase %s: prop %s is scaled or skewed (basis scale %s); online its copies would lose it"
				% [level_id, source.name, world.basis.get_scale()])
	parent.remove_child(source)
	parent.add_child(prop)
	prop.global_transform = Transform3D(world.basis, world * pivot)
	prop.add_child(source)
	source.transform = Transform3D(Basis.IDENTITY, -pivot)
	prop.configure(spec, AABB(Vector3(-box.size.x * 0.5, box.position.y, -box.size.z * 0.5), box.size))


## Wraps this level in the game scene whose data lists its id, or in the classic one when its data does. A level neither
## lists (a new map opened with F6, story 067) plays as a one-level endless run in the game scene: a runtime copy of its
## data holding only this level.
func _launch_in_game() -> void:
	var game: Node = (load(GAME_SCENE_PATH) as PackedScene).instantiate()
	var data: LevelRotationData = game.get(&"data") as LevelRotationData
	if data.index_of(level_id) < 0:
		var classic: Node = (load(CLASSIC_GAME_SCENE_PATH) as PackedScene).instantiate()
		if (classic.get(&"data") as LevelRotationData).index_of(level_id) >= 0:
			game.free()
			game = classic
		else:
			classic.free()
			var own: LevelRotationData = data.duplicate() as LevelRotationData
			var scenes: Array[PackedScene] = [load(scene_file_path) as PackedScene]
			own.level_ids = PackedStringArray([level_id])
			own.level_scenes = scenes
			own.endless = true
			game.set(&"data", own)
	game.set(&"start_level_id", level_id)
	var tree: SceneTree = get_tree()
	tree.root.add_child(game)
	tree.current_scene = game
	queue_free()


## Hands every `table_decor` node (bottles, bowls: visual only, no collider) to the PushableProp nearest to it on the
## floor plane as a rider (PushableProp.add_rider, keeping its world transform): it moves with the table, and falls off
## to the floor when a blast tips the table over (story 039).
func _attach_table_decor() -> void:
	var tables: Array[PushableProp] = get_pushable_props()
	if tables.is_empty():
		return
	for node: Node in get_tree().get_nodes_in_group(GROUP_TABLE_DECOR):
		if not is_ancestor_of(node):
			continue
		var decor: Node3D = node as Node3D
		var best: PushableProp = null
		var best_distance: float = INF
		for table: PushableProp in tables:
			var offset: Vector3 = table.global_position - decor.global_position
			var distance: float = Vector2(offset.x, offset.z).length_squared()
			if distance < best_distance:
				best_distance = distance
				best = table
		best.add_rider(decor)
