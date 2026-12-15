class_name SpectateCamera
extends Node
## Story 053 (D4, online only; LifeSync creates it): a player who bled out watches a living teammate until they return.
## It writes this machine's existing Camera3D (the collapse's camera is suspended by DownState.go_out): behind and over
## the shoulder of the watched teammate's drawn body, looking their way (SpectateCameraData, spectate_camera.tres),
## kept out of walls by a sphere cast from the pivot. Process priority 61: after the collapse (60), before the mirror
## cameras (100), which copy it. A click (SpectateCameraData.switch_action) moves to the next living teammate; a switch
## cuts, the follow is smoothed. Runs on real time (RealClock). No enemy and no free camera (out of scope).

## The watched teammate changed ([param peer] is 0 when none, also after end()).
signal watched_changed(peer: int)

const PROCESS_PRIORITY: int = 61
const DATA_PATH: String = "res://assets/data/player/spectate_camera.tres"

var _camera: Camera3D
var _roster: PlayerRoster
var _data: SpectateCameraData
var _candidates: Array[int] = []
var _watched: int = 0
var _active: bool = false
## True when the next placement cuts (begin, a switch) instead of easing.
var _snap: bool = true
var _pose: Transform3D = Transform3D.IDENTITY
var _clock: RealClock = RealClock.new()
var _shape: SphereShape3D = SphereShape3D.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	process_priority = PROCESS_PRIORITY
	set_process(_active)


## Wires the camera to write, the roster (the teammates' bodies) and the data (null = spectate_camera.tres). Call once.
func setup(camera: Camera3D, roster: PlayerRoster, data: SpectateCameraData) -> void:
	_camera = camera
	_roster = roster
	_data = data if data != null else load(DATA_PATH) as SpectateCameraData
	if _data == null:
		push_error("SpectateCamera: %s is missing or not SpectateCameraData; using the built-in defaults." % DATA_PATH)
		_data = SpectateCameraData.new()
	_shape.radius = _data.camera_radius
	_query.shape = _shape
	_query.collision_mask = _data.collision_mask


## Starts watching: [param peers] are the living teammates in switch order; the first is watched (or 0 when none).
func begin(peers: Array[int]) -> void:
	_active = true
	_candidates = peers.duplicate()
	_snap = true
	_clock = RealClock.new()
	_watch(_candidates[0] if not _candidates.is_empty() else 0)
	set_process(true)


## The living teammates changed. A watched teammate no longer listed moves the view to the first one listed (0 when
## none; the camera then holds still). Before begin() it only stores the list.
func set_candidates(peers: Array[int]) -> void:
	_candidates = peers.duplicate()
	if _active and not _candidates.has(_watched):
		_watch(_candidates[0] if not _candidates.is_empty() else 0)


## Moves to the next living teammate after the watched one (wraps; no change with one or none).
func next() -> void:
	if not _active or _candidates.is_empty():
		return
	var index: int = _candidates.find(_watched)
	_watch(_candidates[(index + 1) % _candidates.size()])


## Stops watching (the player returns). The camera is left where it is; DeathCollapse.stand_up puts it back.
func end() -> void:
	_active = false
	set_process(false)
	_watch(0)


## The watched teammate's peer id, or 0.
func get_watched_peer() -> int:
	return _watched


## True between begin() and end().
func is_active() -> bool:
	return _active


func _watch(peer: int) -> void:
	if peer == _watched:
		return
	_watched = peer
	_snap = true
	watched_changed.emit(peer)


func _process(delta: float) -> void:
	var real_delta: float = _clock.step(delta)
	if Input.is_action_just_pressed(_data.switch_action):
		next()
	var remote: RemotePlayer = _roster.get_remote_player(_watched) if _watched != 0 and _roster != null else null
	if remote == null or _camera == null or not _camera.is_inside_tree():
		return
	var wanted: Transform3D = _wanted_pose(remote)
	if _snap or _data.smoothing_seconds <= 0.0:
		_pose = wanted
		_snap = false
	else:
		var k: float = 1.0 - exp(-real_delta / _data.smoothing_seconds)
		_pose = _pose.interpolate_with(wanted, k)
	_camera.global_transform = _pose


# Behind and over the shoulder in the teammate's look frame (yaw, a share of the pitch), pulled in before walls.
func _wanted_pose(remote: RemotePlayer) -> Transform3D:
	var limit: float = deg_to_rad(_data.pitch_max_degrees)
	var pitch: float = clampf(remote.get_pitch() * _data.follow_pitch_share, -limit, limit)
	var look: Basis = Basis(Vector3.UP, remote.get_yaw()) * Basis(Vector3.RIGHT, pitch)
	var pivot: Vector3 = remote.global_position + Vector3.UP * _data.pivot_height
	var target: Vector3 = pivot + look * Vector3(_data.shoulder_offset, _data.height_offset, _data.distance)
	return Transform3D(look, _clip(pivot, target))


func _clip(from: Vector3, to: Vector3) -> Vector3:
	var motion: Vector3 = to - from
	if motion.length_squared() <= 0.0:
		return to
	var local_player: PlayerController = _roster.local_player
	var skip: Array[RID] = []
	if local_player != null:
		skip.append(local_player.get_rid())
	_query.exclude = skip
	_query.transform = Transform3D(Basis.IDENTITY, from)
	_query.motion = motion
	var result: PackedFloat32Array = _camera.get_world_3d().direct_space_state.cast_motion(_query)
	return from + motion * (1.0 if result.is_empty() else result[0])
