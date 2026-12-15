extends Node
## Debug-only capture driver for story 039 (blasted props tumble), child of a capture scene that instances game.tscn.
## Not used by the game. It stops the waves (story 038's cards never come up), gives the player the grenade launcher
## through the real holder and fires one real grenade at `target`. Everything after that is the game's own physics
## and AI: the driver only arranges the view (the player's yaw and the head's pitch), the player's position, a held
## move_forward key (wall) and one spawned melee enemy (enemy). It prints CAPTURE lines with the movie frame
## (Engine.get_frames_drawn()) so the Movie Maker PNGs can be matched to what happened.
##
## Modes:
## - &"flip": canteen. The grenade lands among the tables; the view stays at the player's eye, so the tables flip in
##   view. Pauses `pause_after_blast` physics frames after the blast when that is > 0.
## - &"rest": as flip; once every thrown prop has come to rest the view turns to their middle, or to the fallen
##   bottles' middle with rest_focus_decor (and the player moves to
##   `rest_view_distance` from it when > 0), and the tree pauses `pause_after_settle` frames later.
## - &"over": plaza. Fired from the balcony at a spot behind a railing; `move_after_fire` frames after the shot (the
##   grenade already in flight) the player is moved to `view_position` on the floor below, looking at `view_look`, so the
##   railing is seen going over the edge and falling. Once the thrown props have come to rest, the view turns to the one
##   that landed lowest, and the tree pauses `pause_after_settle` frames later.
## - &"wall": as over, but the player stays on the balcony. Once the thrown railings have come to rest the player is put
##   at `walk_start` facing `walk_toward`, pitched `walk_pitch_degrees`, and move_forward is held for `walk_frames`
##   frames: the real controller walks into the gap and the BalconyWalls stop it. Pauses `pause_after_walk` after.
## - &"enemy": canteen. As rest; then the thrown table lying closest to on its side is picked, the player stands
##   `enemy_view_distance` from it looking at it, a melee enemy is placed `enemy_gap` behind it (any other enemy is
##   frozen) and walks into it. Pauses `pause_after_push` frames after its first push.
@export var mode: StringName = &"flip"
## Physics frames after the level is ready: when the gun is given, and when it fires.
@export var give_after: int = 4
@export var fire_after: int = 60
## The world point the shot is aimed at.
@export var target: Vector3 = Vector3.ZERO
## Physics frames after the blast at which the tree pauses (0 = not this way).
@export var pause_after_blast: int = 0
## Earliest and latest physics frames after the blast at which the thrown props count as settled (latest = give up).
@export var settle_min_frames: int = 60
@export var settle_max_frames: int = 900
## Physics frames after the props settled at which the tree pauses (rest, over).
@export var pause_after_settle: int = 40
## Rest mode: metres from the thrown props' middle the player is moved to once they settle (0 = stay, only turn).
@export var rest_view_distance: float = 0.0
## Over mode: physics frames after the shot when the player moves, where to, and what the view looks at.
@export var move_after_fire: int = 2
@export var view_position: Vector3 = Vector3.ZERO
@export var view_look: Vector3 = Vector3.ZERO
## Wall mode: where the walk starts, the point it walks toward, the view's pitch and how long the key is held.
@export var walk_start: Vector3 = Vector3.ZERO
@export var walk_toward: Vector3 = Vector3.ZERO
@export var walk_pitch_degrees: float = -50.0
@export var walk_frames: int = 120
@export var pause_after_walk: int = 30
## Enemy mode: metres from the lying table the player stands, metres behind it the enemy starts, frames after its
## first push at which the tree pauses, and frames after placing it at which the tree pauses anyway (no push).
@export var enemy_view_distance: float = 4.0
@export var enemy_gap: float = 3.0
@export var pause_after_push: int = 40
@export var enemy_give_up_frames: int = 600
## Physics frames between CAPTURE log lines while the props move.
@export var log_every: int = 6
## Rest mode: turn the view to the bottles and bowls that fell off the thrown tables (their middle) instead of the
## tables' middle, when any lie on the floor near a thrown table.
@export var rest_focus_decor: bool = false

var _frame: int = 0
var _last_push_pos: Vector3 = Vector3.ZERO
var _ready_at: int = -1
var _game: LevelRotation
var _holder: WeaponHolder
var _fired_at: int = -1
var _blast_at: int = -1
var _settled_at: int = -1
var _start: Dictionary = {}
var _thrown: Array[PushableProp] = []
var _focus: PushableProp
var _pusher: EnemyBase
var _placed_at: int = -1
var _push_seen_at: int = -1


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_holder = _game.get_node("Player/Head/Camera3D/WeaponHolder") as WeaponHolder
	_holder.blast_landed.connect(_on_blast_landed)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
		print("CAPTURE level ready at physics frame %d, movie frame %d" % [_frame, Engine.get_frames_drawn()])
	var age: int = _frame - _ready_at
	if age == give_after:
		_holder.give_gun(load("res://assets/data/weapons/grenade_launcher.tres") as GunData, false, Gun.Grade.PLAIN)
		_holder.switch_to(1)
		for prop: PushableProp in PushableProp.get_all(get_tree()):
			_start[prop] = prop.global_position
	if age == fire_after - 1:
		_aim_at(target)
	if age == fire_after:
		var exclude: Array[RID] = [(_game.player as CollisionObject3D).get_rid()]
		var fired: bool = _holder.get_current_gun().try_fire(_holder.camera, exclude)
		_fired_at = _frame
		print("CAPTURE fired=%s at physics frame %d, movie frame %d" % [fired, _frame, Engine.get_frames_drawn()])
	if _fired_at < 0:
		return
	if mode == &"over" and _frame - _fired_at == move_after_fire:
		_move_player(view_position)
		_aim_at(view_look)
		print("CAPTURE player moved to %s looking at %s (movie frame %d)" % [view_position, view_look, Engine.get_frames_drawn()])
	_track_thrown()
	if _blast_at < 0:
		return
	var since: int = _frame - _blast_at
	if since % log_every == 0 and _settled_at < 0:
		_log_thrown(since)
	if pause_after_blast > 0 and since == pause_after_blast:
		_pause()
		return
	if _settled_at < 0:
		if since >= settle_min_frames and (_all_settled() or since >= settle_max_frames):
			_settled_at = _frame
			_on_settled(since)
		return
	var after: int = _frame - _settled_at
	if mode == &"rest" or mode == &"over":
		if after == pause_after_settle:
			_pause()
	elif mode == &"wall":
		_drive_walk(after)
	elif mode == &"enemy":
		_drive_enemy()


## Adds every prop that started tumbling (the blast's throws and any chain hits) to the thrown list.
func _track_thrown() -> void:
	for prop: PushableProp in _start:
		if is_instance_valid(prop) and prop.is_tumbling() and not _thrown.has(prop):
			_thrown.append(prop)


## True when the game has ended every thrown prop's tumble (PushableProp.is_tumbling, cleared when it settles).
func _all_settled() -> bool:
	for prop: PushableProp in _thrown:
		if prop.is_tumbling():
			return false
	return true


func _log_thrown(since: int) -> void:
	var parts: PackedStringArray = PackedStringArray()
	for prop: PushableProp in _thrown:
		var p: Vector3 = prop.global_position
		parts.append("%s tilt %3.0f at (%.2f, %.2f, %.2f)%s riders %d" % [prop.name, prop.get_up_tilt_degrees(), p.x, p.y, p.z,
				" tumbling" if prop.is_tumbling() else "", prop.get_riders().size()])
	print("CAPTURE +%d physics frames (movie %d): %s" % [since, Engine.get_frames_drawn(), " | ".join(parts)])


## The thrown props have come to rest: prints where each lies and sets up the mode's next view.
func _on_settled(since: int) -> void:
	print("CAPTURE settled %d physics frames after the blast (movie frame %d)%s" % [since, Engine.get_frames_drawn(),
			"" if _all_settled() else " (gave up waiting)"])
	for prop: PushableProp in _thrown:
		var p: Vector3 = prop.global_position
		var moved: float = p.distance_to(_start[prop] as Vector3)
		print("CAPTURE rest %s tilt %.0f at (%.2f, %.2f, %.2f) moved %.2f m, riders left %d%s" % [prop.name,
				prop.get_up_tilt_degrees(), p.x, p.y, p.z, moved, prop.get_riders().size(),
				" (still tumbling)" if prop.is_tumbling() else ""])
	for decor: Node3D in _dropped_decor():
		print("CAPTURE dropped %s at %s" % [decor.name, decor.global_position])
	if _thrown.is_empty():
		print("CAPTURE nothing was thrown")
		return
	if mode == &"rest":
		var middle: Vector3 = Vector3.ZERO
		for prop: PushableProp in _thrown:
			middle += prop.global_position
		middle /= float(_thrown.size())
		if rest_focus_decor:
			var near: Array[Vector3] = []
			for decor: Node3D in _dropped_decor():
				var p: Vector3 = decor.global_position
				for prop: PushableProp in _thrown:
					if p.y < 0.4 and Vector2(p.x - prop.global_position.x, p.z - prop.global_position.z).length() < 4.0:
						near.append(p)
						break
			if near.is_empty():
				print("CAPTURE no dropped bottle or bowl on the floor near a thrown table")
			else:
				middle = Vector3.ZERO
				for p: Vector3 in near:
					middle += p
				middle /= float(near.size())
				print("CAPTURE %d dropped bottles or bowls lie on the floor near the thrown tables" % near.size())
		if rest_view_distance > 0.0:
			var player: Node3D = _game.player as Node3D
			var away: Vector3 = player.global_position - middle
			away.y = 0.0
			_move_player(Vector3(middle.x, player.global_position.y, middle.z) + away.normalized() * rest_view_distance)
		_aim_at(middle + Vector3.UP * 0.2)
		print("CAPTURE view turned to %s" % middle)
	elif mode == &"over":
		for prop: PushableProp in _thrown:
			if _focus == null or prop.global_position.y < _focus.global_position.y:
				_focus = prop
		if _focus.global_position.y > 4.0:
			print("CAPTURE no thrown prop went over: the lowest, %s, rests at y %.2f" % [_focus.name, _focus.global_position.y])
		_aim_at(_focus.global_position + Vector3.UP * 0.3)
		print("CAPTURE view turned to %s, at rest at %s" % [_focus.name, _focus.global_position])


## Wall mode: puts the player at the walk start, holds move_forward and logs where the player gets to.
func _drive_walk(after: int) -> void:
	var player: CharacterBody3D = _game.player
	if after == 1:
		_move_player(walk_start)
		var to: Vector3 = walk_toward - walk_start
		player.rotation.y = atan2(-to.x, -to.z)
		(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(walk_pitch_degrees)
		Input.action_press(&"move_forward")
		print("CAPTURE walk starts at %s toward %s (movie frame %d)" % [walk_start, walk_toward, Engine.get_frames_drawn()])
	elif after <= walk_frames + 1 and after % 10 == 0:
		var p: Vector3 = player.global_position
		print("CAPTURE walk +%d (movie %d): player at (%.2f, %.2f, %.2f) on floor %s, speed %.2f" % [after,
				Engine.get_frames_drawn(), p.x, p.y, p.z, player.is_on_floor(), Vector2(player.velocity.x, player.velocity.z).length()])
	if after == walk_frames + 1:
		Input.action_release(&"move_forward")
		print("CAPTURE walk key released, player at %s (movie frame %d)" % [player.global_position, Engine.get_frames_drawn()])
	if after == walk_frames + 1 + pause_after_walk:
		print("CAPTURE player at %s, on floor %s" % [player.global_position, player.is_on_floor()])
		_pause()


## Enemy mode: picks the table lying closest to on its side, stands the player before it, places a melee enemy behind
## it, and pauses a while after the enemy's first push.
func _drive_enemy() -> void:
	if _placed_at < 0:
		_place_pusher()
		return
	if _push_seen_at < 0:
		for prop: PushableProp in _start:
			if prop.get_last_pusher() == _pusher:
				_push_seen_at = _frame
				_last_push_pos = _focus.global_position
				print("CAPTURE enemy first pushed %s (tilt %.0f) at movie frame %d" % [prop.name, prop.get_up_tilt_degrees(),
						Engine.get_frames_drawn()])
		if _frame - _placed_at == enemy_give_up_frames:
			print("CAPTURE the enemy never pushed a prop")
			_pause()
		elif (_frame - _placed_at) % 10 == 0:
			print("CAPTURE enemy at %s (movie %d)" % [_pusher.global_position, Engine.get_frames_drawn()])
		return
	if (_frame - _push_seen_at) % 6 == 0:
		var p: Vector3 = _focus.global_position
		var speed: float = 0.0 if _frame == _push_seen_at else p.distance_to(_last_push_pos) / (6.0 / Engine.physics_ticks_per_second)
		_last_push_pos = p
		print("CAPTURE push +%d (movie %d): %s tilt %.0f at (%.2f, %.2f, %.2f), %.2f m/s over the last 6 frames, enemy at %s" % [
				_frame - _push_seen_at, Engine.get_frames_drawn(), _focus.name, _focus.get_up_tilt_degrees(), p.x, p.y, p.z, speed,
				_pusher.global_position])
	if _frame - _push_seen_at == pause_after_push:
		_pause()


func _place_pusher() -> void:
	_placed_at = _frame
	var best_off: float = INF
	for prop: PushableProp in _thrown:
		var off: float = absf(prop.get_up_tilt_degrees() - 90.0)
		if off < best_off:
			best_off = off
			_focus = prop
	if _focus == null:
		print("CAPTURE no thrown table to push")
		_pause()
		return
	var table: Vector3 = _focus.global_position
	var player: Node3D = _game.player as Node3D
	# The table top's normal, now lying flat, faces the player first (the best view of a table on its side); then the
	# other horizontal axes. The side nearer the player's start is tried first.
	var top: Vector3 = (_focus.get_node("Pose") as Node3D).global_basis.y
	var dirs: Array[Vector3] = []
	for axis: Vector3 in [top, _focus.global_basis.x, _focus.global_basis.z]:
		var flat: Vector3 = Vector3(axis.x, 0.0, axis.z)
		if flat.length() < 0.5:
			continue
		flat = flat.normalized()
		var toward: Vector3 = player.global_position - table
		if flat.dot(toward) < 0.0:
			flat = -flat
		dirs.append(flat)
		dirs.append(-flat)
	var chosen: Vector3 = Vector3.ZERO
	for dir: Vector3 in dirs:
		if _spot_clear(table + dir * enemy_view_distance) and _spot_clear(table - dir * enemy_gap):
			chosen = dir
			break
	if chosen == Vector3.ZERO:
		print("CAPTURE no clear line through %s; using the first direction" % _focus.name)
		chosen = dirs[0] if not dirs.is_empty() else Vector3.BACK
	var spot: Vector3 = table - chosen * enemy_gap
	_move_player(Vector3(table.x, player.global_position.y, table.z) + chosen * enemy_view_distance)
	_aim_at((table + spot) * 0.5 + Vector3.UP * 0.6)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		if node is EnemyBase:
			(node as EnemyBase).debug_freeze_ai = true
	_pusher = _game.spawner.spawn_enemy(load("res://assets/data/enemies/melee.tres") as EnemyData, spot, 1)
	print("CAPTURE %s (tilt %.0f) at %s: player at %s, enemy placed at %s (movie frame %d)" % [_focus.name,
			_focus.get_up_tilt_degrees(), table, player.global_position, spot, Engine.get_frames_drawn()])


## True when a spot has floor under it, no wall between it and nothing else, and no other prop within a metre.
func _spot_clear(spot: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = (_game.player as Node3D).get_world_3d().direct_space_state
	var skip: Array[RID] = [(_game.player as CollisionObject3D).get_rid()]
	for prop: PushableProp in _start:
		skip.append_array(prop.get_body_rids())
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.0,
			spot + Vector3.DOWN * 1.0, 1, skip)
	if space.intersect_ray(down).is_empty():
		return false
	var across: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			_focus.global_position + Vector3.UP * 0.5, spot + Vector3.UP * 0.5, 1, skip)
	if not space.intersect_ray(across).is_empty():
		return false
	for prop: PushableProp in _start:
		if prop != _focus and prop.closest_box_point(spot + Vector3.UP * 0.5).distance_to(spot + Vector3.UP * 0.5) < 1.0:
			return false
	return true


## The bottles and bowls that have fallen off their table (LevelBase's table_decor, now under a Fallen_ body).
func _dropped_decor() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node in get_tree().get_nodes_in_group(LevelBase.GROUP_TABLE_DECOR):
		var decor: Node3D = node as Node3D
		if decor != null and String(decor.get_parent().name).begins_with("Fallen_"):
			out.append(decor)
	return out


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
	print("CAPTURE blast at physics frame %d (movie frame %d) at %s" % [_frame, Engine.get_frames_drawn(), position])


func _pause() -> void:
	get_tree().paused = true
	print("CAPTURE paused at physics frame %d (movie frame %d)" % [_frame, Engine.get_frames_drawn()])
