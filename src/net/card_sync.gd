class_name CardSync
extends Node
## Story 052 part C (D8): the upgrade cards online. Each player picks their own three cards, nothing pauses, and the
## host's next wave waits for every pick or the timer.
##
## Made by PlayerRoster only when the Session is online (solo has no CardSync, and UpgradeOffer keeps its paused
## offer). It drives this machine's UpgradeOffer (LevelRotation.gate) through UpgradeOffer.set_online.
## - Host: the WaveSpawner's start_offer on a cleared wave reaches _start_round. The round's players are the host and
##   every connected client that has loaded the current visit (EnemySync.get_ready_visit); a client still loading (a
##   late one) is left out and never waited on. The host opens its own offer (UpgradeOffer.open_round_offer) and sends
##   OPEN to each client in the round. Each pick (its own, or a client's PICKED) leaves the waiting list, which goes to
##   everyone in the round as STATUS; when it is empty the round closes (CLOSE, ALL_PICKED). At the timer
##   (CardSyncData.pick_timeout_seconds) every machine still choosing picks a random card itself and reports it. A
##   failed client (PlayerStateSync) still gets cards but is never waited on: the host drops them from the list at
##   once, at the round's start or the moment PlayerStateSync reports the failure (and once more at the timer, should
##   a report be missed), sends STATUS, and closes (ALL_PICKED) when the list empties. The host's own player stays on
##   the list until their own pick (a click or key, or this machine's timer); it never needs the network. At the timer
##   the host waits up to timer_report_grace_seconds for the others' reports, then closes (TIMER). A player who leaves
##   is dropped at once.
##   The host's UpgradeOffer holds the gate until the round closes and its own pick has finished showing, then emits
##   `released`: WaveSpawner and LevelRotation go on through their gate, unchanged. Travel and the run ending cancel
##   the round on every machine (CLOSE, CANCELLED), as they cancel the solo offer.
## - Client: OPEN opens this machine's own offer from its own RunUpgrades (a pick changes this player only, story
##   051). The pick goes to the host as PICKED (flag TIMER when the timer made it; NONE when this machine had no card
##   left, or could not open its offer). STATUS updates the Waiting line. CLOSE ends the round here (a player still
##   choosing gets the timer's card first, reported late) or cancels it. A client's own spawner never clears a wave,
##   so a client never starts a round. An OPEN of a visit this machine has not loaded is answered NONE.
## - No pause: while this machine's cards are up its player is held through PlayerController.set_input_locked (move,
##   look, dive, fire, the weapon keys, buy), and CardSyncData.blocked_actions are released on every press and every
##   frame (Shift and the consume holds poll Input and do not read the lock). UpgradeOffer frees the mouse and
##   swallows keys while the cards are up. The lock is only lifted by this stream when it set it, and never when this
##   player's heart failed in the meantime (the failure keeps the lock and the free mouse).
##   This player's own HeartRate is held as solo's pause holds it (its process mode disabled: no drift, no danger
##   countdown, no zone change), since a chooser cannot consume to steer it. PlayerStateSync keeps sending the held
##   rate. A heart that has already failed is not held. It is let go when the cards close (pick, timer, cancel, the
##   run ending, the session ending). Shift is left alone: its zone lives in the shared world.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as ZoneSync: a raw packet nobody listens to is
## dropped. Every kind is reliable (a round's start, picks and end must not be lost; a handful of packets per wave).
##
## Packet (little-endian), version 1: 0 u8 magic 0x43 | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   OPEN   (host to each client in the round) u16 round | f32 real seconds to pick | u8 n | n x u32 peer ids in the round
##   PICKED (client to host) u16 round | u8 flags (1 TIMER, 2 NONE) | u8 level | u8 n | n bytes card id (UTF-8, <= 64;
##          0 with NONE)
##   STATUS (host to each client in the round) u16 round | u8 n | n x u32 peer ids still choosing
##   CLOSE  (host to each client in the round) u16 round | u8 Close
## A receiver drops another version, a wrong size, a kind it does not take, and a sender other than the host (on a
## client) or outside the session (on the host): counted as rejected. A well-formed packet about a round, a player or
## a card this machine does not know is counted as unknown. Both are logged, rate-limited.

## A round opened on this machine ([param peers]: the host and the clients in it).
signal round_opened(round_id: int, peers: Array[int])
## Host: a player's pick came in (its own, or a client's PICKED, late ones too). Client: this machine's own pick.
## [param card_id] is empty when the player had no card to pick.
signal pick_reported(round_id: int, peer_id: int, card_id: StringName, level: int, by_timer: bool)
## The round ended on this machine ([param reason]: Close).
signal round_closed(round_id: int, reason: int)

## Where the stream's numbers live.
const DATA_PATH: String = "res://assets/data/net/card_sync.tres"
## Group the stream joins (probes find it here).
const GROUP: StringName = &"card_sync"
## First byte of every packet of this stream ('C').
const MAGIC: int = 0x43
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 9
## Units of the header clock per second.
const TIME_UNITS_PER_SECOND: int = 10000
## Most peer ids an OPEN or STATUS may list (a session holds 4; more is malformed).
const MAX_PLAYERS: int = 16
## Longest card id on the wire, in UTF-8 bytes.
const MAX_CARD_ID_BYTES: int = 64
## PICKED flag: the timer picked the card.
const FLAG_TIMER: int = 1
## PICKED flag: no card was picked (none left on that machine, or it could not open its offer).
const FLAG_NONE: int = 2
## OPEN payload bytes before the peer list: u16 round, f32 seconds, u8 count.
const OPEN_BASE_SIZE: int = 7
## PICKED payload bytes before the card id: u16 round, u8 flags, u8 level, u8 id length.
const PICKED_BASE_SIZE: int = 5
## STATUS payload bytes before the peer list: u16 round, u8 count.
const STATUS_BASE_SIZE: int = 3
## CLOSE payload bytes: u16 round, u8 Close.
const CLOSE_SIZE: int = 3

## Packet kinds (byte 2).
enum Kind { OPEN = 1, PICKED = 2, STATUS = 3, CLOSE = 4 }
## Why a round ended: every player in it reported (or left); the timer ended it with someone unreported; travel or
## the run ending cancelled it.
enum Close { ALL_PICKED = 1, TIMER = 2, CANCELLED = 3 }

## The kinds the host takes, from a player in the session (read-only, so nothing is built per packet).
const HOST_TAKES: Array[int] = [Kind.PICKED]
## The kinds a client takes, from the host only (read-only, so nothing is built per packet).
const CLIENT_TAKES: Array[int] = [Kind.OPEN, Kind.STATUS, Kind.CLOSE]

@export var data: CardSyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _offer: UpgradeOffer = null
var _rotation: LevelRotation = null
var _run_state: RunState = null
var _player: PlayerController = null
var _player_states: PlayerStateSync = null
var _active: bool = false
var _is_host: bool = false
## Client: the visit whose level this machine has loaded (-1 before the first).
var _ready_visit: int = -1
## The round as this machine knows it.
var _round_id: int = 0
var _next_round: int = 1
var _round_open: bool = false
var _members: Array[int] = []
var _waiting: Array[int] = []
var _picks: Array[Dictionary] = []
var _opened_msec: int = -1
var _released_msec: int = -1
var _close_reason: int = 0
## Host: when its timer runs out (usec, 0 none). Client: the same on this machine's clock, for get_round only.
var _deadline_usec: int = 0
## Input hold (no pause): this stream is holding the player, set the lock itself, and the heart failed meanwhile.
var _blocking: bool = false
var _owns_lock: bool = false
var _failed_while_blocked: bool = false
var _blocked_actions: Array[StringName] = []
## Heart hold (no pause): this player's HeartRate, whether it is held, and its process mode before.
var _heart: HeartRate = null
var _heart_held: bool = false
var _heart_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _stats: Dictionary = {}
var _sent_bytes: int = 0
var _received_bytes: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Runs before the systems that poll the blocked actions, so a release here is seen by them in the same frame.
	process_priority = -100
	process_physics_priority = -100
	set_process_input(false)
	set_physics_process(false)
	if data == null:
		data = load(DATA_PATH) as CardSyncData
	if data == null:
		push_error("CardSync: %s is missing or not CardSyncData; using the built-in defaults." % DATA_PATH)
		data = CardSyncData.new()
	for key: String in ["rounds", "opens_sent", "picks", "timer_picks", "none_picks", "late_picks", "duplicates", "left",
			"failed_not_waited", "unreported", "statuses_sent", "closes_sent", "late_skipped", "opens", "statuses",
			"closes", "picks_sent", "stale", "rejected", "unknown"]:
		_stats[key] = 0
	for action: StringName in data.blocked_actions:
		if InputMap.has_action(action):
			_blocked_actions.append(action)
		else:
			push_warning("CardSync: input action %s (CardSyncData.blocked_actions) is not in the input map; not blocked."
					% action)
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_rotation = roster.level_rotation if roster != null else null
	_offer = _rotation.gate if _rotation != null else null
	_active = _session != null and _session.is_online() and _scene_mp != null and _offer != null and roster != null
	set_process(_active)
	if not _active:
		if _session != null and _session.is_online() and _offer == null:
			push_warning("CardSync: the scene has no UpgradeOffer (LevelRotation.gate); no upgrade cards online.")
		return
	_is_host = _session.is_host()
	_run_state = _rotation.run_state
	_player = roster.local_player
	_player_states = roster.get_node_or_null(^"PlayerStateSync") as PlayerStateSync
	_offer.set_online(_start_round if _is_host else Callable(), _block_input)
	_offer.local_picked.connect(_on_local_picked)
	_offer.released.connect(_on_offer_released)
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	_rotation.travel_started.connect(_on_travel_started)
	if _run_state != null:
		_run_state.run_ended.connect(_on_run_ended)
	if _player_states != null:
		_player_states.local_heart_failed.connect(_on_local_heart_failed)
	if _is_host:
		_session.player_left.connect(_on_player_left)
		if _player_states != null:
			_player_states.player_heart_failed.connect(_on_player_heart_failed)
	else:
		_rotation.level_ready.connect(_on_level_ready)
		if _rotation.is_level_ready():
			_ready_visit = _rotation.get_visit_index()
	_log("%s: cards per player, no pause; %.0f s to pick" % ["host" if _is_host else "client",
			data.pick_timeout_seconds])


func _exit_tree() -> void:
	_release(true)


func _on_session_ended(_reason: String) -> void:
	_release(false)


## The stream stops: the player is let go (input lock, blocked actions, heart), any round here is cancelled and the
## offer goes back to solo. Safe to run more than once (session end, then leaving the tree). From _exit_tree
## ([param from_exit]) the offer's clean-up is deferred to the end of the frame: when the whole game scene is going,
## the spawner and the rotation are out of the tree by then and ignore the `released` it emits (were it emitted now,
## the rotation, still in the tree, could open the exit mid-teardown); when only this stream goes, the offer is back
## to solo at the end of the frame.
func _release(from_exit: bool) -> void:
	_block_input(false)
	if _offer != null and is_instance_valid(_offer) and _offer.is_online():
		if from_exit:
			_offer.clear_online.call_deferred()
		else:
			_offer.clear_online()
	_disconnect_all()
	_active = false
	set_process(false)
	_held.clear()
	_round_open = false
	_waiting.clear()


func _disconnect_all() -> void:
	if _scene_mp != null:
		_drop(_scene_mp.peer_packet, _on_peer_packet)
	if _session != null:
		_drop(_session.session_ended, _on_session_ended)
		_drop(_session.player_left, _on_player_left)
	if _player_states != null and is_instance_valid(_player_states):
		_drop(_player_states.player_heart_failed, _on_player_heart_failed)
	if _offer != null and is_instance_valid(_offer):
		_drop(_offer.local_picked, _on_local_picked)
		_drop(_offer.released, _on_offer_released)
	if _rotation != null and is_instance_valid(_rotation):
		_drop(_rotation.travel_started, _on_travel_started)
		_drop(_rotation.level_ready, _on_level_ready)
	if _run_state != null and is_instance_valid(_run_state):
		_drop(_run_state.run_ended, _on_run_ended)
	if _player_states != null and is_instance_valid(_player_states):
		_drop(_player_states.local_heart_failed, _on_local_heart_failed)


static func _drop(sig: Signal, callable: Callable) -> void:
	if sig.is_connected(callable):
		sig.disconnect(callable)


# ---- host ------------------------------------------------------------------------------------------------------

## Host, UpgradeOffer's round starter (its start_offer on a cleared wave): opens a round on every machine in it.
## Returns true while the gate holds (false when no round could open here: run ended, traveling).
func _start_round() -> bool:
	if not _active or not _is_host:
		return false
	var members: Array[int] = [SessionService.HOST_PEER_ID]
	var visit: int = _current_visit()
	var connected: PackedInt32Array = _scene_mp.get_peers()
	var enemy_sync: EnemySync = _rotation.spawner.get_net_sync() if _rotation.spawner != null else null
	for player: SessionPlayer in _session.get_players():
		var peer_id: int = player.peer_id
		if peer_id == SessionService.HOST_PEER_ID or not connected.has(peer_id):
			continue
		if enemy_sync != null and enemy_sync.get_ready_visit(peer_id) < visit:
			# A late client (still loading this visit): no cards this round, and nobody waits on it.
			_stats["late_skipped"] += 1
			_log("peer %d has not loaded visit %d; left out of the round" % [peer_id, visit])
			continue
		if members.size() < MAX_PLAYERS:
			members.append(peer_id)
	var seconds: float = maxf(data.pick_timeout_seconds, 0.0)
	var drawn: int = _offer.open_round_offer(seconds)
	if drawn < 0:
		return false
	_begin_round(_next_round, members, seconds)
	_next_round = _next_round % 0xFFFF + 1
	_stats["rounds"] += 1
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(OPEN_BASE_SIZE + members.size() * 4)
	payload.encode_u16(0, _round_id)
	payload.encode_float(2, seconds)
	payload.encode_u8(6, members.size())
	_put_peers(payload, OPEN_BASE_SIZE, members)
	for peer_id: int in members:
		if peer_id != SessionService.HOST_PEER_ID and _send(peer_id, Kind.OPEN, payload):
			_stats["opens_sent"] += 1
	_log("round %d opened for %s, %.0f s" % [_round_id, members, seconds])
	round_opened.emit(_round_id, members.duplicate())
	# A failed client still gets its cards (the OPEN above) but is never waited on.
	var dropped: bool = _drop_failed()
	if drawn == 0:
		# Sends the STATUS (with any failed client dropped above) and closes the round when nobody is left.
		_take_pick(SessionService.HOST_PEER_ID, &"", 0, false, true, false)
	else:
		if dropped:
			_broadcast_status()
		_push_waiting()
	return _offer.is_holding()


## Host: player [param peer_id] is done (picked, or had nothing to pick). Closes the round when nobody is left.
func _take_pick(peer_id: int, card_id: StringName, level: int, by_timer: bool, none: bool, unknown: bool) -> void:
	if not _round_open or not _waiting.has(peer_id):
		return
	_waiting.erase(peer_id)
	_note_pick(peer_id, card_id, level, by_timer, none, false, unknown)
	_broadcast_status()
	_push_waiting()
	if _waiting.is_empty():
		_close_round(Close.ALL_PICKED)


## Host: a client's pick. Returns false when the packet is malformed (the caller rejects it).
func _on_picked(from_id: int, p: PackedByteArray) -> bool:
	if p.size() < HEADER_SIZE + PICKED_BASE_SIZE:
		return false
	var at: int = HEADER_SIZE
	var round_id: int = p.decode_u16(at)
	var flags: int = p.decode_u8(at + 2)
	var level: int = p.decode_u8(at + 3)
	var length: int = p.decode_u8(at + 4)
	var none: bool = (flags & FLAG_NONE) != 0
	if length > MAX_CARD_ID_BYTES or p.size() != HEADER_SIZE + PICKED_BASE_SIZE + length or none != (length == 0) \
			or (flags & ~(FLAG_TIMER | FLAG_NONE)) != 0:
		return false
	var by_timer: bool = (flags & FLAG_TIMER) != 0
	var card_id: StringName = StringName(p.slice(at + 5, at + 5 + length).get_string_from_utf8()) if length > 0 else &""
	var unknown_card: bool = false
	if not none:
		var card: UpgradeCardData = _pool_card(card_id)
		if card == null or level < 1 or level > card.max_level:
			# Every machine runs the same build: a card this pool lacks is a broken or forged report. The player is
			# still counted as done (their upgrades are their own machine's), so the wave is not held by it.
			unknown_card = true
			_stats["unknown"] += 1
			_anomaly("peer %d reported card %s at level %d, not in this pool; counted as done" % [from_id, card_id, level])
	if round_id == 0 or round_id != _round_id or not _members.has(from_id):
		_stats["unknown"] += 1
		_anomaly("a pick for round %d from peer %d, who is not in it (round %d is this host's last)" % [round_id,
				from_id, _round_id])
		return true
	if not _round_open:
		# The round closed at the timer before this report came: kept for the record, nothing waits on it.
		_stats["late_picks"] += 1
		_note_pick(from_id, card_id, level, by_timer, none, true, unknown_card)
		return true
	if not _waiting.has(from_id):
		if _has_pick(from_id):
			_stats["duplicates"] += 1
			_anomaly("peer %d reported a second pick for round %d; ignored" % [from_id, round_id])
			return true
		# A failed player no longer waited on still picked: kept for the record, nothing waits on it.
		_note_pick(from_id, card_id, level, by_timer, none, false, unknown_card)
		return true
	_take_pick(from_id, card_id, level, by_timer, none, unknown_card)
	return true


## Host: ends the round on every machine in it, then opens this machine's gate (after its own pick has shown).
func _close_round(reason: int) -> void:
	if not _round_open:
		return
	if reason != Close.CANCELLED:
		_stats["unreported"] += _waiting.size()
	_finish_round_state(reason)
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(CLOSE_SIZE)
	payload.encode_u16(0, _round_id)
	payload.encode_u8(2, reason)
	for peer_id: int in _members:
		if peer_id != SessionService.HOST_PEER_ID and _send(peer_id, Kind.CLOSE, payload):
			_stats["closes_sent"] += 1
	_log("round %d closed (%s)" % [_round_id, Close.find_key(reason)])
	round_closed.emit(_round_id, reason)
	if reason == Close.CANCELLED:
		_offer.cancel_round()
	else:
		_offer.end_round()


func _broadcast_status() -> void:
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(STATUS_BASE_SIZE + _waiting.size() * 4)
	payload.encode_u16(0, _round_id)
	payload.encode_u8(2, _waiting.size())
	_put_peers(payload, STATUS_BASE_SIZE, _waiting)
	for peer_id: int in _members:
		if peer_id != SessionService.HOST_PEER_ID and _send(peer_id, Kind.STATUS, payload):
			_stats["statuses_sent"] += 1


func _on_player_left(player: SessionPlayer) -> void:
	var peer_id: int = player.peer_id
	var was_waiting: bool = _round_open and _waiting.has(peer_id)
	_members.erase(peer_id)
	if not was_waiting:
		return
	_waiting.erase(peer_id)
	_stats["left"] += 1
	_log("peer %d left mid-round; no longer waited on" % peer_id)
	_broadcast_status()
	_push_waiting()
	if _waiting.is_empty():
		_close_round(Close.ALL_PICKED)


## Host, at its timer: the rest get timer_report_grace_seconds for their machine's timer pick to come in; then the
## round closes. A failed client is dropped here too, should the at-once drop have missed one.
func _check_timer() -> void:
	var now: int = Time.get_ticks_usec()
	if now < _deadline_usec:
		return
	if _drop_failed():
		_broadcast_status()
		_push_waiting()
	if _waiting.is_empty() or now >= _deadline_usec + roundi(maxf(data.timer_report_grace_seconds, 0.0) * 1000000.0):
		if not _waiting.is_empty():
			_anomaly("round %d: no timer pick from %s within %.1f s of the timer; closed without them" % [_round_id,
					_waiting, data.timer_report_grace_seconds])
		_close_round(Close.TIMER)


## Host: PlayerStateSync recorded a failed heart. A client on the waiting list is dropped at once (D4: a failed
## player gets cards but is never waited on); the host's own player stays on it until their own pick.
func _on_player_heart_failed(peer_id: int, _reason: StringName) -> void:
	if not _round_open or peer_id == SessionService.HOST_PEER_ID or not _waiting.has(peer_id):
		return
	_drop_failed_peer(peer_id)
	_broadcast_status()
	_push_waiting()
	if _waiting.is_empty():
		_close_round(Close.ALL_PICKED)


## Host: drops every failed client from the waiting list (never the host's own player). True when one was dropped;
## the caller sends the STATUS.
func _drop_failed() -> bool:
	var dropped: bool = false
	for peer_id: int in _waiting.duplicate():
		if peer_id != SessionService.HOST_PEER_ID and _is_failed(peer_id):
			_drop_failed_peer(peer_id)
			dropped = true
	return dropped


func _drop_failed_peer(peer_id: int) -> void:
	_waiting.erase(peer_id)
	_stats["failed_not_waited"] += 1
	_log("round %d: peer %d is failed; not waited on" % [_round_id, peer_id])


func _has_pick(peer_id: int) -> bool:
	for pick: Dictionary in _picks:
		if int(pick["peer"]) == peer_id:
			return true
	return false


func _is_failed(peer_id: int) -> bool:
	return _player_states != null and is_instance_valid(_player_states) and _player_states.get_failure(peer_id) != &""


func _pool_card(card_id: StringName) -> UpgradeCardData:
	var upgrades: RunUpgrades = _offer.run_upgrades
	if upgrades == null or upgrades.pool == null:
		return null
	for card: UpgradeCardData in upgrades.pool.cards:
		if card != null and card.id == card_id:
			return card
	return null


# ---- client ----------------------------------------------------------------------------------------------------

func _on_level_ready(_level_id: StringName, visit: int) -> void:
	_ready_visit = visit


## Client: the host opened a round: this machine's own cards come up (or NONE goes back).
func _on_open(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() < HEADER_SIZE + OPEN_BASE_SIZE:
		return false
	var at: int = HEADER_SIZE
	var round_id: int = p.decode_u16(at)
	var seconds: float = p.decode_float(at + 2)
	var count: int = p.decode_u8(at + 6)
	if round_id == 0 or count < 1 or count > MAX_PLAYERS or p.size() != HEADER_SIZE + OPEN_BASE_SIZE + count * 4 \
			or not is_finite(seconds) or seconds < 0.0:
		return false
	var peers: Array[int] = _get_peers(p, at + OPEN_BASE_SIZE, count)
	_stats["opens"] += 1
	var me: int = _session.get_local_peer_id()
	if not peers.has(me):
		_stats["unknown"] += 1
		_anomaly("round %d does not list this machine (peer %d); ignored" % [round_id, me])
		return true
	if _round_open:
		_anomaly("round %d opened while round %d was still open here; that one ends first" % [round_id, _round_id])
		_close_here(Close.TIMER)
	seconds = minf(seconds, maxf(data.max_pick_seconds, 0.0))
	_begin_round(round_id, peers, seconds)
	round_opened.emit(round_id, peers.duplicate())
	var drawn: int = -1
	if visit_ok:
		drawn = _offer.open_round_offer(seconds)
	else:
		_stats["stale"] += 1
		_anomaly("round %d is for visit %d (this machine has loaded %d): no cards here, answered NONE" % [round_id,
				p.decode_u16(7), _ready_visit])
	if drawn <= 0:
		_send_own_pick(&"", 0, false, true)
	_log("round %d opened: %d card(s) here, %.0f s" % [round_id, maxi(drawn, 0), seconds])
	_push_waiting()
	return true


func _on_status(p: PackedByteArray) -> bool:
	if p.size() < HEADER_SIZE + STATUS_BASE_SIZE:
		return false
	var round_id: int = p.decode_u16(HEADER_SIZE)
	var count: int = p.decode_u8(HEADER_SIZE + 2)
	if count > MAX_PLAYERS or p.size() != HEADER_SIZE + STATUS_BASE_SIZE + count * 4:
		return false
	_stats["statuses"] += 1
	if round_id != _round_id or not _round_open:
		_stats["unknown"] += 1
		_anomaly("a status for round %d (this machine's round is %d, %s)" % [round_id, _round_id,
				"open" if _round_open else "closed"])
		return true
	_waiting = _get_peers(p, HEADER_SIZE + STATUS_BASE_SIZE, count)
	_push_waiting()
	return true


func _on_close(p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + CLOSE_SIZE:
		return false
	var round_id: int = p.decode_u16(HEADER_SIZE)
	var reason: int = p.decode_u8(HEADER_SIZE + 2)
	if reason < Close.ALL_PICKED or reason > Close.CANCELLED:
		return false
	_stats["closes"] += 1
	if round_id != _round_id or not _round_open:
		_stats["unknown"] += 1
		_anomaly("a close of round %d (this machine's round is %d, %s)" % [round_id, _round_id,
				"open" if _round_open else "closed"])
		return true
	_close_here(reason)
	return true


## Client: the round ends here. A player still choosing gets the timer's card first (UpgradeOffer.end_round), which
## is reported late.
func _close_here(reason: int) -> void:
	_finish_round_state(reason)
	_log("round %d closed by the host (%s)" % [_round_id, Close.find_key(reason)])
	round_closed.emit(_round_id, reason)
	if reason == Close.CANCELLED:
		_offer.cancel_round()
	else:
		_offer.end_round()


## Client: this machine's pick (or NONE) goes to the host.
func _send_own_pick(card_id: StringName, level: int, by_timer: bool, none: bool) -> void:
	var me: int = _session.get_local_peer_id()
	_waiting.erase(me)
	_note_pick(me, card_id, level, by_timer, none, not _round_open, false)
	var id_bytes: PackedByteArray = String(card_id).to_utf8_buffer()
	if id_bytes.size() > MAX_CARD_ID_BYTES:
		_anomaly("card id %s is longer than %d bytes; reported as no card" % [card_id, MAX_CARD_ID_BYTES])
		id_bytes = PackedByteArray()
		none = true
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(PICKED_BASE_SIZE)
	payload.encode_u16(0, _round_id)
	payload.encode_u8(2, (FLAG_TIMER if by_timer else 0) | (FLAG_NONE if none else 0))
	payload.encode_u8(3, clampi(level, 0, 255))
	payload.encode_u8(4, id_bytes.size())
	payload.append_array(id_bytes)
	if _send(SessionService.HOST_PEER_ID, Kind.PICKED, payload):
		_stats["picks_sent"] += 1
	else:
		_anomaly("this player's pick for round %d could not be sent to the host" % _round_id)


# ---- both ------------------------------------------------------------------------------------------------------

## UpgradeOffer.local_picked: this machine's player picked (a click or key, or the timer), or gave up its pick
## ([param card] null: its offer could not open), which goes out as NONE.
func _on_local_picked(card: UpgradeCardData, level: int, by_timer: bool) -> void:
	if not _active:
		return
	var none: bool = card == null
	var card_id: StringName = &"" if none else card.id
	if _is_host:
		_take_pick(SessionService.HOST_PEER_ID, card_id, level, by_timer, none, false)
	elif _round_id != 0:
		_send_own_pick(card_id, level, by_timer, none)


func _on_offer_released() -> void:
	if _round_id != 0 and not _round_open:
		_released_msec = Time.get_ticks_msec()


func _on_travel_started(_from_level_id: StringName) -> void:
	_cancel_here()


func _on_run_ended(_reason: StringName) -> void:
	# The offer's own run-end cancel leaves the input hold as solo leaves its pause; the heart is let go here.
	_hold_heart(false)
	_cancel_here()


## Travel or the run ending: the offer cancels itself (its own signals); the host tells every client.
func _cancel_here() -> void:
	if not _round_open:
		return
	if _is_host:
		_close_round(Close.CANCELLED)
		return
	_finish_round_state(Close.CANCELLED)
	round_closed.emit(_round_id, Close.CANCELLED)
	_offer.cancel_round()


func _begin_round(round_id: int, members: Array[int], seconds: float) -> void:
	_round_id = round_id
	_round_open = true
	_members = members.duplicate()
	_waiting = members.duplicate()
	_picks.clear()
	_opened_msec = Time.get_ticks_msec()
	_released_msec = -1
	_close_reason = 0
	_deadline_usec = Time.get_ticks_usec() + roundi(seconds * 1000000.0)


func _finish_round_state(reason: int) -> void:
	_round_open = false
	_close_reason = reason
	_waiting.clear()
	_deadline_usec = 0
	_push_waiting()


func _note_pick(peer_id: int, card_id: StringName, level: int, by_timer: bool, none: bool, late: bool,
		unknown: bool) -> void:
	_picks.append({"peer": peer_id, "card": card_id, "level": level, "timer": by_timer, "none": none, "late": late,
			"unknown": unknown, "msec": Time.get_ticks_msec()})
	_stats["picks"] += 1
	if by_timer:
		_stats["timer_picks"] += 1
	if none:
		_stats["none_picks"] += 1
	_log("round %d: peer %d %s%s%s" % [_round_id, peer_id, "had no card" if none else "picked %s level %d" % [card_id,
			level], " by the timer" if by_timer else "", " (late)" if late else ""])
	pick_reported.emit(_round_id, peer_id, card_id, level, by_timer)


## The Waiting line on this machine: who in the round is still choosing, by the names RemotePlayer shows, this
## machine's own player left out.
func _push_waiting() -> void:
	if _offer == null or not is_instance_valid(_offer) or _session == null:
		return
	var me: int = _session.get_local_peer_id()
	var names: Array[String] = []
	for peer_id: int in _waiting:
		if peer_id != me:
			names.append(_name_of(peer_id))
	_offer.set_waiting(names)


func _name_of(peer_id: int) -> String:
	var remote: RemotePlayer = roster.get_remote_player(peer_id) if roster != null else null
	if remote != null and remote.get_display_name() != "":
		return remote.get_display_name()
	var player: SessionPlayer = _session.get_player(peer_id)
	if player != null and player.display_name != "":
		return player.display_name
	return data.unnamed_player_text


# ---- input hold (no pause) -------------------------------------------------------------------------------------

## UpgradeOffer's input blocker: holds ([param blocked] true) or lets go of this machine's player while its cards are
## up. Returns, on letting go, whether the mouse may be captured again (false when this player's heart failed in the
## meantime: the failure keeps the lock and the free mouse; false too while the player is down or rising, story 053:
## DownState unlocks and takes the mouse at the rise's end).
func _block_input(blocked: bool) -> bool:
	if blocked:
		_failed_while_blocked = false
		_owns_lock = _player != null and is_instance_valid(_player) and not _player.input_locked
		if _owns_lock:
			_player.set_input_locked(true)
		_set_blocking(true)
		return true
	_set_blocking(false)
	# Story 053: a player down or still rising keeps the lock; DownState unlocks it (and takes the mouse) at the rise's end.
	var down_here: bool = _is_down_here()
	if _owns_lock and not _failed_while_blocked and not down_here and _player != null and is_instance_valid(_player):
		_player.set_input_locked(false)
	_owns_lock = false
	return not _failed_while_blocked and not down_here


func _set_blocking(on: bool) -> void:
	_blocking = on
	set_process_input(on)
	set_physics_process(on)
	_hold_heart(on)
	if on:
		_release_blocked_actions()


## Holds ([param on] true) or lets go of this machine's own HeartRate, as solo's pause holds it: its process mode is
## disabled, so it neither drifts nor runs its danger countdown nor changes zone. A heart that has already failed is
## not held. Letting go restores the process mode it had.
func _hold_heart(on: bool) -> void:
	if on:
		if _heart_held:
			return
		_heart = _player.heart_rate if _player != null and is_instance_valid(_player) else null
		if _heart == null or not is_instance_valid(_heart) or _heart.has_ended() or _heart.get_failure_reason() != &"":
			return
		_heart_mode = _heart.process_mode
		_heart.process_mode = Node.PROCESS_MODE_DISABLED
		_heart_held = true
		_log("heart held at %.1f bpm while the cards are up" % _heart.get_rate())
		return
	if not _heart_held:
		return
	_heart_held = false
	if _heart != null and is_instance_valid(_heart):
		_heart.process_mode = _heart_mode
		_log("heart let go at %.1f bpm" % _heart.get_rate())


func _on_local_heart_failed(_reason: StringName) -> void:
	if _blocking:
		_failed_while_blocked = true


## Story 053: true while this machine's player is down, out or rising (LifeSync's DownState; none in a scene without
## LifeSync).
func _is_down_here() -> bool:
	var down_state: DownState = roster.get_node_or_null(^"LifeSync/DownState") as DownState if roster != null else null
	return down_state != null and (down_state.is_down() or down_state.is_standing_up())


## Story 053 (LifeSync): this machine's player stood up (revived, returned, or at a travel) while its cards hold the
## input. The failure no longer keeps the lock: the card hold takes the lock over (LifeSync stood the player up without
## unlocking it), so closing the cards unlocks it and recaptures the mouse, and the revived heart is held again while
## the cards are up. Does nothing while the cards do not hold the input.
func note_player_stood_up() -> void:
	if not _blocking:
		return
	_failed_while_blocked = false
	_owns_lock = _player != null and is_instance_valid(_player) and _player.input_locked
	_hold_heart(true)


func _release_blocked_actions() -> void:
	for action: StringName in _blocked_actions:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _input(event: InputEvent) -> void:
	if not _blocking:
		return
	for action: StringName in _blocked_actions:
		if event.is_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


func _physics_process(_delta: float) -> void:
	if _blocking:
		_release_blocked_actions()


func _process(_delta: float) -> void:
	if _blocking:
		_release_blocked_actions()
	var now: float = Time.get_ticks_usec() / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if _is_host and _round_open and _deadline_usec > 0:
		_check_timer()


# ---- transport -------------------------------------------------------------------------------------------------

func _on_peer_packet(from_id: int, packet: PackedByteArray) -> void:
	if not _active or packet.size() < 1 or packet.decode_u8(0) != MAGIC:
		return
	if data.debug_incoming_delay_seconds > 0.0:
		_held.append([Time.get_ticks_usec() / 1000000.0 + data.debug_incoming_delay_seconds, from_id, packet])
		return
	_accept(from_id, packet)


func _accept(from_id: int, p: PackedByteArray) -> void:
	if not _active:
		return
	if p.size() < HEADER_SIZE or p.decode_u8(1) != VERSION:
		_reject("a card packet of %d bytes, version %d, from peer %d" % [p.size(), p.decode_u8(1) if p.size() > 1 else -1,
				from_id])
		return
	var kind: int = p.decode_u8(2)
	var allowed: bool = (from_id != SessionService.HOST_PEER_ID and _session.get_player(from_id) != null) if _is_host \
			else from_id == SessionService.HOST_PEER_ID
	var takes: bool = kind in HOST_TAKES if _is_host else kind in CLIENT_TAKES
	if not allowed or not takes:
		_reject("a card packet of kind %d from peer %d (not taken here, or not from %s)" % [kind, from_id,
				"a player" if _is_host else "the host"])
		return
	_received_bytes += p.size()
	var ok: bool = true
	match kind:
		Kind.OPEN:
			ok = _on_open(p, _ready_visit >= 0 and p.decode_u16(7) == _ready_visit & 0xFFFF)
		Kind.PICKED:
			ok = _on_picked(from_id, p)
		Kind.STATUS:
			ok = _on_status(p)
		Kind.CLOSE:
			ok = _on_close(p)
	if not ok:
		_reject("a malformed card packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])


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


# ---- helpers and diagnostics -----------------------------------------------------------------------------------

func _current_visit() -> int:
	return _rotation.get_visit_index() if _rotation != null and is_instance_valid(_rotation) else 0


static func _put_peers(p: PackedByteArray, at: int, peers: Array[int]) -> void:
	for i: int in peers.size():
		p.encode_u32(at + i * 4, peers[i] & 0xFFFFFFFF)


static func _get_peers(p: PackedByteArray, at: int, count: int) -> Array[int]:
	var peers: Array[int] = []
	for i: int in count:
		peers.append(p.decode_u32(at + i * 4))
	return peers


## The round as this machine knows it: round (id; 0 before any), open, members (peer ids in it), waiting (peer ids
## still choosing), picks (one Dictionary per pick: peer, card (id, empty when none), level, timer (the timer picked
## it), none, late (came after the close), unknown (not in this pool), msec), opened_msec, released_msec (when this
## machine's gate opened after the round; -1 while it holds), close_reason (Close; 0 while open) and seconds_left (to
## the timer on this machine's clock; 0 when none). A client's picks hold only its own.
func get_round() -> Dictionary:
	var left: float = 0.0
	if _deadline_usec > 0:
		left = maxf(float(_deadline_usec - Time.get_ticks_usec()) / 1000000.0, 0.0)
	return {"round": _round_id, "open": _round_open, "members": _members.duplicate(), "waiting": _waiting.duplicate(),
			"picks": _picks.duplicate(true), "opened_msec": _opened_msec, "released_msec": _released_msec,
			"close_reason": _close_reason, "seconds_left": left}


## True while a round is open on this machine.
func is_round_open() -> bool:
	return _round_open


## Peer ids in the round still choosing (empty when no round is open).
func get_waiting_peers() -> Array[int]:
	return _waiting.duplicate()


## The picks of the current (or last) round; see get_round.
func get_picks() -> Array[Dictionary]:
	return _picks.duplicate(true)


## When this machine's gate opened after the last round (Time msec), -1 while a round holds it or before any.
func get_released_msec() -> int:
	return _released_msec


## Packets dropped as malformed, from the wrong sender or of a kind not taken here.
func get_rejected_count() -> int:
	return int(_stats["rejected"])


## Well-formed packets about a round, a player or a card this machine does not know.
func get_unknown_count() -> int:
	return int(_stats["unknown"])


## True while this machine's player is held by its cards (input lock and blocked actions). Story 053's LifeSync asks
## it before standing a player up (the cards keep the input locked until they close).
func is_blocking_input() -> bool:
	return _blocking


## True while this machine's own HeartRate is held by its cards (no drift, no danger countdown).
func is_heart_held() -> bool:
	return _heart_held


## Counters by name (host: rounds, opens_sent, statuses_sent, closes_sent, late_skipped, late_picks, duplicates, left,
## failed_not_waited, unreported; client: opens, statuses, closes, picks_sent, stale; both: picks, timer_picks,
## none_picks, rejected, unknown), plus round, sent_bytes and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["round"] = _round_id
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	return out


## True on the host.
func is_host_side() -> bool:
	return _is_host


## True while the stream runs (online, with an UpgradeOffer in the scene).
func is_active() -> bool:
	return _active


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("CARDSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("CARDSYNC anomaly: %s%s" % [text, extra])
