extends Node
## Debug-only capture driver for story 037 (slow motion as a zone), child of a capture scene that instances game.tscn.
## Not used by the game. It stops the waves (spawner.stop(), so no wave or card interferes), freezes the heart once it is
## in the slow heart-rate band (so the run cannot end mid-shot; the HUD shows the frozen rate), gives the player the
## grenade launcher through the real holder and places the zone through the REAL ShiftAbility path (heart set to
## `slow_bpm`, then ShiftAbility.try_activate(), so the zone sits at the player's feet, owned by the player, with the
## real start flash and look). Enemies come from WaveSpawner.spawn_enemy and run their own AI; grenades are fired with
## the real gun. The driver only arranges the view (the player's position, yaw and the head's pitch). The HUD and the
## AbilityLook grade are left as they really are. CAPTURE lines carry the physics frame and the movie frame
## (Engine.get_frames_drawn()) so the Movie Maker PNGs can be paired with the speeds printed.
##
## Modes (canteen):
## - &"inside": the player stays in the zone; `enemy_count` melee enemies are placed `enemy_distance` ahead and walk at
##   the player slowly; a grenade is fired over them at `grenade_target_*` and hangs in the air in view. The tree pauses
##   `pause_after_fire` frames after the shot (0 = never).
## - &"outside": after placing the zone the player steps out to a view point `view_distance` from its centre (picked on
##   the navmesh with a clear line to the centre, or `view_position` when set) looking at the centre. One melee enemy
##   starts in the zone between its centre and the view, one outside the zone on the view's side, off to one side;
##   both walk at the player (the camera), the inside one slowly until it walks out. Speeds are logged.
## - &"edge": as outside, then the player fires a grenade into the zone from the view point and, `move_after_fire`
##   frames later, steps to a side-on point (`side_distance` from the flight line) looking at the edge crossing. The
##   grenade's speed is logged every frame around the crossing; the tree pauses `pause_after_cross` frames after it.
## - &"table": the player stays in the zone and fires at `table_target` (the canteen tables); the blast throws them and
##   they tumble at the zone's time. Each thrown prop's world speed and own-time speed (what it would move unslowed) are
##   logged. Pauses `pause_after_blast` frames after the blast (0 = never).

@export var mode: StringName = &"inside"
## Physics frames after the level is ready: gun given, zone placed, shot fired.
@export var give_after: int = 4
@export var zone_after: int = 20
@export var fire_after: int = 60
## Heart rate (bpm) set before Shift so slow motion is available (the slow band is 10-60 bpm).
@export var slow_bpm: float = 45.0
## Real seconds the zone lasts in this capture (0 = the game's own ShiftAbilityData.slow_seconds).
@export var zone_seconds: float = 0.0
## Physics frames between CAPTURE speed lines.
@export var log_every: int = 6

@export_group("Inside")
@export var enemy_count: int = 3
@export var enemy_distance: float = 4.5
@export var enemy_spacing: float = 1.6
## Where the grenade is aimed: metres ahead of the player and above the floor.
@export var grenade_target_distance: float = 8.0
@export var grenade_target_height: float = 2.6
@export var pause_after_fire: int = 0

@export_group("Outside and edge")
## Metres from the zone's centre the view point is picked at (used when view_position is zero).
@export var view_distance: float = 14.0
@export var view_position: Vector3 = Vector3.ZERO
## Height above the zone centre the view looks at.
@export var view_look_height: float = 1.0
## Frames after the zone is placed at which the player steps out.
@export var step_out_after: int = 10
## The outside enemy's start: metres from the zone's centre toward the view, and sideways (must end up outside radius).
@export var outside_enemy_toward: float = 9.0
@export var outside_enemy_side: float = 4.0
## Metres from the zone's centre toward the view the inside enemy starts (negative = beyond the centre).
@export var inside_enemy_toward: float = 3.0
## Edge: frames after the shot at which the player moves side-on, the side-on distance from the flight line, and frames
## after the grenade crosses the edge at which the tree pauses (0 = never).
@export var move_after_fire: int = 2
@export var side_distance: float = 5.5
@export var side_position: Vector3 = Vector3.ZERO
@export var pause_after_cross: int = 0
## Edge: aim point above the zone's centre (metres).
@export var edge_aim_height: float = 1.6

@export_group("Table")
@export var table_target: Vector3 = Vector3(1.25, 0.1, 4.75)
@export var pause_after_blast: int = 0

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _holder: WeaponHolder
var _shift: ShiftAbility
var _zones: TimeZones
var _center: Vector3 = Vector3.ZERO
var _view: Vector3 = Vector3.ZERO
var _fired_at: int = -1
var _blast_at: int = -1
var _crossed_at: int = -1
var _paused: bool = false
var _tracked: Array[Node3D] = []
var _last_pos: Dictionary = {}
var _last_time: float = 0.0
var _clock: float = 0.0
var _grenade: Grenade
var _grenade_last: Vector3 = Vector3.ZERO
var _grenade_scale: float = 1.0


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_holder = _game.get_node("Player/Head/Camera3D/WeaponHolder") as WeaponHolder
	_holder.blast_landed.connect(_on_blast_landed)
	_shift = _game.get_node("Player/ShiftAbility") as ShiftAbility
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	_frame += 1
	_clock += delta
	if _frame == 2:
		_game.spawner.stop()
		print("CAPTURE waves stopped (spawner.stop) at physics frame 2")
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		_zones = TimeZones.find_for(self)
		(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
		print("CAPTURE mode %s, level ready at physics frame %d, movie frame %d" % [mode, _frame, Engine.get_frames_drawn()])
	var age: int = _frame - _ready_at
	if age == give_after:
		_holder.give_gun(load("res://assets/data/weapons/grenade_launcher.tres") as GunData, false, Gun.Grade.PLAIN)
		_holder.switch_to(1)
	if age == zone_after:
		_place_zone()
	if _center == Vector3.ZERO and age < zone_after:
		return
	match mode:
		&"inside":
			_drive_inside(age)
		&"outside":
			_drive_outside(age)
		&"edge":
			_drive_edge(age)
		&"table":
			_drive_table(age)
	_log_speeds()


# ------------------------------------------------------------------------------------------------ zone

## Real path: heart into the slow band, then ShiftAbility.try_activate() (the zone at the player's feet, owned by them).
func _place_zone() -> void:
	var heart: HeartRate = _game.heart
	heart.set_frozen(false)
	heart.change_rate(slow_bpm - heart.get_rate())
	if zone_seconds > 0.0:
		_shift.data = _shift.data.duplicate() as ShiftAbilityData
		_shift.data.slow_seconds = zone_seconds
	var placed: bool = _shift.try_activate()
	heart.set_frozen(true)
	var zone: TimeZones.Zone = _zones.get_zone(_shift.get_zone_id()) if _zones != null else null
	if zone == null:
		print("CAPTURE zone NOT placed (try_activate=%s, heart %.1f bpm) at physics frame %d" % [placed, heart.get_rate(), _frame])
		return
	_center = zone.center
	print("CAPTURE zone placed via ShiftAbility at %s radius %.1f scale %.2f for %.1f s (heart frozen at %.1f bpm), physics frame %d, movie frame %d"
		% [zone.center, zone.radius, zone.time_scale, _zones.get_time_left(zone.id), heart.get_rate(), _frame, Engine.get_frames_drawn()])


# ------------------------------------------------------------------------------------------------ modes

func _drive_inside(age: int) -> void:
	var player: Node3D = _game.player as Node3D
	var forward: Vector3 = _forward()
	if age == zone_after + 2:
		var right: Vector3 = forward.cross(Vector3.UP)
		var melee: EnemyData = load("res://assets/data/enemies/melee.tres") as EnemyData
		for i: int in enemy_count:
			var side: float = (float(i) - float(enemy_count - 1) * 0.5) * enemy_spacing
			var spot: Vector3 = _nav(player.global_position + forward * (enemy_distance + absf(side) * 0.3) + right * side)
			_track(_game.spawner.spawn_enemy(melee, spot, 1), "enemy%d" % i)
	if age == fire_after - 1:
		_aim_at(player.global_position + forward * grenade_target_distance + Vector3.UP * grenade_target_height)
	if age == fire_after:
		_fire()
	if pause_after_fire > 0 and _fired_at >= 0 and _frame - _fired_at == pause_after_fire:
		_pause()


func _drive_outside(age: int) -> void:
	if age == zone_after + step_out_after:
		_step_out()
		var to_view: Vector3 = _flat(_view - _center).normalized()
		var side: Vector3 = to_view.cross(Vector3.UP)
		var melee: EnemyData = load("res://assets/data/enemies/melee.tres") as EnemyData
		_track(_game.spawner.spawn_enemy(melee, _nav(_center + to_view * inside_enemy_toward), 1), "inside_enemy")
		_track(_game.spawner.spawn_enemy(melee, _nav(_center + to_view * outside_enemy_toward + side * outside_enemy_side), 1),
			"outside_enemy")


func _drive_edge(age: int) -> void:
	if age == zone_after + step_out_after:
		_step_out()
	if age == fire_after - 1:
		_aim_at(_center + Vector3.UP * edge_aim_height)
	if age == fire_after:
		_fire()
	if _fired_at >= 0 and _frame - _fired_at == move_after_fire:
		var line: Vector3 = _flat(_center - _view).normalized()
		var edge: Vector3 = _center - line * (_zone_radius() - 0.5)
		var spot: Vector3 = side_position
		if spot == Vector3.ZERO:
			spot = _pick_point(edge, side_distance, edge + Vector3.UP * edge_aim_height, line.cross(Vector3.UP))
		_move_player(spot)
		_aim_at(edge + Vector3.UP * edge_aim_height)
		print("CAPTURE side-on view at %s looking at the edge %s (physics frame %d, movie frame %d)"
			% [spot, edge, _frame, Engine.get_frames_drawn()])
	_log_grenade()
	if pause_after_cross > 0 and _crossed_at >= 0 and _frame - _crossed_at == pause_after_cross:
		_pause()


func _drive_table(age: int) -> void:
	if age == fire_after - 1:
		_aim_at(table_target)
	if age == fire_after:
		_fire()
	if _blast_at >= 0:
		for prop: PushableProp in PushableProp.get_all(get_tree()):
			if prop.is_tumbling() and not _tracked.has(prop):
				_track(prop, String(prop.name))
	if pause_after_blast > 0 and _blast_at >= 0 and _frame - _blast_at == pause_after_blast:
		_pause()


# ------------------------------------------------------------------------------------------------ helpers

func _fire() -> void:
	var exclude: Array[RID] = [(_game.player as CollisionObject3D).get_rid()]
	var fired: bool = _holder.get_current_gun().try_fire(_holder.camera, exclude)
	_fired_at = _frame
	for node: Node in get_tree().get_nodes_in_group(Grenade.GROUP):
		if node is Grenade and not (node as Grenade).has_exploded():
			_grenade = node as Grenade
			_grenade_last = _grenade.global_position
	if mode != &"edge" and _grenade != null:
		_track(_grenade, "grenade")
	print("CAPTURE fired=%s at physics frame %d, movie frame %d" % [fired, _frame, Engine.get_frames_drawn()])


## The player steps out of the zone to the view point and looks at the zone's centre.
func _step_out() -> void:
	_view = view_position
	if _view == Vector3.ZERO:
		_view = _pick_point(_center, view_distance, _center + Vector3.UP * view_look_height, Vector3.ZERO)
	_move_player(_view)
	_aim_at(_center + Vector3.UP * view_look_height)
	print("CAPTURE player stepped out to %s, %.1f m from the zone centre (physics frame %d, movie frame %d)"
		% [_view, _flat(_view - _center).length(), _frame, Engine.get_frames_drawn()])


## A navmesh point `distance` (flat) from `around`, at about its floor height, with a clear eye line to `look`.
## With `prefer` set, the directions closest to it (either sign) are tried first.
func _pick_point(around: Vector3, distance: float, look: Vector3, prefer: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = (_game.player as Node3D).get_world_3d().direct_space_state
	var best: Vector3 = Vector3.ZERO
	var best_score: float = -INF
	for i: int in 36:
		var dir: Vector3 = Vector3(cos(TAU * i / 36.0), 0.0, sin(TAU * i / 36.0))
		var spot: Vector3 = _nav(around + dir * distance)
		var flat: float = _flat(spot - around).length()
		if absf(flat - distance) > 2.0 or absf(spot.y - around.y) > 0.6:
			continue
		var eye: Vector3 = spot + Vector3.UP * 1.6
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, look, 1)
		ray.exclude = [(_game.player as CollisionObject3D).get_rid()]
		if not space.intersect_ray(ray).is_empty():
			continue
		var score: float = -absf(flat - distance) + (absf(dir.dot(prefer)) * 3.0 if prefer != Vector3.ZERO else 0.0)
		if score > best_score:
			best_score = score
			best = spot
	if best == Vector3.ZERO:
		print("CAPTURE no clear point %.1f m from %s; using the nearest navmesh point" % [distance, around])
		best = _nav(around + Vector3(0.0, 0.0, distance))
	return best


func _zone_radius() -> float:
	var zone: TimeZones.Zone = _zones.get_zone(_shift.get_zone_id()) if _zones != null else null
	return zone.radius if zone != null else 8.0


func _track(node: Node3D, label: String) -> void:
	if node == null:
		return
	node.set_meta(&"capture_label", label)
	_tracked.append(node)
	_last_pos[node] = node.global_position
	print("CAPTURE tracking %s at %s, %.1f m from the zone centre" % [label, node.global_position,
		node.global_position.distance_to(_center)])


## Every log_every physics frames: each tracked body's world speed over the window, its zone scale, and the speed in
## its own time (world speed / scale: what it would move at outside the zone).
func _log_speeds() -> void:
	if _tracked.is_empty() or _frame % log_every != 0:
		return
	var window: float = maxf(_clock - _last_time, 0.0001)
	_last_time = _clock
	var parts: PackedStringArray = PackedStringArray()
	var kept: Array[Node3D] = []
	for node: Node3D in _tracked:
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		kept.append(node)
		var pos: Vector3 = node.global_position
		if node is PushableProp and (node as PushableProp).get_tumble_body() != null:
			pos = (node as PushableProp).get_tumble_body().global_position
		var speed: float = pos.distance_to(_last_pos.get(node, pos) as Vector3) / window
		_last_pos[node] = pos
		var scale: float = _scale_of(node)
		parts.append("%s %.2f m/s (x%.2f, own %.2f m/s, %.1f m from centre)" % [node.get_meta(&"capture_label"), speed,
			scale, speed / maxf(scale, 0.001), pos.distance_to(_center)])
	_tracked = kept
	if not parts.is_empty():
		print("CAPTURE speeds at physics frame %d, movie frame %d: %s" % [_frame, Engine.get_frames_drawn(), "; ".join(parts)])


func _scale_of(node: Node3D) -> float:
	if node is EnemyBase:
		return (node as EnemyBase).get_time_scale()
	if node is Grenade:
		return (node as Grenade).get_time_scale()
	if node is PushableProp:
		return (node as PushableProp).get_time_scale()
	return 1.0 if _zones == null else _zones.time_scale_at(node.global_position)


## Edge mode: the grenade's world step every physics frame near the edge, and the frame it crosses.
func _log_grenade() -> void:
	if _grenade == null or not is_instance_valid(_grenade) or _grenade.has_exploded():
		return
	var pos: Vector3 = _grenade.global_position
	var scale: float = _grenade.get_time_scale()
	var step: float = pos.distance_to(_grenade_last)
	var to_edge: float = pos.distance_to(_center) - _zone_radius()
	if absf(to_edge) < 3.0 or scale != _grenade_scale:
		print("CAPTURE grenade %.2f m %s the edge: world %.2f m/s (x%.2f, own %.2f m/s) physics frame %d, movie frame %d"
			% [absf(to_edge), "outside" if to_edge > 0.0 else "inside", step * Engine.physics_ticks_per_second, scale,
				_grenade.get_velocity().length(), _frame, Engine.get_frames_drawn()])
	if _crossed_at < 0 and scale < 1.0 and _grenade_scale >= 1.0:
		_crossed_at = _frame
		print("CAPTURE grenade crossed the edge at physics frame %d, movie frame %d" % [_frame, Engine.get_frames_drawn()])
	_grenade_scale = scale
	_grenade_last = pos


func _forward() -> Vector3:
	var forward: Vector3 = -_holder.camera.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized()


func _nav(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point((_game.player as Node3D).get_world_3d().navigation_map, point)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _move_player(spot: Vector3) -> void:
	var player: CharacterBody3D = _game.player
	player.global_position = spot
	player.velocity = Vector3.ZERO


## Turns the player (yaw) and the head (pitch) so the view centres on `point`.
func _aim_at(point: Vector3) -> void:
	var player: Node3D = _game.player as Node3D
	var head: Node3D = player.get_node("Head") as Node3D
	var to: Vector3 = point - head.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _on_blast_landed(_data: GunData, position: Vector3) -> void:
	_blast_at = _frame
	print("CAPTURE blast at physics frame %d (movie frame %d) at %s, %.1f m from the zone centre, scale there x%.2f"
		% [_frame, Engine.get_frames_drawn(), position, position.distance_to(_center),
			_zones.time_scale_at(position) if _zones != null else 1.0])


func _pause() -> void:
	if _paused:
		return
	_paused = true
	get_tree().paused = true
	print("CAPTURE paused at physics frame %d (movie frame %d)" % [_frame, Engine.get_frames_drawn()])
