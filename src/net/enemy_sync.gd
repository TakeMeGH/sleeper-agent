class_name EnemySync
extends Node
## Story 048 (D1, the host decides): the host's enemies, waves, doors, exit and travel as every client sees them.
##
## Made by the WaveSpawner only when the Session is online (solo has no EnemySync at all). On the host it watches the
## spawner, every enemy, the level's enemy doors and the LevelRotation, and sends; on a client it receives and drives
## puppets (EnemyBase.make_puppet: an EnemyVisual and a body, no _think, no navigation agent) and mirrors the doors,
## the wave counter, the exit and the travel. A client never decides any of it.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as PlayerRoster, not MultiplayerSpawner or
## MultiplayerSynchronizer: enemies are built in code, not from scenes, the reference does not cover spawn functions
## or replication settings, and an RPC or replicated node needs the same path on a machine that may still be loading.
## A raw packet nobody listens to is dropped.
##
## Packet (little-endian), version 2: 0 u8 magic 0x45 | 1 u8 version | 2 u8 kind | 3 u32 host physics clock
## (1/10000 s, wraps) | 7 u16 visit (the sender's LevelRotation visit index) | 9 payload:
##   STATE   u8 count, then count x 22-byte records: u16 id | 3 x f32 position | u16 yaw | u8 walk speed (0.05 m/s) |
##           u8 flags (1 aiming, 2 reloading, 4 pushing a prop, 8 dead) | u8 attack counter | u8 muzzle counter |
##           u8 hit counter (all wrap) | u8 target slot (0 none). Unreliable, ordered; only changed enemies.
##   SPAWN   u16 id | 3 x f32 position | u16 yaw | u8 n + kind id (UTF-8) | u8 n + node name (UTF-8)
##   DEATH   u16 id | f32 fall x | f32 fall z          DESPAWN u16 id          ARMOUR u16 id
##   DOOR    u8 opening | u8 n + door path under the level root (UTF-8)
##   WAVE    u16 wave | u16 enemies left               EXIT u16 visit          TRAVEL u16 level index | u16 visit
##   LEVEL_READY u16 visit: client to host, this client finished loading that visit's level (resent until
##           acknowledged); host to that client, the acknowledgement (sent after any catch-up).
##   HIT (part B; host to the struck player's machine only) f32 damage | 3 x f32 direction | 3 x f32 origin: a melee
##           swing landed on that player's body on the host; their own player takes it (take_hit) when the puppet's
##           swing is drawn (the host's stamp + interpolation delay, like every event).
## Visits (the travel race): a client accepts a packet only when its header visit is the visit whose level it has
## finished loading (TRAVEL excepted); anything else is stale or early, dropped and counted. The host holds a new
## visit's first wave (LevelRotation) until every client has sent LEVEL_READY for it, so nothing is lost to the drop.
## Every kind but STATE is reliable. A receiver drops another magic or version (logged, rate-limited). Records and
## events are drawn on the client at the host's stamp + interpolation delay, so a door opens as its enemy comes out.

## Host: every client in the session has finished loading the level of [param visit] (LEVEL_READY), or left.
signal clients_ready(visit: int)

const DATA_PATH: String = "res://assets/data/net/enemy_sync.tres"
## Group the stream joins (story 049: ShotSync finds it to name an enemy on the wire).
const GROUP: StringName = &"enemy_sync"
const MAGIC: int = 0x45
const VERSION: int = 2
const HEADER_SIZE: int = 9
const RECORD_SIZE: int = 22
const TIME_UNITS_PER_SECOND: int = 10000
## Walk speed step on the wire (m/s); 255 steps reach 12.75 m/s.
const SPEED_QUANTUM: float = 0.05
const MAX_COORDINATE: float = 100000.0
const FLAG_AIMING: int = 1
const FLAG_RELOADING: int = 2
const FLAG_PUSHING: int = 4
const FLAG_DEAD: int = 8
## Meta on a host enemy and its puppet: the stream id (1-65535).
const META_NET_ID: StringName = &"net_id"
## Probe-only: how many LEVEL_READY sends this node skips on purpose (an int meta a probe sets; the game never does).
const META_DEBUG_DROP_LEVEL_READY: StringName = &"debug_drop_level_ready"

enum Kind { STATE = 1, SPAWN = 2, DEATH = 3, DESPAWN = 4, ARMOUR = 5, DOOR = 6, WAVE = 7, EXIT = 8, TRAVEL = 9, LEVEL_READY = 10, HIT = 11 }


## Host: one enemy being sent.
class HostTrack:
	var enemy: EnemyBase
	var net_id: int = 0
	var attacks: int = 0
	var flashes: int = 0
	var hits: int = 0
	var sent: bool = false
	var last_pos: Vector3 = Vector3.ZERO
	var last_yaw: float = 0.0
	var last_tail: PackedByteArray = PackedByteArray()
	var last_sent_sec: float = -1000000.0
	var repeat_left: int = 0


## Client: one puppet and its states, [time, position, yaw, speed, flags, attacks, flashes, hits, slot].
class PuppetTrack:
	var enemy: EnemyBase
	var net_id: int = 0
	var spawn_time: float = 0.0
	var shown: bool = false
	var despawned: bool = false
	var samples: Array[Array] = []
	## [time, kind, payload], oldest first.
	var events: Array[Array] = []
	var seen_attacks: int = 0
	var seen_flashes: int = 0
	var seen_hits: int = 0


@export var data: EnemySyncData
## The spawner this stream belongs to (set by WaveSpawner before adding it).
var spawner: WaveSpawner

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _rotation: LevelRotation = null
var _active: bool = false
var _is_host: bool = false
# host
var _next_id: int = 1
var _host_tracks: Dictionary = {}
var _sent_bytes_to: Dictionary = {}
var _first_send_usec: int = -1
var _state_packets: int = 0
var _records_sent: int = 0
var _event_packets: int = 0
# client
var _tracks: Dictionary = {}
var _events: Array[Array] = []
## Client: the visit whose level this machine has finished loading (-1 while loading); only its packets are accepted.
var _ready_visit: int = -1
## Client: packets dropped for another visit, by kind.
var _stale: Dictionary = {}
## Host: the highest visit each client has reported loaded (LEVEL_READY), by peer id.
var _ready_visits: Dictionary = {}
## Client: the highest wave the host has started that this machine re-emitted as its spawner's wave_started.
var _shown_wave: int = 0
## Client: LEVEL_READY is resent until the host acknowledges it (true = nothing to resend).
var _ready_confirmed: bool = true
var _ready_since_msec: int = 0
var _next_ready_send_msec: int = 0
## Client: catch-up spawns for enemies this machine already had (expected, not an anomaly).
var _catch_up_known: int = 0
## Client: colour slot -> the node enemies aim at, rebuilt once per update_draw.
var _slot_nodes: Dictionary = {}
## Host: the visit whose first wave is held for the clients (-1 = none), and peer id -> the visit it was late for.
var _hold_visit: int = -1
var _late_peers: Dictionary = {}
var _catch_ups_sent: int = 0
## Host diagnostics: the last catch-up {peer, visit, ids, doors, wave, exit, msec} and hold timeout {visit, late, msec}.
var _last_catch_up: Dictionary = {}
var _last_hold_timeout: Dictionary = {}
## Client: LEVEL_READY sends for the loaded visit, and sends skipped on purpose (probe meta).
var _level_ready_sends: int = 0
var _level_ready_dropped: int = 0
var _first_stamp: int = -1
var _offsets: PackedFloat64Array = PackedFloat64Array()
var _render_time: float = 0.0
var _last_now: float = 0.0
var _has_clock: bool = false
var _received_bytes: int = 0
var _received_records: int = 0
var _unknown_records: int = 0
var _spawns_received: int = 0
var _duplicate_spawns: int = 0
var _rejected_packets: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0
## Part B: hits sent (host), received and applied (client).
var _hits_sent: int = 0
var _hits_received: int = 0
var _hits_applied: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


## Story 049: the enemy with stream id [param net_id] here (the host's enemy, or a client's puppet), or null.
func find_enemy(net_id: int) -> EnemyBase:
	var track: Variant = _host_tracks.get(net_id) if _is_host else _tracks.get(net_id)
	if track == null:
		return null
	var enemy: EnemyBase = track.enemy as EnemyBase
	return enemy if is_instance_valid(enemy) else null


## Story 049: the stream id of the enemy [param collider] belongs to (the collider or its parent), 0 for none.
static func net_id_of(collider: Object) -> int:
	var node: Node = collider as Node
	for i: int in 2:
		if node == null:
			return 0
		if node.has_meta(META_NET_ID):
			return int(node.get_meta(META_NET_ID))
		node = node.get_parent()
	return 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After every enemy has moved this physics tick, so a state is that tick's result (stamped with that tick).
	process_physics_priority = 100
	if data == null:
		data = load(DATA_PATH) as EnemySyncData
	if data == null:
		push_error("EnemySync: %s is missing or not EnemySyncData; using the built-in defaults." % DATA_PATH)
		data = EnemySyncData.new()
	_session = get_node_or_null("/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_active = _session != null and _session.is_online() and _scene_mp != null and spawner != null
	set_process(_active)
	set_physics_process(_active)
	if not _active:
		return
	_is_host = _session.is_host()
	_rotation = spawner.get_parent() as LevelRotation
	if _rotation == null:
		_rotation = get_tree().get_first_node_in_group(&"game") as LevelRotation
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	if _rotation != null:
		_rotation.level_loaded.connect(_on_level_loaded)
		_rotation.level_ready.connect(_on_level_ready)
	if _is_host:
		_session.player_left.connect(_on_player_left)
		spawner.enemy_spawned.connect(_on_enemy_spawned)
		spawner.wave_started.connect(func(_n: int) -> void: _send_wave())
		spawner.enemies_left_changed.connect(func(_n: int) -> void: _send_wave())
		if _rotation != null:
			_rotation.exit_opened.connect(func(_id: StringName) -> void: _send_event(Kind.EXIT, _u16(_rotation.get_visit_index())))
	set_physics_process(_is_host)
	set_process(not _is_host)
	_log("%s: states at %.0f Hz, drawn %.0f ms behind" % ["host" if _is_host else "client", data.send_rate_hz,
			data.interpolation_delay_seconds * 1000.0])


func _exit_tree() -> void:
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null and _session.session_ended.is_connected(_on_session_ended):
		_session.session_ended.disconnect(_on_session_ended)
	if _session != null and _session.player_left.is_connected(_on_player_left):
		_session.player_left.disconnect(_on_player_left)


func _on_session_ended(_reason: String) -> void:
	_active = false
	set_process(false)
	set_physics_process(false)


# ---- host: watching ----------------------------------------------------------------------------------------------

func _on_enemy_spawned(enemy: EnemyBase) -> void:
	var track: HostTrack = HostTrack.new()
	track.enemy = enemy
	track.net_id = _next_id
	_next_id = _next_id % 65535 + 1
	enemy.set_meta(META_NET_ID, track.net_id)
	_host_tracks[track.net_id] = track
	enemy.damaged.connect(func(_amount: float, left: float) -> void:
		if left > 0.0:
			track.hits += 1)
	enemy.shot_fired.connect(func() -> void: track.flashes += 1)
	enemy.hit_teammate.connect(_on_hit_teammate)
	if enemy.get_visual() != null:
		enemy.get_visual().attack_started.connect(func() -> void: track.attacks += 1)
	enemy.died.connect(func(_e: EnemyBase) -> void: _send_death(track))
	enemy.tree_exiting.connect(func() -> void: _on_enemy_gone(track))
	if enemy is BossEnemy:
		(enemy as BossEnemy).armour_broken.connect(func() -> void: _send_event(Kind.ARMOUR, _u16(track.net_id)))
	_send_event(Kind.SPAWN, _spawn_payload(enemy, track.net_id))


## SPAWN: u16 id | 3 x f32 position | u16 yaw | kind id | node name (a catch-up appends a u8 1).
func _spawn_payload(enemy: EnemyBase, net_id: int) -> PackedByteArray:
	var payload: PackedByteArray = _u16(net_id)
	payload.append_array(_vec3(enemy.global_position))
	payload.append_array(_u16(PlayerSnapshot.quantize_yaw(enemy.global_rotation.y)))
	payload.append_array(_text(String(enemy.data.id)))
	payload.append_array(_text(String(enemy.name)))
	return payload


func _send_death(track: HostTrack) -> void:
	var fall: Vector3 = track.enemy.get_last_hit_direction() if is_instance_valid(track.enemy) else Vector3.ZERO
	var payload: PackedByteArray = _u16(track.net_id)
	payload.resize(10)
	payload.encode_float(2, fall.x)
	payload.encode_float(6, fall.z)
	# The dying tick's state goes out in the same tick (dead flag, final position).
	track.repeat_left = maxi(track.repeat_left, 1)
	_send_event(Kind.DEATH, payload)


func _on_enemy_gone(track: HostTrack) -> void:
	_host_tracks.erase(track.net_id)
	_send_event(Kind.DESPAWN, _u16(track.net_id))


func _on_level_loaded(_level_id: StringName, visit: int) -> void:
	if not _is_host:
		# A new level: the old level's puppets and events are gone with it (its packets are stale from now on).
		_tracks.clear()
		_events.clear()
		return
	var level: LevelBase = _rotation.get_level() if _rotation != null else null
	if level == null:
		return
	for node: Node in level.find_children("*", "SpawnDoor", true, false):
		var door: SpawnDoor = node as SpawnDoor
		var payload_of: Callable = _door_payload.bind(String(level.get_path_to(door)))
		door.moved.connect(func(opening: bool) -> void: _send_event(Kind.DOOR, payload_of.call(opening)))


## DOOR: u8 opening | the door's path under the level root.
func _door_payload(opening: bool, path: String) -> PackedByteArray:
	var payload: PackedByteArray = PackedByteArray([1 if opening else 0])
	payload.append_array(_text(path))
	return payload


## Client: this machine finished loading the level of [param visit]: accept its packets and tell the host.
func _on_level_ready(_level_id: StringName, visit: int) -> void:
	if _is_host or not _active:
		return
	_ready_visit = visit
	_ready_confirmed = false
	_ready_since_msec = Time.get_ticks_msec()
	_level_ready_sends = 0
	_log("level ready: visit %d; %d stale packet(s) dropped so far %s" % [visit, _stale_total(), _stale_by_name()])
	_send_level_ready()


## Client: sends LEVEL_READY for the loaded visit (again every data.level_ready_resend_seconds until confirmed).
func _send_level_ready() -> void:
	_next_ready_send_msec = Time.get_ticks_msec() + roundi(data.level_ready_resend_seconds * 1000.0)
	if not _can_send() or not _scene_mp.get_peers().has(SessionService.HOST_PEER_ID):
		return
	if int(get_meta(META_DEBUG_DROP_LEVEL_READY, 0)) > 0:
		set_meta(META_DEBUG_DROP_LEVEL_READY, int(get_meta(META_DEBUG_DROP_LEVEL_READY)) - 1)
		_level_ready_dropped += 1
		_log("probe: LEVEL_READY for visit %d dropped on purpose" % _ready_visit)
		return
	var packet: PackedByteArray = _header(Kind.LEVEL_READY)
	packet.append_array(_u16(_ready_visit))
	if _scene_mp.send_bytes(packet, SessionService.HOST_PEER_ID, MultiplayerPeer.TRANSFER_MODE_RELIABLE) == OK:
		_level_ready_sends += 1


func _resend_level_ready() -> void:
	if _ready_confirmed or _ready_visit < 0:
		return
	var now: int = Time.get_ticks_msec()
	if now - _ready_since_msec > roundi(data.level_ready_resend_max_seconds * 1000.0):
		_ready_confirmed = true
		_anomaly("visit %d: the host did not acknowledge LEVEL_READY in %.0f s; it is no longer resent"
				% [_ready_visit, data.level_ready_resend_max_seconds])
		return
	if now >= _next_ready_send_msec:
		_send_level_ready()


## Host: a client reported a level loaded.
func _on_level_ready_packet(from_id: int, p: PackedByteArray) -> void:
	if _session.get_player(from_id) == null or p.size() < HEADER_SIZE + 2:
		_anomaly("a LEVEL_READY from peer %d, not a player (or short), was dropped" % from_id)
		return
	var visit: int = mini(p.decode_u16(HEADER_SIZE), _current_visit())
	var before: int = int(_ready_visits.get(from_id, -1))
	_ready_visits[from_id] = maxi(before, visit)
	if visit > before:
		_log("client %d has loaded visit %d" % [from_id, visit])
	if int(_late_peers.get(from_id, -1)) == visit and visit == _current_visit():
		_late_peers.erase(from_id)
		_send_catch_up(from_id)
	# The acknowledgement: the client stops resending (reliable and after the catch-up, so it arrives after it).
	_send_to(from_id, Kind.LEVEL_READY, _u16(visit))
	_check_clients_ready()


func _on_player_left(player: SessionPlayer) -> void:
	_ready_visits.erase(player.peer_id)
	_late_peers.erase(player.peer_id)
	_check_clients_ready()


func _check_clients_ready() -> void:
	var visit: int = _current_visit()
	if are_clients_ready(visit):
		if visit == _hold_visit:
			_hold_visit = -1
		clients_ready.emit(visit)


## Host: LevelRotation's travel asks whether [param visit]'s first wave must wait for the clients. False when every
## client has already loaded it (no hold). True starts the wait: clients_ready(visit) comes when the last client
## reports, or after data.first_wave_hold_timeout_seconds with the late peers logged (they get a catch-up later).
func wait_for_clients(visit: int) -> bool:
	if not _is_host or not _active or are_clients_ready(visit):
		return false
	_hold_visit = visit
	# Real seconds (always processed, the game's time scale ignored): a network timeout.
	get_tree().create_timer(data.first_wave_hold_timeout_seconds, true, false, true).timeout.connect(
			_on_hold_timeout.bind(visit))
	return true


func _on_hold_timeout(visit: int) -> void:
	if visit != _hold_visit or visit != _current_visit() or not _active:
		return
	_hold_visit = -1
	var late: PackedStringArray = PackedStringArray()
	var late_ids: PackedInt32Array = PackedInt32Array()
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and get_ready_visit(player.peer_id) < visit:
			_late_peers[player.peer_id] = visit
			late_ids.append(player.peer_id)
			late.append("%s (id %d, loaded visit %d)" % [player.display_name, player.peer_id, get_ready_visit(player.peer_id)])
	_anomaly("visit %d: the first wave waited %.1f s for every client and starts now; late: %s"
			% [visit, data.first_wave_hold_timeout_seconds, ", ".join(late)])
	_last_hold_timeout = {&"visit": visit, &"late": late_ids, &"msec": Time.get_ticks_msec()}
	clients_ready.emit(visit)


## Host: a peer that loaded the visit after its wave had started gets what it missed, to it alone: a SPAWN (marked as
## a catch-up) per living enemy, an open for every door that is open, the wave counter, and the exit if it is open.
func _send_catch_up(peer_id: int) -> void:
	var enemies: int = 0
	var ids: PackedInt32Array = PackedInt32Array()
	for id: int in _host_tracks:
		var track: HostTrack = _host_tracks[id]
		if not is_instance_valid(track.enemy) or not track.enemy.is_inside_tree() or track.enemy.is_dead():
			continue
		var payload: PackedByteArray = _spawn_payload(track.enemy, track.net_id)
		payload.append(1)
		_send_to(peer_id, Kind.SPAWN, payload)
		# Its state goes out on the next send even at rest, so the new puppet is not left on its spawn sample.
		track.repeat_left = maxi(track.repeat_left, 1)
		enemies += 1
		ids.append(track.net_id)
	var doors: int = 0
	var level: LevelBase = _rotation.get_level() if _rotation != null else null
	if level != null:
		for node: Node in level.find_children("*", "SpawnDoor", true, false):
			var door: SpawnDoor = node as SpawnDoor
			if door.get_state() == SpawnDoor.State.OPENING or door.get_state() == SpawnDoor.State.OPEN:
				_send_to(peer_id, Kind.DOOR, _door_payload(true, String(level.get_path_to(door))))
				doors += 1
	var wave: PackedByteArray = _u16(spawner.get_wave())
	wave.append_array(_u16(spawner.get_enemies_left()))
	_send_to(peer_id, Kind.WAVE, wave)
	var exit_open: bool = _rotation != null and _rotation.is_exit_open()
	if exit_open:
		_send_to(peer_id, Kind.EXIT, _u16(_current_visit()))
	_catch_ups_sent += 1
	_last_catch_up = {&"peer": peer_id, &"visit": _current_visit(), &"ids": ids, &"doors": doors, &"wave": spawner.get_wave(),
			&"exit": exit_open, &"msec": Time.get_ticks_msec()}
	_anomaly("late peer %d loaded visit %d after its wave started: caught up with %d enemies, %d open door(s), wave %d, exit %s"
			% [peer_id, _current_visit(), enemies, doors, spawner.get_wave(), "open" if exit_open else "closed"])


## Host: the last catch-up sent: {peer, visit, ids (net ids of the living enemies sent), doors, wave, exit, msec}; {}
## before any.
func get_last_catch_up() -> Dictionary:
	return _last_catch_up


## Host: the last first-wave hold that timed out: {visit, late (peer ids), msec}; {} before any.
func get_last_hold_timeout() -> Dictionary:
	return _last_hold_timeout


## Host: one reliable event to [param peer_id] alone.
func _send_to(peer_id: int, kind: Kind, payload: PackedByteArray) -> void:
	if not _is_host or not _can_send() or not _scene_mp.get_peers().has(peer_id):
		return
	var packet: PackedByteArray = _header(kind)
	packet.append_array(payload)
	if _scene_mp.send_bytes(packet, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE) == OK:
		_sent_bytes_to[peer_id] = int(_sent_bytes_to.get(peer_id, 0)) + packet.size()
		_event_packets += 1


## Host: true when every client in the session has reported the level of [param visit] loaded (true with none).
func are_clients_ready(visit: int) -> bool:
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and int(_ready_visits.get(player.peer_id, -1)) < visit:
			return false
	return true


## Host: the highest visit [param peer_id] has reported loaded (-1 for none).
func get_ready_visit(peer_id: int) -> int:
	return int(_ready_visits.get(peer_id, -1))


func _current_visit() -> int:
	return _rotation.get_visit_index() if _rotation != null else 0


func _stale_total() -> int:
	var n: int = 0
	for k: int in _stale:
		n += int(_stale[k])
	return n


func _send_wave() -> void:
	var payload: PackedByteArray = _u16(spawner.get_wave())
	payload.append_array(_u16(spawner.get_enemies_left()))
	_send_event(Kind.WAVE, payload)


## Host: tells every client to load level [param level_index] as visit [param visit_index] (LevelRotation's travel,
## the one place a travel is decided).
func send_travel(level_index: int, visit_index: int) -> void:
	var payload: PackedByteArray = _u16(level_index)
	payload.append_array(_u16(visit_index))
	_send_event(Kind.TRAVEL, payload)
	_log("travel sent: level %d visit %d" % [level_index, visit_index])


# ---- host: sending -----------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _is_host or not _can_send():
		return
	if Engine.get_physics_frames() % get_ticks_per_send() == 0:
		_send_states()


## Physics ticks between two state packets: send_rate_hz rounded to the physics rate (3 at 60 ticks and 20 Hz).
func get_ticks_per_send() -> int:
	return maxi(1, roundi(float(Engine.physics_ticks_per_second) / maxf(data.send_rate_hz, 0.1)))


func _can_send() -> bool:
	return _active and _session.is_online() and not _session.is_leaving() and _scene_mp.has_multiplayer_peer() \
			and _scene_mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _send_states() -> void:
	var now: float = Time.get_ticks_usec() / 1000000.0
	var me: SessionPlayer = _session.get_local_player()
	var local_slot: int = me.slot if me != null else 1
	var records: Array[PackedByteArray] = []
	var gone: Array[int] = []
	for id: int in _host_tracks:
		var track: HostTrack = _host_tracks[id]
		if not is_instance_valid(track.enemy) or not track.enemy.is_inside_tree():
			gone.append(id)
			continue
		var record: PackedByteArray = _build_record(track, local_slot)
		var pos: Vector3 = track.enemy.global_position
		var yaw: float = track.enemy.global_rotation.y
		var tail: PackedByteArray = record.slice(16)
		var changed: bool = not track.sent or pos.distance_to(track.last_pos) > data.position_epsilon \
				or absf(angle_difference(yaw, track.last_yaw)) > deg_to_rad(data.yaw_epsilon_degrees) \
				or tail != track.last_tail
		if changed:
			track.repeat_left = data.change_repeat_sends
		elif track.repeat_left > 0:
			track.repeat_left -= 1
		elif now - track.last_sent_sec < data.keepalive_seconds:
			continue
		track.sent = true
		track.last_pos = pos
		track.last_yaw = yaw
		track.last_tail = tail
		track.last_sent_sec = now
		records.append(record)
	for id: int in gone:
		_host_tracks.erase(id)
	var i: int = 0
	while i < records.size():
		var count: int = mini(data.max_records_per_packet, records.size() - i)
		var packet: PackedByteArray = _header(Kind.STATE)
		packet.append(count)
		for k: int in count:
			packet.append_array(records[i + k])
		_broadcast(packet, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
		_state_packets += 1
		_records_sent += count
		i += count


func _build_record(track: HostTrack, local_slot: int) -> PackedByteArray:
	var enemy: EnemyBase = track.enemy
	var r: PackedByteArray = PackedByteArray()
	r.resize(RECORD_SIZE)
	r.encode_u16(0, track.net_id)
	r.encode_float(2, enemy.global_position.x)
	r.encode_float(6, enemy.global_position.y)
	r.encode_float(10, enemy.global_position.z)
	r.encode_u16(14, PlayerSnapshot.quantize_yaw(enemy.global_rotation.y))
	r.encode_u8(16, clampi(roundi(enemy.get_locomotion_speed() / SPEED_QUANTUM), 0, 255))
	var flags: int = 0
	var visual: EnemyVisual = enemy.get_visual()
	if enemy.is_aiming():
		flags |= FLAG_AIMING
	if visual != null and visual.is_reloading():
		flags |= FLAG_RELOADING
	if enemy.is_pushing_prop():
		flags |= FLAG_PUSHING
	if enemy.is_dead():
		flags |= FLAG_DEAD
	r.encode_u8(17, flags)
	r.encode_u8(18, track.attacks & 0xFF)
	r.encode_u8(19, track.flashes & 0xFF)
	r.encode_u8(20, track.hits & 0xFF)
	r.encode_u8(21, _target_slot(enemy.get_target(), local_slot))
	return r


## Colour slot of an enemy's target as every machine knows it: this host's own player, or a teammate body.
func _target_slot(target: Node3D, local_slot: int) -> int:
	if target == null or not is_instance_valid(target):
		return 0
	if target is RemotePlayer:
		return (target as RemotePlayer).get_slot()
	if target.is_in_group(&"player"):
		return local_slot
	return 0


## Host (part B): a melee swing landed on teammate [param target]'s body here. The hit goes, reliable, to that
## player's machine only, where their own player takes it (PlayerController.take_hit, as a hit in solo).
func _on_hit_teammate(target: Node3D, damage: float, direction: Vector3, origin: Vector3) -> void:
	var remote: RemotePlayer = target as RemotePlayer
	if remote == null or not _is_host or not _can_send():
		return
	var peer_id: int = remote.get_peer_id()
	if not _scene_mp.get_peers().has(peer_id):
		_anomaly("a hit on teammate %d, no longer connected, was dropped" % peer_id)
		return
	var packet: PackedByteArray = _header(Kind.HIT)
	var amount: PackedByteArray = PackedByteArray()
	amount.resize(4)
	amount.encode_float(0, damage)
	packet.append_array(amount)
	packet.append_array(_vec3(direction))
	packet.append_array(_vec3(origin))
	var err: Error = _scene_mp.send_bytes(packet, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	if err != OK:
		_anomaly("sending a hit to peer %d failed: %s" % [peer_id, error_string(err)])
		return
	_sent_bytes_to[peer_id] = int(_sent_bytes_to.get(peer_id, 0)) + packet.size()
	_event_packets += 1
	_hits_sent += 1
	_log("hit sent to teammate %d: %.2f damage from (%.2f, %.2f, %.2f)" % [peer_id, damage, origin.x, origin.y, origin.z])


func _send_event(kind: Kind, payload: PackedByteArray) -> void:
	if not _is_host or not _can_send():
		return
	var packet: PackedByteArray = _header(kind)
	packet.append_array(payload)
	_broadcast(packet, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_event_packets += 1


func _broadcast(packet: PackedByteArray, mode: MultiplayerPeer.TransferMode) -> void:
	if _first_send_usec < 0:
		_first_send_usec = Time.get_ticks_usec()
	var connected: PackedInt32Array = _scene_mp.get_peers()
	for player: SessionPlayer in _session.get_players():
		var id: int = player.peer_id
		if id == SessionService.HOST_PEER_ID or not connected.has(id):
			continue
		var err: Error = _scene_mp.send_bytes(packet, id, mode)
		if err != OK:
			_anomaly("sending %d bytes to peer %d failed: %s" % [packet.size(), id, error_string(err)])
			continue
		_sent_bytes_to[id] = int(_sent_bytes_to.get(id, 0)) + packet.size()


func _header(kind: Kind) -> PackedByteArray:
	var h: PackedByteArray = PackedByteArray()
	h.resize(HEADER_SIZE)
	h.encode_u8(0, MAGIC)
	h.encode_u8(1, VERSION)
	h.encode_u8(2, kind)
	h.encode_u32(3, (Engine.get_physics_frames() * TIME_UNITS_PER_SECOND / Engine.physics_ticks_per_second) & 0xFFFFFFFF)
	h.encode_u16(7, _current_visit() & 0xFFFF)
	return h


# ---- client: receiving -------------------------------------------------------------------------------------------

func _on_peer_packet(from_id: int, packet: PackedByteArray) -> void:
	if not _active or packet.size() < 1 or packet.decode_u8(0) != MAGIC:
		return
	if _is_host:
		if packet.size() >= HEADER_SIZE and packet.decode_u8(1) == VERSION and packet.decode_u8(2) == Kind.LEVEL_READY:
			_on_level_ready_packet(from_id, packet)
		return
	if from_id != SessionService.HOST_PEER_ID:
		_rejected_packets += 1
		_anomaly("an enemy packet from peer %d, not the host, was dropped" % from_id)
		return
	if packet.size() < HEADER_SIZE or packet.decode_u8(1) != VERSION:
		_rejected_packets += 1
		_anomaly("an enemy packet of %d bytes, version %d, was dropped" % [packet.size(),
				packet.decode_u8(1) if packet.size() > 1 else -1])
		return
	_received_bytes += packet.size()
	var kind: int = packet.decode_u8(2)
	if kind != Kind.TRAVEL and packet.decode_u16(7) != _ready_visit:
		# The travel race: a packet of a visit this machine has left, or has not finished loading.
		_stale[kind] = int(_stale.get(kind, 0)) + 1
		_anomaly("a %s packet for visit %d was dropped (this machine has loaded visit %d)" % [Kind.find_key(kind),
				packet.decode_u16(7), _ready_visit])
		return
	var arrival: float = Time.get_ticks_usec() / 1000000.0
	var stamp: int = packet.decode_u32(3)
	var first: int = _first_stamp if _first_stamp >= 0 else stamp
	var t: float = _stamp_diff_seconds(stamp, first)
	if not _decode(packet, t):
		_rejected_packets += 1
		_anomaly("a malformed enemy packet (kind %d, %d bytes) was dropped" % [kind, packet.size()])
		return
	# The clock learns only from packets that decoded.
	_first_stamp = first
	_offsets.append(arrival - t)
	if _offsets.size() > data.clock_window_packets:
		_offsets = _offsets.slice(_offsets.size() - data.clock_window_packets)


func _decode(p: PackedByteArray, t: float) -> bool:
	var at: int = HEADER_SIZE
	match p.decode_u8(2):
		Kind.STATE:
			if p.size() < at + 1:
				return false
			var count: int = p.decode_u8(at)
			if p.size() != at + 1 + count * RECORD_SIZE:
				return false
			for k: int in count:
				_accept_record(p, at + 1 + k * RECORD_SIZE, t)
		Kind.SPAWN:
			if p.size() < at + 17:
				return false
			return _apply_spawn(p, t)
		Kind.DEATH, Kind.DESPAWN, Kind.ARMOUR:
			if p.size() < at + (10 if p.decode_u8(2) == Kind.DEATH else 2):
				return false
			var track: PuppetTrack = _tracks.get(p.decode_u16(at)) as PuppetTrack
			if track != null:
				track.events.append([t, p.decode_u8(2), p.slice(at)])
		Kind.DOOR, Kind.WAVE, Kind.EXIT:
			# Shortest payloads: DOOR u8 + a text length, WAVE 2 x u16, EXIT u16.
			var kind: int = p.decode_u8(2)
			if p.size() < at + (4 if kind == Kind.WAVE else 2):
				return false
			if kind == Kind.DOOR and _read_text(p, at + 1).is_empty():
				return false
			_events.append([t, kind, p.slice(at)])
		Kind.HIT:
			if p.size() != at + 28:
				return false
			_hits_received += 1
			_events.append([t, p.decode_u8(2), p.slice(at)])
		Kind.LEVEL_READY:
			# The host's acknowledgement of this machine's LEVEL_READY: stop resending. (Only the acknowledgement
			# counts: after a hold timed out the host sends waves and states to a client it has not heard from.)
			if p.size() < at + 2:
				return false
			if p.decode_u16(at) == _ready_visit:
				_ready_confirmed = true
		Kind.TRAVEL:
			if p.size() < at + 4:
				return false
			var level_index: int = p.decode_u16(at)
			var visit: int = p.decode_u16(at + 2)
			if _rotation == null or not _rotation.follow_host_travel(level_index, visit):
				# Refused (a travel under way, the run over, an old visit, an unknown level): this machine stays on its
				# level, so its puppets, events and accepted visit stay as they are.
				_anomaly("the host's travel to level %d visit %d was refused here; staying on visit %d"
						% [level_index, visit, _rotation.get_visit_index() if _rotation != null else -1])
				return true
			_log("travel received: level %d visit %d" % [level_index, visit])
			_tracks.clear()
			_events.clear()
			_ready_visit = -1
			_ready_confirmed = true
		_:
			return false
	return true


func _apply_spawn(p: PackedByteArray, t: float) -> bool:
	var at: int = HEADER_SIZE
	var id: int = p.decode_u16(at)
	var pos: Vector3 = Vector3(p.decode_float(at + 2), p.decode_float(at + 6), p.decode_float(at + 10))
	var yaw: float = PlayerSnapshot.dequantize_yaw(p.decode_u16(at + 14))
	var kind_text: Array = _read_text(p, at + 16)
	if kind_text.is_empty():
		return false
	var name_text: Array = _read_text(p, int(kind_text[1]))
	if name_text.is_empty() or not pos.is_finite() or absf(pos.x) > MAX_COORDINATE or absf(pos.y) > MAX_COORDINATE \
			or absf(pos.z) > MAX_COORDINATE:
		return false
	var after: int = int(name_text[1])
	var catch_up: bool = p.size() > after and p.decode_u8(after) == 1
	_spawns_received += 1
	if _tracks.has(id) and catch_up:
		# A late report's catch-up names an enemy this machine already shows: nothing to do.
		_catch_up_known += 1
		return true
	if _tracks.has(id):
		_duplicate_spawns += 1
		_anomaly("enemy %d was announced twice; the second spawn was ignored" % id)
		return true
	var enemy_data: EnemyData = spawner.data.get_enemy_data(StringName(kind_text[0])) if spawner.data != null else null
	if enemy_data == null:
		_anomaly("enemy kind %s is not in this machine's wave data; enemy %d is not shown" % [kind_text[0], id])
		return true
	var enemy: EnemyBase = spawner.spawn_puppet(enemy_data, String(name_text[0]), pos, yaw)
	if enemy == null:
		return true
	enemy.set_meta(META_NET_ID, id)
	var track: PuppetTrack = PuppetTrack.new()
	track.enemy = enemy
	track.net_id = id
	track.spawn_time = t
	track.samples.append([t, pos, yaw, 0.0, 0, 0, 0, 0, 0])
	_tracks[id] = track
	return true


func _accept_record(p: PackedByteArray, at: int, t: float) -> void:
	var track: PuppetTrack = _tracks.get(p.decode_u16(at)) as PuppetTrack
	if track == null or track.despawned:
		# Unreliable states can overtake the reliable spawn, or trail a despawn: nothing to move.
		_unknown_records += 1
		return
	var pos: Vector3 = Vector3(p.decode_float(at + 2), p.decode_float(at + 6), p.decode_float(at + 10))
	if not pos.is_finite() or absf(pos.x) > MAX_COORDINATE or absf(pos.y) > MAX_COORDINATE or absf(pos.z) > MAX_COORDINATE:
		_anomaly("enemy %d: a state with a garbage position was dropped" % track.net_id)
		return
	var sample: Array = [t, pos, PlayerSnapshot.dequantize_yaw(p.decode_u16(at + 14)), p.decode_u8(at + 16) * SPEED_QUANTUM,
			p.decode_u8(at + 17), p.decode_u8(at + 18), p.decode_u8(at + 19), p.decode_u8(at + 20), p.decode_u8(at + 21)]
	var samples: Array[Array] = track.samples
	if not samples.is_empty():
		var last: Array = samples[samples.size() - 1]
		if t <= float(last[0]):
			return
		# An enemy at rest sends nothing: it stood still until just before this state, it did not glide all along.
		var interval: float = float(get_ticks_per_send()) / float(Engine.physics_ticks_per_second)
		if t - float(last[0]) > interval * 1.5:
			var hold: Array = last.duplicate()
			hold[0] = t - interval
			samples.append(hold)
	samples.append(sample)
	while samples.size() > 2 and float(samples[1][0]) < t - data.buffer_seconds:
		samples.pop_front()
	_received_records += 1


# ---- client: drawing ---------------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _is_host:
		return
	_resend_level_ready()
	if _first_stamp < 0:
		return
	update_draw(Time.get_ticks_usec() / 1000000.0)


## Draws every puppet and applies every due event at this machine's clock [param now_sec] (public for probes).
func update_draw(now_sec: float) -> void:
	var target: float = now_sec - _min_offset() - data.interpolation_delay_seconds
	if not _has_clock or absf(target - _render_time) > data.clock_snap_seconds:
		_render_time = target
		_has_clock = true
	else:
		var step: float = maxf(now_sec - _last_now, 0.0)
		_render_time += step
		_render_time += (target - _render_time) * minf(1.0, data.clock_correction_rate * step)
	_last_now = now_sec
	_build_slot_nodes()
	while not _events.is_empty() and float(_events[0][0]) <= _render_time:
		var event: Array = _events.pop_front()
		_apply_event(int(event[1]), event[2] as PackedByteArray)
	var gone: Array[int] = []
	for id: int in _tracks:
		var track: PuppetTrack = _tracks[id]
		if not is_instance_valid(track.enemy) or track.enemy.is_queued_for_deletion():
			gone.append(id)
			continue
		_draw_track(track, _render_time)
	for id: int in gone:
		_tracks.erase(id)


func _draw_track(track: PuppetTrack, t: float) -> void:
	var enemy: EnemyBase = track.enemy
	if not track.shown:
		if t < track.spawn_time:
			return
		track.shown = true
		enemy.puppet_show()
	var samples: Array[Array] = track.samples
	var a: Array = samples[0]
	var b: Array = []
	for i: int in range(samples.size() - 1, -1, -1):
		if float(samples[i][0]) <= t:
			a = samples[i]
			b = samples[i + 1] if i + 1 < samples.size() else []
			break
	var pos: Vector3 = a[1]
	var yaw: float = a[2]
	var speed: float = a[3]
	if not b.is_empty() and (a[1] as Vector3).distance_to(b[1] as Vector3) <= data.snap_distance:
		var span: float = float(b[0]) - float(a[0])
		var f: float = clampf((t - float(a[0])) / span, 0.0, 1.0) if span > 0.0 else 1.0
		pos = (a[1] as Vector3).lerp(b[1] as Vector3, f)
		yaw = lerp_angle(float(a[2]), float(b[2]), f)
		speed = lerpf(float(a[3]), float(b[3]), f)
	if not track.despawned:
		enemy.puppet_set_pose(pos, yaw)
	var flags: int = int(a[4])
	var aim: Node3D = _slot_node(int(a[8]))
	var chest: Vector3 = aim.global_position + Vector3.UP * enemy.coop_scaling.target_chest_height if aim != null else Vector3.ZERO
	enemy.puppet_apply_look(speed, chest, aim != null, flags & FLAG_AIMING != 0, flags & FLAG_RELOADING != 0,
			flags & FLAG_PUSHING != 0)
	var visual: EnemyVisual = enemy.get_visual()
	# Counters wrap at 256: a forward step of 1-127 is new; 0 or a step back (a reordered state) is not.
	var attacks: int = (int(a[5]) - track.seen_attacks) & 0xFF
	var flashes: int = (int(a[6]) - track.seen_flashes) & 0xFF
	var hits: int = (int(a[7]) - track.seen_hits) & 0xFF
	if attacks >= 1 and attacks < 128 and visual != null:
		visual.play_attack()
	if flashes >= 1 and flashes < 128 and visual != null and visual.has_muzzle():
		visual.show_muzzle_flash()
	if hits >= 1 and hits < 128:
		enemy.puppet_stagger()
	track.seen_attacks = int(a[5])
	track.seen_flashes = int(a[6])
	track.seen_hits = int(a[7])
	while not track.events.is_empty() and float(track.events[0][0]) <= t:
		var event: Array = track.events.pop_front()
		var payload: PackedByteArray = event[2]
		match int(event[1]):
			Kind.DEATH:
				enemy.puppet_die(Vector3(payload.decode_float(2), 0.0, payload.decode_float(6)) if payload.size() >= 10 else Vector3.ZERO)
			Kind.ARMOUR:
				if enemy is BossEnemy:
					(enemy as BossEnemy).puppet_break_armour()
			Kind.DESPAWN:
				track.despawned = true
				if not enemy.is_dead():
					enemy.queue_free()


func _apply_event(kind: int, p: PackedByteArray) -> void:
	match kind:
		Kind.DOOR:
			var path: Array = _read_text(p, 1)
			var path_text: String = String(path[0]) if not path.is_empty() else ""
			var level: LevelBase = _rotation.get_level() if _rotation != null else null
			var door: SpawnDoor = null
			if level != null and not path_text.is_empty():
				door = level.get_node_or_null(NodePath(path_text)) as SpawnDoor
			if door == null:
				_anomaly("door %s is not in this level" % (path_text if not path_text.is_empty() else "?"))
			elif p.decode_u8(0) == 1:
				door.open()
			else:
				door.close()
		Kind.WAVE:
			var wave: int = p.decode_u16(0)
			var left: int = p.decode_u16(2)
			if spawner.run_state != null:
				spawner.run_state.wave = wave
				spawner.run_state.enemies_left = left
			spawner.enemies_left_changed.emit(left)
			# The host's wave start, re-emitted on this machine's (idle) spawner, so local listeners see it. Never
			# wave_cleared: the rotation counts that one and would decide the exit here.
			if wave > _shown_wave:
				_shown_wave = wave
				spawner.wave_started.emit(wave)
		Kind.EXIT:
			if _rotation != null and p.decode_u16(0) == _rotation.get_visit_index():
				_rotation.open_exit()
		Kind.HIT:
			var player: Node = _rotation.player if _rotation != null else null
			if player == null or not player.has_method(&"take_hit"):
				_anomaly("a hit arrived with no local player to take it")
				return
			var origin: Vector3 = Vector3(p.decode_float(16), p.decode_float(20), p.decode_float(24))
			player.call(&"take_hit", p.decode_float(0), Vector3(p.decode_float(4), p.decode_float(8), p.decode_float(12)),
					origin)
			_hits_applied += 1


## The node an enemy aims at on this machine, by colour slot: this machine's Player, or a teammate body.
func _slot_node(slot: int) -> Node3D:
	return _slot_nodes.get(slot) as Node3D if slot > 0 else null


## Builds the colour slot -> node table once per drawn frame (not per puppet).
func _build_slot_nodes() -> void:
	_slot_nodes.clear()
	if _rotation == null:
		return
	var me: SessionPlayer = _session.get_local_player()
	if me != null and is_instance_valid(_rotation.player):
		_slot_nodes[me.slot] = _rotation.player
	var roster: PlayerRoster = _rotation.get_node_or_null("Players") as PlayerRoster
	if roster != null:
		for remote: RemotePlayer in roster.get_remote_players():
			if not _slot_nodes.has(remote.get_slot()):
				_slot_nodes[remote.get_slot()] = remote


func _min_offset() -> float:
	var best: float = INF
	for offset: float in _offsets:
		best = minf(best, offset)
	return best


## Seconds from [param first] to [param stamp] on the host's wrapping 1/10000 s clock.
static func _stamp_diff_seconds(stamp: int, first: int) -> float:
	var d: int = (stamp - first) & 0xFFFFFFFF
	if d >= 0x80000000:
		d -= 0x100000000
	return float(d) / float(TIME_UNITS_PER_SECOND)


# ---- encoding helpers --------------------------------------------------------------------------------------------

static func _u16(value: int) -> PackedByteArray:
	var b: PackedByteArray = PackedByteArray()
	b.resize(2)
	b.encode_u16(0, value & 0xFFFF)
	return b


static func _vec3(v: Vector3) -> PackedByteArray:
	var b: PackedByteArray = PackedByteArray()
	b.resize(12)
	b.encode_float(0, v.x)
	b.encode_float(4, v.y)
	b.encode_float(8, v.z)
	return b


static func _text(s: String) -> PackedByteArray:
	var bytes: PackedByteArray = s.to_utf8_buffer()
	if bytes.size() > 255:
		bytes = bytes.slice(0, 255)
	var out: PackedByteArray = PackedByteArray([bytes.size()])
	out.append_array(bytes)
	return out


## [text, offset after it], or [] when the packet is too short.
static func _read_text(p: PackedByteArray, at: int) -> Array:
	if at >= p.size():
		return []
	var n: int = p.decode_u8(at)
	if at + 1 + n > p.size():
		return []
	return [p.slice(at + 1, at + 1 + n).get_string_from_utf8(), at + 1 + n]


# ---- diagnostics -------------------------------------------------------------------------------------------------

## Host: payload bytes sent to [param peer_id] so far (states and events).
func get_sent_bytes_to(peer_id: int) -> int:
	return int(_sent_bytes_to.get(peer_id, 0))


## Host: seconds since the first packet was sent (0 before).
func get_send_seconds() -> float:
	return 0.0 if _first_send_usec < 0 else (Time.get_ticks_usec() - _first_send_usec) / 1000000.0


## Part B: {sent} on the host, {received, applied} on a client: melee hits on teammates (Kind.HIT).
func get_hit_counts() -> Dictionary:
	return {&"sent": _hits_sent, &"received": _hits_received, &"applied": _hits_applied}


## Host: {state_packets, records, event_packets, tracked}.
func get_host_stats() -> Dictionary:
	return {&"state_packets": _state_packets, &"records": _records_sent, &"event_packets": _event_packets,
			&"tracked": _host_tracks.size(), &"catch_ups": _catch_ups_sent, &"late_peers": _late_peers.size()}


## Client: {bytes, records, unknown_records, spawns, duplicate_spawns, rejected, puppets, stale, stale_by_kind,
## ready_visit}. stale counts packets dropped for a visit other than the one loaded (stale_by_kind by Kind name).
func get_client_stats() -> Dictionary:
	return {&"bytes": _received_bytes, &"records": _received_records, &"unknown_records": _unknown_records,
			&"spawns": _spawns_received, &"duplicate_spawns": _duplicate_spawns, &"rejected": _rejected_packets,
			&"puppets": _tracks.size(), &"stale": _stale_total(), &"stale_by_kind": _stale_by_name(),
			&"ready_visit": _ready_visit, &"catch_up_known": _catch_up_known, &"level_ready_sends": _level_ready_sends,
			&"level_ready_dropped": _level_ready_dropped}


func _stale_by_name() -> Dictionary:
	var out: Dictionary = {}
	for k: int in _stale:
		out[Kind.find_key(k)] = _stale[k]
	return out


## Client: the host-clock time (seconds since the first packet) the puppets are drawn at now.
func get_render_time() -> float:
	return _render_time


## Client: the host physics stamp (1/10000 s, as sent) of [param render_seconds] on this stream's clock.
func render_time_to_stamp(render_seconds: float) -> int:
	return (_first_stamp + roundi(render_seconds * TIME_UNITS_PER_SECOND)) & 0xFFFFFFFF


## True on the host (sending), false on a client (drawing).
func is_sender() -> bool:
	return _is_host


func _log(text: String) -> void:
	if data.log_events:
		print("ENEMYSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("ENEMYSYNC anomaly: %s%s" % [text, extra])
