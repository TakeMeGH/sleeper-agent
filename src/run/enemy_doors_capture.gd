extends Node
## Debug-only capture driver for story 040 (enemy doors stay open until their enemies are out; the player never goes
## through an enemy door), child of a capture scene that instances game.tscn. Not used by the game. It stops the waves
## (so story 038's cards never come up), freezes the heart, and drives one door of the loaded level the way the
## WaveSpawner does: SpawnDoor.open(), the group's members spawned through WaveSpawner.spawn_enemy() from the burst on,
## then SpawnDoor.close_when_clear() after the last one. Everything else is the game's own: the doorway zone, the close
## timing, the AI walking out, the player controller against the barrier. Staging the driver does on top, all logged:
## the view (player position, yaw, head pitch), freezing an enemy with debug_freeze_ai (held_open, closed_after) and a
## held move_forward key (player_stopped). Prints CAPTURE lines with the physics frame and the movie frame
## (Engine.get_frames_drawn()) so the Movie Maker PNGs can be matched to what happened; pauses the tree at the shot.
##
## Modes:
## - &"come_out": the group comes out of the open door toward the view; pauses once the first member is `pause_depth`
##   past the threshold.
## - &"held_open": one enemy (group[0]) is spawned at the burst `hold_depth` from the threshold (negative = in the
##   doorway) and frozen there; the door is told to close when clear. Pauses `hold_frames` after the spawn, well past the
##   old close time (close_delay after the last spawn), with the door still open.
## - &"closed_after": as held_open; `release_after` frames after the spawn the view moves to a lure spot to one side
##   and the enemy is let go, so it walks out toward it. Once it is `refreeze_depth` past the threshold and out of the
##   zone it is frozen again and the view returns; the door closes close_delay later. Pauses `pause_after_closed`
##   frames after the door reports CLOSED.
## - &"player_stopped": the door opens with no group (it stays open); the player starts `walk_from` in front of the
##   threshold facing in and walks in (move_forward held) until the barrier stops it. Pauses `walk_frames` frames after
##   the key went down, the key still held.

@export var mode: StringName = &"come_out"
## Name of the SpawnDoor node in the level (DoorNW, DoorGroundNorth, ...).
@export var door_name: StringName = &"DoorNW"
## Where the view stands: metres past the threshold (level side) and across the door along the doorway's +X.
@export var view_out: float = 5.0
@export var view_across: float = 1.5
## Height above the threshold's floor the view looks at.
@export var look_height: float = 1.1
## Physics frames after the level is ready when the door starts opening.
@export var open_after: int = 20
## Enemy ids of the group (EnemyData ids in the wave data), first to last. held modes use group[0] only.
@export var group: Array[StringName] = [&"melee", &"melee", &"ranged_pistol"]
## Seconds between members (the wave data's group_spawn_interval is 0.4).
@export var member_interval: float = 0.4
## come_out: metres past the threshold the first member must reach for the pause.
@export var pause_depth: float = 0.6
## held modes: metres past the threshold the held enemy stands (negative = in the doorway).
@export var hold_depth: float = -0.3
## held_open: physics frames after the spawn at which the tree pauses.
@export var hold_frames: int = 210
## closed_after: physics frames after the spawn at which the enemy is let go; where the view stands meanwhile (metres
## past the threshold and across); the depth at which it is frozen again; frames after CLOSED at which the tree pauses.
@export var release_after: int = 210
@export var lure_out: float = 6.0
@export var lure_across: float = -4.0
@export var refreeze_depth: float = 2.2
@export var pause_after_closed: int = 20
## player_stopped: metres in front of the threshold the walk starts, the view's pitch, frames the key is held.
@export var walk_from: float = 3.0
@export var walk_pitch_degrees: float = -5.0
@export var walk_frames: int = 120
## player_stopped: just before the pause, the camera alone (not the body, so the held key still pushes straight in)
## turns this far to the side and pitches to stopped_pitch_degrees, so the shot shows the door frame beside the player
## instead of the unlit corridor behind it. 0 keeps the view straight in.
@export var stopped_turn_degrees: float = 0.0
@export var stopped_pitch_degrees: float = -5.0
## Physics frames between CAPTURE log lines.
@export var log_every: int = 6

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _door: SpawnDoor
var _doorway: SpawnDoorway
var _enemies: Array[EnemyBase] = []
var _opened_at: int = -1
var _next_member: int = 0
var _spawned_at: int = -1
var _released_at: int = -1
var _refrozen_at: int = -1
var _closed_at: int = -1
var _walk_at: int = -1
var _paused: bool = false


func _ready() -> void:
	_game = get_parent() as LevelRotation
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	Input.action_release(&"move_forward")


func _physics_process(_delta: float) -> void:
	if get_tree().paused or _paused:
		return
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		if not _setup():
			return
	var age: int = _frame - _ready_at
	if mode == &"player_stopped":
		_drive_walk(age)
	else:
		_drive_door(age)
	if age % log_every == 0 and not _paused:
		_log()


func _setup() -> bool:
	for node: Node in get_tree().get_nodes_in_group(SpawnDoor.GROUP):
		if node.name == door_name and _game.get_level().is_ancestor_of(node):
			_door = node as SpawnDoor
	if _door == null or _door.doorway == null:
		push_error("EnemyDoorsCapture: no SpawnDoor %s with a doorway in %s" % [door_name, _game.get_current_level_id()])
		set_physics_process(false)
		return false
	_doorway = _door.doorway
	_ready_at = _frame
	(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
	_game.heart.set_frozen(true)
	if mode == &"player_stopped":
		_stand(walk_from, 0.0)
		_face_in(walk_pitch_degrees)
	else:
		_stand(view_out, view_across)
		_look_at_door()
	print("CAPTURE %s level %s door %s ready at physics frame %d, movie frame %d; threshold %s, out %s; close_delay %.2f s, physics %d Hz" % [
		mode, _game.get_current_level_id(), door_name, _frame, Engine.get_frames_drawn(), _doorway.global_position, _out(),
		_door.data.close_delay, Engine.physics_ticks_per_second])
	return true


# ------------------------------------------------------------------------------------------------ door modes

func _drive_door(age: int) -> void:
	if age == open_after:
		_door.open()
		_opened_at = _frame
		print("CAPTURE door open() at physics frame %d (movie frame %d)" % [_frame, Engine.get_frames_drawn()])
	if _opened_at >= 0:
		_spawn_due()
	if mode == &"come_out" and not _enemies.is_empty():
		var first: EnemyBase = _enemies[0]
		if is_instance_valid(first) and _depth(first.global_position) >= pause_depth:
			_pause("first member %.2f m past the threshold, %d of %d spawned" % [_depth(first.global_position), _enemies.size(), group.size()])
		return
	if _spawned_at < 0:
		return
	var since: int = _frame - _spawned_at
	match mode:
		&"held_open":
			if since == hold_frames:
				_pause("%.2f s after the spawn (old close time %.2f s)" % [_seconds(since), _door.data.close_delay])
		&"closed_after":
			_drive_release(since)


func _spawn_due() -> void:
	var count: int = 1 if mode != &"come_out" else group.size()
	if _next_member >= count:
		return
	var due: int = _opened_at + _frames(_door.get_open_lead()) + _frames(member_interval) * _next_member
	if _frame < due:
		return
	var id: StringName = group[_next_member]
	var at: Vector3
	if mode == &"come_out":
		at = _door.spawn_point.global_position + WaveSpawner.jitter_offset(_next_member, _game.spawner.spawn_jitter)
	else:
		at = _doorway.global_position + _out() * hold_depth + Vector3.UP * 0.05
	var enemy: EnemyBase = _game.spawner.spawn_enemy(_game.spawner.data.get_enemy_data(id), at, 1)
	if mode != &"come_out":
		enemy.debug_freeze_ai = true
	_enemies.append(enemy)
	_next_member += 1
	print("CAPTURE spawned %s at %s (depth %.2f, frozen %s) at physics frame %d (movie frame %d), door %s" % [
		id, at, _depth(at), enemy.debug_freeze_ai, _frame, Engine.get_frames_drawn(), _door.get_state_name()])
	if _next_member >= count:
		_door.close_when_clear()
		_spawned_at = _frame
		print("CAPTURE last member spawned; close_when_clear() at physics frame %d (movie frame %d); old close time = physics frame %d" % [
			_frame, Engine.get_frames_drawn(), _frame + _frames(_door.data.close_delay)])


func _drive_release(since: int) -> void:
	var enemy: EnemyBase = _enemies[0]
	if since == release_after:
		_stand(lure_out, lure_across)
		_look_at_door()
		enemy.debug_freeze_ai = false
		_released_at = _frame
		print("CAPTURE enemy let go at physics frame %d (movie frame %d), door %s pending %s; view moved to the lure spot %s" % [
			_frame, Engine.get_frames_drawn(), _door.get_state_name(), _door.is_close_pending(), _game.player.global_position])
	if _released_at >= 0 and _refrozen_at < 0 and _depth(enemy.global_position) >= refreeze_depth and not _doorway.has_body(enemy):
		enemy.debug_freeze_ai = true
		_refrozen_at = _frame
		_stand(view_out, view_across)
		_look_at_door()
		print("CAPTURE enemy out (depth %.2f, in zone %s) and held again at physics frame %d (movie frame %d); view back at %s; door %s" % [
			_depth(enemy.global_position), _doorway.has_body(enemy), _frame, Engine.get_frames_drawn(), _game.player.global_position,
			_door.get_state_name()])
	if _refrozen_at >= 0 and _closed_at < 0 and _door.get_state() == SpawnDoor.State.CLOSED:
		_closed_at = _frame
		print("CAPTURE door CLOSED at physics frame %d (movie frame %d), %.2f s after the enemy was held outside" % [
			_frame, Engine.get_frames_drawn(), _seconds(_frame - _refrozen_at)])
	if _closed_at >= 0 and _frame - _closed_at == pause_after_closed:
		_pause("door closed, enemy outside at depth %.2f" % _depth(enemy.global_position))


# ------------------------------------------------------------------------------------------------ player_stopped

func _drive_walk(age: int) -> void:
	if age == open_after:
		_door.open()
		_opened_at = _frame
		print("CAPTURE door open() at physics frame %d (movie frame %d); no group, so it stays open" % [_frame, Engine.get_frames_drawn()])
	if _opened_at >= 0 and _walk_at < 0 and _door.get_state() == SpawnDoor.State.OPEN:
		_stand(walk_from, 0.0)
		_face_in(walk_pitch_degrees)
		Input.action_press(&"move_forward")
		_walk_at = _frame
		print("CAPTURE move_forward held from physics frame %d (movie frame %d), player %s depth %.2f" % [
			_frame, Engine.get_frames_drawn(), _game.player.global_position, _depth(_game.player.global_position)])
	if _walk_at >= 0 and stopped_turn_degrees != 0.0 and _frame - _walk_at == walk_frames - 4:
		var head: Node3D = _game.player.get_node("Head") as Node3D
		(head.get_node("Camera3D") as Node3D).rotation.y = deg_to_rad(stopped_turn_degrees)
		head.rotation.x = deg_to_rad(stopped_pitch_degrees)
		print("CAPTURE camera turned %.0f deg to the side, pitch %.0f, at physics frame %d (movie frame %d); body still faces in" % [
			stopped_turn_degrees, stopped_pitch_degrees, _frame, Engine.get_frames_drawn()])
	if _walk_at >= 0 and _frame - _walk_at == walk_frames:
		_pause("player stopped at depth %.2f (barrier half thickness %.2f), key still held" % [
			_depth(_game.player.global_position), _door.data.barrier_size.z * 0.5])


# ------------------------------------------------------------------------------------------------ helpers

func _out() -> Vector3:
	var z: Vector3 = _doorway.global_basis.z
	return Vector3(z.x, 0.0, z.z).normalized()


func _across() -> Vector3:
	var x: Vector3 = _doorway.global_basis.x
	return Vector3(x.x, 0.0, x.z).normalized()


## Metres past the threshold toward the level (negative = in the doorway).
func _depth(point: Vector3) -> float:
	return _doorway.to_local(point).z


func _frames(seconds: float) -> int:
	return int(round(seconds * float(Engine.physics_ticks_per_second)))


func _seconds(frames: int) -> float:
	return float(frames) / float(Engine.physics_ticks_per_second)


func _stand(out_distance: float, across_distance: float) -> void:
	var player: CharacterBody3D = _game.player
	player.global_position = _doorway.global_position + _out() * out_distance + _across() * across_distance + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO


func _look_at_door() -> void:
	var player: Node3D = _game.player as Node3D
	var head: Node3D = player.get_node("Head") as Node3D
	var to: Vector3 = _doorway.global_position + Vector3.UP * look_height - head.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


func _face_in(pitch_degrees: float) -> void:
	var player: Node3D = _game.player as Node3D
	var into: Vector3 = -_out()
	player.rotation.y = atan2(-into.x, -into.z)
	(player.get_node("Head") as Node3D).rotation.x = deg_to_rad(pitch_degrees)


func _log() -> void:
	var parts: PackedStringArray = PackedStringArray()
	for enemy: EnemyBase in _enemies:
		if is_instance_valid(enemy):
			parts.append("%s %s depth %.2f in_zone %s state %s frozen %s" % [enemy.data.id, enemy.global_position,
				_depth(enemy.global_position), _doorway.has_body(enemy), enemy.get_state(), enemy.debug_freeze_ai])
	print("CAPTURE f=%d movie=%d door %s pending %s empty %.2f s zone %d | player %s depth %.2f | %s" % [_frame,
		Engine.get_frames_drawn(), _door.get_state_name(), _door.is_close_pending(), _door.get_empty_time(),
		_door.count_enemies_in_doorway(), _game.player.global_position, _depth(_game.player.global_position), "; ".join(parts)])


func _pause(why: String) -> void:
	_log()
	_paused = true
	get_tree().paused = true
	print("CAPTURE paused at physics frame %d (movie frame %d): %s" % [_frame, Engine.get_frames_drawn(), why])
