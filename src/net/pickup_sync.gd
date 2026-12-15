class_name PickupSync
extends Node
## Story 051 part B (D1, the host decides; D5, Max Ammo fills every player's guns): enemy drops and who takes them, as
## every machine sees them.
##
## Made by PlayerRoster only when the Session is online (solo has no PickupSync: EnemyBase._spawn_drops and DropPickup
## keep today's path, the one player collecting within pickup_radius).
## - Host: EnemyBase rolls the drops as in solo, asking is_ammo_allowed() (story 025 online: ammo drops while ANY player
##   carries a gun besides the pistol; each client reports its own with CARRY), and hands each new DropPickup to
##   track_host_pickup. Every pickup goes to every client as SPAWN. The pickup never collects by itself
##   (DropPickup.net_decided): every physics frame this stream tests it against every player, the host's own Player
##   and each RemotePlayer where the host draws it, with today's rule (within DropData.pickup_radius across the floor
##   and pickup_height_tolerance up or down). A failed player is skipped: the host's own when its heart has ended
##   (HeartRate.has_ended: online, that player's heart failed), a teammate when PlayerStateSync has their failure (the
##   host's record, or their latest state) or they are not targetable (down). The nearest player inside takes it.
##   - The host's own player: DropPickup.collect as in solo (counts and limits, sound, banner); nothing added (full)
##     leaves it on the ground, as today.
##   - A teammate: the pickup is held for them (nobody else is offered it, and it neither expires nor falls to the cap)
##     and GIVE goes to their machine, which adds it to its own player's kit (DropPickup.add_kind_to: its own
##     WeaponHolder / SubstanceInventory, so its own counts and limits apply) and answers ANSWER: TAKEN, or FULL when
##     nothing fit (today's rule: a full player does not take it), STALE or ENDED. The answer is how the host knows.
##     TAKEN removes it here; anything else lets it go (that teammate is asked again after decline_retry_seconds,
##     others at once); no answer within offer_timeout_seconds lets it go too.
##   Every removal goes to every client as REMOVE with its reason: TAKEN (with the taker), EXPIRED (the host's expiry
##   is the one that counts) or GONE (the pickup cap evicted it, or its level was freed).
## - Client: its copies only show (DropPickup.spawn_copy: the host's resting point and age, so the bob, spin and blink
##   match; no floor probe, no cap, never collects). A SPAWN or REMOVE is drawn when this machine's view of the host
##   clock reaches its stamp, an interpolation delay behind (the enemies' delay, so a drop appears as its enemy's puppet
##   falls). A GIVE is applied at once: it is this player's own pickup. A copy whose REMOVE never comes goes by itself
##   copy_expiry_grace_seconds after its lifetime.
## - Effects. The taker hears today's pickup sound (and for Max Ammo sees the banner and hears the sting), as in solo.
##   Every other machine: a teammate's ammo or dose take plays the pickup sound at the pickup, in 3D (data can switch
##   it to today's flat sound); a Max Ammo take fills this machine's own player's guns (WeaponHolder.fill_all_spare)
##   and shows the banner and plays the sting, whoever took it; a Max Ammo expiry plays its fizzle and puff.
## - Catch-up: when a client reports a level loaded (EnemySync's LEVEL_READY, read here as it passes, as ZoneSync
##   does), the host sends it every pickup on the ground as SPAWN (flag catch-up, with its age), once per visit per
##   peer. A client shows a catch-up at once and ignores an id it holds or has seen go.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as the other streams: a raw packet nobody listens
## to is dropped. Every kind is reliable (a pickup's appearance, take and removal must not be lost; a few per kill).
##
## Packet (little-endian), version 1: 0 u8 magic 0x55 | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   SPAWN  (host to all)       u32 pickup id | u8 pickup kind | 3 x f32 resting point | f32 age (s) | u8 flags
##                              (1 catch-up)
##   REMOVE (host to all)       u32 pickup id | u8 pickup kind | u8 Reason | u32 taker peer id (0 none)
##   GIVE   (host to the taker) u32 pickup id | u8 pickup kind
##   ANSWER (taker to host)     u32 pickup id | u8 Answer
##   CARRY  (client to host)    u8 1 when this player carries a gun besides the pistol, else 0
## Pickup kind = PickupSyncData.pickup_kinds index + 1. A receiver drops another magic or version, a wrong size, a kind
## it does not take, and a sender other than the host (on a client) or outside the session (on the host); each is
## counted and logged, rate-limited. A client drops a SPAWN of a visit other than the level it has loaded (the catch-up
## brings it) and answers a GIVE of another visit STALE. REMOVE, ANSWER and CARRY are taken from any visit (pickup ids
## never repeat within a run).

## Host: [param peer_id] took pickup [param id]. Client: this machine took it, or drew a teammate's take of it.
signal pickup_taken(id: int, pickup_kind: StringName, peer_id: int)
## Any machine: pickup [param id] left this machine's ground ([param reason] is a Reason).
signal pickup_removed(id: int, reason: int)
## Any machine: a Max Ammo filled this machine's own player's guns ([param filled]: slot -> rounds added; empty when
## they were already full). [param taker_peer] took it.
signal max_ammo_filled(id: int, taker_peer: int, filled: Dictionary)

## Where the stream's numbers live.
const DATA_PATH: String = "res://assets/data/net/pickup_sync.tres"
## Group the stream joins (EnemyBase and probes find it here).
const GROUP: StringName = &"pickup_sync"
## First byte of every packet of this stream ('U').
const MAGIC: int = 0x55
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 9
## Units of the header clock per second.
const TIME_UNITS_PER_SECOND: int = 10000
## A coordinate beyond this (m) is malformed.
const MAX_COORDINATE: float = 100000.0
## SPAWN flag: sent as a catch-up, not when the pickup dropped.
const FLAG_CATCH_UP: int = 1
## SPAWN payload bytes: u32 id, u8 kind, 3 x f32 resting point, f32 age, u8 flags.
const SPAWN_SIZE: int = 22
## REMOVE payload bytes: u32 id, u8 kind, u8 reason, u32 taker.
const REMOVE_SIZE: int = 10
## GIVE payload bytes: u32 id, u8 kind.
const GIVE_SIZE: int = 5
## ANSWER payload bytes: u32 id, u8 answer.
const ANSWER_SIZE: int = 5
## CARRY payload bytes: u8 carries a non-pistol gun.
const CARRY_SIZE: int = 1

## Packet kinds (byte 2).
enum Kind { SPAWN = 1, REMOVE = 2, GIVE = 3, ANSWER = 4, CARRY = 5 }
## Why a pickup left the ground.
enum Reason { TAKEN = 1, EXPIRED = 2, GONE = 3 }
## A taker's answer to GIVE.
enum Answer { TAKEN = 1, FULL = 2, STALE = 3, ENDED = 4 }

## The kinds the host takes, from a player in the session (read-only, so nothing is built per packet).
const HOST_TAKES: Array[int] = [Kind.ANSWER, Kind.CARRY]
## The kinds a client takes, from the host only (read-only, so nothing is built per packet).
const CLIENT_TAKES: Array[int] = [Kind.SPAWN, Kind.REMOVE, Kind.GIVE]


## Host: one pickup on the ground, decided here.
class HostPickup:
	## The host's pickup.
	var pickup: DropPickup
	## Stream id (1 and up, never repeated within a run).
	var id: int = 0
	## The pickup's kind.
	var kind: StringName = &""
	## The teammate it is offered to (0 none).
	var offered_to: int = 0
	## When the offer went (usec).
	var offer_usec: int = 0
	## peer id -> usec before which that peer is not offered it again (FULL, STALE, ENDED or no answer).
	var retry_after: Dictionary[int, int] = {}


@export var data: PickupSyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _rotation: LevelRotation = null
var _active: bool = false
var _is_host: bool = false
## Client: SPAWN and REMOVE draw delay (s); set in _ready from data (EnemySyncData's delay, or data.draw_delay_seconds).
var _draw_delay: float = 0.0
# host
var _next_id: int = 1
## Host: id -> HostPickup.
var _tracks: Dictionary[int, HostPickup] = {}
## Host: peer id -> that player's last CARRY.
var _carry: Dictionary[int, bool] = {}
## Host: peer id -> the last visit that peer was caught up for.
var _caught_up_visits: Dictionary[int, int] = {}
var _last_catch_up: Dictionary = {}
# client
## Client: the visit whose level this machine has loaded (-1 before the first).
var _ready_visit: int = -1
## Client: id -> DropPickup copy on the ground (an entry can hold a freed copy until _copy_of or a prune meets it).
var _copies: Dictionary[int, DropPickup] = {}
## Client: id -> the visit (_ready_visit) when it was removed or taken here; a later SPAWN of one is not shown. Ids of
## earlier visits are pruned on each level ready.
var _gone: Dictionary[int, int] = {}
## Client: id -> the visit when this machine added it through a GIVE it answered TAKEN. A repeated GIVE of it (the host
## re-offered after the answer came late) answers TAKEN again and adds nothing. Pruned with a visit of margin.
var _given: Dictionary[int, int] = {}
## Client: [t (s on the host clock since _first_stamp), kind, payload], in arrival (= stamp) order.
var _queue: Array[Array] = []
var _first_stamp: int = -1
var _offsets: PackedFloat64Array = PackedFloat64Array()
var _sent_carry: int = -1
# both
var _takes: Array[Dictionary] = []
var _removals: Array[Dictionary] = []
var _fills: Array[Dictionary] = []
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _stats: Dictionary = {}
var _sent_bytes: int = 0
var _received_bytes: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


## Joins GROUP, so EnemyBase (find_host_stream) and probes find the stream.
func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After the players have moved this physics tick, so the take test sees this tick's positions.
	process_physics_priority = 100
	if data == null:
		data = load(DATA_PATH) as PickupSyncData
	if data == null:
		push_error("PickupSync: %s is missing or not PickupSyncData; using the built-in defaults." % DATA_PATH)
		data = PickupSyncData.new()
	for key: String in ["spawned", "spawns_sent", "offers", "takes_local", "takes_remote", "declines_full",
			"declines_stale", "declines_ended", "offer_timeouts", "late_answers", "expiries", "evictions", "removes_sent",
			"catch_ups_sent", "catch_up_pickups", "carry_received", "spawns_received", "copies_shown", "duplicates",
			"removes_received", "removes_unknown", "gives", "gives_taken", "gives_full", "gives_stale", "gives_ended",
			"copy_expiries", "carry_sent", "stale", "rejected", "max_ammo_fills", "late_answers_accepted",
			"gives_repeated", "max_ammo_fills_skipped"]:
		_stats[key] = 0
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_rotation = roster.level_rotation if roster != null else null
	_active = _session != null and _session.is_online() and _scene_mp != null and roster != null \
			and data.drop_data != null
	set_process(_active)
	set_physics_process(false)
	if not _active:
		if _session != null and _session.is_online() and data.drop_data == null:
			push_warning("PickupSync: %s names no drop_data; drops stay the host's alone." % DATA_PATH)
		return
	_is_host = _session.is_host()
	_draw_delay = data.draw_delay_seconds
	if not _is_host and _rotation != null and _rotation.is_level_ready() and not _rotation.is_traveling():
		# Made after this machine's level finished loading: its level_ready has passed, so the visit is taken from here.
		_ready_visit = _rotation.get_visit_index()
	if data.use_enemy_draw_delay:
		var enemy_data: EnemySyncData = load(EnemySync.DATA_PATH) as EnemySyncData
		if enemy_data != null:
			_draw_delay = enemy_data.interpolation_delay_seconds
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	if _is_host:
		_session.player_left.connect(_on_player_left)
		set_physics_process(true)
	elif _rotation != null:
		_rotation.level_ready.connect(_on_level_ready)
	_log("%s: drops %s, drawn %.0f ms behind" % ["host" if _is_host else "client",
			"decided here" if _is_host else "shown from the host", _draw_delay * 1000.0])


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


## The stream stops: the host's pickups go back to today's rule (its own player collects them); a client's copies are
## left to expire on their own.
func _release() -> void:
	_active = false
	set_process(false)
	set_physics_process(false)
	_held.clear()
	_queue.clear()
	for id: int in _tracks:
		var track: HostPickup = _tracks[id]
		if is_instance_valid(track.pickup):
			track.pickup.net_decided = false
			track.pickup.expiry_held = false
	_tracks.clear()


## The host's stream when this machine hosts an online run, else null (solo, or a client): EnemyBase asks it.
static func find_host_stream(tree: SceneTree) -> PickupSync:
	if tree == null:
		return null
	var sync: PickupSync = tree.get_first_node_in_group(GROUP) as PickupSync
	return sync if sync != null and sync.is_active() and sync.is_host_side() else null


# ---- host ------------------------------------------------------------------------------------------------------

## Host, story 025 online: true while any player carries a gun besides the pistol, this machine's own (no WeaponHolder
## = allowed, as in solo) or a teammate whose last CARRY said so. Ammo on the ground is anyone's to take, so it is worth
## dropping while anyone can use it; the killer's guns alone would starve a teammate with a shotgun whenever a
## pistol-only player got the kill.
func is_ammo_allowed() -> bool:
	var me: PlayerController = roster.local_player if roster != null else null
	var holder: WeaponHolder = me.weapon_holder if me != null and is_instance_valid(me) else null
	if holder == null or holder.has_non_pistol():
		return true
	for peer: int in _carry:
		if bool(_carry[peer]) and _session.get_player(peer) != null:
			return true
	return false


## Host (EnemyBase._spawn_drops): [param pickup] is on the ground. It gets a stream id, is decided here from now on
## (it never collects by itself) and goes to every client as SPAWN.
func track_host_pickup(pickup: DropPickup) -> void:
	if not _active or not _is_host or pickup == null or not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
		return
	if _kind_index(pickup.kind) == 0:
		_anomaly("pickup kind %s is not in PickupSyncData.pickup_kinds (%s); it stays the host's alone" % [pickup.kind,
				DATA_PATH])
		return
	var track: HostPickup = HostPickup.new()
	track.pickup = pickup
	track.id = _next_id
	_next_id = _next_id % 0xFFFFFFFF + 1
	track.kind = pickup.kind
	pickup.net_id = track.id
	pickup.net_decided = true
	pickup.expired.connect(_on_host_expired.bind(track.id))
	pickup.tree_exiting.connect(_on_host_pickup_exiting.bind(track.id))
	pickup.max_ammo_collected.connect(_on_host_max_ammo.bind(track.id))
	_tracks[track.id] = track
	_stats["spawned"] += 1
	_stats["spawns_sent"] += _broadcast(Kind.SPAWN, _spawn_payload(track, 0))
	_log("pickup %d (%s) dropped at %s" % [track.id, track.kind, pickup.global_position])


func _physics_process(_delta: float) -> void:
	if not _active or not _is_host or _tracks.is_empty():
		return
	var now: int = Time.get_ticks_usec()
	var players: Array[Array] = _host_candidates()
	for id: int in _tracks.keys():
		var track: HostPickup = _tracks.get(id) as HostPickup
		if track == null or not is_instance_valid(track.pickup) or track.pickup.is_queued_for_deletion() \
				or not track.pickup.is_inside_tree():
			continue
		if track.offered_to != 0:
			if now - track.offer_usec > roundi(data.offer_timeout_seconds * 1000000.0):
				_stats["offer_timeouts"] += 1
				_anomaly("pickup %d: peer %d did not answer in %.1f s; let go" % [id, track.offered_to,
						data.offer_timeout_seconds])
				_release_offer(track, now)
			continue
		var taker: Array = _nearest_inside(track, players, now)
		if taker.is_empty():
			continue
		var peer: int = int(taker[1])
		if peer == _session.get_local_peer_id():
			_take_local(track)
		else:
			_offer(track, peer, now)


## Host: every player who may take a pickup now, [node, peer id]: this machine's own player unless its heart has
## ended (solo's rule; online it means this player's heart failed), and every teammate drawn here who is targetable
## (not down) and whose heart has not failed (_teammate_failed).
func _host_candidates() -> Array[Array]:
	var out: Array[Array] = []
	var me: PlayerController = roster.local_player
	if me != null and is_instance_valid(me) and me.is_inside_tree() and not _run_over(me):
		out.append([me, _session.get_local_peer_id()])
	var states: PlayerStateSync = PlayerStateSync.find_for(self)
	for remote: RemotePlayer in roster.get_remote_players():
		if is_instance_valid(remote) and remote.is_inside_tree() and remote.has_state() and remote.is_targetable() \
				and not _teammate_failed(states, remote.get_peer_id()):
			out.append([remote, remote.get_peer_id()])
	return out


## Host: true when teammate [param peer_id]'s heart has failed, by part A's PlayerStateSync: the failure the host
## recorded (get_failure, cleared on a revive), or their latest state says so. False without the stream.
static func _teammate_failed(states: PlayerStateSync, peer_id: int) -> bool:
	if states == null or not states.is_active():
		return false
	if states.get_failure(peer_id) != &"":
		return true
	var state: PlayerStateSync.TeammateState = states.get_state(peer_id)
	return state != null and state.is_failed()


## Host: the nearest player inside the pickup's reach (today's rule), [node, peer id], or [] when none.
func _nearest_inside(track: HostPickup, players: Array[Array], now: int) -> Array:
	var drops: DropData = track.pickup.get_drop_data()
	var at: Vector3 = track.pickup.global_position
	var best: Array = []
	var best_distance: float = INF
	for entry: Array in players:
		if now < int(track.retry_after.get(int(entry[1]), 0)):
			continue
		var offset: Vector3 = (entry[0] as Node3D).global_position - at
		var distance: float = Vector2(offset.x, offset.z).length()
		if distance <= drops.pickup_radius and absf(offset.y) <= drops.pickup_height_tolerance \
				and distance < best_distance:
			best = entry
			best_distance = distance
	return best


## Host: this machine's own player takes it as in solo (collect: counts, limits, sound, banner). Nothing added leaves
## it on the ground, as today.
func _take_local(track: HostPickup) -> void:
	if not track.pickup.collect(roster.local_player):
		return
	var me: int = _session.get_local_peer_id()
	_tracks.erase(track.id)
	_stats["takes_local"] += 1
	_note_take(track.id, track.kind, me)
	_finish_removal(track.id, track.kind, Reason.TAKEN, me)


## Host: GIVE to the teammate standing on it; it is held for them until they answer.
func _offer(track: HostPickup, peer: int, now: int) -> void:
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(GIVE_SIZE)
	payload.encode_u32(0, track.id & 0xFFFFFFFF)
	payload.encode_u8(4, _kind_index(track.kind))
	if not _send(peer, Kind.GIVE, payload):
		track.retry_after[peer] = now + roundi(data.decline_retry_seconds * 1000000.0)
		return
	track.offered_to = peer
	track.offer_usec = now
	track.pickup.expiry_held = true
	_stats["offers"] += 1
	_log("pickup %d (%s) offered to peer %d" % [track.id, track.kind, peer])


## Host: the offer ends without a take; that peer waits decline_retry_seconds before it is offered again.
func _release_offer(track: HostPickup, now: int) -> void:
	if track.offered_to != 0:
		track.retry_after[track.offered_to] = now + roundi(data.decline_retry_seconds * 1000000.0)
	track.offered_to = 0
	if is_instance_valid(track.pickup):
		track.pickup.expiry_held = false


## Host: a teammate's answer to GIVE. Returns false when the packet is malformed in size.
func _on_answer(from_id: int, p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + ANSWER_SIZE:
		return false
	var id: int = p.decode_u32(HEADER_SIZE)
	var answer: int = p.decode_u8(HEADER_SIZE + 4)
	if answer < Answer.TAKEN or answer > Answer.ENDED:
		return false
	var track: HostPickup = _tracks.get(id) as HostPickup
	if track != null and answer == Answer.TAKEN and track.offered_to == 0:
		# The answer came after the offer timed out, and nobody else holds it: the take stands (the taker has already
		# added it), so it goes the usual take path instead of being offered and added again.
		_stats["late_answers_accepted"] += 1
		_anomaly("peer %d answered TAKEN for pickup %d after its offer timed out; the take stands" % [from_id, id])
		track.offered_to = from_id
	if track == null or track.offered_to != from_id:
		_stats["late_answers"] += 1
		_anomaly("peer %d answered %s for pickup %d after the host had let it go%s" % [from_id,
				str(Answer.find_key(answer)), id, " (a second grant)" if answer == Answer.TAKEN else ""])
		return true
	if answer != Answer.TAKEN:
		_stats["declines_%s" % str(Answer.find_key(answer)).to_lower()] += 1
		_log("pickup %d: peer %d answered %s" % [id, from_id, str(Answer.find_key(answer))])
		_release_offer(track, Time.get_ticks_usec())
		return true
	_tracks.erase(id)
	_stats["takes_remote"] += 1
	_note_take(id, track.kind, from_id)
	var pickup: DropPickup = track.pickup if is_instance_valid(track.pickup) else null
	_show_teammate_take(id, track.kind, from_id, pickup)
	_finish_removal(id, track.kind, Reason.TAKEN, from_id)
	return true


## Host: a teammate's guns changed (story 025 online).
func _on_carry(from_id: int, p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + CARRY_SIZE or p.decode_u8(HEADER_SIZE) > 1:
		return false
	_carry[from_id] = p.decode_u8(HEADER_SIZE) == 1
	_stats["carry_received"] += 1
	return true


## Host: the pickup lay out its lifetime here (the expiry that counts): every client removes it.
func _on_host_expired(_kind: StringName, id: int) -> void:
	var track: HostPickup = _tracks.get(id) as HostPickup
	if track == null:
		return
	_tracks.erase(id)
	_stats["expiries"] += 1
	_finish_removal(id, track.kind, Reason.EXPIRED, 0)


## Host: a tracked pickup left the tree by another way (the cap evicted it, or its level was freed).
func _on_host_pickup_exiting(id: int) -> void:
	var track: HostPickup = _tracks.get(id) as HostPickup
	if track == null:
		return
	_tracks.erase(id)
	_stats["evictions"] += 1
	_finish_removal(id, track.kind, Reason.GONE, 0)


## Host: this machine's own player took a Max Ammo (collect filled its guns and showed the banner).
func _on_host_max_ammo(filled: Dictionary, id: int) -> void:
	_note_fill(id, _session.get_local_peer_id() if _session != null else 0, filled)


func _finish_removal(id: int, pickup_kind: StringName, reason: int, taker: int) -> void:
	_note_removal(id, pickup_kind, reason, taker)
	if not _active or not is_inside_tree():
		return
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(REMOVE_SIZE)
	payload.encode_u32(0, id & 0xFFFFFFFF)
	payload.encode_u8(4, _kind_index(pickup_kind))
	payload.encode_u8(5, reason)
	payload.encode_u32(6, taker & 0xFFFFFFFF)
	_stats["removes_sent"] += _broadcast(Kind.REMOVE, payload)


func _on_player_left(player: SessionPlayer) -> void:
	_carry.erase(player.peer_id)
	_caught_up_visits.erase(player.peer_id)
	for id: int in _tracks:
		var track: HostPickup = _tracks[id]
		if track.offered_to == player.peer_id:
			track.offered_to = 0
			if is_instance_valid(track.pickup):
				track.pickup.expiry_held = false


## Host: a client finished loading a level (EnemySync's LEVEL_READY, passing by): it gets every pickup on the ground.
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
	for id: int in _tracks:
		var track: HostPickup = _tracks[id]
		if is_instance_valid(track.pickup) and track.pickup.is_inside_tree() and not track.pickup.is_queued_for_deletion() \
				and _send(from_id, Kind.SPAWN, _spawn_payload(track, FLAG_CATCH_UP)):
			ids.append(id)
	_stats["catch_ups_sent"] += 1
	_stats["catch_up_pickups"] += ids.size()
	_last_catch_up = {"peer": from_id, "visit": visit, "ids": ids, "msec": Time.get_ticks_msec()}
	if not ids.is_empty():
		_log("catch-up to peer %d, visit %d: pickups %s" % [from_id, visit, ids])


func _spawn_payload(track: HostPickup, flags: int) -> PackedByteArray:
	var p: PackedByteArray = PackedByteArray()
	p.resize(SPAWN_SIZE)
	p.encode_u32(0, track.id & 0xFFFFFFFF)
	p.encode_u8(4, _kind_index(track.kind))
	_put_vec3(p, 5, track.pickup.global_position)
	p.encode_float(17, track.pickup.get_age())
	p.encode_u8(21, flags)
	return p


# ---- client ----------------------------------------------------------------------------------------------------

func _on_level_ready(_level_id: StringName, visit: int) -> void:
	_ready_visit = visit
	_prune(visit)
	# A host that was still loading may have missed the last CARRY (a raw packet nobody listens to is dropped).
	_check_carry(true)


## Client, on each level ready: copies that are gone (freed with their level, or leaving) leave the table, with this
## stream's expired connection; ids that went before [param visit] leave _gone (a SPAWN of an earlier visit is dropped
## as stale anyway); _given keeps one visit of margin.
func _prune(visit: int) -> void:
	for id: int in _copies.keys():
		var held: Variant = _copies[id]
		if is_instance_valid(held) and not (held as DropPickup).is_queued_for_deletion():
			continue
		if is_instance_valid(held):
			var copy: DropPickup = held as DropPickup
			for connection: Dictionary in copy.expired.get_connections():
				var callable: Callable = connection["callable"]
				if callable.get_object() == self:
					copy.expired.disconnect(callable)
		_copies.erase(id)
	for id: int in _gone.keys():
		if _gone[id] < visit:
			_gone.erase(id)
	for id: int in _given.keys():
		if _given[id] < visit - 1:
			_given.erase(id)


## Client: the copy of pickup [param id] on this machine's ground, or null (none, or freed).
func _copy_of(id: int) -> DropPickup:
	var held: Variant = _copies.get(id)
	return held as DropPickup if is_instance_valid(held) else null


## Client: tells the host when this player's guns change between pistol-only and not (story 025 online).
func _check_carry(force: bool) -> void:
	var me: PlayerController = roster.local_player if roster != null else null
	if me == null or not is_instance_valid(me) or me.weapon_holder == null:
		return
	var carry: int = 1 if me.weapon_holder.has_non_pistol() else 0
	if carry == _sent_carry and not force:
		return
	if _send(SessionService.HOST_PEER_ID, Kind.CARRY, PackedByteArray([carry])):
		_sent_carry = carry
		_stats["carry_sent"] += 1


## Client: a pickup dropped on the host (or a catch-up). Returns false when malformed.
func _on_spawn(p: PackedByteArray, visit_ok: bool, t: float) -> bool:
	if p.size() != HEADER_SIZE + SPAWN_SIZE:
		return false
	var at: int = HEADER_SIZE
	var id: int = p.decode_u32(at)
	var pickup_kind: StringName = _kind_of(p.decode_u8(at + 4))
	var rest: Vector3 = _get_vec3(p, at + 5)
	var age: float = p.decode_float(at + 17)
	if id == 0 or pickup_kind == &"" or not _sane(rest) or not is_finite(age) or age < 0.0:
		return false
	_stats["spawns_received"] += 1
	if not visit_ok:
		_stats["stale"] += 1
		_anomaly("pickup %d for visit %d was dropped (this machine has loaded visit %d); the catch-up brings it"
				% [id, p.decode_u16(7), _ready_visit])
		return true
	if _copies.has(id) or _gone.has(id):
		_stats["duplicates"] += 1
		return true
	if p.decode_u8(at + 21) & FLAG_CATCH_UP != 0:
		_show_spawn(p.slice(at))
	else:
		_queue.append([t, Kind.SPAWN, p.slice(at)])
	return true


## Client: the host removed a pickup. This machine's own take was done with its GIVE; the rest is drawn in order.
func _on_remove(p: PackedByteArray, t: float) -> bool:
	if p.size() != HEADER_SIZE + REMOVE_SIZE:
		return false
	var at: int = HEADER_SIZE
	var id: int = p.decode_u32(at)
	var reason: int = p.decode_u8(at + 5)
	if id == 0 or _kind_of(p.decode_u8(at + 4)) == &"" or reason < Reason.TAKEN or reason > Reason.GONE:
		return false
	_stats["removes_received"] += 1
	if reason == Reason.TAKEN and p.decode_u32(at + 6) == _session.get_local_peer_id():
		_gone[id] = _ready_visit
		return true
	_queue.append([t, Kind.REMOVE, p.slice(at)])
	return true


## Client: the host gives this machine's player a pickup it stands on: added here, with this player's own counts and
## limits; the answer tells the host whether it fit.
func _on_give(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + GIVE_SIZE:
		return false
	var id: int = p.decode_u32(HEADER_SIZE)
	var pickup_kind: StringName = _kind_of(p.decode_u8(HEADER_SIZE + 4))
	if id == 0 or pickup_kind == &"":
		return false
	_stats["gives"] += 1
	var me: PlayerController = roster.local_player
	var answer: int = Answer.TAKEN
	if _given.has(id):
		# Already added here (the host re-offered after this machine's TAKEN came late): TAKEN again, nothing added.
		_stats["gives_repeated"] += 1
	elif not visit_ok:
		answer = Answer.STALE
	elif me == null or not is_instance_valid(me) or _run_over(me):
		# This player's heart has failed (online, HeartRate.has_ended): a failed player takes nothing.
		answer = Answer.ENDED
	else:
		var result: Dictionary = DropPickup.add_kind_to(me, pickup_kind, data.drop_data)
		if int(result["added"]) <= 0:
			answer = Answer.FULL
		else:
			_given[id] = _ready_visit
			var copy: DropPickup = _copy_of(id)
			var parent: Node = copy.get_parent() if copy != null else _effects_parent()
			DropPickup.play_pickup_sound_on(parent, pickup_kind, data.drop_data)
			if DropPickup.kind_is_max_ammo(pickup_kind):
				DropPickup.show_max_ammo_banner_on(parent, data.drop_data)
				_note_fill(id, _session.get_local_peer_id(), result["filled"] as Dictionary)
			_copies.erase(id)
			_gone[id] = _ready_visit
			if copy != null:
				copy.remove_from_ground(false)
				pickup_removed.emit(id, Reason.TAKEN)
			_note_take(id, pickup_kind, _session.get_local_peer_id())
	_stats["gives_%s" % str(Answer.find_key(answer)).to_lower()] += 1
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(ANSWER_SIZE)
	payload.encode_u32(0, id & 0xFFFFFFFF)
	payload.encode_u8(4, answer)
	if not _send(SessionService.HOST_PEER_ID, Kind.ANSWER, payload):
		_anomaly("the answer to pickup %d could not be sent; the host lets it go after %.1f s" % [id,
				data.offer_timeout_seconds])
	_log("pickup %d (%s) given here: %s" % [id, pickup_kind, str(Answer.find_key(answer))])
	return true


## Client: draws every queued SPAWN and REMOVE whose host stamp this machine's view of the host clock has reached.
func _draw_due(now_sec: float) -> void:
	if _queue.is_empty():
		return
	var render: float = now_sec - _min_offset() - _draw_delay
	while not _queue.is_empty() and float(_queue[0][0]) <= render:
		var item: Array = _queue.pop_front()
		if int(item[1]) == Kind.SPAWN:
			_show_spawn(item[2] as PackedByteArray)
		else:
			_apply_remove(item[2] as PackedByteArray)


## Client: a copy of the host's pickup goes on the ground here ([param payload]: the SPAWN payload).
func _show_spawn(payload: PackedByteArray) -> void:
	var id: int = payload.decode_u32(0)
	if _copies.has(id) or _gone.has(id):
		return
	var parent: Node = _drop_parent()
	if parent == null:
		_anomaly("pickup %d has nowhere to go on this machine (no WaveSpawner or level)" % id)
		return
	var copy: DropPickup = DropPickup.spawn_copy(parent, _kind_of(payload.decode_u8(4)), _get_vec3(payload, 5),
			data.drop_data, id, payload.decode_float(17), data.copy_expiry_grace_seconds)
	copy.expired.connect(_on_copy_expired.bind(id))
	_copies[id] = copy
	_stats["copies_shown"] += 1


## Client: draws the host's removal ([param payload]: the REMOVE payload).
func _apply_remove(payload: PackedByteArray) -> void:
	var id: int = payload.decode_u32(0)
	var pickup_kind: StringName = _kind_of(payload.decode_u8(4))
	var reason: int = payload.decode_u8(5)
	var taker: int = payload.decode_u32(6)
	var copy: DropPickup = _copy_of(id)
	_copies.erase(id)
	_gone[id] = _ready_visit
	if copy == null and reason != Reason.TAKEN:
		_stats["removes_unknown"] += 1
	_note_removal(id, pickup_kind, reason, taker)
	if reason == Reason.TAKEN:
		_note_take(id, pickup_kind, taker)
		_show_teammate_take(id, pickup_kind, taker, copy)
	elif copy != null:
		copy.remove_from_ground(reason == Reason.EXPIRED)


## Client: a copy lay out its lifetime and the grace with no REMOVE from the host.
func _on_copy_expired(_kind: StringName, id: int) -> void:
	_copies.erase(id)
	_gone[id] = _ready_visit
	_stats["copy_expiries"] += 1
	_anomaly("pickup %d expired here with no REMOVE from the host" % id)


# ---- both ------------------------------------------------------------------------------------------------------

## A teammate ([param taker]) took pickup [param id]; this machine shows it. Max Ammo (D5) fills this machine's own
## player's guns and shows the banner and sting whoever took it; an ammo or dose take plays the pickup sound at the
## pickup. [param pickup] (this machine's, may be null) leaves the ground. A player whose heart has failed is not
## filled (the same rule on host and client).
func _show_teammate_take(id: int, pickup_kind: StringName, taker: int, pickup: DropPickup) -> void:
	var parent: Node = pickup.get_parent() if pickup != null else _effects_parent()
	if DropPickup.kind_is_max_ammo(pickup_kind):
		var me: PlayerController = roster.local_player
		if me != null and is_instance_valid(me) and not _run_over(me):
			var result: Dictionary = DropPickup.add_kind_to(me, pickup_kind, data.drop_data)
			_note_fill(id, taker, result["filled"] as Dictionary)
		else:
			# A failed player takes nothing (as GIVE answers ENDED); the banner and sting still play.
			_stats["max_ammo_fills_skipped"] += 1
			_log("Max Ammo %d (taken by peer %d): this player's heart has failed; no fill" % [id, taker])
		DropPickup.play_pickup_sound_on(parent, pickup_kind, data.drop_data)
		DropPickup.show_max_ammo_banner_on(parent, data.drop_data)
	elif pickup != null:
		if data.teammate_take_sound_positional:
			pickup.play_pickup_sound_at_rest(data.teammate_take_unit_size, data.teammate_take_max_distance)
		else:
			DropPickup.play_pickup_sound_on(parent, pickup_kind, pickup.get_drop_data())
	if pickup != null:
		pickup.remove_from_ground(false)


func _note_take(id: int, pickup_kind: StringName, peer: int) -> void:
	_push(_takes, {"id": id, "kind": pickup_kind, "peer": peer, "msec": Time.get_ticks_msec()})
	pickup_taken.emit(id, pickup_kind, peer)


func _note_removal(id: int, pickup_kind: StringName, reason: int, taker: int) -> void:
	_push(_removals, {"id": id, "kind": pickup_kind, "reason": reason, "taker": taker, "msec": Time.get_ticks_msec()})
	pickup_removed.emit(id, reason)
	_log("pickup %d (%s) removed: %s%s" % [id, pickup_kind, str(Reason.find_key(reason)),
			" by peer %d" % taker if taker != 0 else ""])


func _note_fill(id: int, taker: int, filled: Dictionary) -> void:
	var rounds: int = 0
	for amount: Variant in filled.values():
		rounds += int(amount)
	_stats["max_ammo_fills"] += 1
	_push(_fills, {"id": id, "taker": taker, "filled": filled.duplicate(), "rounds": rounds,
			"msec": Time.get_ticks_msec()})
	max_ammo_filled.emit(id, taker, filled)
	_log("Max Ammo %d (taken by peer %d) filled this player's guns: %d rounds" % [id, taker, rounds])


func _push(list: Array[Dictionary], entry: Dictionary) -> void:
	list.append(entry)
	while list.size() > maxi(data.history_limit, 1):
		list.pop_front()


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_usec() / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if _is_host:
		return
	_check_carry(false)
	_draw_due(now)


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
		_reject("a pickup packet of %d bytes, version %d, from peer %d" % [p.size(),
				p.decode_u8(1) if p.size() > 1 else -1, from_id])
		return
	var kind: int = p.decode_u8(2)
	var allowed: bool = (from_id != SessionService.HOST_PEER_ID and _session.get_player(from_id) != null) if _is_host \
			else from_id == SessionService.HOST_PEER_ID
	var takes: bool = kind in HOST_TAKES if _is_host else kind in CLIENT_TAKES
	if not allowed or not takes:
		_reject("a pickup packet of kind %d from peer %d (not taken here, or not from %s)" % [kind, from_id,
				"a player" if _is_host else "the host"])
		return
	_received_bytes += p.size()
	var loaded: int = _current_visit() if _is_host else _ready_visit
	var visit_ok: bool = p.decode_u16(7) == loaded & 0xFFFF
	var arrival: float = Time.get_ticks_usec() / 1000000.0
	var stamp: int = p.decode_u32(3)
	var first: int = _first_stamp if _first_stamp >= 0 else stamp
	var t: float = _stamp_diff_seconds(stamp, first)
	var ok: bool = true
	match kind:
		Kind.SPAWN:
			ok = _on_spawn(p, visit_ok, t)
		Kind.REMOVE:
			ok = _on_remove(p, t)
		Kind.GIVE:
			ok = _on_give(p, visit_ok)
		Kind.ANSWER:
			ok = _on_answer(from_id, p)
		Kind.CARRY:
			ok = _on_carry(from_id, p)
	if not ok:
		_reject("a malformed pickup packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])
		return
	if not _is_host:
		# The host-clock estimate learns only from packets that decoded.
		_first_stamp = first
		_offsets.append(arrival - t)
		if _offsets.size() > maxi(data.clock_window_packets, 1):
			_offsets = _offsets.slice(_offsets.size() - maxi(data.clock_window_packets, 1))


## Host: to every connected client. Returns how many were sent.
func _broadcast(kind: Kind, payload: PackedByteArray) -> int:
	var sent: int = 0
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and _send(player.peer_id, kind, payload):
			sent += 1
	return sent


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


## Where a client's copies go: where the WaveSpawner puts enemy puppets (the host's drops sit under its enemies' parent).
func _drop_parent() -> Node:
	var spawner: WaveSpawner = get_tree().get_first_node_in_group(WaveSpawner.GROUP) as WaveSpawner
	if spawner != null:
		if spawner.enemy_parent != null and is_instance_valid(spawner.enemy_parent) and spawner.enemy_parent.is_inside_tree():
			return spawner.enemy_parent
		if spawner.get_parent() != null:
			return spawner.get_parent()
	return _rotation.get_level() if _rotation != null else null


func _effects_parent() -> Node:
	var parent: Node = _drop_parent()
	return parent if parent != null else self


static func _run_over(player: Node) -> bool:
	var heart: HeartRate = player.get("heart_rate") as HeartRate
	return heart != null and heart.has_ended()


func _kind_index(pickup_kind: StringName) -> int:
	var at: int = data.pickup_kinds.find(pickup_kind)
	return at + 1 if at >= 0 and at < 255 else 0


func _kind_of(index: int) -> StringName:
	return data.pickup_kinds[index - 1] if index >= 1 and index <= data.pickup_kinds.size() else &""


func _min_offset() -> float:
	var best: float = INF
	for offset: float in _offsets:
		best = minf(best, offset)
	return best if best < INF else 0.0


## Seconds from [param first] to [param stamp] on the sender's wrapping 1/10000 s clock (negative when before it).
static func _stamp_diff_seconds(stamp: int, first: int) -> float:
	var d: int = (stamp - first) & 0xFFFFFFFF
	if d >= 0x80000000:
		d -= 0x100000000
	return float(d) / TIME_UNITS_PER_SECOND


static func _sane(v: Vector3) -> bool:
	return v.is_finite() and absf(v.x) <= MAX_COORDINATE and absf(v.y) <= MAX_COORDINATE and absf(v.z) <= MAX_COORDINATE


static func _put_vec3(p: PackedByteArray, at: int, v: Vector3) -> void:
	p.encode_float(at, v.x)
	p.encode_float(at + 4, v.y)
	p.encode_float(at + 8, v.z)


static func _get_vec3(p: PackedByteArray, at: int) -> Vector3:
	return Vector3(p.decode_float(at), p.decode_float(at + 4), p.decode_float(at + 8))


## Counters by name. Host: spawned, spawns_sent (SPAWN packets, one per client), offers, takes_local, takes_remote,
## declines_full / _stale / _ended, offer_timeouts, late_answers, expiries, evictions, removes_sent (packets),
## catch_ups_sent, catch_up_pickups, carry_received. Client: spawns_received, copies_shown, duplicates,
## removes_received, removes_unknown, gives, gives_taken / _full / _stale / _ended, copy_expiries, carry_sent. Both:
## stale, rejected, max_ammo_fills. Plus pickups_now (host: tracked; client: copies shown), queued (client: SPAWN and
## REMOVE waiting for their draw time), sent_bytes and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["pickups_now"] = _tracks.size() if _is_host else _copies.size()
	out["queued"] = _queue.size()
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	return out


## Who took which, oldest first: {id, kind, peer, msec}. Host: every take. Client: its own takes and the teammates'
## takes it has drawn.
func get_takes() -> Array[Dictionary]:
	return _takes.duplicate()


## Removals seen here, oldest first: {id, kind, reason (Reason), taker (0 none), msec}. Host: every removal it sent.
## Client: the REMOVEs it has drawn (its own takes are in get_takes).
func get_removals() -> Array[Dictionary]:
	return _removals.duplicate()


## Max Ammo fills of this machine's own player, oldest first: {id, taker (peer), filled (slot -> rounds), rounds, msec}.
func get_max_ammo_fills() -> Array[Dictionary]:
	return _fills.duplicate()


## The pickups on this machine's ground now, one Dictionary each: id, kind, position (resting point), age, and on the
## host offered_to (peer, 0 none).
func get_pickup_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if _is_host:
		for id: int in _tracks:
			var track: HostPickup = _tracks[id]
			if is_instance_valid(track.pickup):
				list.append({"id": id, "kind": track.kind, "position": track.pickup.global_position,
						"age": track.pickup.get_age(), "offered_to": track.offered_to})
		return list
	for id: int in _copies:
		var copy: DropPickup = _copy_of(id)
		if copy != null:
			list.append({"id": id, "kind": copy.kind, "position": copy.global_position, "age": copy.get_age()})
	return list


## Host: peer id -> the last CARRY of that teammate (true: carries a gun besides the pistol).
func get_carry() -> Dictionary:
	return _carry.duplicate()


## Host: the last catch-up sent: {peer, visit, ids (pickup ids sent), msec}; {} before any.
func get_last_catch_up() -> Dictionary:
	return _last_catch_up


## True on the host.
func is_host_side() -> bool:
	return _is_host


## True while the stream runs (online, with drop data).
func is_active() -> bool:
	return _active


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("PICKUPSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("PICKUPSYNC anomaly: %s%s" % [text, extra])
