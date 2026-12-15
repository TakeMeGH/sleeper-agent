class_name Revive
extends Node
## Story 053 (D4, online only; LifeSync creates it and asks the host): reviving a downed teammate by holding F beside
## them, with the same action and the same kind of hold as buying (Interactor).
##
## Every physics frame it looks for the nearest downed teammate (set_downed_peers) whose drawn body is within the
## radius (horizontal metres from this player) and inside the view cone (the full cone width in degrees, half to each
## side of the camera's look, measured flat). While one is in reach the Interactor is suppressed (no buy prompt, no
## buy: a revive wins over a buy station). A fresh press of the action on the target starts a hold that fills in real
## seconds (frame delta divided by Engine.time_scale) over the hold seconds; letting go, looking away, moving out of
## reach, diving or the player's own input being blocked (PlayerController.is_input_blocked: locked, or held by the
## online Esc menu, story 054) cancels it. A full hold emits hold_completed and the ring stays full (get_progress() 1)
## until LifeSync calls finish() (the host revived them) or cancel() (the host refused): the same "waiting for the
## host" as a story 052 buy. While it waits, input does not change it; only this player's input being blocked (they
## went down, or opened the Esc menu) cancels it. Holds and waits need the action released and pressed again to start
## anew.
## It takes plain floats (LifeSync passes them from its revive data).

## The teammate in reach changed ([param peer] is 0 when none).
signal target_changed(peer: int)
## A hold on [param peer] started.
signal hold_started(peer: int)
## A hold (or a wait for the host) on [param peer] ended without a revive: let go, out of reach, refused, cancel().
signal hold_cancelled(peer: int)
## A hold on [param peer] is full; the ring stays full until finish() or cancel().
signal hold_completed(peer: int)

## Input action held to revive (the same F as buying, Interactor.action).
@export var action: StringName = &"interact"

var _player: PlayerController
var _camera: Camera3D
var _interactor: Interactor
var _roster: PlayerRoster
var _radius: float = 0.0
var _hold_seconds: float = 0.0
var _cone_cos: float = 1.0
var _downed: Array[int] = []
## The teammate in reach found by the last scan (0 = none), and the one shown and held (0 = none).
var _scan_target: int = 0
var _target: int = 0
var _holding: bool = false
var _waiting: bool = false
var _progress: float = 0.0
var _was_held: bool = false


## Wires this machine's player, its camera, its Interactor (suppressed while a revive is in reach) and the roster (the
## teammates' bodies). [param radius] horizontal metres, [param hold_seconds] real seconds of a full hold,
## [param cone_degrees] the full width of the view cone. Call once.
func setup(player: PlayerController, camera: Camera3D, interactor: Interactor, roster: PlayerRoster, radius: float,
		hold_seconds: float, cone_degrees: float) -> void:
	_player = player
	_camera = camera
	_interactor = interactor
	_roster = roster
	_radius = radius
	_hold_seconds = hold_seconds
	_cone_cos = cos(deg_to_rad(clampf(cone_degrees, 0.0, 360.0) * 0.5))


## The downed teammates (peer ids) that may be revived now. A hold (not yet full) on a peer no longer listed is
## cancelled; a wait for the host is left to finish() or cancel().
func set_downed_peers(peers: Array[int]) -> void:
	_downed = peers.duplicate()
	if _holding and not _downed.has(_target):
		_cancel_hold()
	if not _waiting:
		_scan_target = find_target()
		_apply_suppression()


## The host revived [param peer]: a hold or wait on them ends (no hold_cancelled). Ignored for another peer.
func finish(peer: int) -> void:
	if peer == 0 or peer != _target:
		return
	_holding = false
	_waiting = false
	_progress = 0.0
	_apply_suppression()


## Ends a hold or a wait for the host without a revive (the host refused, or the target is gone); emits
## hold_cancelled. Does nothing when neither runs. The action must be pressed again to start a new hold.
func cancel() -> void:
	if not _holding and not _waiting:
		return
	_waiting = false
	_cancel_hold()


## The teammate in reach (or being revived), or 0.
func get_target_peer() -> int:
	return _target


## 0-1 fill of the hold (0 when none; 1 while the full hold waits for the host).
func get_progress() -> float:
	if _waiting:
		return 1.0
	return clampf(_progress, 0.0, 1.0) if _holding else 0.0


## True while a hold is filling.
func is_holding() -> bool:
	return _holding


## True while a full hold waits for the host's answer.
func is_waiting_for_host() -> bool:
	return _waiting


func _exit_tree() -> void:
	if _interactor != null and is_instance_valid(_interactor):
		_interactor.set_suppressed(false)


func _physics_process(_delta: float) -> void:
	_scan_target = find_target()
	_apply_suppression()


func _process(delta: float) -> void:
	update(delta / maxf(Engine.time_scale, 0.001), Input.is_action_pressed(action), false)


## One step with real seconds and the held state of the action. rescan looks for the target now (probes); the game loop
## passes false and uses the target the last physics frame found.
func update(real_delta: float, held: bool, rescan: bool = true) -> void:
	if _player == null:
		return
	if rescan:
		_scan_target = find_target()
	var blocked: bool = _is_blocked()
	if _waiting:
		if not blocked:
			_was_held = held
			_apply_suppression()
			return
		cancel()
	var peer: int = 0 if blocked else _scan_target
	if peer != _target:
		if _holding:
			_cancel_hold()
		_target = peer
		target_changed.emit(_target)
	var pressed: bool = held and not blocked
	if not pressed:
		if _holding:
			_cancel_hold()
		_was_held = false
		_apply_suppression()
		return
	var just_pressed: bool = not _was_held
	_was_held = true
	if _target != 0 and just_pressed and not _holding:
		_holding = true
		_progress = 0.0
		hold_started.emit(_target)
	if _holding:
		_progress += real_delta / maxf(_hold_seconds, 0.001)
		if _progress >= 1.0:
			_progress = 1.0
			_holding = false
			_waiting = true
			hold_completed.emit(_target)
	_apply_suppression()


## The nearest downed teammate within the radius and the view cone, or 0. Blocked (input locked, diving): 0.
func find_target() -> int:
	if _player == null or _camera == null or _roster == null or _downed.is_empty() or not _camera.is_inside_tree() \
			or _is_blocked():
		return 0
	var from: Vector3 = _player.global_position
	var forward: Vector3 = -_camera.global_basis.z
	forward.y = 0.0
	var best: int = 0
	var best_distance: float = INF
	for peer: int in _downed:
		var remote: RemotePlayer = _roster.get_remote_player(peer)
		if remote == null or not remote.is_visible_in_tree():
			continue
		var offset: Vector3 = remote.global_position - from
		offset.y = 0.0
		var distance: float = offset.length()
		if distance > _radius or distance >= best_distance:
			continue
		# Standing on the body, or looking straight down: any direction is in the cone.
		if distance > 0.0 and forward.length_squared() > 0.0 \
				and forward.normalized().dot(offset / distance) < _cone_cos:
			continue
		best = peer
		best_distance = distance
	return best


func _is_blocked() -> bool:
	if _player.is_input_blocked():
		return true
	return _player.dive_state != null and _player.dive_state.is_diving()


func _cancel_hold() -> void:
	_holding = false
	_progress = 0.0
	hold_cancelled.emit(_target)


func _apply_suppression() -> void:
	if _interactor == null:
		return
	var in_reach: bool = _scan_target != 0 and not _is_blocked()
	_interactor.set_suppressed(_holding or _waiting or in_reach)
