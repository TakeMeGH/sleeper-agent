class_name LifeSync
extends Node
## Story 053 (D4; D3): every player's life online. The host decides each life state (PLAYING, DOWN, OUT); every
## machine shows it. Made by PlayerRoster after SlotSync, only when the Session is online: solo has no LifeSync, and
## story 018's death flow (heart -> RunState.end_run -> collapse, tip, results) is unchanged there.
##
## It makes the online-only nodes (nobody edits game.tscn): DownState, Revive and SpectateCamera for this machine's
## player, and the CoopOverlay (bleed-out timer, revive prompt and ring, the out line, the exit count). Its messages go
## to the scene's NetMessages stack (story 054; PlayerRoster makes it before this stream, see _post).
## - Down: this machine's heart fails (PlayerStateSync.local_heart_failed): it goes down here at once (DownState: the
##   collapse, input locked, crosshair hidden, not targetable; Revive and the buy Interactor are switched off) and a
##   client reports its STATS. The host, on PlayerStateSync.player_heart_failed, sets DOWN with the bleed-out timer
##   (ReviveData.bleed_out_seconds, real time), sends LIFE to every client, and checks for the run end. Teammates lay
##   the body down (RemotePlayer.set_life, not targetable) and its name tag reads "DOWN 0:24"; their screens post
##   "<name> is down" (LifeSyncData.down_message_text) to NetMessages.
## - Revive: Revive's hold on a downed teammate sends REVIVE_HOLD on, letting go sends off. The host checks the
##   reviver is PLAYING, the target DOWN and not being revived by another, and the horizontal distance within the
##   radius plus a tolerance (the reviver through its newest snapshot) at the start and every tick. While a hold runs
##   the target's bleed timer pauses (ReviveData.pause_bleed_while_reviving). After revive_hold_seconds of host time it
##   sends LIFE PLAYING REVIVED (other = the reviver) and calls PlayerStateSync.clear_failure. A refused or stopped
##   hold is told to its reviver alone (LIFE with FLAG_REFUSED), so a reviver's full ring never waits for ever. The
##   revived machine stands up (DownState.stand_up at stand_up_rate_bpm; input unlocks unless CardSync's cards hold
##   it, which then take the lock over). Every screen posts "<A> revived <B>" to NetMessages.
## - Bleed out: the timer runs out on the host: OUT. That machine spectates (SpectateCamera, a click = the next
##   living teammate); the others hide the body. At the host's next WaveSpawner.wave_started every OUT player is set
##   PLAYING (RETURNED): spectating ends, an instant stand-up, placed at its slot's start, 80 bpm, each substance
##   raised to its start count; guns and points are kept.
## - Run end: once every session player is DOWN or OUT the host waits results_grace_seconds (the last STATS and
##   collapse land), then sends RESULTS: time survived, wave reached, and per player kills, points earned (each
##   machine counts its own and reports them in STATS), how they went down and whether they bled out. Every machine
##   then calls RunEndScreen.set_team_results and RunState.end_shared_run, so the solo chain (RunFlow: the collapse
##   already down, hold, fade, tip, results) plays. The host's Restart calls Session.restart_run (every machine
##   reloads the game scene; the all-loaded wait runs again), its Menu and a client's Leave call Session.leave.
## - Travel: LevelRotation.exit_gate is this stream's. A walk-in (LevelExit -> LevelRotation.travel_from_exit) travels
##   only when the host counts every PLAYING player inside the open exit (LevelExit.contains_point; 10 Hz, and at once
##   on the host's own walk-in); the count goes to every client as EXIT on each change ("2/3 at the exit"). At the
##   travel every DOWN or OUT player becomes PLAYING (TRAVEL) and each machine stands its own player up on its own
##   travel_started (DOWN as after a revive, OUT as after a return, both at 80 bpm; a PLAYING player keeps their
##   heart rate, substances and everything else, as in solo): no ordering between streams is relied on. Every machine
##   holds the new level's fade-in (LevelRotation.hold_fade_in) until the host's GO, which the host sends once every
##   client has loaded the visit (EnemySync.clients_ready, which also comes at its hold timeout; also after the host's
##   own fade-in ended at its limit, for a late client), or until fade_in_hold_max_seconds. A GO for an older visit
##   never releases a newer hold (LevelRotation.release_fade_in).
## - A heart that fails between a machine's travel_started and its new level being ready is not a down: that machine's
##   heart beats again at the stand-up rate when the level loads or is ready. The host does not count it either: its
##   own in the same window (failures_in_travel, the failure cleared), a client's because PlayerStateSync records no
##   client failure until that client has loaded the host's current visit (its LEVEL_READY follows the failure on the
##   same reliable channel). The same rule drops a STATE or FAILED still in flight from a client's previous game scene
##   after a Restart. A failure after the level is ready (during the fade-in hold) is a down on the new level.
## - A client's own down the host never answers (no LIFE about that player within
##   ReviveData.unanswered_failure_seconds) was not counted by the host: it came while the host was still loading a
##   level the client had already loaded. The host's word is PLAYING, so that client stands up as after a revive (no
##   message; counted, logged). The host never waits on itself: its own failures are decided at once.
## - The host leaving (D3): the Session ends the run on every machine with its message. This stream only stops (no
##   wait, no hold of its own: the fade-in hold has its own limit, the results grace timer does nothing once stopped).
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as the other streams. Every kind is reliable.
## Packet (little-endian), version 1: 0 u8 magic 0x4C | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   LIFE        (host to clients) u32 peer | u8 state (RunState.Life) | u8 Cause | u32 other (the reviver of a
##               REVIVED) | u32 reviver (holding a revive now, 0 none) | u16 bleed-out seconds left (0.01 s) |
##               u8 flags (FLAG_REFUSED: to one reviver, their hold was refused or stopped) | u16 revive held (0.01 s)
##   REVIVE_HOLD (client to host) u32 target | u8 on (0 off, 1 on). An on from another visit is refused.
##   STATS       (client to host) u32 kills | u32 points earned (PointsWallet.get_earned): this machine's own.
##   EXIT        (host to clients) u8 living players inside the exit | u8 living players. Dropped from another visit.
##   GO          (host to clients) no payload: the header's visit may fade in.
##   RESULTS     (host to clients) f32 time survived | u16 wave reached | u8 n | n x (u32 peer | u8 slot | u32 kills |
##               u32 points | u8 reason (0 none, 1 passed out, 2 heart attack) | u8 flags (1 bled out))
## A receiver drops another version, a wrong size, a value out of range, a kind it does not take, and a sender other
## than the host (on a client) or outside the session (on the host): counted as rejected. A well-formed packet about
## a player this machine does not know, or from another visit, is counted as unknown or stale. All logged,
## rate-limited. The host catches a client up (every player not PLAYING, and the exit count) once per visit when the
## client's EnemySync LEVEL_READY passes by. STATS has no plausibility band: each machine reports its own kills and
## points, as EconomySync's EARN does. Left as they are on purpose: GO's visit is the header's u16 (wraps after 65535
## travels); LIFE order rests on the reliable channel; the results timer after a stop does nothing (_active).

## Player [param peer_id]'s life changed to [param state] (RunState.Life) for [param cause] (Cause); [param other_peer]
## is the reviver of a REVIVED, else 0. Not emitted for a revive hold starting or stopping (see get_reviver).
signal life_changed(peer_id: int, state: int, cause: int, other_peer: int)
## This machine's player finished standing up (revived, returned or at a travel).
signal local_stood_up

## Where the stream's own numbers live.
const DATA_PATH: String = "res://assets/data/net/life_sync.tres"
## Where the down, revive, run end and fade-in numbers live.
const REVIVE_DATA_PATH: String = "res://assets/data/net/revive.tres"
## The co-op overlay this stream makes.
const OVERLAY_SCENE_PATH: String = "res://src/ui/coop/coop_overlay.tscn"
## Group the stream joins (story 054's teammate panel and probes find it here, see find_for).
const GROUP: StringName = &"life_sync"
## First byte of every packet of this stream ('L').
const MAGIC: int = 0x4C
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 9
## Units of the header clock per second.
const TIME_UNITS_PER_SECOND: int = 10000
## Wire units of a duration per second.
const SECOND_UNITS: float = 100.0
## Most players a RESULTS may list (a session holds 4; more is malformed).
const MAX_PLAYERS: int = 16
## Payload bytes of each kind (RESULTS: before the rows, and per row).
const LIFE_SIZE: int = 19
const REVIVE_HOLD_SIZE: int = 5
const STATS_SIZE: int = 8
const EXIT_SIZE: int = 2
const RESULTS_BASE_SIZE: int = 7
const RESULTS_ROW_SIZE: int = 15
## LIFE flag: sent to one reviver only, their hold on this player was refused or stopped by the host.
const FLAG_REFUSED: int = 1
## RESULTS row flag: the player bled out.
const ROW_FLAG_BLED_OUT: int = 1
## How a player went down, by wire index (0 = none); the same order as Cause's first values.
const REASONS: Array[StringName] = [&"", HeartRate.REASON_PASSED_OUT, HeartRate.REASON_HEART_ATTACK]
## get_exit_count() while no count is shown (the exit is closed, or a travel runs).
const NO_EXIT_COUNT: Vector2i = Vector2i(-1, -1)

## Packet kinds (byte 2).
enum Kind { LIFE = 1, REVIVE_HOLD = 2, STATS = 3, EXIT = 4, GO = 5, RESULTS = 6 }
## Why a life changed: down (passed out, heart attack), out (bled out), playing (revived, returned at a wave start,
## stood up at a travel). NONE: the start of the run.
enum Cause { NONE = 0, PASSED_OUT = 1, HEART_ATTACK = 2, BLED_OUT = 3, REVIVED = 4, RETURNED = 5, TRAVEL = 6 }

## The kinds the host takes, from a player in the session (read-only, so nothing is built per packet).
const HOST_TAKES: Array[int] = [Kind.REVIVE_HOLD, Kind.STATS]
## The kinds a client takes, from the host only.
const CLIENT_TAKES: Array[int] = [Kind.LIFE, Kind.EXIT, Kind.GO, Kind.RESULTS]

@export var data: LifeSyncData
@export var revive_data: ReviveData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _rotation: LevelRotation = null
var _run_state: RunState = null
var _player: PlayerController = null
var _player_states: PlayerStateSync = null
var _cards: CardSync = null
var _enemy_sync: EnemySync = null
var _run_end_screen: RunEndScreen = null
var _inventory: SubstanceInventory = null
var _interactor: Interactor = null
var _down_state: DownState = null
var _revive: Revive = null
var _spectate: SpectateCamera = null
var _overlay: CoopOverlay = null
## The scene's NetMessages (story 054), found on the first post.
var _messages: NetMessages = null
var _active: bool = false
var _is_host: bool = false
var _me: int = SessionService.HOST_PEER_ID
## Every player's life details as this machine knows them, by peer id (the states live in RunState): the cause of the
## last change, its other peer, the bleed-out seconds left, who holds a revive on them (0 none) and for how long, and
## how they last went down (HeartRate.REASON_*).
var _cause: Dictionary[int, int] = {}
var _other: Dictionary[int, int] = {}
var _bleed_left: Dictionary[int, float] = {}
var _reviver: Dictionary[int, int] = {}
var _revive_elapsed: Dictionary[int, float] = {}
var _down_reason: Dictionary[int, StringName] = {}
## Host: each client's kills and points earned (STATS).
var _peer_kills: Dictionary[int, int] = {}
var _peer_points: Dictionary[int, int] = {}
## This machine's own kills (instance ids of the enemies its shots killed), and what its last STATS said.
var _killed_ids: Dictionary[int, bool] = {}
var _sent_kills: int = -1
var _sent_points: int = -1
## The exit count shown here (host: counted; client: the last EXIT).
var _exit_count: Vector2i = NO_EXIT_COUNT
var _exit_poll_left: float = 0.0
## Host: the visit whose GO went out, and the visit each client was caught up on.
var _go_visit: int = -1
var _caught_up_visits: Dictionary[int, int] = {}
## The run's end is decided (host: every player down or out; client: RESULTS came), and the results went up.
var _ending: bool = false
var _results_shown: bool = false
## From this machine's travel_started until its new level is ready: a heart failing then is not a down.
var _in_travel_load: bool = false
## This machine's heart failed in that window and has not been revived yet (_recover_travel_failure).
var _travel_failure_pending: bool = false
## Client: real seconds left for the host to answer this player's own down with a LIFE about them; -1 none pending
## (_tick_unanswered_failure).
var _unanswered_left: float = -1.0
var _last_usec: int = 0
## The status line last given to each downed teammate's name tag.
var _tag_texts: Dictionary[int, String] = {}
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _stats: Dictionary = {}
var _sent_bytes: int = 0
var _received_bytes: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


## The LifeSync of the running scene as seen from [param from_node], or null (solo, or not in a tree).
static func find_for(from_node: Node) -> LifeSync:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as LifeSync


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		data = load(DATA_PATH) as LifeSyncData
	if data == null:
		push_error("LifeSync: %s is missing or not LifeSyncData; using the built-in defaults." % DATA_PATH)
		data = LifeSyncData.new()
	if revive_data == null:
		revive_data = load(REVIVE_DATA_PATH) as ReviveData
	if revive_data == null:
		push_error("LifeSync: %s is missing or not ReviveData; using the built-in defaults." % REVIVE_DATA_PATH)
		revive_data = ReviveData.new()
	for key: String in ["downs", "revive_holds", "revives", "revives_refused", "revives_stopped", "bled_out",
			"returned", "travel_stand_ups", "failures_in_travel", "unanswered_failures", "lives_sent", "exits_sent",
			"gos_sent", "results_sent", "catch_ups_sent", "stats_received", "lives", "exits", "gos", "results",
			"stats_sent", "revive_holds_sent", "stale", "rejected", "unknown"]:
		_stats[key] = 0
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_rotation = roster.level_rotation if roster != null else null
	_player = roster.local_player if roster != null else null
	_player_states = roster.get_node_or_null(^"PlayerStateSync") as PlayerStateSync if roster != null else null
	var flow: RunFlow = null
	if _rotation != null:
		for node: Node in _rotation.find_children("*", "RunFlow", false, false):
			flow = node as RunFlow
	_active = _session != null and _session.is_online() and _scene_mp != null and _rotation != null \
			and _player != null and _player_states != null and flow != null and flow.collapse != null \
			and flow.run_end_screen != null
	set_process(_active)
	if not _active:
		if _session != null and _session.is_online():
			push_warning("LifeSync: the scene lacks the player, PlayerStateSync, LevelRotation or RunFlow (with its "
					+ "collapse and results); no down, revive or shared run end online.")
		return
	_is_host = _session.is_host()
	_me = _session.get_local_peer_id()
	_run_state = _rotation.run_state
	_run_end_screen = flow.run_end_screen
	_cards = roster.get_node_or_null(^"CardSync") as CardSync
	_enemy_sync = _rotation.spawner.get_net_sync() if _rotation.spawner != null else null
	_inventory = _player.get_node_or_null(^"SubstanceInventory") as SubstanceInventory
	_interactor = _player.get_node_or_null(^"Head/Camera3D/Interactor") as Interactor
	_build_nodes(flow)
	_rotation.exit_gate = _exit_allows_travel
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	_session.player_left.connect(_on_player_left)
	_player_states.local_heart_failed.connect(_on_local_heart_failed)
	_rotation.travel_started.connect(_on_travel_started)
	_rotation.level_loaded.connect(_on_level_loaded)
	if _player.weapon_holder != null:
		_player.weapon_holder.shot_hit.connect(_on_shot_hit)
	_run_end_screen.restart_chosen.connect(_on_restart_chosen)
	_run_end_screen.menu_chosen.connect(_on_leave_chosen)
	_run_end_screen.leave_chosen.connect(_on_leave_chosen)
	_rotation.level_ready.connect(_on_level_ready)
	if _is_host:
		_player_states.player_heart_failed.connect(_on_player_heart_failed)
		if _rotation.spawner != null:
			_rotation.spawner.wave_started.connect(_on_wave_started)
		if _enemy_sync != null:
			_enemy_sync.clients_ready.connect(_on_clients_ready)
	_last_usec = Time.get_ticks_usec()
	_log("%s: bleed out %.0f s, revive hold %.1f s within %.1f m" % ["host" if _is_host else "client",
			revive_data.bleed_out_seconds, revive_data.revive_hold_seconds, revive_data.revive_radius_meters])


## Makes this machine's DownState, Revive, SpectateCamera (each pausable: they stop while the results pause the
## tree) and the CoopOverlay, and wires them.
func _build_nodes(flow: RunFlow) -> void:
	var camera: Camera3D = flow.collapse.camera
	_down_state = DownState.new()
	_down_state.name = "DownState"
	_down_state.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_down_state)
	_down_state.setup(_player, flow.collapse, flow.crosshair)
	_down_state.set_input_gate(_cards_hold_input)
	_down_state.stood_up.connect(_on_local_stood_up)
	_revive = Revive.new()
	_revive.name = "Revive"
	_revive.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_revive)
	_revive.setup(_player, camera, _interactor, roster, revive_data.revive_radius_meters,
			revive_data.revive_hold_seconds, revive_data.revive_cone_degrees)
	_revive.hold_started.connect(_on_revive_hold_started)
	_revive.hold_cancelled.connect(_on_revive_hold_cancelled)
	_spectate = SpectateCamera.new()
	_spectate.name = "SpectateCamera"
	_spectate.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_spectate)
	_spectate.setup(camera, roster, null)
	_spectate.watched_changed.connect(_on_watched_changed)
	var scene: PackedScene = load(OVERLAY_SCENE_PATH) as PackedScene
	_overlay = scene.instantiate() as CoopOverlay if scene != null else null
	if _overlay == null:
		push_error("LifeSync: %s is missing or not a CoopOverlay; the down, revive and exit lines are not shown."
				% OVERLAY_SCENE_PATH)
		return
	add_child(_overlay)


func _exit_tree() -> void:
	_release()
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null:
		if _session.session_ended.is_connected(_on_session_ended):
			_session.session_ended.disconnect(_on_session_ended)
		if _session.player_left.is_connected(_on_player_left):
			_session.player_left.disconnect(_on_player_left)


func _on_session_ended(_reason: String) -> void:
	_release()


## The stream stops (the session ended, or the scene goes): nothing more is decided, sent or held here; the exit
## goes back to travelling on a walk-in. Safe to run more than once.
func _release() -> void:
	_active = false
	set_process(false)
	_held.clear()
	if _rotation != null and is_instance_valid(_rotation) and _rotation.exit_gate == _exit_allows_travel:
		_rotation.exit_gate = Callable()


# ---- host: deciding --------------------------------------------------------------------------------------------

## Host: PlayerStateSync recorded a failed heart (a client's FAILED, or the host's own): that player goes DOWN. While
## this host is between its travel_started and its new level being ready, no failure is a down (everyone starts the
## next level up): it is counted and cleared, and the failing machine revives its own heart (_recover_travel_failure).
## A client's failure during the client's own travel never gets here: PlayerStateSync does not record a failure from
## a client that has not loaded the host's current visit yet.
func _on_player_heart_failed(peer_id: int, reason: StringName) -> void:
	if not _active or _ending or _run_state.has_ended() or _session.get_player(peer_id) == null:
		return
	if _in_travel_load:
		_stats["failures_in_travel"] += 1
		_player_states.clear_failure(peer_id)
		_log("peer %d's heart failed (%s) during the travel; not a down" % [peer_id, reason])
		return
	if get_life(peer_id) != RunState.Life.PLAYING:
		_stats["unknown"] += 1
		_anomaly("peer %d's heart failed (%s) while %s; ignored" % [peer_id, reason,
				RunState.Life.find_key(get_life(peer_id))])
		return
	_stats["downs"] += 1
	_publish(peer_id, RunState.Life.DOWN, _cause_for(reason), 0, 0)
	_check_run_end()


## Host: sets [param peer_id]'s life here and sends it to every client. A new DOWN starts the full bleed-out timer;
## a DOWN player keeps theirs (a revive hold starting or stopping); back to PLAYING clears their failure in
## PlayerStateSync, so the next one is recorded anew. Any revive hold starts from zero.
func _publish(peer_id: int, state: int, cause: int, other: int, reviver: int) -> void:
	var bleed: float = 0.0
	if state == RunState.Life.DOWN:
		bleed = get_bleed_left(peer_id) if get_life(peer_id) == RunState.Life.DOWN else revive_data.bleed_out_seconds
	_apply_life(peer_id, state, cause, other, reviver, bleed, 0.0, false)
	if state == RunState.Life.PLAYING:
		_player_states.clear_failure(peer_id)
	var payload: PackedByteArray = _life_payload(peer_id, false)
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and _send(player.peer_id, Kind.LIFE, payload):
			_stats["lives_sent"] += 1


## Host: a revive hold by [param reviver] on [param target] starts ([param on]) or is let go. A start is checked now
## (and every tick after); a refusal goes to the reviver alone.
func _host_revive_request(reviver: int, target: int, on: bool, visit_ok: bool) -> void:
	var current: int = int(_reviver.get(target, 0))
	if not on:
		if current == reviver:
			_stop_revive(target, false, "let go")
		return
	if current == reviver:
		return
	var why: String = "" if visit_ok else "the hold is from another visit"
	if why == "" and current != 0:
		why = "peer %d is already reviving them" % current
	if why == "":
		why = _revive_problem(reviver, target)
	if why != "":
		_stats["revives_refused"] += 1
		_log("revive of %d by %d refused: %s" % [target, reviver, why])
		_tell_refused(reviver, target)
		return
	# One hold per reviver: a hold on someone else ends first.
	for other_target: int in _reviver.keys():
		if int(_reviver[other_target]) == reviver:
			_stop_revive(other_target, false, "the reviver moved to another")
	_stats["revive_holds"] += 1
	_log("peer %d is reviving %d" % [reviver, target])
	_publish(target, RunState.Life.DOWN, int(_cause.get(target, Cause.NONE)), int(_other.get(target, 0)), reviver)


## Host: why [param reviver] cannot (go on) revive [param target] now, or "" when they can.
func _revive_problem(reviver: int, target: int) -> String:
	if _ending:
		return "the run is ending"
	if _rotation.is_traveling():
		return "a travel runs"
	if _session.get_player(reviver) == null or _session.get_player(target) == null:
		return "a player left"
	if get_life(reviver) != RunState.Life.PLAYING:
		return "the reviver is %s" % RunState.Life.find_key(get_life(reviver))
	if get_life(target) != RunState.Life.DOWN:
		return "the target is %s" % RunState.Life.find_key(get_life(target))
	var distance: float = _horizontal_distance(reviver, target)
	if distance > revive_data.revive_radius_meters + revive_data.revive_distance_tolerance_meters:
		return "%.2f m apart" % distance
	return ""


## Host: the hold on [param target] ends without a revive; [param by_host] (a check failed) tells the reviver.
func _stop_revive(target: int, by_host: bool, why: String) -> void:
	var reviver: int = int(_reviver.get(target, 0))
	if reviver == 0:
		return
	if by_host:
		_stats["revives_stopped"] += 1
	_log("revive of %d by %d stopped: %s" % [target, reviver, why])
	if get_life(target) == RunState.Life.DOWN:
		_publish(target, RunState.Life.DOWN, int(_cause.get(target, Cause.NONE)), int(_other.get(target, 0)), 0)
	else:
		_reviver[target] = 0
	if by_host:
		_tell_refused(reviver, target)


## Host: [param reviver]'s hold on [param target] was refused or stopped: their own Revive here, or a LIFE with
## FLAG_REFUSED to them alone.
func _tell_refused(reviver: int, target: int) -> void:
	if reviver == _me:
		if _revive.get_target_peer() == target:
			_revive.cancel()
		return
	_send(reviver, Kind.LIFE, _life_payload(target, true))


func _complete_revive(target: int) -> void:
	var reviver: int = int(_reviver.get(target, 0))
	_stats["revives"] += 1
	_publish(target, RunState.Life.PLAYING, Cause.REVIVED, reviver, 0)


## Host, every frame: the revive holds (checked, completed), the bleed-outs, and the exit count.
func _host_tick(real_delta: float) -> void:
	for target: int in _reviver.keys():
		if not _reviver.has(target) or int(_reviver[target]) == 0:
			continue
		var why: String = _revive_problem(int(_reviver[target]), target)
		if why != "":
			_stop_revive(target, true, why)
		elif float(_revive_elapsed.get(target, 0.0)) >= revive_data.revive_hold_seconds:
			_complete_revive(target)
	for player: SessionPlayer in _session.get_players():
		var peer_id: int = player.peer_id
		if get_life(peer_id) == RunState.Life.DOWN and get_bleed_left(peer_id) <= 0.0:
			_stats["bled_out"] += 1
			_publish(peer_id, RunState.Life.OUT, Cause.BLED_OUT, 0, 0)
	_exit_poll_left -= real_delta
	if _exit_poll_left <= 0.0:
		_exit_poll_left = 1.0 / maxf(data.exit_poll_hz, 0.1)
		_poll_exit()
		if _all_at_exit():
			_rotation.travel_to_next_level()


## Host: every OUT player returns at the start of a wave.
func _on_wave_started(_wave: int) -> void:
	if not _active or _ending:
		return
	for player: SessionPlayer in _session.get_players():
		if get_life(player.peer_id) == RunState.Life.OUT:
			_stats["returned"] += 1
			_publish(player.peer_id, RunState.Life.PLAYING, Cause.RETURNED, 0, 0)


## Host: when every session player is DOWN or OUT the run's end is decided now; the results follow after the grace.
func _check_run_end() -> void:
	if not _is_host or _ending or _run_state.has_ended():
		return
	for player: SessionPlayer in _session.get_players():
		if get_life(player.peer_id) == RunState.Life.PLAYING:
			return
	_ending = true
	_log("every player is down or out; the results in %.1f s" % revive_data.results_grace_seconds)
	get_tree().create_timer(maxf(revive_data.results_grace_seconds, 0.0), true, false, true).timeout.connect(
			_send_results)


func _send_results() -> void:
	if not _active or _results_shown:
		return
	var rows: Array[Dictionary] = []
	for player: SessionPlayer in _session.get_players():
		var peer_id: int = player.peer_id
		var own: bool = peer_id == _me
		rows.append({"peer": peer_id, "slot": player.slot,
				"kills": _killed_ids.size() if own else int(_peer_kills.get(peer_id, 0)),
				"points": _run_state.get_points_earned() if own else int(_peer_points.get(peer_id, 0)),
				"reason": _down_reason.get(peer_id, &""), "bled_out": get_life(peer_id) == RunState.Life.OUT})
	rows.resize(mini(rows.size(), MAX_PLAYERS))
	var seconds: float = _run_state.get_time_survived()
	var wave: int = _run_state.get_wave()
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(RESULTS_BASE_SIZE + rows.size() * RESULTS_ROW_SIZE)
	payload.encode_float(0, seconds)
	payload.encode_u16(4, clampi(wave, 0, 0xFFFF))
	payload.encode_u8(6, rows.size())
	for i: int in rows.size():
		var at: int = RESULTS_BASE_SIZE + i * RESULTS_ROW_SIZE
		var row: Dictionary = rows[i]
		payload.encode_u32(at, int(row["peer"]) & 0xFFFFFFFF)
		payload.encode_u8(at + 4, clampi(int(row["slot"]), 0, 0xFF))
		payload.encode_u32(at + 5, clampi(int(row["kills"]), 0, 0x7FFFFFFF))
		payload.encode_u32(at + 9, clampi(int(row["points"]), 0, 0x7FFFFFFF))
		payload.encode_u8(at + 13, maxi(REASONS.find(row["reason"]), 0))
		payload.encode_u8(at + 14, ROW_FLAG_BLED_OUT if bool(row["bled_out"]) else 0)
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and _send(player.peer_id, Kind.RESULTS, payload):
			_stats["results_sent"] += 1
	_show_results(seconds, wave, rows)


## Host: the living players inside the open exit and the living players, sent to every client on a change.
func _poll_exit() -> void:
	var count: Vector2i = _count_exit()
	if count == _exit_count:
		return
	_set_exit_count(count)
	if count == NO_EXIT_COUNT:
		return
	var payload: PackedByteArray = PackedByteArray([clampi(count.x, 0, 0xFF), clampi(count.y, 0, 0xFF)])
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and _send(player.peer_id, Kind.EXIT, payload):
			_stats["exits_sent"] += 1


func _count_exit() -> Vector2i:
	if _ending or _rotation.is_traveling() or not _rotation.is_exit_open():
		return NO_EXIT_COUNT
	var exit: LevelExit = _rotation.get_level().get_exit()
	var count: Vector2i = Vector2i.ZERO
	for player: SessionPlayer in _session.get_players():
		if get_life(player.peer_id) != RunState.Life.PLAYING:
			continue
		count.y += 1
		var body: Node3D = _body_of(player.peer_id)
		if body != null and exit.contains_point(_position_of(player.peer_id, body)):
			count.x += 1
	return count


func _all_at_exit() -> bool:
	return _exit_count.y >= 1 and _exit_count.x == _exit_count.y


## LevelRotation.exit_gate: true when a walk-in may travel now. The host recounts at once; a client never travels by
## itself (the host's TRAVEL takes it along).
func _exit_allows_travel() -> bool:
	if not _active or not _is_host:
		return false
	_poll_exit()
	return _all_at_exit()


## Every machine: the travel's window for a failed heart ends (one in it is revived now). Host: the new level's
## fade-in may start everywhere once every client has loaded it.
func _on_level_ready(_level_id: StringName, visit: int) -> void:
	if not _active:
		return
	if _in_travel_load:
		_in_travel_load = false
		if _travel_failure_pending:
			_recover_travel_failure()
	if _is_host and _rotation.is_traveling() and (_enemy_sync == null or _enemy_sync.are_clients_ready(visit)):
		_send_go(visit)


## Host: every client has loaded [param visit] (or EnemySync's hold timed out). The GO goes out even when this host's
## own fade-in already ended at its limit, so a client that loaded late fades in now instead of waiting for its own
## limit. Only for the current visit, a travelled-to one (the first level has no GO), and once.
func _on_clients_ready(visit: int) -> void:
	if _active and visit > 0 and visit == _rotation.get_visit_index() and _rotation.is_level_ready():
		_send_go(visit)


func _send_go(visit: int) -> void:
	if not _active or _go_visit >= visit:
		return
	_go_visit = visit
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and _send(player.peer_id, Kind.GO, PackedByteArray()):
			_stats["gos_sent"] += 1
	_log("visit %d: GO (every client has loaded it, or the hold timed out)" % visit)
	_rotation.release_fade_in(visit)


## Host: a client finished loading a level (EnemySync's LEVEL_READY, passing by): once per visit it gets every player
## not PLAYING (a client still loading the game scene missed their LIFE) and the exit count.
func _on_enemy_packet(from_id: int, p: PackedByteArray) -> void:
	if p.size() < EnemySync.HEADER_SIZE + 2 or p.decode_u8(1) != EnemySync.VERSION \
			or p.decode_u8(2) != EnemySync.Kind.LEVEL_READY:
		return
	if from_id == SessionService.HOST_PEER_ID or _session.get_player(from_id) == null:
		return
	var visit: int = _current_visit()
	if p.decode_u16(EnemySync.HEADER_SIZE) != visit & 0xFFFF or int(_caught_up_visits.get(from_id, -1)) >= visit:
		return
	_caught_up_visits[from_id] = visit
	var lives: int = 0
	for player: SessionPlayer in _session.get_players():
		if get_life(player.peer_id) != RunState.Life.PLAYING \
				and _send(from_id, Kind.LIFE, _life_payload(player.peer_id, false)):
			lives += 1
	if _exit_count != NO_EXIT_COUNT:
		_send(from_id, Kind.EXIT, PackedByteArray([clampi(_exit_count.x, 0, 0xFF), clampi(_exit_count.y, 0, 0xFF)]))
	_stats["catch_ups_sent"] += 1
	_log("catch-up to peer %d, visit %d: %d life state(s), exit %s" % [from_id, visit, lives, _exit_count])


# ---- every machine: showing a life --------------------------------------------------------------------------------

## Takes [param peer_id]'s life (the host's decision, a LIFE, or this machine's own guess when its heart fails or a
## travel starts) and shows it: this machine's own player goes down, out or stands up; a teammate's body lies down,
## hides or stands. [param refused]: a LIFE that tells this machine its revive hold on them was refused or stopped.
func _apply_life(peer_id: int, state: int, cause: int, other: int, reviver: int, bleed_left: float,
		revive_elapsed: float, refused: bool) -> void:
	var previous: int = get_life(peer_id)
	_cause[peer_id] = cause
	_other[peer_id] = other
	_bleed_left[peer_id] = bleed_left if state == RunState.Life.DOWN else 0.0
	_reviver[peer_id] = reviver if state == RunState.Life.DOWN else 0
	_revive_elapsed[peer_id] = revive_elapsed if int(_reviver[peer_id]) != 0 else 0.0
	if state == RunState.Life.DOWN and cause >= Cause.PASSED_OUT and cause <= Cause.HEART_ATTACK:
		_down_reason[peer_id] = REASONS[cause]
	var changed: bool = state != previous
	if changed:
		_run_state.set_player_life(peer_id, state)
	if peer_id == _me:
		if changed:
			_apply_local(state, cause)
	else:
		var remote: RemotePlayer = roster.get_remote_player(peer_id)
		if remote != null and remote.get_life() != state:
			remote.set_life(state)
		if state != RunState.Life.DOWN:
			_tag_texts.erase(peer_id)
		_answer_local_revive(peer_id, state, cause, other, refused)
	_refresh_lists()
	if not changed:
		return
	_log("peer %d: %s -> %s (%s%s)" % [peer_id, RunState.Life.find_key(previous), RunState.Life.find_key(state),
			Cause.find_key(cause), ", by %d" % other if other != 0 else ""])
	if state == RunState.Life.DOWN and peer_id != _me:
		_post(data.down_message_text.format({"name": _name_of(peer_id)}), NetMessages.KIND_DOWN)
	elif state == RunState.Life.PLAYING and cause == Cause.REVIVED:
		_post(data.revived_message_text.format({"reviver": _name_of(other), "target": _name_of(peer_id)}),
				NetMessages.KIND_REVIVED)
	life_changed.emit(peer_id, state, cause, other)


## This machine's own player changed life.
func _apply_local(state: int, cause: int) -> void:
	match state:
		RunState.Life.DOWN:
			_go_down_here(REASONS[cause] if cause < REASONS.size() else &"")
		RunState.Life.OUT:
			_go_down_here(&"")
			_down_state.go_out()
			_spectate.begin(_living_teammates())
			_show_out()
		RunState.Life.PLAYING:
			if not _down_state.is_down():
				return
			match cause:
				Cause.RETURNED:
					_stand_up_returned()
				Cause.TRAVEL:
					_stand_up_for_travel()
				_:
					_stand_up_revived()


## Down here: the collapse (DownState), and nothing to revive or buy while down.
func _go_down_here(reason: StringName) -> void:
	_down_state.go_down(reason)
	_revive.cancel()
	_revive.process_mode = Node.PROCESS_MODE_DISABLED
	if _interactor != null:
		_interactor.set_suppressed(true)
	if _overlay != null:
		_overlay.hide_revive_prompt()


## Revived (and DOWN at a travel): the rise, at the stand-up rate.
func _stand_up_revived() -> void:
	_stand_up_here(-1.0)


## The stand-up itself: the heart at the stand-up rate and the rise ([param rise_seconds]: -1 the data's, 0 at once).
## Input unlocks at the rise's end unless the card round holds it then (DownState's input gate, _cards_hold_input). A
## round holding the input now takes the lock over at once; one that opens during the rise takes it at the rise's end
## (_on_local_stood_up). Either way CardSync leaves the unlock to DownState until the rise ends.
func _stand_up_here(rise_seconds: float) -> void:
	_down_state.stand_up(revive_data.stand_up_rate_bpm, rise_seconds, true)
	if _cards_hold_input():
		_cards.note_player_stood_up()
	_after_stand_up()


## DownState's input gate: true while this machine's card round holds the input.
func _cards_hold_input() -> bool:
	return _cards != null and is_instance_valid(_cards) and _cards.is_blocking_input()


## Returned at a wave start: spectating ends, an instant stand-up, then the player is placed at its start (a teleport
## after a rise would glide the camera across the level), then each substance is raised to its start count.
func _stand_up_returned() -> void:
	_spectate.end()
	_stand_up_here(0.0)
	_rotation.place_local_player_at_start()
	roster.mark_placement()
	if _inventory != null:
		_inventory.restore_start_counts()


## A travel: DOWN stands up as after a revive, OUT as after a return (the next level's load places the player).
## A player already standing is left exactly as solo leaves them at a level change.
func _stand_up_for_travel() -> void:
	if not _down_state.is_down():
		return
	_stats["travel_stand_ups"] += 1
	if not _down_state.is_out():
		_stand_up_revived()
		return
	_spectate.end()
	_stand_up_here(0.0)
	if _inventory != null:
		_inventory.restore_start_counts()


func _after_stand_up() -> void:
	_revive.process_mode = Node.PROCESS_MODE_PAUSABLE
	if _interactor != null:
		_interactor.set_suppressed(false)
	if _overlay != null:
		_overlay.hide_own_state()


## The rise ended. A card round that opened during it kept the input locked (the gate) and takes the lock over now.
func _on_local_stood_up() -> void:
	if _cards_hold_input():
		_cards.note_player_stood_up()
	local_stood_up.emit()


## This machine's Revive on [param peer_id]: the host revived them by this player (finish), or the hold was refused,
## they are no longer down, or another player revives them (cancel).
func _answer_local_revive(peer_id: int, state: int, cause: int, other: int, refused: bool) -> void:
	if _revive.get_target_peer() != peer_id or not (_revive.is_holding() or _revive.is_waiting_for_host()):
		return
	if state == RunState.Life.PLAYING and cause == Cause.REVIVED and other == _me:
		_revive.finish(peer_id)
	elif refused or state != RunState.Life.DOWN or int(_reviver.get(peer_id, 0)) not in [0, _me]:
		_revive.cancel()


## Revive's downed teammates (not those another player is reviving) and the spectator's living teammates.
func _refresh_lists() -> void:
	var downed: Array[int] = []
	for player: SessionPlayer in _session.get_players():
		var peer_id: int = player.peer_id
		if peer_id != _me and get_life(peer_id) == RunState.Life.DOWN and int(_reviver.get(peer_id, 0)) in [0, _me]:
			downed.append(peer_id)
	_revive.set_downed_peers(downed)
	_spectate.set_candidates(_living_teammates())
	# Revive sets the Interactor's suppression from its own reach; a downed player keeps it suppressed.
	if _down_state.is_down() and _interactor != null:
		_interactor.set_suppressed(true)


func _living_teammates() -> Array[int]:
	var living: Array[int] = []
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != _me and get_life(player.peer_id) == RunState.Life.PLAYING:
			living.append(player.peer_id)
	return living


func _on_local_heart_failed(reason: StringName) -> void:
	if not _active or _results_shown:
		return
	# From the travel's start until the new level is ready: no down here (the host does not count it either); the heart
	# beats again when the new level loads or is ready.
	if _in_travel_load:
		_travel_failure_pending = true
		if not _is_host:
			_stats["failures_in_travel"] += 1
		return
	# The host's own failure reaches _on_player_heart_failed at once (PlayerStateSync), which decides it.
	if _is_host:
		return
	var was_playing: bool = get_life(_me) == RunState.Life.PLAYING
	_apply_life(_me, RunState.Life.DOWN, _cause_for(reason), 0, 0, revive_data.bleed_out_seconds, 0.0, false)
	# Down here at once; the host's LIFE about this player confirms it (or says otherwise) within one round trip.
	if was_playing and revive_data.unanswered_failure_seconds > 0.0:
		_unanswered_left = revive_data.unanswered_failure_seconds
	_send_stats_if_changed()


## Every machine: its own player stands up at the travel's start; the host also sets every DOWN or OUT player
## PLAYING (TRAVEL) for everyone.
func _on_travel_started(_from_level_id: StringName) -> void:
	if not _active:
		return
	_in_travel_load = true
	_unanswered_left = -1.0
	_set_exit_count(NO_EXIT_COUNT)
	if _is_host:
		for player: SessionPlayer in _session.get_players():
			if get_life(player.peer_id) != RunState.Life.PLAYING:
				_publish(player.peer_id, RunState.Life.PLAYING, Cause.TRAVEL, 0, 0)
	elif get_life(_me) != RunState.Life.PLAYING:
		_apply_life(_me, RunState.Life.PLAYING, Cause.TRAVEL, 0, 0, 0.0, 0.0, false)


## Every machine: a level loaded; a travel's fade-in waits for the host's GO here.
func _on_level_loaded(_level_id: StringName, visit: int) -> void:
	if not _active:
		return
	_set_exit_count(NO_EXIT_COUNT)
	if _rotation.is_traveling():
		_rotation.hold_fade_in(visit, revive_data.fade_in_hold_max_seconds)
		if _travel_failure_pending:
			_recover_travel_failure()


## This machine's heart failed during a travel (not a down): it beats again at the stand-up rate and the input that
## PlayerStateSync locked on the failure is let go (or handed to the card round), so nobody starts the new level failed.
## Run when the new level loads, and when it is ready (a failure in between). A player still PLAYING whose heart did
## not fail keeps their rate.
func _recover_travel_failure() -> void:
	_travel_failure_pending = false
	if _restart_heart_here():
		_log("this player's heart failed during the travel; it beats again at %.0f bpm" % _player.heart_rate.get_rate())


## This machine's failed heart (not down) beats again at the stand-up rate and the input PlayerStateSync locked on the
## failure is let go, or handed to the card round. False when there is nothing to do: the heart beats, the player is
## down (a stand-up does it), or the run is ending.
func _restart_heart_here() -> bool:
	var heart: HeartRate = _player.heart_rate
	if _ending or _down_state.is_down() or heart.get_failure_reason() == &"":
		return false
	heart.revive(revive_data.stand_up_rate_bpm)
	if _cards_hold_input():
		_cards.note_player_stood_up()
	else:
		_player.set_input_locked(false)
		if not OS.has_feature("web"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


## Client: counts down the wait for the host's answer to this player's own down (real time).
func _tick_unanswered_failure(real_delta: float) -> void:
	if _unanswered_left < 0.0:
		return
	_unanswered_left -= real_delta
	if _unanswered_left <= 0.0:
		_recover_unanswered_failure()


## Client: this player went down here and no LIFE about them came from the host within
## ReviveData.unanswered_failure_seconds, so the host did not count the failure and its word is PLAYING. The player
## stands up as after a revive (the rise; the heart at the stand-up rate; the input to DownState's unlock or to the card
## round), without the revived message. Never during the run end or a travel's load (its own recovery runs there),
## and never once the host has said DOWN or OUT (any LIFE about this player stops the wait).
func _recover_unanswered_failure() -> void:
	_unanswered_left = -1.0
	if _is_host or _results_shown or _ending or _run_state.has_ended() or _in_travel_load:
		return
	var stood: bool = false
	if get_life(_me) == RunState.Life.DOWN and _down_state.is_down() and not _down_state.is_out():
		_apply_life(_me, RunState.Life.PLAYING, Cause.NONE, 0, 0, 0.0, 0.0, false)
		stood = true
	else:
		stood = _restart_heart_here()
	if not stood:
		return
	_stats["unanswered_failures"] += 1
	_anomaly(("the host did not answer this player's down within %.1f s (it did not count the failure); standing "
			+ "up here at %.0f bpm") % [revive_data.unanswered_failure_seconds, revive_data.stand_up_rate_bpm])


func _on_player_left(player: SessionPlayer) -> void:
	if not _active:
		return
	var peer_id: int = player.peer_id
	# Their entries go first, so nothing below sends or re-creates anything about them.
	for table: Dictionary in [_cause, _other, _bleed_left, _reviver, _revive_elapsed, _down_reason, _tag_texts]:
		table.erase(peer_id)
	if _revive.get_target_peer() == peer_id:
		_revive.cancel()
	if _is_host:
		for target: int in _reviver.keys():
			if int(_reviver.get(target, 0)) == peer_id:
				_stop_revive(target, false, "the reviver left")
		_caught_up_visits.erase(peer_id)
		_peer_kills.erase(peer_id)
		_peer_points.erase(peer_id)
	_refresh_lists()
	_check_run_end()


func _on_revive_hold_started(peer: int) -> void:
	if not _active or _session.get_player(peer) == null:
		return
	if _is_host:
		_host_revive_request(_me, peer, true, true)
	elif _send(SessionService.HOST_PEER_ID, Kind.REVIVE_HOLD, _hold_payload(peer, true)):
		_stats["revive_holds_sent"] += 1


## Revive let go of [param peer] (also when they left: nothing is sent about a player no longer in the session).
func _on_revive_hold_cancelled(peer: int) -> void:
	if peer == 0 or not _active or _session.get_player(peer) == null:
		return
	if _is_host:
		_host_revive_request(_me, peer, false, true)
	elif _send(SessionService.HOST_PEER_ID, Kind.REVIVE_HOLD, _hold_payload(peer, false)):
		_stats["revive_holds_sent"] += 1


func _on_watched_changed(_peer: int) -> void:
	if get_life(_me) == RunState.Life.OUT:
		_show_out()


func _show_out() -> void:
	if _overlay != null:
		var watched: int = _spectate.get_watched_peer()
		_overlay.show_out(_name_of(watched) if watched != 0 else "")


func _on_shot_hit(_position: Vector3, _normal: Vector3, collider: Object, damageable: bool, killed: bool,
		_direction: Vector3) -> void:
	var node: Node = collider as Node
	if not damageable or not killed or node == null:
		return
	var enemy: EnemyBase = node as EnemyBase
	if enemy == null:
		enemy = node.get_parent() as EnemyBase
	# By enemy: pellets of one blast that all report the kill count once.
	_killed_ids[enemy.get_instance_id() if enemy != null else node.get_instance_id()] = true


## Client: this machine's kills and points go to the host when they changed (on going down, and after it should a
## bullet still in flight pay).
func _send_stats_if_changed() -> void:
	var kills: int = _killed_ids.size()
	var points: int = _run_state.get_points_earned()
	if kills == _sent_kills and points == _sent_points:
		return
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(STATS_SIZE)
	payload.encode_u32(0, clampi(kills, 0, 0x7FFFFFFF))
	payload.encode_u32(4, clampi(points, 0, 0x7FFFFFFF))
	if _send(SessionService.HOST_PEER_ID, Kind.STATS, payload):
		_sent_kills = kills
		_sent_points = points
		_stats["stats_sent"] += 1


## Every machine: the team results ([param wire]: {peer, slot, kills, points, reason, bled_out}) go up through the
## solo chain: RunEndScreen gets the rows, then RunState ends the shared run (RunFlow: hold, fade, tip, results).
func _show_results(seconds: float, wave: int, wire: Array[Dictionary]) -> void:
	if _results_shown:
		return
	_results_shown = true
	_ending = true
	var rows: Array[Dictionary] = []
	for w: Dictionary in wire:
		var peer_id: int = int(w["peer"])
		var player: SessionPlayer = _session.get_player(peer_id)
		rows.append({"peer_id": peer_id, "name": _name_of(peer_id),
				"color": _session.get_slot_color(player.slot if player != null else int(w["slot"])),
				"kills": int(w["kills"]), "points": int(w["points"]), "reason": w["reason"],
				"bled_out": bool(w["bled_out"]), "is_local": peer_id == _me})
	if _overlay != null:
		_overlay.hide_own_state()
		_overlay.hide_revive_prompt()
		_overlay.hide_exit_count()
	_log("results: %.1f s, wave %d, %d player(s)" % [seconds, wave, rows.size()])
	_run_end_screen.set_team_results(rows, _is_host)
	_run_state.end_shared_run(seconds, wave, rows)


## The host's Restart on the team results (each guarded press re-emits; Session ignores a repeat).
func _on_restart_chosen() -> void:
	var err: Error = _session.restart_run()
	if err != OK and err != ERR_BUSY:
		_anomaly("Restart was refused by the session: %s" % error_string(err))


## The host's Menu or a client's Leave on the team results (Session ignores a repeat).
func _on_leave_chosen() -> void:
	_session.leave()


func _set_exit_count(count: Vector2i) -> void:
	_exit_count = count
	if _overlay == null:
		return
	if count == NO_EXIT_COUNT:
		_overlay.hide_exit_count()
	else:
		_overlay.show_exit_count(count.x, count.y)


# ---- every frame -----------------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_delta: float = maxf(float(now - _last_usec) / 1000000.0, 0.0)
	_last_usec = now
	while not _held.is_empty() and float(_held[0][0]) <= now / 1000000.0:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if not _active or _results_shown:
		return
	_tick_timers(real_delta)
	if _is_host:
		_host_tick(real_delta)
	else:
		_tick_unanswered_failure(real_delta)
		if get_life(_me) != RunState.Life.PLAYING:
			_send_stats_if_changed()
	_update_views()


## Every machine counts each downed player's bleed-out timer (paused while a revive is held, when the data says so)
## and each revive hold; the host's numbers decide, a client's are reset by each LIFE.
func _tick_timers(real_delta: float) -> void:
	for peer_id: int in _bleed_left.keys():
		if get_life(peer_id) != RunState.Life.DOWN:
			continue
		var reviving: bool = int(_reviver.get(peer_id, 0)) != 0
		if reviving:
			_revive_elapsed[peer_id] = float(_revive_elapsed.get(peer_id, 0.0)) + real_delta
		if not (reviving and revive_data.pause_bleed_while_reviving):
			_bleed_left[peer_id] = maxf(float(_bleed_left[peer_id]) - real_delta, 0.0)


## The downed teammates' name tags, this player's own down box, and the revive prompt.
func _update_views() -> void:
	for peer_id: int in _bleed_left.keys():
		if peer_id == _me or get_life(peer_id) != RunState.Life.DOWN:
			continue
		var remote: RemotePlayer = roster.get_remote_player(peer_id)
		if remote == null or remote.name_label == null:
			continue
		var text: String = data.down_tag_text.format({"time": _clock_text(get_bleed_left(peer_id))})
		if _tag_texts.get(peer_id, "") != text:
			_tag_texts[peer_id] = text
			remote.name_label.set_status(text)
	if _overlay == null:
		return
	match get_life(_me):
		RunState.Life.DOWN:
			var reviver: int = get_reviver(_me)
			_overlay.show_down(get_bleed_left(_me), reviver == 0 or not revive_data.pause_bleed_while_reviving,
					_name_of(reviver) if reviver != 0 else "", get_revive_progress(_me))
		RunState.Life.PLAYING:
			var target: int = _revive.get_target_peer()
			if target != 0:
				_overlay.show_revive_prompt(_name_of(target), _revive.get_progress(), _revive.is_waiting_for_host())
			else:
				_overlay.hide_revive_prompt()


## m:ss, rounded up (the overlay's own timer rounds the same way).
static func _clock_text(seconds: float) -> String:
	var whole: int = ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


# ---- transport -------------------------------------------------------------------------------------------------

func _on_peer_packet(from_id: int, packet: PackedByteArray) -> void:
	if not _active or packet.size() < 1:
		return
	var magic: int = packet.decode_u8(0)
	if _is_host and magic == EnemySync.MAGIC:
		_on_enemy_packet(from_id, packet)
		return
	if magic != MAGIC:
		return
	if data.debug_incoming_delay_seconds > 0.0:
		_held.append([Time.get_ticks_usec() / 1000000.0 + data.debug_incoming_delay_seconds, from_id, packet])
		return
	_accept(from_id, packet)


func _accept(from_id: int, p: PackedByteArray) -> void:
	if not _active:
		return
	if p.size() < HEADER_SIZE or p.decode_u8(1) != VERSION:
		_reject("a life packet of %d bytes, version %d, from peer %d" % [p.size(), p.decode_u8(1) if p.size() > 1 else -1,
				from_id])
		return
	var kind: int = p.decode_u8(2)
	var allowed: bool = (from_id != SessionService.HOST_PEER_ID and _session.get_player(from_id) != null) if _is_host \
			else from_id == SessionService.HOST_PEER_ID
	var takes: bool = kind in HOST_TAKES if _is_host else kind in CLIENT_TAKES
	if not allowed or not takes:
		_reject("a life packet of kind %d from peer %d (not taken here, or not from %s)" % [kind, from_id,
				"a player" if _is_host else "the host"])
		return
	_received_bytes += p.size()
	var visit_ok: bool = p.decode_u16(7) == _current_visit() & 0xFFFF
	var ok: bool = true
	match kind:
		Kind.LIFE:
			ok = _on_life(p)
		Kind.REVIVE_HOLD:
			ok = _on_revive_hold(from_id, p, visit_ok)
		Kind.STATS:
			ok = _on_stats(from_id, p)
		Kind.EXIT:
			ok = _on_exit(p, visit_ok)
		Kind.GO:
			ok = p.size() == HEADER_SIZE
			if ok:
				_stats["gos"] += 1
				_rotation.release_fade_in(p.decode_u16(7))
		Kind.RESULTS:
			ok = _on_results(p)
	if not ok:
		_reject("a malformed life packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])


## Client: the host's LIFE.
func _on_life(p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + LIFE_SIZE:
		return false
	var at: int = HEADER_SIZE
	var peer_id: int = p.decode_u32(at)
	var state: int = p.decode_u8(at + 4)
	var cause: int = p.decode_u8(at + 5)
	var flags: int = p.decode_u8(at + 16)
	if state > RunState.Life.OUT or cause > Cause.TRAVEL or (flags & ~FLAG_REFUSED) != 0:
		return false
	_stats["lives"] += 1
	if _session.get_player(peer_id) == null:
		_stats["unknown"] += 1
		_anomaly("a LIFE about peer %d, not in this machine's session; ignored" % peer_id)
		return true
	if peer_id == _me:
		_unanswered_left = -1.0
	_apply_life(peer_id, state, cause, p.decode_u32(at + 6), p.decode_u32(at + 10), p.decode_u16(at + 14) / SECOND_UNITS,
			p.decode_u16(at + 17) / SECOND_UNITS, (flags & FLAG_REFUSED) != 0)
	return true


## Host: a client's revive hold starts or stops.
func _on_revive_hold(from_id: int, p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + REVIVE_HOLD_SIZE:
		return false
	var target: int = p.decode_u32(HEADER_SIZE)
	var on: int = p.decode_u8(HEADER_SIZE + 4)
	if on > 1 or target == from_id:
		return false
	if _session.get_player(target) == null:
		# The target just left: the reviver's own machine cancels on its player_left.
		_stats["unknown"] += 1
		_anomaly("peer %d's revive hold names peer %d, not in the session; ignored" % [from_id, target])
		return true
	if on == 1 and not visit_ok:
		_stats["stale"] += 1
	_host_revive_request(from_id, target, on == 1, visit_ok)
	return true


## Host: a client's kills and points.
func _on_stats(from_id: int, p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + STATS_SIZE:
		return false
	_peer_kills[from_id] = p.decode_u32(HEADER_SIZE)
	_peer_points[from_id] = p.decode_u32(HEADER_SIZE + 4)
	_stats["stats_received"] += 1
	return true


## Client: the host's exit count, for the level this machine has loaded.
func _on_exit(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + EXIT_SIZE:
		return false
	var count: Vector2i = Vector2i(p.decode_u8(HEADER_SIZE), p.decode_u8(HEADER_SIZE + 1))
	if count.x > count.y or count.y > MAX_PLAYERS:
		return false
	_stats["exits"] += 1
	if not visit_ok or _rotation.is_traveling():
		_stats["stale"] += 1
		return true
	_set_exit_count(count)
	return true


## Client: the host's team results.
func _on_results(p: PackedByteArray) -> bool:
	if p.size() < HEADER_SIZE + RESULTS_BASE_SIZE:
		return false
	var at: int = HEADER_SIZE
	var seconds: float = p.decode_float(at)
	var count: int = p.decode_u8(at + 6)
	if not is_finite(seconds) or seconds < 0.0 or count > MAX_PLAYERS \
			or p.size() != HEADER_SIZE + RESULTS_BASE_SIZE + count * RESULTS_ROW_SIZE:
		return false
	var rows: Array[Dictionary] = []
	for i: int in count:
		var row: int = at + RESULTS_BASE_SIZE + i * RESULTS_ROW_SIZE
		var reason: int = p.decode_u8(row + 13)
		var flags: int = p.decode_u8(row + 14)
		if reason >= REASONS.size() or (flags & ~ROW_FLAG_BLED_OUT) != 0:
			return false
		rows.append({"peer": p.decode_u32(row), "slot": p.decode_u8(row + 4), "kills": p.decode_u32(row + 5),
				"points": p.decode_u32(row + 9), "reason": REASONS[reason], "bled_out": flags != 0})
	_stats["results"] += 1
	_show_results(seconds, p.decode_u16(at + 4), rows)
	return true


func _send(peer_id: int, kind: Kind, payload: PackedByteArray) -> bool:
	if not _active or _session.is_leaving() or not _scene_mp.has_multiplayer_peer() \
			or not _scene_mp.get_peers().has(peer_id):
		return false
	var packet: PackedByteArray = PackedByteArray()
	packet.resize(HEADER_SIZE)
	packet.encode_u8(0, MAGIC)
	packet.encode_u8(1, VERSION)
	packet.encode_u8(2, kind)
	# Whole 1/10000 s units of the physics clock: the integer division is meant.
	@warning_ignore("integer_division")
	packet.encode_u32(3, (Engine.get_physics_frames() * TIME_UNITS_PER_SECOND / Engine.physics_ticks_per_second) & 0xFFFFFFFF)
	packet.encode_u16(7, _current_visit() & 0xFFFF)
	packet.append_array(payload)
	var err: Error = _scene_mp.send_bytes(packet, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	if err != OK:
		_anomaly("sending a %s packet to peer %d failed: %s" % [Kind.find_key(kind), peer_id, error_string(err)])
		return false
	_sent_bytes += packet.size()
	return true


## The LIFE payload of [param peer_id] as this machine holds it; [param refused] marks it for one reviver.
func _life_payload(peer_id: int, refused: bool) -> PackedByteArray:
	var p: PackedByteArray = PackedByteArray()
	p.resize(LIFE_SIZE)
	p.encode_u32(0, peer_id & 0xFFFFFFFF)
	p.encode_u8(4, get_life(peer_id))
	p.encode_u8(5, int(_cause.get(peer_id, Cause.NONE)))
	p.encode_u32(6, int(_other.get(peer_id, 0)) & 0xFFFFFFFF)
	p.encode_u32(10, get_reviver(peer_id) & 0xFFFFFFFF)
	p.encode_u16(14, clampi(roundi(get_bleed_left(peer_id) * SECOND_UNITS), 0, 0xFFFF))
	p.encode_u8(16, FLAG_REFUSED if refused else 0)
	p.encode_u16(17, clampi(roundi(float(_revive_elapsed.get(peer_id, 0.0)) * SECOND_UNITS), 0, 0xFFFF))
	return p


static func _hold_payload(target: int, on: bool) -> PackedByteArray:
	var p: PackedByteArray = PackedByteArray()
	p.resize(REVIVE_HOLD_SIZE)
	p.encode_u32(0, target & 0xFFFFFFFF)
	p.encode_u8(4, 1 if on else 0)
	return p


# ---- helpers ---------------------------------------------------------------------------------------------------

func _current_visit() -> int:
	return _rotation.get_visit_index() if _rotation != null and is_instance_valid(_rotation) else 0


static func _cause_for(reason: StringName) -> int:
	return maxi(REASONS.find(reason), Cause.NONE)


## This machine's player, or the teammate's body ([param peer_id]); null when there is none.
func _body_of(peer_id: int) -> Node3D:
	if peer_id == _me:
		return _player
	return roster.get_remote_player(peer_id)


## Where [param peer_id] is as this machine knows it: its own player's position, a teammate's newest snapshot.
func _position_of(peer_id: int, body: Node3D) -> Vector3:
	return body.global_position if peer_id == _me else (body as RemotePlayer).get_latest_position()


## Metres between two players on the ground plane (INF when either has no body here).
func _horizontal_distance(a: int, b: int) -> float:
	var body_a: Node3D = _body_of(a)
	var body_b: Node3D = _body_of(b)
	if body_a == null or body_b == null:
		return INF
	var offset: Vector3 = _position_of(b, body_b) - _position_of(a, body_a)
	return Vector2(offset.x, offset.z).length()


## Posts [param text] as a [param kind] (NetMessages.KIND_*) line to the scene's NetMessages, looked up on the first
## post (PlayerRoster adds it before this stream). Nothing when there is none.
func _post(text: String, kind: StringName) -> void:
	if _messages == null or not is_instance_valid(_messages):
		_messages = NetMessages.find_for(self)
	if _messages != null:
		_messages.post(text, kind)


func _name_of(peer_id: int) -> String:
	if peer_id == _me:
		var me: SessionPlayer = _session.get_local_player()
		if me != null and me.display_name != "":
			return me.display_name
		return data.unnamed_player_text
	var remote: RemotePlayer = roster.get_remote_player(peer_id)
	if remote != null and remote.get_display_name() != "":
		return remote.get_display_name()
	var player: SessionPlayer = _session.get_player(peer_id)
	if player != null and player.display_name != "":
		return player.display_name
	return data.unnamed_player_text


# ---- story 054's teammate panel and probes ---------------------------------------------------------------------

## Player [param peer_id]'s life (RunState.Life; PLAYING for anyone never down).
func get_life(peer_id: int) -> int:
	return _run_state.get_player_life(peer_id) if _run_state != null else RunState.Life.PLAYING


## Seconds left on [param peer_id]'s bleed-out timer while DOWN (0 otherwise). A client's runs on from the host's
## last LIFE.
func get_bleed_left(peer_id: int) -> float:
	return float(_bleed_left.get(peer_id, 0.0)) if get_life(peer_id) == RunState.Life.DOWN else 0.0


## Who holds a revive on [param peer_id] now (0 none).
func get_reviver(peer_id: int) -> int:
	return int(_reviver.get(peer_id, 0))


## 0-1 of the revive hold on [param peer_id] (0 when none runs).
func get_revive_progress(peer_id: int) -> float:
	if get_reviver(peer_id) == 0:
		return 0.0
	return clampf(float(_revive_elapsed.get(peer_id, 0.0)) / maxf(revive_data.revive_hold_seconds, 0.001), 0.0, 1.0)


## (living players inside the exit, living players) as shown on this machine; NO_EXIT_COUNT (-1, -1) while none is.
func get_exit_count() -> Vector2i:
	return _exit_count


## Counters by name (host: downs, revive_holds, revives, revives_refused, revives_stopped, bled_out, returned,
## lives_sent, exits_sent, gos_sent, results_sent, catch_ups_sent, stats_received; client: lives, exits, gos, results,
## stats_sent, revive_holds_sent, unanswered_failures (this player went down here and the host never answered, so they
## stood up here); both: travel_stand_ups, failures_in_travel (this machine's heart failed between its travel_started
## and its new level being ready; the host also counts its own there), stale, rejected, unknown), plus kills (this
## machine's own), sent_bytes and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["kills"] = _killed_ids.size()
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	return out


## True on the host.
func is_host_side() -> bool:
	return _is_host


## True while the stream runs (online, with the player, its heart stream and the death flow in the scene).
func is_active() -> bool:
	return _active


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("LIFESYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("LIFESYNC anomaly: %s%s" % [text, extra])
