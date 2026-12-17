class_name ZoneSync
extends Node
## Story 050 part B (D1, the host decides; brief feature 39, "one authority decides what is slowed"): the slow-motion
## zones as every machine sees them.
##
## Made by PlayerRoster only when the Session is online (solo has no ZoneSync, and TimeZones keeps its solo path).
## - Host: its TimeZones is the authority (TimeZones.Authority.HOST). Its own player's Shift places a zone as in solo.
##   A client's Shift arrives as a REQUEST: the feet position and the duration that client's ShiftAbility computed (the
##   duration and the cooldown are the placer's, with their own upgrades). The host checks it (the placer's body is
##   here and the centre is within max_center_offset of it, the request rate, the run is on, the visit), clamps the
##   duration to max_zone_seconds and places the zone with the placer's RemotePlayer as owner (one zone per player: a
##   new one replaces the old); or answers REFUSED. Every zone its TimeZones places goes to every client as ADD; every
##   zone it removes (expiry, the placer's END, run end, level change, the placer leaving) as REMOVE.
## - Client: its TimeZones only mirrors (TimeZones.Authority.MIRROR: add_zone refuses; zones come from ADD only).
##   ShiftAbility asks through zone_requester instead of placing; the ADD that answers is bound to the ability
##   (ShiftAbility.bind_requested_zone) with this machine's Player as owner, so get_zone_id, is_caster_in_own_zone, the
##   dive hang and the slow-motion look work as in solo, a round trip after the press. A teammate's zone gets their
##   RemotePlayer as owner. The placer's own effect end removes its own mirror at once and sends END (the one removal a
##   client makes of its own accord, of its own zone); every other removal is the host's REMOVE (or, should it never
##   come, the mirror's own expiry plus mirror_expiry_grace_seconds). Refused, or unanswered after
##   request_timeout_seconds: the slow motion ends at once with no cooldown (ShiftAbility.cancel_zone_request). An ADD
##   of this player's that no slow motion waits for any more is ended at once (END).
## - Ids: the host's zone id is on the wire; a client maps it to its own TimeZones id (get_local_id, get_host_id).
## - Catch-up: when a client reports a level loaded (EnemySync's LEVEL_READY, read here as it passes; this stream sends
##   no ready of its own), the host sends it every zone up as ADD (flag catch-up), once per visit per peer (LEVEL_READY
##   resends are not caught up again). A client ignores an id it holds.
## - Story 069: a zone that follows its placer moves on every machine from that machine's copy of the placer (the
##   mirror's owner node above); no packet carries the movement. An ADD's centre is where the zone is when it is sent
##   (a catch-up sends where it has moved to), and a mirror whose owner this machine cannot find stays there.
## - D6: online no player is slowed (no player system asks the zones, and TimeZones answers 1.0 for a player owner, so
##   no player's voice is pitched). D7 lives in WorldTimeScale and ShotSync (the local hitstop).
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as ShotSync and EnemySync: a raw packet nobody
## listens to is dropped. Every kind is reliable (a zone's start and end must not be lost; a few packets per Shift).
##
## Packet (little-endian), version 1: 0 u8 magic 0x5A | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   REQUEST (client to host) u16 request id | u8 zone kind | 3 x f32 feet position | f32 duration (real s)
##   END     (client to host) u32 host zone id: the placer's slow motion ended
##   ADD     (host to all) u32 host zone id | u32 owner peer id (0 none) | u16 request id (0: the host's own, or a
##           catch-up) | u8 zone kind | 3 x f32 centre | f32 radius | f32 time scale inside | f32 real seconds left |
##           u8 flags (1 catch-up)
##   REMOVE  (host to all) u32 host zone id
##   REFUSED (host to the placer) u16 request id | u8 Refusal
## Zone kind = ZoneSyncData.zone_kinds index + 1 (the voice and look values; the radius and scale come from the host).
## A receiver drops another magic or version, a wrong size, a kind it does not take, and a sender other than the host
## (on a client) or outside the session (on the host). A client drops an ADD of a visit other than the level it has
## loaded (the catch-up brings it); the host refuses a REQUEST of another visit (STALE). Each is counted and logged,
## rate-limited. REMOVE, END and REFUSED are taken from any visit (ids never repeat within a run).

## Client: a host zone is shown here now, as [param local_id] of this machine's TimeZones.
signal zone_mirrored(host_id: int, local_id: int, owner_peer: int)
## Client: this machine's request was answered by the host's zone; [param seconds] from request to answer.
signal request_answered(request_id: int, host_id: int, seconds: float)
## Host: a teammate's zone request was refused. Client: this machine's was ([param peer_id] is this machine's).
signal request_refused(peer_id: int, request_id: int, reason: int)
## Host: a teammate's zone request was placed as [param host_id].
signal request_accepted(peer_id: int, request_id: int, host_id: int)

## Where the stream's numbers live.
const DATA_PATH: String = "res://assets/data/net/zone_sync.tres"
## Group the stream joins (probes find it here).
const GROUP: StringName = &"zone_sync"
## First byte of every packet of this stream ('Z').
const MAGIC: int = 0x5A
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 9
## Units of the header clock per second.
const TIME_UNITS_PER_SECOND: int = 10000
## A coordinate beyond this (m) is malformed.
const MAX_COORDINATE: float = 100000.0
## ADD flag: sent as a catch-up, not when the zone was placed.
const FLAG_CATCH_UP: int = 1
## REQUEST payload bytes: u16 request id, u8 zone kind, 3 x f32 feet, f32 duration.
const REQUEST_SIZE: int = 19
## END payload bytes: u32 host zone id.
const END_SIZE: int = 4
## ADD payload bytes: u32 host id, u32 owner peer, u16 request id, u8 kind, 3 x f32 centre, 3 x f32 (radius, scale,
## seconds left), u8 flags.
const ADD_SIZE: int = 36
## REMOVE payload bytes: u32 host zone id.
const REMOVE_SIZE: int = 4
## REFUSED payload bytes: u16 request id, u8 Refusal.
const REFUSED_SIZE: int = 3

## Packet kinds (byte 2).
enum Kind { REQUEST = 1, END = 2, ADD = 3, REMOVE = 4, REFUSED = 5 }
## Why the host refused a request.
enum Refusal { RATE = 1, ORIGIN = 2, MALFORMED = 3, ENDED = 4, STALE = 5, NOT_PLACED = 6 }

## The kinds the host takes, from a player in the session (read-only, so nothing is built per packet).
const HOST_TAKES: Array[int] = [Kind.REQUEST, Kind.END]
## The kinds a client takes, from the host only (read-only, so nothing is built per packet).
const CLIENT_TAKES: Array[int] = [Kind.ADD, Kind.REMOVE, Kind.REFUSED]

@export var data: ZoneSyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _zones: TimeZones = null
var _shift: ShiftAbility = null
var _rotation: LevelRotation = null
var _active: bool = false
var _is_host: bool = false
## Client: the visit whose level this machine has loaded (-1 before the first).
var _ready_visit: int = -1
## Client: host zone id -> local zone id, and back; local ids of this machine's player's zones.
var _local_by_host: Dictionary = {}
var _host_by_local: Dictionary = {}
var _own_local: Dictionary = {}
## Client: the local id being removed on the host's REMOVE (its removal sends no END).
var _removing_by_host: int = 0
## Client: the request waiting for the host (0 none) and when it was sent.
var _pending_request: int = 0
var _pending_since_usec: int = 0
var _next_request: int = 1
## Host: the request being placed (read by _on_zone_added): its peer and request id.
var _placing_peer: int = 0
var _placing_request: int = 0
## Host: the owner peer of every zone up, by zone id.
var _owner_by_zone: Dictionary = {}
## Host: when each peer's last accepted request came (usec).
var _last_request_usec: Dictionary = {}
var _last_catch_up: Dictionary = {}
## Host: the last visit each peer was caught up for (one catch-up per visit per peer, not one per LEVEL_READY resend).
var _caught_up_visits: Dictionary = {}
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
	if data == null:
		data = load(DATA_PATH) as ZoneSyncData
	if data == null:
		push_error("ZoneSync: %s is missing or not ZoneSyncData; using the built-in defaults." % DATA_PATH)
		data = ZoneSyncData.new()
	for key: String in ["requests", "accepted", "refused_rate", "refused_origin", "refused_malformed", "refused_ended",
			"refused_stale", "refused_not_placed", "adds_sent", "removes_sent", "ends", "ends_ignored", "catch_ups_sent",
			"catch_up_zones", "requests_sent", "requests_answered", "refused", "timed_out", "adds", "mirrored",
			"duplicates", "late_adds", "removes", "removes_unknown", "ends_sent", "rejected", "stale"]:
		_stats[key] = 0
	_stats["answer_seconds_max"] = 0.0
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_zones = TimeZones.find_for(self)
	_rotation = roster.level_rotation if roster != null else null
	_active = _session != null and _session.is_online() and _scene_mp != null and _zones != null and roster != null
	set_process(_active)
	if not _active:
		if _session != null and _session.is_online() and _zones == null:
			push_warning("ZoneSync: the scene has no TimeZones; no zone goes over the network.")
		return
	_is_host = _session.is_host()
	_zones.set_authority(TimeZones.Authority.HOST if _is_host else TimeZones.Authority.MIRROR)
	_zones.zone_added.connect(_on_zone_added)
	_zones.zone_removed.connect(_on_zone_removed)
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	if roster.local_player != null:
		_shift = roster.local_player.shift_ability
		if _shift == null:
			_shift = roster.local_player.get_node_or_null(^"ShiftAbility") as ShiftAbility
	if _is_host:
		_session.player_left.connect(_on_player_left)
	else:
		if _shift != null:
			_shift.zone_requester = _request_zone
		if _rotation != null:
			_rotation.level_ready.connect(_on_level_ready)
	_log("%s: zones %s, %d zone kind(s) on the wire" % ["host" if _is_host else "client",
			"decided here" if _is_host else "mirrored from the host", data.zone_kinds.size()])


func _exit_tree() -> void:
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null:
		if _session.session_ended.is_connected(_on_session_ended):
			_session.session_ended.disconnect(_on_session_ended)
		if _session.player_left.is_connected(_on_player_left):
			_session.player_left.disconnect(_on_player_left)
	if _rotation != null and is_instance_valid(_rotation) and _rotation.level_ready.is_connected(_on_level_ready):
		_rotation.level_ready.disconnect(_on_level_ready)
	_release()


func _on_session_ended(_reason: String) -> void:
	_release()


## The stream stops: the local ShiftAbility places its own zones again, and TimeZones goes back to solo (a client's
## mirrors go with it).
func _release() -> void:
	_active = false
	set_process(false)
	_held.clear()
	if _shift != null and is_instance_valid(_shift):
		_shift.zone_requester = Callable()
		if _pending_request != 0:
			_shift.cancel_zone_request(_pending_request)
	_pending_request = 0
	if _zones != null and is_instance_valid(_zones):
		if _zones.zone_added.is_connected(_on_zone_added):
			_zones.zone_added.disconnect(_on_zone_added)
		if _zones.zone_removed.is_connected(_on_zone_removed):
			_zones.zone_removed.disconnect(_on_zone_removed)
		_zones.set_authority(TimeZones.Authority.SOLO)
	_local_by_host.clear()
	_host_by_local.clear()
	_own_local.clear()
	_owner_by_zone.clear()


# ---- host ------------------------------------------------------------------------------------------------------

## Host: every zone its TimeZones places (its own player's, or a teammate's request) goes to every client.
func _on_zone_added(zone_id: int) -> void:
	if not _active or not _is_host:
		return
	var zone: TimeZones.Zone = _zones.get_zone(zone_id)
	if zone == null:
		return
	zone.owner_peer = _placing_peer if _placing_peer != 0 else _owner_peer_of(zone.owner)
	_owner_by_zone[zone_id] = zone.owner_peer
	if _kind_index(zone.data) == 0:
		# Every client would reject the ADD (kind 0): a build error, said once here instead.
		push_error("ZoneSync: zone %d's TimeZoneData (%s) is not in ZoneSyncData.zone_kinds (%s); it is not sent to the "
				% [zone_id, zone.data.resource_path if zone.data != null else "none", DATA_PATH]
				+ "clients.")
		return
	_broadcast(Kind.ADD, _add_payload(zone, _placing_request, 0))
	_stats["adds_sent"] += 1
	_log("zone %d placed for peer %d at %s, %.1f s" % [zone_id, zone.owner_peer, zone.center,
			_zones.get_time_left(zone_id)])


## Host: a zone went (expiry, END, run end, level change, a player leaving): every client removes it. Client: the map
## forgets it, and this player's own zone ended here (its effect end, run end, level change) sends END.
func _on_zone_removed(zone_id: int) -> void:
	if _is_host:
		_owner_by_zone.erase(zone_id)
		if _active and is_inside_tree():
			_broadcast(Kind.REMOVE, _u32(zone_id))
			_stats["removes_sent"] += 1
		return
	var host_id: int = int(_host_by_local.get(zone_id, 0))
	_host_by_local.erase(zone_id)
	if host_id != 0:
		_local_by_host.erase(host_id)
	var mine: bool = _own_local.has(zone_id)
	_own_local.erase(zone_id)
	if mine and host_id != 0 and zone_id != _removing_by_host and _active and is_inside_tree():
		if _send(SessionService.HOST_PEER_ID, Kind.END, _u32(host_id)):
			_stats["ends_sent"] += 1


func _on_player_left(player: SessionPlayer) -> void:
	_last_request_usec.erase(player.peer_id)
	_caught_up_visits.erase(player.peer_id)
	for zone_id: int in _owner_by_zone.keys():
		if int(_owner_by_zone[zone_id]) == player.peer_id:
			_zones.remove_zone(zone_id)


## Host: a teammate's Shift. Returns false when the packet is malformed in size (the caller rejects it).
func _on_request(from_id: int, p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + REQUEST_SIZE:
		return false
	var at: int = HEADER_SIZE
	var request_id: int = p.decode_u16(at)
	var zone_data: TimeZoneData = _zone_kind(p.decode_u8(at + 2))
	var feet: Vector3 = _get_vec3(p, at + 3)
	var seconds: float = p.decode_float(at + 15)
	_stats["requests"] += 1
	if not visit_ok or (_rotation != null and _rotation.is_traveling()):
		_stats["stale"] += 1
		_refuse(from_id, request_id, Refusal.STALE)
		return true
	if request_id == 0 or zone_data == null or not _sane(feet) or not is_finite(seconds) or seconds <= 0.0:
		_refuse(from_id, request_id, Refusal.MALFORMED)
		return true
	# Story 051: the run, not the host's own heart (online a failed heart no longer ends the run, D4).
	if _rotation != null and _rotation.run_state != null and _rotation.run_state.has_ended():
		_refuse(from_id, request_id, Refusal.ENDED)
		return true
	var now: int = Time.get_ticks_usec()
	if _last_request_usec.has(from_id) \
			and now - int(_last_request_usec[from_id]) < roundi(data.min_request_interval_seconds * 1000000.0):
		_refuse(from_id, request_id, Refusal.RATE)
		return true
	var body: RemotePlayer = roster.get_remote_player(from_id)
	if body == null or body.global_position.distance_to(feet) > data.max_center_offset:
		_refuse(from_id, request_id, Refusal.ORIGIN)
		return true
	_last_request_usec[from_id] = now
	# One zone per player: a new one replaces the old.
	for zone_id: int in _owner_by_zone.keys():
		if int(_owner_by_zone[zone_id]) == from_id:
			_zones.remove_zone(zone_id)
	_placing_peer = from_id
	_placing_request = request_id
	var placed: int = _zones.add_zone(feet, zone_data, minf(seconds, data.max_zone_seconds), body)
	_placing_peer = 0
	_placing_request = 0
	if placed == 0:
		_refuse(from_id, request_id, Refusal.NOT_PLACED)
		return true
	_stats["accepted"] += 1
	request_accepted.emit(from_id, request_id, placed)
	return true


## Host: the placer's slow motion ended; their zone goes (a zone of someone else's is left alone).
func _on_end(from_id: int, p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + END_SIZE:
		return false
	var zone_id: int = p.decode_u32(HEADER_SIZE)
	_stats["ends"] += 1
	if not _owner_by_zone.has(zone_id):
		return true
	if int(_owner_by_zone[zone_id]) != from_id:
		_stats["ends_ignored"] += 1
		_anomaly("peer %d asked to end zone %d of peer %d; ignored" % [from_id, zone_id, int(_owner_by_zone[zone_id])])
		return true
	_zones.remove_zone(zone_id)
	return true


func _refuse(peer_id: int, request_id: int, reason: int) -> void:
	var key: String = "refused_%s" % str(Refusal.find_key(reason)).to_lower()
	_stats[key] = int(_stats.get(key, 0)) + 1
	request_refused.emit(peer_id, request_id, reason)
	_anomaly("zone request %d from peer %d refused (%s)" % [request_id, peer_id, str(Refusal.find_key(reason))])
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(REFUSED_SIZE)
	payload.encode_u16(0, request_id & 0xFFFF)
	payload.encode_u8(2, reason)
	_send(peer_id, Kind.REFUSED, payload)


## Host: a client finished loading a level (EnemySync's LEVEL_READY, passing by): it gets every zone up.
func _on_enemy_packet(from_id: int, p: PackedByteArray) -> void:
	if p.size() < EnemySync.HEADER_SIZE + 2 or p.decode_u8(1) != EnemySync.VERSION \
			or p.decode_u8(2) != EnemySync.Kind.LEVEL_READY:
		return
	if from_id == SessionService.HOST_PEER_ID or _session.get_player(from_id) == null:
		return
	var visit: int = p.decode_u16(EnemySync.HEADER_SIZE)
	if visit != _current_visit() & 0xFFFF or (_rotation != null and _rotation.is_traveling()):
		return
	# Once per visit per peer: EnemySync resends LEVEL_READY until acknowledged, and each resend passes by here.
	if int(_caught_up_visits.get(from_id, -1)) >= _current_visit():
		return
	_caught_up_visits[from_id] = _current_visit()
	var ids: Array[int] = []
	for zone: TimeZones.Zone in _zones.get_zones():
		if _kind_index(zone.data) == 0:
			continue
		if _send(from_id, Kind.ADD, _add_payload(zone, 0, FLAG_CATCH_UP)):
			ids.append(zone.host_id)
	_stats["catch_ups_sent"] += 1
	_stats["catch_up_zones"] += ids.size()
	_last_catch_up = {"peer": from_id, "visit": visit, "ids": ids, "msec": Time.get_ticks_msec()}
	if not ids.is_empty():
		_log("catch-up to peer %d, visit %d: zones %s" % [from_id, visit, ids])


func _add_payload(zone: TimeZones.Zone, request_id: int, flags: int) -> PackedByteArray:
	var p: PackedByteArray = PackedByteArray()
	p.resize(ADD_SIZE)
	p.encode_u32(0, zone.host_id & 0xFFFFFFFF)
	p.encode_u32(4, zone.owner_peer & 0xFFFFFFFF)
	p.encode_u16(8, request_id & 0xFFFF)
	p.encode_u8(10, _kind_index(zone.data))
	_put_vec3(p, 11, zone.center)
	p.encode_float(23, zone.radius)
	p.encode_float(27, zone.time_scale)
	p.encode_float(31, _zones.get_time_left(zone.id))
	p.encode_u8(35, flags)
	return p


## The peer id of a zone owner on this machine: a RemotePlayer's, this machine's own for its Player, else 0.
func _owner_peer_of(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return 0
	if node is RemotePlayer:
		return (node as RemotePlayer).get_peer_id()
	if node == roster.local_player or (_shift != null and node == _shift.caster):
		return _session.get_local_peer_id()
	return 0


# ---- client ----------------------------------------------------------------------------------------------------

## Client, ShiftAbility.zone_requester: asks the host for a zone at [param feet] lasting [param seconds] real seconds.
## Returns the request id (0 when it could not be sent).
func _request_zone(feet: Vector3, seconds: float) -> int:
	if not _active or _is_host or _shift == null:
		return 0
	var kind: int = _kind_index(_shift.zone_data)
	if kind == 0:
		_anomaly("the Shift zone data is not in ZoneSyncData.zone_kinds; no zone was asked for")
		return 0
	var request_id: int = _next_request
	_next_request = _next_request % 0xFFFF + 1
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(REQUEST_SIZE)
	payload.encode_u16(0, request_id)
	payload.encode_u8(2, kind)
	_put_vec3(payload, 3, feet)
	payload.encode_float(15, seconds)
	if not _send(SessionService.HOST_PEER_ID, Kind.REQUEST, payload):
		_anomaly("zone request %d could not be sent to the host" % request_id)
		return 0
	_pending_request = request_id
	_pending_since_usec = Time.get_ticks_usec()
	_stats["requests_sent"] += 1
	_log("zone request %d at %s, %.1f s" % [request_id, feet, seconds])
	return request_id


func _on_level_ready(_level_id: StringName, visit: int) -> void:
	_ready_visit = visit


## Client: the host placed a zone (or catches this machine up): it is mirrored here.
func _on_add(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + ADD_SIZE:
		return false
	var at: int = HEADER_SIZE
	var host_id: int = p.decode_u32(at)
	var owner_peer: int = p.decode_u32(at + 4)
	var request_id: int = p.decode_u16(at + 8)
	var zone_data: TimeZoneData = _zone_kind(p.decode_u8(at + 10))
	var center: Vector3 = _get_vec3(p, at + 11)
	var radius: float = p.decode_float(at + 23)
	var inside_scale: float = p.decode_float(at + 27)
	var left: float = p.decode_float(at + 31)
	if host_id == 0 or zone_data == null or not _sane(center) or not is_finite(radius) or radius <= 0.0 \
			or radius > MAX_COORDINATE or not is_finite(inside_scale) or inside_scale < 0.0 or inside_scale > 1.0 \
			or not is_finite(left) or left < 0.0:
		return false
	if not visit_ok:
		_stats["stale"] += 1
		_anomaly("zone %d for visit %d was dropped (this machine has loaded visit %d); the catch-up brings it"
				% [host_id, p.decode_u16(7), _ready_visit])
		return true
	_stats["adds"] += 1
	if _local_by_host.has(host_id):
		_stats["duplicates"] += 1
		return true
	var mine: bool = owner_peer == _session.get_local_peer_id()
	var owner_node: Node = null
	if mine:
		owner_node = _shift.caster if _shift != null and _shift.caster != null else roster.local_player
	elif owner_peer != 0:
		owner_node = roster.get_remote_player(owner_peer)
	var local_id: int = _zones.mirror_zone(host_id, center, radius, inside_scale, zone_data, left, owner_node,
			owner_peer, data.mirror_expiry_grace_seconds)
	if local_id == 0:
		return true
	_local_by_host[host_id] = local_id
	_host_by_local[local_id] = host_id
	_stats["mirrored"] += 1
	zone_mirrored.emit(host_id, local_id, owner_peer)
	if not mine:
		return true
	_own_local[local_id] = true
	if request_id != 0 and request_id == _pending_request and _shift != null and is_instance_valid(_shift) \
			and _shift.bind_requested_zone(request_id, local_id):
		var seconds: float = float(Time.get_ticks_usec() - _pending_since_usec) / 1000000.0
		_pending_request = 0
		_stats["requests_answered"] += 1
		_stats["answer_seconds_max"] = maxf(float(_stats["answer_seconds_max"]), seconds)
		request_answered.emit(request_id, host_id, seconds)
		_log("zone request %d answered by zone %d (local %d) in %.3f s" % [request_id, host_id, local_id, seconds])
		return true
	# No slow motion waits for it any more (the request was given up, or this machine's effect is already over): this
	# player's zone ends at once (its removal sends END).
	_stats["late_adds"] += 1
	_anomaly("zone %d (request %d) of this player arrived with no slow motion waiting for it; ended" % [host_id,
			request_id])
	_zones.remove_zone(local_id)
	return true


func _on_remove(p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + REMOVE_SIZE:
		return false
	var local_id: int = int(_local_by_host.get(p.decode_u32(HEADER_SIZE), 0))
	if local_id == 0:
		_stats["removes_unknown"] += 1
		return true
	_stats["removes"] += 1
	_removing_by_host = local_id
	_zones.remove_zone(local_id)
	_removing_by_host = 0
	return true


func _on_refused(p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + REFUSED_SIZE:
		return false
	var request_id: int = p.decode_u16(HEADER_SIZE)
	var reason: int = p.decode_u8(HEADER_SIZE + 2)
	_stats["refused"] += 1
	request_refused.emit(_session.get_local_peer_id(), request_id, reason)
	_anomaly("the host refused zone request %d (%s); the slow motion ends with no cooldown" % [request_id,
			str(Refusal.find_key(reason))])
	if request_id == _pending_request:
		_pending_request = 0
		if _shift != null and is_instance_valid(_shift):
			_shift.cancel_zone_request(request_id)
	return true


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var now: float = now_usec / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if _is_host or _pending_request == 0:
		return
	if _shift == null or not is_instance_valid(_shift) or _shift.get_zone_request_id() != _pending_request:
		# The slow motion that asked is over (run end, level change): a late answer is ended when it comes.
		_pending_request = 0
		return
	if now_usec - _pending_since_usec > roundi(data.request_timeout_seconds * 1000000.0):
		var request_id: int = _pending_request
		_pending_request = 0
		_stats["timed_out"] += 1
		_anomaly("zone request %d had no answer from the host in %.1f s; the slow motion ends with no cooldown"
				% [request_id, data.request_timeout_seconds])
		_shift.cancel_zone_request(request_id)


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
		_reject("a zone packet of %d bytes, version %d, from peer %d" % [p.size(), p.decode_u8(1) if p.size() > 1 else -1,
				from_id])
		return
	var kind: int = p.decode_u8(2)
	var allowed: bool = (from_id != SessionService.HOST_PEER_ID and _session.get_player(from_id) != null) if _is_host \
			else from_id == SessionService.HOST_PEER_ID
	var takes: bool = kind in HOST_TAKES if _is_host else kind in CLIENT_TAKES
	if not allowed or not takes:
		_reject("a zone packet of kind %d from peer %d (not taken here, or not from %s)" % [kind, from_id,
				"a player" if _is_host else "the host"])
		return
	_received_bytes += p.size()
	var loaded: int = _current_visit() if _is_host else _ready_visit
	var visit_ok: bool = p.decode_u16(7) == loaded & 0xFFFF
	var ok: bool = true
	match kind:
		Kind.REQUEST:
			ok = _on_request(from_id, p, visit_ok)
		Kind.END:
			ok = _on_end(from_id, p)
		Kind.ADD:
			ok = _on_add(p, visit_ok)
		Kind.REMOVE:
			ok = _on_remove(p)
		Kind.REFUSED:
			ok = _on_refused(p)
	if not ok:
		_reject("a malformed zone packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])


## Host: to every connected client.
func _broadcast(kind: Kind, payload: PackedByteArray) -> void:
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID:
			_send(player.peer_id, kind, payload)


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
	return _rotation.get_visit_index() if _rotation != null else 0


func _kind_index(zone_data: TimeZoneData) -> int:
	if zone_data == null:
		return 0
	for i: int in data.zone_kinds.size():
		var kind: TimeZoneData = data.zone_kinds[i]
		if kind != null and (kind == zone_data or (kind.resource_path != "" and kind.resource_path == zone_data.resource_path)):
			return i + 1
	return 0


func _zone_kind(index: int) -> TimeZoneData:
	return data.zone_kinds[index - 1] if index >= 1 and index <= data.zone_kinds.size() else null


static func _u32(value: int) -> PackedByteArray:
	var p: PackedByteArray = PackedByteArray()
	p.resize(4)
	p.encode_u32(0, value & 0xFFFFFFFF)
	return p


static func _sane(v: Vector3) -> bool:
	return v.is_finite() and absf(v.x) <= MAX_COORDINATE and absf(v.y) <= MAX_COORDINATE and absf(v.z) <= MAX_COORDINATE


static func _put_vec3(p: PackedByteArray, at: int, v: Vector3) -> void:
	p.encode_float(at, v.x)
	p.encode_float(at + 4, v.y)
	p.encode_float(at + 8, v.z)


static func _get_vec3(p: PackedByteArray, at: int) -> Vector3:
	return Vector3(p.decode_float(at), p.decode_float(at + 4), p.decode_float(at + 8))


## Counters by name (host: requests, accepted, refused_rate / _origin / _malformed / _ended / _stale / _not_placed,
## adds_sent, removes_sent, ends, ends_ignored, catch_ups_sent, catch_up_zones; client: requests_sent,
## requests_answered, answer_seconds_max, refused, timed_out, adds, mirrored, duplicates, late_adds, removes,
## removes_unknown, ends_sent; both: rejected, stale), plus pending_request (client: the request id waiting, 0 none),
## zones_now (zones this machine's TimeZones holds), sent_bytes and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["pending_request"] = _pending_request
	out["zones_now"] = _zones.get_zone_count() if _zones != null and is_instance_valid(_zones) else 0
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	return out


## Every zone this machine holds now (mirrored ones on a client), one Dictionary each: local_id, host_id, center,
## radius, time_scale, owner_peer, time_left (real s) and mine (this machine's player placed it).
func get_zone_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if _zones == null or not is_instance_valid(_zones):
		return list
	var me: int = _session.get_local_peer_id() if _session != null else 0
	for zone: TimeZones.Zone in _zones.get_zones():
		list.append({"local_id": zone.id, "host_id": zone.host_id, "center": zone.center, "radius": zone.radius,
				"time_scale": zone.time_scale, "owner_peer": zone.owner_peer,
				"time_left": _zones.get_time_left(zone.id), "mine": zone.owner_peer != 0 and zone.owner_peer == me})
	return list


## This machine's TimeZones id of the host's zone [param host_id] (0 when not held). On the host the ids are the same.
func get_local_id(host_id: int) -> int:
	if _is_host:
		return host_id if _zones != null and _zones.get_zone(host_id) != null else 0
	return int(_local_by_host.get(host_id, 0))


## The host's id of this machine's zone [param local_id] (0 when unknown).
func get_host_id(local_id: int) -> int:
	if _is_host:
		return local_id if _zones != null and _zones.get_zone(local_id) != null else 0
	return int(_host_by_local.get(local_id, 0))


## Host: the last catch-up sent: {peer, visit, ids (host zone ids sent), msec}; {} before any.
func get_last_catch_up() -> Dictionary:
	return _last_catch_up


## Client: the request id waiting for the host (0 when none).
func get_pending_request() -> int:
	return _pending_request


## True on the host.
func is_host_side() -> bool:
	return _is_host


## True while the stream runs (online, with a TimeZones in the scene).
func is_active() -> bool:
	return _active


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("ZONESYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("ZONESYNC anomaly: %s%s" % [text, extra])
