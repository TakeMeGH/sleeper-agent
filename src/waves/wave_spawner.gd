class_name WaveSpawner
extends Node
## Runs waves of melee/ranged enemies (and a boss every few waves) at Marker3D spawn points
## (group `spawn_point`). Feeds the HUD's RunState with wave and enemies left. A spawn point with a SpawnDoor
## (canteen) has its door started burst_time seconds before each group's first member and, after the last, closed once
## its doorway is empty (SpawnDoor.close_when_clear, story 040).
## Story 065: on a level with areas (LevelBase.get_areas) the points are the open areas' (added through
## add_spawn_points) and each group's point is chosen when the group starts: the nearest to the player by walking
## distance, skipping points nearer than data.spawn_min_distance, taking turns through the nearest
## data.spawn_nearest_count (see rank_spawn_points). A level without areas keeps story 019's fixed rotation.

signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal enemies_left_changed(count: int)
signal enemy_killed(enemy: EnemyBase)
## An enemy was added to the scene (after it is placed and its died signal is connected).
signal enemy_spawned(enemy: EnemyBase)
## A group's spawn begins at spawn_point (its door starts opening, or its first member appears when it has no
## door); group_size is the number of members the group has in the current plan.
signal group_spawning(spawn_point: Node3D, group_size: int)

## Group every spawner joins; enemies find it to ask about the wave's Max Ammo.
const GROUP: StringName = &"wave_spawner"

const GROUP_SPAWN: StringName = &"spawn_point"

@export var data: WaveData
@export var drop_data: DropData
@export var run_state: RunState
## Node enemies are added under; defaults to the spawner's parent.
@export var enemy_parent: Node
@export var start_wave: int = 1
## Seconds before the first wave when start() is called.
@export var start_delay: float = 1.5
@export var auto_start: bool = false
## Seeds the spawner's rng when non-zero. Spawn order and points are deterministic (story 019) and no
## longer use it; kept for callers that set it.
@export var rng_seed: int = 0
## Radius (metres, horizontal) of the ring a group's later members are placed on around the spawn point,
## so a group does not stack. Deterministic: member k sits at angle k x golden angle (member 0 on the marker).
@export var spawn_jitter: float = 1.0
## Optional gate (story 038: the upgrade offer). After a cleared wave the spawner waits while gate.is_holding(),
## then runs delay_between_waves. Empty = no wait (test arenas and capture scenes).
@export var gate: UpgradeOffer

var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _wave: int = 0
var _running: bool = false
var _run_id: int = 0
var _queue: Array[EnemyData] = []
var _queue_wave: int = 0
var _alive: Array[EnemyBase] = []
var _kills: int = 0
var _wave_limit: int = 0
var _waves_done: int = 0
## Groups spawned since start(); the next group uses point (this mod point count).
var _group_counter: int = 0
## Spawn points of opened areas (story 029), in the order they were added; they follow the level's own points.
var _extra_points: Array[Node3D] = []
## Set when points were added; the running wave re-plans its remaining groups at the next group start.
var _replan_pending: bool = false
## Story 034: true once a chance Max Ammo dropped in the running wave; cleared when the next wave starts.
var _max_ammo_dropped: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	if auto_start:
		start()


## Starts running waves from first_wave (or start_wave when < 1) after start_delay.
## wave_limit > 0 stops the spawner after that many waves have been cleared (a level visit);
## 0 keeps spawning forever (test arenas).
func start(first_wave: int = -1, wave_limit: int = 0) -> void:
	_wave = (first_wave if first_wave > 0 else start_wave) - 1
	_wave_limit = wave_limit
	_waves_done = 0
	_group_counter = 0
	_prune()
	_running = true
	_run_id += 1
	_run(_run_id)


## Stops spawning; living enemies stay. Every open door closes as soon as its doorway holds no living enemy (story 040:
## never on an enemy; SpawnDoor.close_when_clear keeps a two-tick minimum, so an enemy spawned this frame is seen).
func stop() -> void:
	_running = false
	_run_id += 1
	_queue.clear()
	_prune()
	_publish()
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(SpawnDoor.GROUP):
			(node as SpawnDoor).close_when_clear(0.0)


## Adds the spawn points of an opened area (story 029 DoorArea, story 065 LevelArea) to the rotation: appended after the level's own points
## and after earlier additions, in the given order. A point already added is skipped.
func add_spawn_points(points: Array[Node3D]) -> void:
	for point: Node3D in points:
		if is_instance_valid(point) and not _extra_points.has(point):
			_extra_points.append(point)
			_replan_pending = true


## Forgets every added area point (the level was left; the points are freed with it).
func clear_extra_points() -> void:
	_extra_points.clear()


## Number of spawn points in the rotation now (the level's own plus opened areas').
func get_spawn_point_count() -> int:
	return _get_points().size()


## Story 034: true while the running wave has not dropped its one chance Max Ammo yet.
func can_drop_max_ammo() -> bool:
	return not _max_ammo_dropped


## Story 034: records that a chance Max Ammo dropped in this wave (the boss's guaranteed one is not recorded).
func note_max_ammo_dropped() -> void:
	_max_ammo_dropped = true


## Current wave number (0 before the first wave).
func get_wave() -> int:
	return _wave


## Enemies still to spawn plus enemies alive.
func get_enemies_left() -> int:
	return _queue.size() + _alive.size()


## Kills since start.
func get_kills() -> int:
	return _kills


## {enemy id: count} for a wave. See WaveData.get_wave_mix.
func get_wave_mix(wave: int) -> Dictionary:
	return data.get_wave_mix(wave)


## {health, speed, damage} multipliers for an enemy id at a wave. See WaveData.get_scaling.
func get_wave_scaling(wave: int, id: StringName) -> Dictionary:
	return data.get_scaling(wave, id)


## Builds the spawn queue for a wave: mix order (wave table order), no shuffle.
func build_wave_queue(wave: int) -> Array[EnemyData]:
	var out: Array[EnemyData] = []
	var mix: Dictionary = data.get_wave_mix(wave)
	for id: StringName in mix:
		var enemy_data: EnemyData = data.get_enemy_data(id)
		for i: int in int(mix[id]):
			out.append(enemy_data)
	return out


## Splits a wave total into groups of group_size; the last group takes the rest (7, 3 -> [3, 3, 1]).
static func split_groups(total: int, size: int) -> Array[int]:
	var out: Array[int] = []
	var step: int = maxi(size, 1)
	var left: int = maxi(total, 0)
	while left > 0:
		var n: int = mini(step, left)
		out.append(n)
		left -= n
	return out


## Deterministic spawn plan for a list of enemy ids: [{id, group, member, point_index, time}].
## Group g uses point (first_group + g) mod point_count; member k spawns within_seconds after member k-1;
## the next group starts between_seconds after its predecessor's last member.
static func build_spawn_plan(ids: Array[StringName], size: int, within_seconds: float,
		between_seconds: float, point_count: int, first_group: int = 0) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var index: int = 0
	var start_time: float = 0.0
	var sizes: Array[int] = split_groups(ids.size(), size)
	for g: int in sizes.size():
		for k: int in sizes[g]:
			plan.append({
				&"id": ids[index],
				&"group": g,
				&"member": k,
				&"point_index": (first_group + g) % maxi(point_count, 1),
				&"time": start_time + float(k) * within_seconds,
			})
			index += 1
		start_time += float(sizes[g] - 1) * within_seconds + between_seconds
	return plan


## Spawn plan of a wave with the data's group size and timings. point_count < 0 uses the number of
## spawn_point markers in the tree. first_group is the round-robin offset (the live spawner continues
## across waves; 0 restarts at the first point).
func get_spawn_plan(wave: int, point_count: int = -1, first_group: int = 0) -> Array[Dictionary]:
	var ids: Array[StringName] = []
	for enemy_data: EnemyData in build_wave_queue(wave):
		ids.append(enemy_data.id)
	var points: int = point_count if point_count >= 0 else _get_points().size()
	return build_spawn_plan(ids, data.group_size, data.group_spawn_interval, data.spawn_interval, points, first_group)


## Horizontal offset of group member k on the ring around the spawn point (member 0 = no offset).
static func jitter_offset(member: int, radius: float) -> Vector3:
	if member <= 0:
		return Vector3.ZERO
	var angle: float = float(member) * 2.399963
	return Vector3(cos(angle), 0.0, sin(angle)) * radius


## Spawns one enemy of the given type at a world position with the wave's scaling applied.
func spawn_enemy(enemy_data: EnemyData, world_position: Vector3, wave: int) -> EnemyBase:
	var enemy: EnemyBase
	match enemy_data.kind:
		EnemyData.Kind.RANGED:
			enemy = RangedEnemy.new()
		EnemyData.Kind.BOSS:
			enemy = BossEnemy.new()
		_:
			enemy = MeleeEnemy.new()
	var scaling: Dictionary = data.get_scaling(wave, enemy_data.id)
	enemy.name = "%s_%d" % [enemy_data.id, _kills + _alive.size() + 1]
	enemy.data = enemy_data
	enemy.drop_data = drop_data
	enemy.health_multiplier = scaling["health"]
	enemy.speed_multiplier = scaling["speed"]
	enemy.damage_multiplier = scaling["damage"]
	var parent: Node = enemy_parent if enemy_parent != null else get_parent()
	parent.add_child(enemy)
	enemy.global_position = world_position
	enemy.died.connect(_on_enemy_died)
	_alive.append(enemy)
	enemy_spawned.emit(enemy)
	return enemy


func _is_current(id: int) -> bool:
	return is_inside_tree() and _running and id == _run_id


func _run(id: int) -> void:
	await get_tree().create_timer(start_delay, false).timeout
	while _is_current(id):
		_wave += 1
		await _run_wave(id)
		if not _is_current(id):
			return
		_waves_done += 1
		if _wave_limit > 0 and _waves_done >= _wave_limit:
			_running = false
			return
		if gate != null and gate.is_holding():
			await gate.released
			if not _is_current(id):
				return
		await get_tree().create_timer(data.delay_between_waves, false).timeout


func _run_wave(id: int) -> void:
	_queue_wave = _wave
	_max_ammo_dropped = false
	_queue = build_wave_queue(_wave)
	# Story 065: with areas the plan only times the spawns; each group's point is chosen as the group starts, and the
	# chosen point's door opens then, its first member coming through door.get_open_lead() seconds later.
	var level: LevelBase = LevelBase.find_current(get_tree())
	var by_distance: bool = level != null and not level.get_areas().is_empty()
	var first_group: int = _group_counter
	var plan: Array[Dictionary] = get_spawn_plan(_wave, -1, _group_counter)
	_group_counter += split_groups(plan.size(), data.group_size).size()
	var doors: Array[SpawnDoor] = []
	if not by_distance:
		doors = _get_doors()
	var leads: Array[float] = []
	for door: SpawnDoor in doors:
		leads.append(door.get_open_lead() if door != null else 0.0)
	var schedule: Array[Dictionary] = build_door_schedule(plan, leads)
	wave_started.emit(_wave)
	_publish()
	var previous_time: float = 0.0
	var index: int = 0
	var turn: int = 0
	var point: Node3D = null
	var door: SpawnDoor = null
	_replan_pending = false
	while index < schedule.size():
		var event: Dictionary = schedule[index]
		var wait: float = float(event[&"time"]) - previous_time
		previous_time = float(event[&"time"])
		if wait > 0.0:
			await get_tree().create_timer(wait, false).timeout
		# Story 064: at data.max_alive the next event (a spawn, or the door opening of the next group) waits for a
		# death; the events after it keep their spacing, so the rest of the wave comes in later groups.
		_prune()
		while _is_current(id) and _alive.size() >= data.max_alive:
			await get_tree().process_frame
			_prune()
		if not _is_current(id) or _queue.is_empty():
			return
		if _replan_pending and _starts_group(event, leads):
			# An area opened: plan the groups still to come over the new point list (deterministic: the same
			# remaining queue, the next group's round-robin index, the doors' leads read now).
			_replan_pending = false
			first_group += int(event[&"group"])
			if not by_distance:
				doors = _get_doors()
			leads.clear()
			for fresh: SpawnDoor in doors:
				leads.append(fresh.get_open_lead() if fresh != null else 0.0)
			var ids: Array[StringName] = []
			for queued: EnemyData in _queue:
				ids.append(queued.id)
			schedule = build_door_schedule(build_spawn_plan(ids, data.group_size, data.group_spawn_interval,
					data.spawn_interval, _get_points().size(), first_group), leads)
			index = 0
			event = schedule[0]
			previous_time = float(event[&"time"])
		index += 1
		if not by_distance:
			var points: Array[Node3D] = _get_points()
			var point_index: int = int(event[&"point_index"])
			point = points[point_index % points.size()] if not points.is_empty() else null
			door = doors[point_index] if point_index < doors.size() else null
			if _starts_group(event, leads):
				_announce_group(schedule, event, point)
			if event[&"kind"] == &"open":
				door.open()
				continue
		elif int(event[&"member"]) == 0:
			var ranked: Array[Dictionary] = rank_spawn_points(
					(get_tree().get_first_node_in_group(&"player") as Node3D).global_position)
			# Reachable points at or past the minimum; when every reachable point is nearer, the farthest reachable one;
			# when no point has a path (an unsynced map), all of them in tree order.
			var reachable: Array[Dictionary] = []
			var usable: Array[Dictionary] = []
			for entry: Dictionary in ranked:
				if float(entry[&"length"]) < INF:
					reachable.append(entry)
					if float(entry[&"length"]) >= data.spawn_min_distance:
						usable.append(entry)
			if usable.is_empty():
				if reachable.is_empty():
					usable = ranked
				else:
					usable.append(reachable[-1])
			point = usable[turn % mini(data.spawn_nearest_count, usable.size())][&"point"] if not usable.is_empty() else null
			turn += 1
			door = SpawnDoor.find_for_point(get_tree(), point) if point != null else null
			_announce_group(schedule, event, point)
			if door != null and door.get_open_lead() > 0.0:
				door.open()
				await get_tree().create_timer(door.get_open_lead(), false).timeout
				if not _is_current(id) or _queue.is_empty():
					return
		_spawn_next(point, int(event[&"member"]))
		if door != null and bool(event[&"last_member"]):
			door.close_when_clear()
	while true:
		if not _is_current(id):
			return
		_prune()
		if _alive.is_empty():
			break
		await get_tree().process_frame
	if gate != null:
		# Before any wave_cleared listener runs, so gate.is_holding() is already true for all of them.
		gate.start_offer()
	wave_cleared.emit(_wave)


## Story 065: the spawn points now in use ranked by walking distance from `from` (the player), nearest first:
## [{&"point": Node3D, &"length": float}]. length is the navigation path length on the current level's map from `from`
## to the point's place on the map; a point the path does not reach (it ends further than data.spawn_reach_tolerance
## from that place) gets INF and ranks after every reachable point. Equal lengths keep tree order.
func rank_spawn_points(from: Vector3) -> Array[Dictionary]:
	var map: RID = LevelBase.find_current(get_tree()).nav_region.get_navigation_map()
	var ranked: Array[Dictionary] = []
	for point: Node3D in _get_points():
		var goal: Vector3 = NavigationServer3D.map_get_closest_point(map, point.global_position)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, goal, true)
		var length: float = INF
		if not path.is_empty() and path[path.size() - 1].distance_to(goal) <= data.spawn_reach_tolerance:
			length = 0.0
			for i: int in range(1, path.size()):
				length += path[i - 1].distance_to(path[i])
		ranked.append({&"point": point, &"length": length})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la: float = float(a[&"length"])
		var lb: float = float(b[&"length"])
		if la != lb and not is_equal_approx(la, lb):
			return la < lb
		return (b[&"point"] as Node).is_greater_than(a[&"point"] as Node))
	return ranked


## Turns a spawn plan (see build_spawn_plan) into timed events: [{kind, time, point_index, member, last_member}],
## sorted by time. kind &"spawn" is one plan entry; a point with a door (leads[point_index] > 0) also gets a
## kind &"open" event leads[point_index] seconds before its group's first member, so the enemy comes through as
## the door bursts open. When an open would fall before 0 the whole wave is shifted later by that much. With no
## doors (all leads 0, or leads empty) the events are the plan's spawns at the plan's times.
static func build_door_schedule(plan: Array[Dictionary], leads: Array[float]) -> Array[Dictionary]:
	var shift: float = 0.0
	for entry: Dictionary in plan:
		if int(entry[&"member"]) == 0:
			shift = maxf(shift, _lead_of(leads, int(entry[&"point_index"])) - float(entry[&"time"]))
	var events: Array[Dictionary] = []
	for i: int in plan.size():
		var entry: Dictionary = plan[i]
		var point_index: int = int(entry[&"point_index"])
		var time: float = float(entry[&"time"]) + shift
		var lead: float = _lead_of(leads, point_index)
		if int(entry[&"member"]) == 0 and lead > 0.0:
			events.append({&"kind": &"open", &"time": time - lead, &"point_index": point_index,
				&"member": -1, &"last_member": false, &"group": int(entry[&"group"]), &"seq": events.size()})
		var last: bool = i + 1 >= plan.size() or int(plan[i + 1][&"group"]) != int(entry[&"group"])
		events.append({&"kind": &"spawn", &"time": time, &"point_index": point_index,
			&"member": int(entry[&"member"]), &"last_member": last, &"group": int(entry[&"group"]), &"seq": events.size()})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a[&"time"]), float(b[&"time"])):
			return float(a[&"time"]) < float(b[&"time"])
		return int(a[&"seq"]) < int(b[&"seq"]))
	return events


## Emits group_spawning for the event's group at its spawn point (nothing when there is no point).
func _announce_group(schedule: Array[Dictionary], event: Dictionary, point: Node3D) -> void:
	var size: int = 0
	for other: Dictionary in schedule:
		if other[&"kind"] == &"spawn" and int(other[&"group"]) == int(event[&"group"]):
			size += 1
	if point != null:
		group_spawning.emit(point, size)


static func _starts_group(event: Dictionary, leads: Array[float]) -> bool:
	if event[&"kind"] == &"open":
		return true
	return int(event[&"member"]) == 0 and _lead_of(leads, int(event[&"point_index"])) <= 0.0


static func _lead_of(leads: Array[float], point_index: int) -> float:
	return leads[point_index] if point_index >= 0 and point_index < leads.size() else 0.0


## The SpawnDoor of each spawn point (same order as the points), null where a point has none.
func _get_doors() -> Array[SpawnDoor]:
	var doors: Array[SpawnDoor] = []
	for point: Node3D in _get_points():
		doors.append(SpawnDoor.find_for_point(get_tree(), point))
	return doors


## Spawns the next queued enemy as group member `member` on the ring around point (at the origin when there is none).
func _spawn_next(point: Node3D, member: int) -> void:
	var enemy_data: EnemyData = _queue.pop_front()
	var at: Vector3 = Vector3.ZERO
	if point == null:
		push_warning("WaveSpawner: no spawn points (group 'spawn_point' or an open area's); spawning at the origin")
	else:
		at = point.global_position + jitter_offset(member, spawn_jitter)
	spawn_enemy(enemy_data, at, _queue_wave)
	_publish()


func _get_points() -> Array[Node3D]:
	var points: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(GROUP_SPAWN):
		if node is Node3D:
			points.append(node as Node3D)
	# Sorted by path so the round-robin order does not depend on group insertion order.
	points.sort_custom(func(a: Node3D, b: Node3D) -> bool: return str(a.get_path()).naturalnocasecmp_to(str(b.get_path())) < 0)
	for extra: Node3D in _extra_points:
		if is_instance_valid(extra) and extra.is_inside_tree() and not points.has(extra):
			points.append(extra)
	return points


func _exit_tree() -> void:
	stop()


func _on_enemy_died(enemy: EnemyBase) -> void:
	_alive.erase(enemy)
	_kills += 1
	enemy_killed.emit(enemy)
	_publish()


func _prune() -> void:
	var before: int = _alive.size()
	var kept: Array[EnemyBase] = []
	for e: EnemyBase in _alive:
		if is_instance_valid(e):
			kept.append(e)
	_alive = kept
	if _alive.size() != before:
		_publish()


func _publish() -> void:
	var left: int = get_enemies_left()
	if run_state != null:
		run_state.wave = _wave
		run_state.enemies_left = left
	enemies_left_changed.emit(left)
