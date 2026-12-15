extends Node
## Debug-only capture driver for story 041 (gun sway), child of a capture scene that instances game.tscn. Not used by
## the game. It stops the waves (so no wave or upgrade card interferes), freezes the heart, turns off the player's mouse
## look (real input) and scripts the view and the movement itself: the view is turned by writing the player's yaw and
## the head's pitch in _process (process_priority below the viewmodel's 100, so the viewmodel reads the turned camera
## that frame, as it does after mouse look), and movement holds the real move actions (Input.action_press), so the real
## controller moves the body. The sway itself is the game's own. It prints CAPTURE lines with the movie frame
## (Engine.get_frames_drawn()) and the process frame: every frame of the motion (the sway angles and the bob offset),
## and the frame of each interesting moment, so the Movie Maker PNGs can be matched to the log.
##
## Modes (canteen):
## - &"rest": stands still with the pistol; the frame `start_after` frames after the level is ready is the rest shot.
## - &"turn": turns left at `turn_rate_degrees` for `turn_seconds`, waits `settle_seconds`, then looks up at
##   `pitch_rate_degrees` for `pitch_seconds`. The lag peaks at about the end of each (frames printed).
## - &"strafe": holds move_right for `move_seconds`; the roll is full from about 0.4 s in (frame printed).
## - &"walk": holds move_forward for `move_seconds`; the bob's high and low points after the ease-in are printed.
## - &"lmg_turn": gives the LMG (the real holder) `give_after` frames after the level is ready, then the turn mode's
##   left turn only, at the same frame offset, for the side-by-side with &"turn".

@export var mode: StringName = &"rest"
## Process frames after the level is ready when the motion starts (the gun is raised and the view is still by then).
@export var start_after: int = 45
## Frames after the level is ready when the LMG is given and switched to (lmg_turn).
@export var give_after: int = 4

@export_group("Turn")
## Degrees per second of the left turn, and how long it lasts.
@export var turn_rate_degrees: float = 240.0
@export var turn_seconds: float = 0.4
## Seconds still between the turn and the look up.
@export var settle_seconds: float = 1.0
## Degrees per second of the look up, and how long it lasts.
@export var pitch_rate_degrees: float = 120.0
@export var pitch_seconds: float = 0.3

@export_group("Move")
## Seconds the move action (strafe right or walk forward) is held.
@export var move_seconds: float = 1.0
## Seconds into a strafe when the roll counts as full (the strafe shot).
@export var strafe_shot_seconds: float = 0.5
## Seconds into a walk after which the bob counts as eased in (its high and low are picked after this).
@export var bob_from_seconds: float = 0.4

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _player: PlayerController
var _viewmodel: Viewmodel
## Seconds since the motion started.
var _clock: float = 0.0
var _done: bool = false
## Interesting moments: label -> [value, movie frame, process frame].
var _peaks: Dictionary = {}


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_player = _game.player as PlayerController
	_viewmodel = _player.get_node("Head/Camera3D/Viewmodel") as Viewmodel
	process_priority = 0


func _process(delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
		_player.set_process_unhandled_input(false)
		print("CAPTURE waves stopped, mouse look off at process frame %d" % Engine.get_process_frames())
	if not _game.is_level_ready() or _done:
		return
	if _ready_at < 0:
		_ready_at = _frame
		_game.heart.set_frozen(true)
		(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
		var sway: ViewmodelSwayData = _viewmodel.data.sway
		print("CAPTURE mode %s, level ready at process frame %d, movie frame %d; motion starts %d frames later; sway %s"
				% [mode, Engine.get_process_frames(), Engine.get_frames_drawn(), start_after,
				"on" if sway != null and sway.enabled else "off"])
	var age: int = _frame - _ready_at
	if mode == &"lmg_turn" and age == give_after:
		var holder: WeaponHolder = _player.weapon_holder
		holder.give_gun(load("res://assets/data/weapons/lmg.tres") as GunData, false, Gun.Grade.PLAIN)
		holder.switch_to(1)
		print("CAPTURE LMG given and switched to at movie frame %d" % Engine.get_frames_drawn())
	if age == start_after:
		print("CAPTURE %s start (the rest pose) at movie frame %d, process frame %d" % [mode, Engine.get_frames_drawn(),
				Engine.get_process_frames()])
	if age < start_after:
		return
	match mode:
		&"turn", &"lmg_turn":
			_drive_turn(delta)
		&"strafe":
			_drive_move(&"move_right", delta)
		&"walk":
			_drive_move(&"move_forward", delta)
		_:
			_log_after_viewmodel.call_deferred()
			if age >= start_after + 15:
				_finish()
	_clock += delta


## Left turn, then (turn mode) a look up. Each frame turns by rate x this frame's delta.
func _drive_turn(delta: float) -> void:
	var yaw_end: float = turn_seconds
	var pitch_start: float = turn_seconds + settle_seconds
	var pitch_end: float = pitch_start + (pitch_seconds if mode == &"turn" else 0.0)
	if _clock < yaw_end:
		_player.rotate_y(deg_to_rad(turn_rate_degrees * minf(delta, yaw_end - _clock)))
	elif mode == &"turn" and _clock >= pitch_start and _clock < pitch_end:
		_player.head.rotation.x += deg_to_rad(pitch_rate_degrees * minf(delta, pitch_end - _clock))
	_log_after_viewmodel.call_deferred()
	if _clock < pitch_start:
		_note_peak("yaw lag (turn left)", -1)
	elif mode == &"turn":
		_note_peak("pitch lag (look up)", 0)
	if _clock > pitch_end + settle_seconds:
		_finish()


## Holds a move action for move_seconds, then lets go and waits for the sway to settle.
func _drive_move(action: StringName, delta: float) -> void:
	if _clock < move_seconds:
		Input.action_press(action)
	else:
		Input.action_release(action)
	_log_after_viewmodel.call_deferred()
	if action == &"move_right" and absf(_clock - strafe_shot_seconds) < delta * 0.5:
		_peaks["strafe roll at %.2f s" % strafe_shot_seconds] = [0.0, Engine.get_frames_drawn(), Engine.get_process_frames(), 2]
	if action == &"move_forward" and _clock >= bob_from_seconds and _clock < move_seconds:
		_note_bob()
	if _clock > move_seconds + settle_seconds:
		_finish()


## Remembers the frame of the largest lag so far on one axis (1 yaw, 0 pitch). The value is read after the viewmodel ran.
func _note_peak(label: String, axis: int) -> void:
	if not _peaks.has(label):
		_peaks[label] = [0.0, -1, -1, axis if axis >= 0 else 1]


## Bob high and low after the ease-in (read after the viewmodel ran this frame).
func _note_bob() -> void:
	if not _peaks.has("bob high"):
		_peaks["bob high"] = [-INF, -1, -1, -2]
		_peaks["bob low"] = [INF, -1, -1, -3]


## Logs this frame's sway once every node has processed (deferred to the end of the frame), and updates the peaks.
func _log_after_viewmodel() -> void:
	var degrees: Vector3 = _viewmodel.get_sway_degrees()
	var offset: Vector3 = _viewmodel.get_sway_offset()
	var movie: int = Engine.get_frames_drawn()
	var process: int = Engine.get_process_frames()
	for label: String in _peaks:
		var entry: Array = _peaks[label]
		var kind: int = entry[3]
		if kind == 0 or kind == 1:
			if label.begins_with("yaw") and _clock > turn_seconds + settle_seconds:
				continue
			if absf(degrees[kind]) > absf(float(entry[0])):
				_peaks[label] = [degrees[kind], movie, process, kind]
		elif kind == 2 and entry[2] == process:
			_peaks[label] = [degrees.z, movie, process, kind]
		elif kind == -2 and offset.y > float(entry[0]):
			_peaks[label] = [offset.y, movie, process, kind]
		elif kind == -3 and offset.y < float(entry[0]):
			_peaks[label] = [offset.y, movie, process, kind]
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	print("CAPTURE t=%.3f movie frame %d process frame %d: sway pitch %.3f yaw %.3f roll %.3f deg, offset (%.4f, %.4f, %.4f) m, ground speed %.2f m/s on floor %s"
			% [_clock, movie, process, degrees.x, degrees.y, degrees.z, offset.x, offset.y, offset.z, speed, _player.is_on_floor()])


func _finish() -> void:
	_done = true
	for action: StringName in [&"move_forward", &"move_right"]:
		Input.action_release(action)
	for label: String in _peaks:
		var entry: Array = _peaks[label]
		var unit: String = "m" if int(entry[3]) < 0 else "deg"
		print("CAPTURE SHOT %s: %.4f %s at movie frame %d (process frame %d)" % [label, entry[0], unit, entry[1], entry[2]])
	print("CAPTURE %s done at movie frame %d (quit after this)" % [mode, Engine.get_frames_drawn()])
