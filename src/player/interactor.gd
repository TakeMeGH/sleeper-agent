class_name Interactor
extends Node
## The shared interaction (story 026; the weapon box 027 and the doors 029 reuse it): every physics frame it casts
## a ray from the camera and remembers the BuyStation in reach; every rendered frame, while the interact action is
## held, it fills a hold; a full hold buys, letting go early cancels. A press on a station that cannot be bought is
## refused at once. Interact is ignored while diving or while the player's input is blocked
## (PlayerController.is_input_blocked: locked, or held by the online Esc menu, story 054). The hold counts real
## seconds (frame delta divided by Engine.time_scale), so hitstop and slow motion do not stretch it and the frame rate
## does not either. The BuyPrompt reads get_target / get_refusal / get_hold_progress and the signals.
## Story 052, online: a full hold on a station that is_host_checked asks the host (EconomySync.request_buy) instead of
## buying here. Until the answer the ring stays full and a new press is ignored; a GRANT ends as a buy here (the station
## applied it: points taken, goods given), a refusal (or no answer in time) as a refused press, and the host's reason
## stays on the prompt until the player looks away or presses again. Solo (no EconomySync) is unchanged.
## Story 053, online: while Revive suppresses it (a downed teammate in reach, or a revive held or waiting), it has no
## target (no prompt) and buys nothing; an F still held when the suppression ends is not a new press. Solo never
## suppresses it.

## Emitted when the station in reach changes (null = none, also when the station was freed).
signal target_changed(station: BuyStation)
## Emitted when a started hold is cancelled (released early, looked away, dive).
signal hold_cancelled(station: BuyStation)
## Emitted after a successful buy.
signal bought(station: BuyStation)
## Emitted after a refused press or buy.
signal refused(station: BuyStation, reason: BuyStation.Refusal)

@export var data: InteractorData
@export var camera: Camera3D
@export var body: PlayerController
@export var holder: WeaponHolder
@export var inventory: SubstanceInventory
@export var viewmodel: Viewmodel
## Input action polled each frame.
@export var action: StringName = &"interact"

var _target: BuyStation
var _has_target: bool = false
var _scan_target: BuyStation
var _refusal: BuyStation.Refusal = BuyStation.Refusal.NONE
var _progress: float = 0.0
var _armed: bool = false
## Price of the target when the hold started; a hold is dropped when the offer changes under it.
var _armed_price: int = 0
var _was_held: bool = false
var _context_override: BuyContext
var _query: PhysicsRayQueryParameters3D
## Story 052, online: the station whose buy waits for the host (null none).
var _waiting_station: BuyStation
var _waiting: bool = false
## Story 052, online: the host's last refusal, shown for that station until the player looks away or presses again.
var _answer_refusal: BuyStation.Refusal = BuyStation.Refusal.NONE
var _answer_station: BuyStation
## Story 053: see set_suppressed().
var _suppressed: bool = false


func _physics_process(_delta: float) -> void:
	_scan_target = _find_target()


func _process(delta: float) -> void:
	update(delta / maxf(Engine.time_scale, 0.001), Input.is_action_pressed(action), false)


## One step with real seconds and the held state of the action. rescan casts the look ray now (probes); the
## game loop passes false and uses the target the last physics frame found.
func update(real_delta: float, held: bool, rescan: bool = true) -> void:
	if _has_target and not is_instance_valid(_target):
		# The station was freed (level rotation): drop it and everything that hung on it.
		_target = null
		_has_target = false
		_armed = false
		_progress = 0.0
		target_changed.emit(null)
	if rescan:
		_scan_target = _find_target()
	var blocked: bool = _is_blocked()
	var station: BuyStation = null
	if not blocked and is_instance_valid(_scan_target):
		station = _scan_target
	if station != _target:
		if _armed:
			_cancel()
		_target = station
		_has_target = station != null
		target_changed.emit(_target)
	_refusal = BuyStation.Refusal.NONE
	var context: BuyContext = null
	var pressed: bool = held and not blocked
	if _answer_refusal != BuyStation.Refusal.NONE and (_answer_station != _target or (pressed and not _was_held)):
		_answer_refusal = BuyStation.Refusal.NONE
		_answer_station = null
	if _target != null:
		context = make_context()
		_refusal = _target.can_buy(context)
		if _refusal == BuyStation.Refusal.NONE and _answer_refusal != BuyStation.Refusal.NONE:
			_refusal = _answer_refusal
		if _armed and (_refusal != BuyStation.Refusal.NONE or _target.get_price() != _armed_price):
			_cancel()
	if not pressed:
		if _armed:
			_cancel()
		# Story 053: an F held through a suppression (a revive) does not start a buy when it ends.
		_was_held = held and _suppressed
		return
	var just_pressed: bool = not _was_held
	_was_held = true
	if _target == null or _waiting:
		return
	if just_pressed:
		if _refusal != BuyStation.Refusal.NONE:
			_target.refuse(_refusal)
			refused.emit(_target, _refusal)
			return
		_armed = true
		_armed_price = _target.get_price()
		_progress = 0.0
	if not _armed:
		return
	_progress += real_delta / maxf(data.hold_seconds, 0.001)
	if _progress >= 1.0:
		var done: BuyStation = _target
		_armed = false
		_progress = 0.0
		var economy: EconomySync = done.get_economy() if done.is_host_checked() else null
		if economy != null:
			# Story 052: the host decides; the answer may come at once (the host's own player).
			_waiting = true
			_waiting_station = done
			economy.request_buy(done, done.get_price(), context, _on_host_answer.bind(done))
			return
		if done.buy(context):
			_play_dip(done)
			bought.emit(done)
		else:
			refused.emit(done, done.can_buy(context))


## The station in reach, or null.
func get_target() -> BuyStation:
	return _target if _has_target and is_instance_valid(_target) else null


## Why the target cannot be bought now (NONE when it can or there is no target).
func get_refusal() -> BuyStation.Refusal:
	return _refusal


## 0-1 fill of the hold in progress (0 when none; full while the station in reach waits for the host's answer).
func get_hold_progress() -> float:
	if _waiting and _target != null and _target == _waiting_station:
		return 1.0
	return clampf(_progress, 0.0, 1.0) if _armed else 0.0


## Story 052, online: true while a buy of this player waits for the host's answer.
func is_waiting_for_host() -> bool:
	return _waiting


## Story 052, online: the host answered the buy of [param station] (EconomySync calls it once per request). A grant has
## already been applied by the station (points taken, goods given).
func _on_host_answer(_request_id: int, granted: bool, reason: BuyStation.Refusal, station: BuyStation) -> void:
	_waiting = false
	_waiting_station = null
	if not is_instance_valid(station):
		return
	if granted:
		_play_dip(station)
		bought.emit(station)
		return
	_answer_refusal = reason if reason != BuyStation.Refusal.NONE else BuyStation.Refusal.UNAVAILABLE
	_answer_station = station
	if station == _target:
		_refusal = _answer_refusal
	refused.emit(station, _answer_refusal)


## Story 053 (D4, online): while [param value] is true there is no target (no prompt), a hold in progress is
## cancelled, and nothing is bought; Revive sets it while a downed teammate is in reach or a revive is held.
func set_suppressed(value: bool) -> void:
	_suppressed = value


## Story 053: true while set_suppressed(true) is in force.
func is_suppressed() -> bool:
	return _suppressed


## True while a hold is running.
func is_holding() -> bool:
	return _armed


## Ends a hold in progress without buying, as letting go early does (hold_cancelled is emitted). Does nothing when
## no hold is armed. The upgrade offer calls it when the cards appear.
func cancel_hold() -> void:
	if _armed:
		_cancel()


## Replaces the context the interactor builds from the run (probes and tests).
func set_context(context: BuyContext) -> void:
	_context_override = context


## The context handed to stations: the run's wallet, the player's guns and substances.
func make_context() -> BuyContext:
	if _context_override != null:
		return _context_override
	var wallet: PointsWallet = null
	var game: Node = get_tree().get_first_node_in_group(&"game")
	if game != null:
		var run_state: RunState = game.get("run_state") as RunState
		if run_state != null:
			wallet = run_state.get_wallet()
	return BuyContext.new(wallet, holder, inventory)


func _is_blocked() -> bool:
	if _suppressed:
		return true
	if body == null:
		return false
	if body.is_input_blocked():
		return true
	return body.dive_state != null and body.dive_state.is_diving()


func _cancel() -> void:
	var was: BuyStation = _target
	_armed = false
	_progress = 0.0
	hold_cancelled.emit(was)


func _find_target() -> BuyStation:
	if camera == null or not camera.is_inside_tree():
		return null
	if _query == null:
		_query = PhysicsRayQueryParameters3D.new()
		_query.collision_mask = BuyStation.LAYER_WORLD | BuyStation.LAYER_INTERACT
		if body != null:
			_query.exclude = [body.get_rid()]
	var origin: Vector3 = camera.global_position
	_query.from = origin
	_query.to = origin - camera.global_basis.z * data.reach_meters
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(_query)
	if hit.is_empty():
		return null
	return hit["collider"] as BuyStation


func _play_dip(station: BuyStation) -> void:
	if viewmodel != null and station.data != null and station.data.gun_dip_seconds > 0.0:
		viewmodel.play_dip(station.data.gun_dip_depth, station.data.gun_dip_degrees, station.data.gun_dip_seconds)
