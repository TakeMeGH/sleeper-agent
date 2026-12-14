class_name PlayerStateSync
extends Node
## Story 051 (brief feature 43, "each player has their own heart, substances, guns and points"; D4): the teammate
## state stream, and a failing heart reported to the host.
##
## Made by PlayerRoster only when the Session is online (solo has no PlayerStateSync, and the heart ends the run as
## before). Each machine runs its own Player (D1): its heart, substances, Shift, dive and guns run there from its own
## inputs. This stream only reports them:
## - STATE: every machine samples its own player at PlayerStateSyncData.send_rate_hz and sends it unreliable: a client
##   to the host, the host to every client. The host forwards each client's STATE to the other clients with the origin
##   overwritten by the real sender (a client can only ever report itself), in the transfer mode it came in. A zone
##   change, a danger countdown starting or stopping, and a failure also send it reliable at once (merged to at most
##   one per min_reliable_interval_seconds, a failure never delayed). Every STATE carries the whole state, so a lost
##   one is repaired by the next; a receiver keeps the newest by sequence.
## - FAILED: when this machine's heart fails (passing out or a heart attack) a client tells the host, reliable; the
##   host's own failure is recorded directly. The host records it and emits player_heart_failed, which story 053 turns
##   into the down state (D4).
## - The failed player's own machine (until story 053): HeartRate.ends_run_on_failure is set false here, so the heart
##   stops and emits only HeartRate.failed; RunState.end_run is not called (it would stop the host's waves for everyone
##   and stop a client following travel), the run end screen does not show (it pauses the tree, which on the host
##   freezes the shared world, and its PLAY AGAIN reloads the scene, which breaks the session). Instead the player is
##   held where they fell: input locked (as the solo death collapse does) and the mouse released
##   (PlayerStateSyncData.lock_input_on_failure, release_mouse_on_failure). Everyone else plays on.
##
## Every machine keeps the newest state of every teammate: get_state(peer_id) returns a TeammateState (a new object per
## accepted STATE, never changed afterwards) and teammate_state_changed(peer_id) fires on each. The RemotePlayer body
## already gets the gun in hand, reloading and consuming through the PlayerSnapshot; this stream does not drive it.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as the other streams: a raw packet nobody
## listens to is dropped.
##
## Packet (little-endian), version 1: 0 u8 magic 0x48 ('H') | 1 u8 version | 2 u8 kind | 3 u8 flags (1 sent reliable)
## | 4 u32 origin peer (the host overwrites it on a forward) | 8 u16 sequence (the origin's, wraps) | 10 payload:
##   STATE  (each machine its own; the host forwards) 0 u16 heart rate (0.1 bpm) | 2 u8 zone (HeartRate.Zone) |
##          3 u8 danger reason (0 none, 1 passed out, 2 heart attack) | 4 u16 danger seconds left (0.01 s) |
##          6 u8 failure (0 none, 1 passed out, 2 heart attack) | 7 u8 shift (ShiftState) | 8 u16 shift seconds left
##          (0.01 s: the effect's while active, the cooldown's while cooling) | 10 u8 gun in hand (PlayerSyncData
##          gun_ids index + 1, 0 none or unknown) | 11 u8 gun flags (1 Overdosed) | 12 u16 magazine | 14 s16 spare
##          (-1 infinite) | 16 u8 n | 17 n x u8 substance count (PlayerStateSyncData.substance_kinds order)
##   FAILED (client to host, reliable) 0 u8 reason (1 passed out, 2 heart attack) | 1 u8 failure number (this player's
##          failures so far, wraps; a repeat of the last one is ignored)
## A receiver drops another version, a wrong size, a value out of range, a kind it does not take, and a sender other
## than the host (on a client) or outside the session (on the host); each is counted and logged, rate-limited.

## A teammate's newest state was taken (on every machine; [param peer_id] is never this machine's own).
signal teammate_state_changed(peer_id: int)
## A teammate's state was forgotten (they left the session).
signal teammate_state_removed(peer_id: int)
## Host only: the heart of player [param peer_id] failed ([param reason] is HeartRate.REASON_PASSED_OUT or
## REASON_HEART_ATTACK). Story 053 starts that player's down state from here (D4). Fires for the host's own player too.
signal player_heart_failed(peer_id: int, reason: StringName)
## This machine's own player's heart failed (online; the run goes on).
signal local_heart_failed(reason: StringName)

## Where the stream's numbers live.
const DATA_PATH: String = "res://assets/data/net/player_state_sync.tres"
## Group the stream joins (the teammate panel and probes find it here, see find_for).
const GROUP: StringName = &"player_state_sync"
## First byte of every packet of this stream ('H', heart).
const MAGIC: int = 0x48
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 10
## Header flag: the packet was sent reliable (the host forwards it the same way).
const FLAG_RELIABLE: int = 1
## STATE payload bytes before the substance counts.
const STATE_FIXED_SIZE: int = 17
## A STATE naming more substance counts than this is malformed.
const MAX_SUBSTANCES: int = 16
## FAILED payload bytes: u8 reason, u8 failure number.
const FAILED_SIZE: int = 2
## STATE gun flag: the gun in hand is Overdosed (Jackpot grade).
const GUN_FLAG_OVERDOSED: int = 1
## Wire units of the heart rate per bpm.
const RATE_UNITS_PER_BPM: float = 10.0
## Wire units of a countdown per second.
const SECOND_UNITS: float = 100.0
## The spare value of a gun with infinite spare ammo.
const SPARE_INFINITE: int = -1
## Reasons by wire index (0 = none).
const REASONS: Array[StringName] = [&"", HeartRate.REASON_PASSED_OUT, HeartRate.REASON_HEART_ATTACK]

## Packet kinds (byte 2).
enum Kind { STATE = 1, FAILED = 2 }
## What a player's Shift is doing.
enum ShiftState { READY = 0, SLOW_MOTION = 1, SUPERSPEED = 2, COOLING = 3 }


## One player's state as the teammate panel (story 054) reads it. A new object per accepted STATE: a reference the
## panel holds is never changed under it. Read-only by contract.
class TeammateState extends RefCounted:
	## Whose state this is.
	var peer_id: int = 0
	## Heart rate (bpm, to 0.1).
	var heart_rate: float = 0.0
	## The heart's zone.
	var zone: HeartRate.Zone = HeartRate.Zone.NORMAL
	## The running danger countdown (HeartRate.REASON_*), or &"" when none runs.
	var danger_reason: StringName = &""
	## Seconds left on the danger countdown (0 when none runs).
	var danger_seconds_left: float = 0.0
	## Why their heart failed (HeartRate.REASON_*), or &"" while it beats.
	var failure: StringName = &""
	## What their Shift is doing.
	var shift: ShiftState = ShiftState.READY
	## Seconds left on the Shift effect (SLOW_MOTION, SUPERSPEED) or its cooldown (COOLING); 0 when READY.
	var shift_seconds_left: float = 0.0
	## The gun in hand (GunData.gun_id), or &"" when none or not in PlayerSyncData.gun_ids.
	var gun_id: StringName = &""
	## True when the gun in hand is Overdosed.
	var overdosed: bool = false
	## Rounds in the magazine of the gun in hand.
	var magazine: int = 0
	## Spare rounds of the gun in hand; SPARE_INFINITE (-1) for infinite spare.
	var spare: int = 0
	## Substance counts by kind (PlayerStateSyncData.substance_kinds).
	var substances: Dictionary[StringName, int] = {}
	## The sender's sequence of the STATE this came from.
	var sequence: int = 0
	## Time.get_ticks_msec() when this machine took it (0 for a state built locally).
	var received_msec: int = 0

	## True once their heart has failed.
	func is_failed() -> bool:
		return failure != &""

	## Their count of substance [param kind] (0 when unknown).
	func get_count(kind: StringName) -> int:
		return int(substances.get(kind, 0))

	## Every field as a Dictionary (probe logs).
	func to_dictionary() -> Dictionary:
		return {"peer_id": peer_id, "heart_rate": heart_rate, "zone": HeartRate.Zone.find_key(zone),
				"danger_reason": danger_reason, "danger_seconds_left": danger_seconds_left, "failure": failure,
				"shift": PlayerStateSync.ShiftState.find_key(shift), "shift_seconds_left": shift_seconds_left,
				"gun_id": gun_id, "overdosed": overdosed, "magazine": magazine, "spare": spare,
				"substances": substances.duplicate(), "sequence": sequence, "received_msec": received_msec}


@export var data: PlayerStateSyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _player: PlayerController = null
var _heart: HeartRate = null
var _shift: ShiftAbility = null
var _holder: WeaponHolder = null
var _inventory: SubstanceInventory = null
var _gun_ids: Array[StringName] = []
var _active: bool = false
var _is_host: bool = false
## This machine's STATE sequence (u16, wraps).
var _sequence: int = 0
## This machine's player's failures so far (u8, wraps).
var _failure_number: int = 0
var _reliable_pending: bool = false
var _last_reliable_usec: int = -1000000000
var _last_danger_reason: StringName = &""
## The newest state of every teammate, by peer id; their last sequence and when it was taken (usec).
var _states: Dictionary[int, TeammateState] = {}
var _last_sequence: Dictionary[int, int] = {}
var _last_taken_usec: Dictionary[int, int] = {}
## Host: every failure recorded ({peer, reason, number, msec}, oldest first), the current one by peer, and the last
## failure number taken from each peer.
var _failures: Array[Dictionary] = []
var _failed_by_peer: Dictionary[int, StringName] = {}
var _last_failure_number: Dictionary[int, int] = {}
## Host: peers whose failure was cleared (story 053) and whose STATEs may still carry it until one without a failure
## arrives; a STATE failure from them is not recorded again meanwhile.
var _cleared_until_beat: Dictionary[int, bool] = {}
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _stats: Dictionary = {}
var _sent_bytes: int = 0
var _received_bytes: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


## The PlayerStateSync of the running scene as seen from [param from_node], or null (solo, or not in a tree).
static func find_for(from_node: Node) -> PlayerStateSync:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as PlayerStateSync


## Joins GROUP, so find_for finds the stream.
func _enter_tree() -> void:
	add_to_group(GROUP)


## Online only: finds this machine's player systems, stops the heart ending the run (D4) and starts the stream.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		data = load(DATA_PATH) as PlayerStateSyncData
	if data == null:
		push_error("PlayerStateSync: %s is missing or not PlayerStateSyncData; using the built-in defaults." % DATA_PATH)
		data = PlayerStateSyncData.new()
	for key: String in ["states_sent", "states_sent_reliable", "packets_sent", "send_failed", "states_received",
			"states_forwarded", "stale", "unknown_origin", "rejected", "failures_sent", "failures_recorded",
			"failures_duplicate", "failures_from_state", "failures_not_loaded"]:
		_stats[key] = 0
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	if roster != null:
		_player = roster.local_player
		if roster.data != null:
			_gun_ids = roster.data.gun_ids
	if _player != null:
		_heart = _player.heart_rate if _player.heart_rate != null else _player.get_node_or_null(^"HeartRate") as HeartRate
		_shift = _player.shift_ability if _player.shift_ability != null \
				else _player.get_node_or_null(^"ShiftAbility") as ShiftAbility
		_holder = _player.weapon_holder if _player.weapon_holder != null \
				else _player.get_node_or_null(^"Head/Camera3D/WeaponHolder") as WeaponHolder
		_inventory = _player.get_node_or_null(^"SubstanceInventory") as SubstanceInventory
	_active = _session != null and _session.is_online() and _scene_mp != null and _heart != null
	set_physics_process(_active)
	set_process(_active)
	if not _active:
		if _session != null and _session.is_online():
			push_warning("PlayerStateSync: no local player heart; no state goes over the network.")
		return
	_is_host = _session.is_host()
	# D4: online a failing heart does not end the run; the host is told and story 053 puts the player down.
	_heart.ends_run_on_failure = false
	_heart.failed.connect(_on_local_heart_failed)
	_heart.zone_changed.connect(_on_zone_changed)
	_heart.danger_countdown_changed.connect(_on_danger_changed)
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.player_left.connect(_on_player_left)
	_session.session_ended.connect(_on_session_ended)
	_log("%s: %d-byte states at %.0f Hz (%d tick(s) apart)" % ["host" if _is_host else "client",
			HEADER_SIZE + STATE_FIXED_SIZE + data.substance_kinds.size(), data.send_rate_hz, get_ticks_per_send()])


## Disconnects from the Session, the multiplayer API and the heart.
func _exit_tree() -> void:
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null:
		if _session.player_left.is_connected(_on_player_left):
			_session.player_left.disconnect(_on_player_left)
		if _session.session_ended.is_connected(_on_session_ended):
			_session.session_ended.disconnect(_on_session_ended)
	if _heart != null and is_instance_valid(_heart):
		if _heart.failed.is_connected(_on_local_heart_failed):
			_heart.failed.disconnect(_on_local_heart_failed)
		if _heart.zone_changed.is_connected(_on_zone_changed):
			_heart.zone_changed.disconnect(_on_zone_changed)
		if _heart.danger_countdown_changed.is_connected(_on_danger_changed):
			_heart.danger_countdown_changed.disconnect(_on_danger_changed)


## The stream stops. HeartRate.ends_run_on_failure stays false: the Session takes everyone back to the menu (D3), and
## a run end screen that paused the tree on the way out could hold that up.
func _on_session_ended(_reason: String) -> void:
	_active = false
	_held.clear()
	set_process(false)
	set_physics_process(false)


func _on_player_left(player: SessionPlayer) -> void:
	var peer_id: int = player.peer_id
	_last_sequence.erase(peer_id)
	_last_taken_usec.erase(peer_id)
	_failed_by_peer.erase(peer_id)
	_last_failure_number.erase(peer_id)
	_cleared_until_beat.erase(peer_id)
	if _states.erase(peer_id):
		teammate_state_removed.emit(peer_id)


# ---- this machine's player ---------------------------------------------------------------------------------------

func _on_zone_changed(_zone: HeartRate.Zone, _previous_zone: HeartRate.Zone) -> void:
	if data.reliable_on_zone_change:
		_reliable_pending = true


func _on_danger_changed(_seconds_left: float, reason: StringName) -> void:
	if reason == _last_danger_reason:
		return
	_last_danger_reason = reason
	if data.reliable_on_danger_change:
		_reliable_pending = true


## This machine's heart failed: the host records it (its own) or is told (FAILED); the state goes out reliable now;
## the player is held where they fell until story 053's down state exists.
func _on_local_heart_failed(reason: StringName) -> void:
	_failure_number = (_failure_number + 1) & 0xFF
	_log("this player's heart failed (%s), failure %d" % [reason, _failure_number])
	local_heart_failed.emit(reason)
	if _is_host:
		_record_failure(SessionService.HOST_PEER_ID, reason, _failure_number)
	else:
		var p: PackedByteArray = PackedByteArray()
		p.resize(FAILED_SIZE)
		p.encode_u8(0, maxi(REASONS.find(reason), 0))
		p.encode_u8(1, _failure_number)
		if _send(_packet(Kind.FAILED, true, _local_peer_id(), _sequence, p), SessionService.HOST_PEER_ID, true):
			_stats["failures_sent"] += 1
		else:
			_anomaly("this player's heart failure (%s) could not be sent to the host" % reason)
	if _can_send():
		send_local_state(true)
	else:
		_reliable_pending = true
	_hold_local_player()


func _hold_local_player() -> void:
	if not data.lock_input_on_failure or _player == null or not is_instance_valid(_player):
		return
	_player.set_input_locked(true)
	if data.release_mouse_on_failure:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---- sending ----------------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _can_send():
		return
	if _reliable_pending \
			and Time.get_ticks_usec() - _last_reliable_usec >= roundi(data.min_reliable_interval_seconds * 1000000.0):
		send_local_state(true)
		return
	# Whole physics ticks apart, so the sends are evenly spaced (as the snapshot stream).
	if Engine.get_physics_frames() % get_ticks_per_send() == 0:
		send_local_state(false)


## Physics ticks between two unreliable STATEs: send_rate_hz rounded to the physics rate (6 at 60 ticks and 10 Hz).
func get_ticks_per_send() -> int:
	return maxi(1, roundi(float(Engine.physics_ticks_per_second) / maxf(data.send_rate_hz, 0.1)))


func _can_send() -> bool:
	return _active and _session.is_online() and _session.is_run_started() and not _session.is_leaving() \
			and _scene_mp.has_multiplayer_peer() \
			and _scene_mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Sends this machine's player state now, [param reliable] or not: a client to the host, the host to every client.
func send_local_state(reliable: bool) -> void:
	var state: TeammateState = build_local_state()
	if state == null:
		return
	_sequence = (_sequence + 1) & 0xFFFF
	var packet: PackedByteArray = _packet(Kind.STATE, reliable, _local_peer_id(), _sequence,
			encode_state(state, _gun_ids, data.substance_kinds))
	if _is_host:
		for player: SessionPlayer in _session.get_players():
			if player.peer_id != SessionService.HOST_PEER_ID:
				_send(packet, player.peer_id, reliable)
	else:
		_send(packet, SessionService.HOST_PEER_ID, reliable)
	_stats["states_sent"] += 1
	if reliable:
		_stats["states_sent_reliable"] += 1
		_reliable_pending = false
		_last_reliable_usec = Time.get_ticks_usec()


## This machine's player's state now, read through the player's public API (nothing in the player is changed). Null
## when the stream has no heart to read.
func build_local_state() -> TeammateState:
	if _heart == null or not is_instance_valid(_heart):
		return null
	var s: TeammateState = TeammateState.new()
	s.peer_id = _local_peer_id()
	s.heart_rate = _heart.get_rate()
	s.zone = _heart.get_zone()
	s.danger_reason = _heart.get_countdown_reason()
	s.danger_seconds_left = _heart.get_countdown_left() if s.danger_reason != &"" else 0.0
	s.failure = _heart.get_failure_reason()
	if _shift != null and is_instance_valid(_shift):
		if _shift.is_active():
			s.shift = ShiftState.SLOW_MOTION if _shift.get_active_kind() == ShiftAbility.KIND_SLOW_MOTION \
					else ShiftState.SUPERSPEED
			s.shift_seconds_left = _shift.get_effect_left()
		elif _shift.get_cooldown_left() > 0.0:
			s.shift = ShiftState.COOLING
			s.shift_seconds_left = _shift.get_cooldown_left()
	var gun: Gun = _holder.get_current_gun() if _holder != null and is_instance_valid(_holder) else null
	if gun != null and gun.data != null:
		s.gun_id = gun.data.gun_id
		s.overdosed = gun.is_overdosed()
		s.magazine = gun.magazine
		s.spare = gun.get_spare_display()
	for kind: StringName in data.substance_kinds:
		var known: bool = _inventory != null and is_instance_valid(_inventory) and kind in SubstanceInventory.KINDS
		s.substances[kind] = _inventory.get_count(kind) if known else 0
	return s


func _send(packet: PackedByteArray, peer_id: int, reliable: bool) -> bool:
	if not _active or _session.is_leaving() or not _scene_mp.has_multiplayer_peer() \
			or not _scene_mp.get_peers().has(peer_id):
		return false
	var mode: MultiplayerPeer.TransferMode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable \
			else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	var err: Error = _scene_mp.send_bytes(packet, peer_id, mode)
	if err != OK:
		_stats["send_failed"] += 1
		_anomaly("sending a %s packet to peer %d failed: %s" % [Kind.find_key(packet.decode_u8(2)), peer_id,
				error_string(err)])
		return false
	_stats["packets_sent"] += 1
	_sent_bytes += packet.size()
	return true


# ---- receiving --------------------------------------------------------------------------------------------------

func _on_peer_packet(from_id: int, packet: PackedByteArray) -> void:
	if not _active or packet.size() < 1 or packet.decode_u8(0) != MAGIC:
		return
	if data.debug_incoming_delay_seconds > 0.0:
		_held.append([Time.get_ticks_usec() / 1000000.0 + data.debug_incoming_delay_seconds, from_id, packet])
		return
	_accept(from_id, packet)


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_usec() / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)


func _accept(from_id: int, p: PackedByteArray) -> void:
	if not _active:
		return
	if p.size() < HEADER_SIZE or p.decode_u8(1) != VERSION:
		_reject("a state packet of %d bytes, version %d, from peer %d" % [p.size(),
				p.decode_u8(1) if p.size() > 1 else -1, from_id])
		return
	var kind: int = p.decode_u8(2)
	if _is_host:
		var from_player: bool = from_id != SessionService.HOST_PEER_ID and _session.get_player(from_id) != null
		if not from_player or (kind != Kind.STATE and kind != Kind.FAILED):
			_reject("a state packet of kind %d from peer %d (not a player, or not taken by the host)" % [kind, from_id])
			return
	elif from_id != SessionService.HOST_PEER_ID or kind != Kind.STATE:
		_reject("a state packet of kind %d from peer %d (not the host, or not taken by a client)" % [kind, from_id])
		return
	_received_bytes += p.size()
	if kind == Kind.STATE:
		_on_state(from_id, p)
	else:
		_on_failed(from_id, p)


func _on_state(from_id: int, p: PackedByteArray) -> void:
	var s: TeammateState = decode_state(p, HEADER_SIZE, _gun_ids, data.substance_kinds)
	if s == null:
		_reject("a malformed STATE (%d bytes) from peer %d" % [p.size(), from_id])
		return
	# The host takes the sender as the origin (a client reports only itself); a client takes the host's stamp.
	var origin: int = from_id if _is_host else int(p.decode_u32(4))
	if origin == _local_peer_id():
		return
	if _session.get_player(origin) == null:
		# A player who just left, or one this list does not know yet.
		_stats["unknown_origin"] += 1
		return
	var sequence: int = p.decode_u16(8)
	var now: int = Time.get_ticks_usec()
	if _last_sequence.has(origin) and not is_newer_sequence(sequence, _last_sequence[origin]) \
			and now - _last_taken_usec[origin] < roundi(data.sequence_reset_seconds * 1000000.0):
		_stats["stale"] += 1
		return
	if _is_host:
		_forward(origin, p)
	s.peer_id = origin
	s.sequence = sequence
	s.received_msec = Time.get_ticks_msec()
	_states[origin] = s
	_last_sequence[origin] = sequence
	_last_taken_usec[origin] = now
	_stats["states_received"] += 1
	if _is_host:
		_check_state_failure(origin, s.failure)
	teammate_state_changed.emit(origin)


## Host: a STATE that carries a failure the host has not recorded (its FAILED was never sent, or not yet arrived) is
## recorded from the STATE, as the next failure number after the last one taken from that peer: the client numbers its
## failures 1, 2, ... in the same way, so a FAILED that arrives later carries that number and counts as a duplicate.
## Dedupe: the peer has no current failure (clear_failure resets it), and after clear_failure a STATE without a
## failure must arrive first (STATEs sent before the revive still carry the old one).
func _check_state_failure(origin: int, failure: StringName) -> void:
	if failure == &"":
		_cleared_until_beat.erase(origin)
		return
	if get_failure(origin) != &"" or _cleared_until_beat.has(origin):
		return
	_stats["failures_from_state"] += 1
	_record_failure(origin, failure, (int(_last_failure_number.get(origin, 0)) + 1) & 0xFF)


## Host: passes a client's STATE on to every other client, stamped with the real sender, in the mode it came in.
func _forward(origin: int, p: PackedByteArray) -> void:
	var out: PackedByteArray = p.duplicate()
	out.encode_u32(4, origin & 0xFFFFFFFF)
	var reliable: bool = (p.decode_u8(3) & FLAG_RELIABLE) != 0
	for player: SessionPlayer in _session.get_players():
		var id: int = player.peer_id
		if id != SessionService.HOST_PEER_ID and id != origin and _send(out, id, reliable):
			_stats["states_forwarded"] += 1


## Host: a client's heart failed.
func _on_failed(from_id: int, p: PackedByteArray) -> void:
	var reason_index: int = p.decode_u8(HEADER_SIZE) if p.size() == HEADER_SIZE + FAILED_SIZE else 0
	if reason_index < 1 or reason_index >= REASONS.size():
		_reject("a malformed FAILED (%d bytes) from peer %d" % [p.size(), from_id])
		return
	_record_failure(from_id, REASONS[reason_index], p.decode_u8(HEADER_SIZE + 1))


## Host: records player [param peer_id]'s failure [param number] and emits player_heart_failed (a repeat of the last
## number taken from that player is ignored). Story 053: a client's failure counts only once that client has loaded
## the host's current level visit (_client_has_loaded); before that it is not recorded (see there).
func _record_failure(peer_id: int, reason: StringName, number: int) -> void:
	if peer_id != SessionService.HOST_PEER_ID and not _client_has_loaded(peer_id):
		# Neither the failure nor its number is kept: the client's next real failure (numbered afresh by a new game
		# scene after a Restart) is recorded. Its STATEs still carrying this failure are ignored until one beats.
		_stats["failures_not_loaded"] += 1
		_cleared_until_beat[peer_id] = true
		_log("player %d's heart failure (%s, failure %d) came before they loaded this visit; not recorded" % [peer_id,
				reason, number])
		return
	if int(_last_failure_number.get(peer_id, -1)) == number:
		_stats["failures_duplicate"] += 1
		return
	_last_failure_number[peer_id] = number
	_failed_by_peer[peer_id] = reason
	_failures.append({"peer": peer_id, "reason": reason, "number": number, "msec": Time.get_ticks_msec()})
	_stats["failures_recorded"] += 1
	_log("player %d's heart failed (%s), failure %d" % [peer_id, reason, number])
	player_heart_failed.emit(peer_id, reason)


# ---- wire format ------------------------------------------------------------------------------------------------

## A packet of this stream: the header, then [param payload].
static func _packet(kind: Kind, reliable: bool, origin: int, sequence: int, payload: PackedByteArray) -> PackedByteArray:
	var p: PackedByteArray = PackedByteArray()
	p.resize(HEADER_SIZE)
	p.encode_u8(0, MAGIC)
	p.encode_u8(1, VERSION)
	p.encode_u8(2, kind)
	p.encode_u8(3, FLAG_RELIABLE if reliable else 0)
	p.encode_u32(4, origin & 0xFFFFFFFF)
	p.encode_u16(8, sequence & 0xFFFF)
	p.append_array(payload)
	return p


## The STATE payload of [param s]; the gun by its index in [param gun_ids], the counts in [param kinds] order.
static func encode_state(s: TeammateState, gun_ids: Array[StringName], kinds: Array[StringName]) -> PackedByteArray:
	var n: int = mini(kinds.size(), MAX_SUBSTANCES)
	var p: PackedByteArray = PackedByteArray()
	p.resize(STATE_FIXED_SIZE + n)
	p.encode_u16(0, clampi(roundi(s.heart_rate * RATE_UNITS_PER_BPM), 0, 0xFFFF))
	p.encode_u8(2, clampi(int(s.zone), 0, 0xFF))
	p.encode_u8(3, maxi(REASONS.find(s.danger_reason), 0))
	p.encode_u16(4, clampi(roundi(s.danger_seconds_left * SECOND_UNITS), 0, 0xFFFF))
	p.encode_u8(6, maxi(REASONS.find(s.failure), 0))
	p.encode_u8(7, clampi(int(s.shift), 0, 0xFF))
	p.encode_u16(8, clampi(roundi(s.shift_seconds_left * SECOND_UNITS), 0, 0xFFFF))
	p.encode_u8(10, gun_ids.find(s.gun_id) + 1 if s.gun_id != &"" else 0)
	p.encode_u8(11, GUN_FLAG_OVERDOSED if s.overdosed else 0)
	p.encode_u16(12, clampi(s.magazine, 0, 0xFFFF))
	p.encode_s16(14, clampi(s.spare, SPARE_INFINITE, 0x7FFF))
	p.encode_u8(16, n)
	for i: int in n:
		p.encode_u8(STATE_FIXED_SIZE + i, clampi(s.get_count(kinds[i]), 0, 0xFF))
	return p


## The state in a STATE payload starting at byte [param at] of [param p], or null when it is malformed (a wrong size
## or a value out of range). peer_id, sequence and received_msec are left for the caller.
static func decode_state(p: PackedByteArray, at: int, gun_ids: Array[StringName], kinds: Array[StringName]) -> TeammateState:
	if p.size() < at + STATE_FIXED_SIZE:
		return null
	var n: int = p.decode_u8(at + 16)
	if n > MAX_SUBSTANCES or p.size() != at + STATE_FIXED_SIZE + n:
		return null
	var zone: int = p.decode_u8(at + 2)
	var danger: int = p.decode_u8(at + 3)
	var failure: int = p.decode_u8(at + 6)
	var shift: int = p.decode_u8(at + 7)
	var gun: int = p.decode_u8(at + 10)
	var spare: int = p.decode_s16(at + 14)
	if zone > HeartRate.Zone.HIGH or danger >= REASONS.size() or failure >= REASONS.size() \
			or shift > ShiftState.COOLING or gun > gun_ids.size() or spare < SPARE_INFINITE:
		return null
	var s: TeammateState = TeammateState.new()
	s.heart_rate = p.decode_u16(at) / RATE_UNITS_PER_BPM
	s.zone = zone as HeartRate.Zone
	s.danger_reason = REASONS[danger]
	s.danger_seconds_left = p.decode_u16(at + 4) / SECOND_UNITS
	s.failure = REASONS[failure]
	s.shift = shift as ShiftState
	s.shift_seconds_left = p.decode_u16(at + 8) / SECOND_UNITS
	s.gun_id = gun_ids[gun - 1] if gun > 0 else &""
	s.overdosed = (p.decode_u8(at + 11) & GUN_FLAG_OVERDOSED) != 0
	s.magazine = p.decode_u16(at + 12)
	s.spare = spare
	for i: int in n:
		if i < kinds.size():
			s.substances[kinds[i]] = p.decode_u8(at + STATE_FIXED_SIZE + i)
	return s


## True when u16 sequence [param a] is newer than [param b] (wrap-aware: up to half the range ahead).
static func is_newer_sequence(a: int, b: int) -> bool:
	var d: int = (a - b) & 0xFFFF
	return d != 0 and d < 0x8000


# ---- the teammate panel's API (story 054) and probes ------------------------------------------------------------

## The newest state of teammate [param peer_id], or null when none has arrived (or they left).
func get_state(peer_id: int) -> TeammateState:
	return _states.get(peer_id, null) as TeammateState


## The newest state of every teammate, by peer id (a copy of the table; the states themselves are never changed).
func get_states() -> Dictionary[int, TeammateState]:
	var copy: Dictionary[int, TeammateState] = {}
	for peer_id: int in _states:
		copy[peer_id] = _states[peer_id]
	return copy


## The peer ids of every teammate with a state, in arrival order of their first.
func get_teammate_ids() -> Array[int]:
	var ids: Array[int] = []
	ids.assign(_states.keys())
	return ids


## Seconds since teammate [param peer_id]'s newest state arrived, or -1.0 when none has.
func get_state_age_seconds(peer_id: int) -> float:
	var s: TeammateState = get_state(peer_id)
	return -1.0 if s == null else (Time.get_ticks_msec() - s.received_msec) / 1000.0


## This machine's own player's state as it would be sent now (null when inactive).
func get_local_state() -> TeammateState:
	return build_local_state() if _active else null


## Host: every failure recorded this run, oldest first: {peer, reason, number, msec}.
func get_failures() -> Array[Dictionary]:
	return _failures.duplicate()


## Host: why player [param peer_id]'s heart failed, or &"" when it has not (or clear_failure was called since).
func get_failure(peer_id: int) -> StringName:
	return _failed_by_peer.get(peer_id, &"")


## Host, story 053: true once client [param peer_id] has loaded the host's current level visit (EnemySync's
## LEVEL_READY). Until then a failure from them belongs to a level, or a whole game scene, this host has left: a STATE or
## FAILED from the client's previous run still in flight after a Restart (the new run starts at visit 0 again, and the
## new EnemySync knows no client yet), or a failure during the client's own travel, which LifeSync on that client does
## not count as a down either (it ends that window when its new level is ready, the moment it sends LEVEL_READY on the
## same reliable channel). True without an EnemySync (nothing to tell).
func _client_has_loaded(peer_id: int) -> bool:
	var rotation: LevelRotation = roster.level_rotation if roster != null else null
	var sync: EnemySync = rotation.spawner.get_net_sync() if rotation != null and rotation.spawner != null else null
	return sync == null or sync.get_ready_visit(peer_id) >= rotation.get_visit_index()


## Host, for story 053: player [param peer_id] is back up (revived or returned); a later failure is recorded anew.
func clear_failure(peer_id: int) -> void:
	if _failed_by_peer.erase(peer_id):
		_cleared_until_beat[peer_id] = true


## Counters by name: states_sent, states_sent_reliable, packets_sent (forwards and FAILED included), send_failed,
## states_received, states_forwarded (host), stale, unknown_origin, rejected, failures_sent (client),
## failures_recorded, failures_duplicate and failures_from_state (host: recorded from a STATE whose FAILED had not
## come), failures_not_loaded (host, story 053: a client's failure from before it loaded the current visit, not
## recorded); plus sent_bytes, received_bytes and teammates (states held).
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	out["teammates"] = _states.size()
	return out


## True on the host.
func is_host_side() -> bool:
	return _is_host


## True while the stream runs (online, with a local player).
func is_active() -> bool:
	return _active


func _local_peer_id() -> int:
	return _session.get_local_peer_id() if _session != null else SessionService.HOST_PEER_ID


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("PLAYERSTATE %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("PLAYERSTATE anomaly: %s%s" % [text, extra])
