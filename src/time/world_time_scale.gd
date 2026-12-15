class_name WorldTimeScale
extends RefCounted
## Story 050 (D7, no shared freeze): the one door to Engine.time_scale. Every writer in the game (ShiftAbility's kill
## hitstop and its restores, the run-end screen's restart, the Session's return to the menu) goes through set_scale.
## It writes only when the value changes, and online it never writes a scale other than 1.0: that would freeze or slow
## the shared world on the host (and a client's whole view of it). Online the kill hitstop is local instead
## (ShiftAbility.local_hitstop, PlayerTime). Solo is unchanged: the hitstop writes its scale and a restore writes 1.0.
## Online is read from the Session autoload (SessionService.is_online) when it is there; none counts as solo.
## The counters are static (they outlive a scene change) so a probe can prove nothing was written online (get_stats).

## Writes that changed Engine.time_scale (solo and online).
static var _writes: int = 0
## Writes made while online: only a restore to 1.0 of a scale someone else changed can happen. A probe expects 0.
static var _online_writes: int = 0
## Requests for a scale other than 1.0 refused because the game was online.
static var _refused: int = 0
## The source of the last write.
static var _last_source: StringName = &""


## Sets Engine.time_scale to [param value] on behalf of [param source] (a short name kept for the stats). Returns true
## when it wrote. Nothing is written when the scale already has the value. Online only 1.0 is ever written; any other
## value is refused and counted (D7).
static func set_scale(value: float, source: StringName) -> bool:
	var online: bool = is_online()
	if online and not is_equal_approx(value, 1.0):
		_refused += 1
		return false
	if Engine.time_scale == value:
		return false
	Engine.time_scale = value
	_writes += 1
	_last_source = source
	if online:
		_online_writes += 1
	return true


## True while a network session is open (the Session autoload says so); false in solo or when there is no Session.
static func is_online() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var session: SessionService = tree.root.get_node_or_null(^"Session") as SessionService
	return session != null and session.is_online()


## Probe counters: writes, online_writes (0 when nothing was written online), refused (non-1.0 requests made online),
## last_source, and time_scale (the engine's scale now).
static func get_stats() -> Dictionary:
	return {"writes": _writes, "online_writes": _online_writes, "refused": _refused, "last_source": _last_source,
			"time_scale": Engine.time_scale}


## Zeroes the counters (probes, before a measured stretch).
static func reset_stats() -> void:
	_writes = 0
	_online_writes = 0
	_refused = 0
	_last_source = &""
