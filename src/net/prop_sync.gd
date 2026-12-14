class_name PropSync
extends Node
## Story 050 (D1, the host decides): the host's pushable props (the canteen's tables, the plaza's railings and bins) as
## every client sees them.
##
## Made by PlayerRoster only when the Session is online (solo has no PropSync, so a solo PushableProp is unchanged). On
## the host it watches every PushableProp of the loaded level and sends the ones that move; on a client it makes every
## prop a copy (PushableProp.make_copy: no simulation, no Jolt tumble body, no ledge check, no TimeZoneBody, never
## pushed, knocked or thrown) and draws it at the host's pose, interpolated behind the host's clock as EnemySync draws its
## puppets. The copy's collider follows the drawn pose (the tumble box while the host's prop tumbles, the lying or
## upright pushable box otherwise), so a client's own player and grenades collide with what they see.
##
## Teammates (host only): a teammate is a RemotePlayer with no collider. Each gets a kinematic capsule here (an
## AnimatableBody3D with a copy of the local player's collision shape, at the drawn teammate) on physics layer 11
## "teammate_body" (LevelBase.LAYER_TEAMMATE_BODY). Only the props see that layer (PushableProp.set_net_collision_mask:
## the kinematic move, the turn check and the tumble body), so the host never pushes a table through a client. Enemies,
## the player, bullets, blasts and grenades leave it out, and the props' rest checks (ledge_ground_mask,
## settle_clear_mask, rider_collision_mask: world only) skip it as they skip the player.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as EnemySync and for the same reasons.
##
## Packet (little-endian), version 1: 0 u8 magic 0x4F | 1 u8 version | 2 u8 kind | 3 u32 host physics clock
## (1/10000 s, wraps) | 7 u16 visit (the sender's LevelRotation visit index) | 9 payload:
##   STATE  u8 count, then count x 37-byte records. Unreliable, ordered; only props that moved since their last send.
##   REST   the same layout, reliable: the final pose of a prop that came to rest (to every client), and the catch-up
##          (to one client: every prop not at its level-start pose, flagged snap).
##   record 0 u16 id | 2 u8 flags (1 tumbling, 2 lying: a tumble has landed it, 4 at rest, 8 snap: jump, do not glide) |
##          3 3 x f32 drawn position | 15 4 x s16 drawn rotation (unit quaternion x 32767) | 23 3 x s16 Pose offset
##          (PropSyncData.pose_offset_quantum m) | 29 4 x s16 Pose rotation (unit quaternion x 32767).
##          "Drawn" is the Pose child's world transform (the visual; the tumble body while tumbling). "Pose" is the Pose
##          child's transform under the prop (constant during a tumble and a slide, set when a tumble lands). The prop's
##          own frame is drawn x pose^-1, and its collider follows from pose and flags exactly as on the host.
##   RIDERS u16 id | u8 catch-up: the prop's riders (bottles, bowls) fell off on the host. Reliable.
##   LEVEL_READY client to host: u16 visit | u16 prop count | u32 hash of the sorted prop paths (resent until
##          acknowledged); host to that client: u16 visit, the acknowledgement, sent after the catch-up.
## Prop ids: 1 + the index of the prop's path under the level root in the sorted list of every prop's path. Every machine
## builds the same level scene the same way (LevelBase._wrap_pushable keeps the imported node's name and parent), so the
## ids match; the LEVEL_READY count and hash check it (a mismatch is logged).
## Visits: as EnemySync, a client accepts a packet only when its header visit is the visit whose level it has finished
## loading; anything else is stale, dropped and counted. Props reset with the level (it is rebuilt on every machine).
## Riders: the host sends RIDERS when a prop's riders drop; the client drops the copy's riders itself at the event's drawn
## time (a local, cosmetic drop: FallenRider bodies leaving at the copy's drawn velocity). Fallen riders are not synced.

const DATA_PATH: String = "res://assets/data/net/prop_sync.tres"
## Group the stream joins (probes find it there).
const GROUP: StringName = &"prop_sync"
const MAGIC: int = 0x4F
const VERSION: int = 1
const HEADER_SIZE: int = 9
const RECORD_SIZE: int = 37
const TIME_UNITS_PER_SECOND: int = 10000
## Fixed-point scale of a unit-quaternion component on the wire (s16; part of the format, not a tuning value).
const QUAT_SCALE: float = 32767.0
const MAX_COORDINATE: float = 100000.0
const FLAG_TUMBLING: int = 1
const FLAG_LYING: int = 2
const FLAG_RESTING: int = 4
const FLAG_SNAP: int = 8
## Meta on a prop on every machine: its stream id (1-65535).
const META_NET_ID: StringName = &"prop_net_id"

enum Kind { STATE = 1, REST = 2, RIDERS = 3, LEVEL_READY = 4 }


## Host: one prop being watched.
class HostTrack:
	var prop: PushableProp
	var net_id: int = 0
	var start_drawn: Transform3D = Transform3D.IDENTITY
	var start_pose: Transform3D = Transform3D.IDENTITY
	var start_flags: int = 0
	var last_drawn: Transform3D = Transform3D.IDENTITY
	var last_pose: Transform3D = Transform3D.IDENTITY
	var last_flags: int = 0
	var moving: bool = false
	var riders_dropped: bool = false


## Client: one copy, its samples [time, drawn Transform3D, pose Transform3D, flags] and its due rider drops [time].
class CopyTrack:
	var prop: PushableProp
	var net_id: int = 0
	var samples: Array[Array] = []
	var events: Array[float] = []
	## True once the copy has been drawn at its newest sample with nothing newer to glide to.
	var idle: bool = true
	var shown_flags: int = FLAG_RESTING


@export var data: PropSyncData
## The roster this stream belongs to (set by PlayerRoster before adding it): its level_rotation, local_player and
## teammate bodies.
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _rotation: LevelRotation = null
var _active: bool = false
var _is_host: bool = false
## Net id -> HostTrack (host) or CopyTrack (client), for the loaded level.
var _tracks: Dictionary = {}
var _level_id: int = 0
var _prop_count: int = 0
var _path_hash: int = 0
# host
var _sent_bytes_to: Dictionary = {}
var _state_packets: int = 0
var _records_sent: int = 0
var _rest_records_sent: int = 0
var _rider_events_sent: int = 0
var _catch_ups_sent: int = 0
var _ready_visits: Dictionary = {}
var _hash_mismatches: int = 0
## Peer id -> the teammate's AnimatableBody3D.
var _teammate_bodies: Dictionary = {}
# client
var _ready_visit: int = -1
var _stale: Dictionary = {}
var _ready_confirmed: bool = true
var _ready_since_msec: int = 0
var _next_ready_send_msec: int = 0
var _level_ready_sends: int = 0
var _first_stamp: int = -1
var _offsets: PackedFloat64Array = PackedFloat64Array()
var _render_time: float = 0.0
var _last_now: float = 0.0
var _has_clock: bool = false
var _received_bytes: int = 0
var _records_received: int = 0
var _rest_records_received: int = 0
var _unknown_records: int = 0
var _rejected_packets: int = 0
var _rider_events_received: int = 0
var _rider_events_applied: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# After every prop has moved this physics tick (props run at PushableProp.PHYSICS_PRIORITY), so a state is that
	# tick's result, stamped with that tick.
	process_physics_priority = 100
	if data == null:
		data = load(DATA_PATH) as PropSyncData
	if data == null:
		push_error("PropSync: %s is missing or not PropSyncData; using the built-in defaults." % DATA_PATH)
		data = PropSyncData.new()
	_session = get_node_or_null("/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_rotation = roster.level_rotation if roster != null else null
	_active = _session != null and _session.is_online() and _scene_mp != null and _rotation != null
	set_process(false)
	set_physics_process(false)
	if not _active:
		return
	_is_host = _session.is_host()
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	_rotation.level_loaded.connect(_on_level_loaded)
	_rotation.level_ready.connect(_on_level_ready)
	if _is_host:
		_session.player_left.connect(_on_player_left)
		roster.remote_player_added.connect(_add_teammate_body)
		roster.remote_player_removed.connect(_remove_teammate_body)
		for remote: RemotePlayer in roster.get_remote_players():
			_add_teammate_body(remote)
	if _rotation.get_level() != null:
		_watch_level(_rotation.get_level())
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
	_disconnect_level_and_roster()


func _on_session_ended(_reason: String) -> void:
	_active = false
	set_process(false)
	set_physics_process(false)
	_disconnect_level_and_roster()
	for peer_id: int in _teammate_bodies.keys():
		_remove_teammate_body(peer_id)


## Disconnects the LevelRotation and roster signals (the session ended, or this node leaves the tree).
func _disconnect_level_and_roster() -> void:
	if _rotation != null and is_instance_valid(_rotation):
		if _rotation.level_loaded.is_connected(_on_level_loaded):
			_rotation.level_loaded.disconnect(_on_level_loaded)
		if _rotation.level_ready.is_connected(_on_level_ready):
			_rotation.level_ready.disconnect(_on_level_ready)
	if roster != null and is_instance_valid(roster):
		if roster.remote_player_added.is_connected(_add_teammate_body):
			roster.remote_player_added.disconnect(_add_teammate_body)
		if roster.remote_player_removed.is_connected(_remove_teammate_body):
			roster.remote_player_removed.disconnect(_remove_teammate_body)


# ---- the level's props -------------------------------------------------------------------------------------------

func _on_level_loaded(_level_id_name: StringName, _visit: int) -> void:
	if not _active:
		return
	if not _is_host:
		# A new level: the old level's copies are gone with it, and its packets are stale until this one is ready.
		_ready_visit = -1
		_ready_confirmed = true
	_watch_level(_rotation.get_level())


## Numbers the level's props by their sorted paths; the host starts watching them, a client makes them copies.
func _watch_level(level: LevelBase) -> void:
	if level == null or level.get_instance_id() == _level_id:
		return
	_level_id = level.get_instance_id()
	_tracks.clear()
	var by_path: Dictionary = {}
	var paths: PackedStringArray = PackedStringArray()
	for prop: PushableProp in level.get_pushable_props():
		var path: String = String(level.get_path_to(prop))
		by_path[path] = prop
		paths.append(path)
	paths.sort()
	if paths.size() > 65535:
		_anomaly("level %s has %d props; only the first 65535 are synced" % [level.level_id, paths.size()])
		paths.resize(65535)
	_prop_count = paths.size()
	_path_hash = "\n".join(paths).hash() & 0xFFFFFFFF
	for i: int in paths.size():
		var prop: PushableProp = by_path[paths[i]]
		var id: int = i + 1
		prop.set_meta(META_NET_ID, id)
		if _is_host:
			var track: HostTrack = HostTrack.new()
			track.prop = prop
			track.net_id = id
			track.start_drawn = prop.get_drawn_transform()
			track.start_pose = prop.get_pose_transform()
			track.start_flags = _flags_of(prop)
			track.last_drawn = track.start_drawn
			track.last_pose = track.start_pose
			track.last_flags = track.start_flags
			prop.set_net_collision_mask(LevelBase.LAYER_TEAMMATE_BODY)
			prop.riders_dropped.connect(_on_riders_dropped.bind(track))
			_tracks[id] = track
		else:
			prop.make_copy()
			var copy: CopyTrack = CopyTrack.new()
			copy.prop = prop
			copy.net_id = id
			_tracks[id] = copy
	_log("level %s: %d props (path hash %08x)" % [level.level_id, _prop_count, _path_hash])


## The stream id of [param prop] (0 when it is not synced).
static func net_id_of(prop: PushableProp) -> int:
	return int(prop.get_meta(META_NET_ID, 0)) if prop != null else 0


## The prop with stream id [param net_id] on this machine (the host's prop, or a client's copy), or null.
func find_prop(net_id: int) -> PushableProp:
	if not _tracks.has(net_id):
		return null
	var held: Variant = (_tracks[net_id] as HostTrack).prop if _is_host else (_tracks[net_id] as CopyTrack).prop
	return held as PushableProp if is_instance_valid(held) else null


## Every stream id of the loaded level, ascending.
func get_prop_ids() -> PackedInt32Array:
	var ids: PackedInt32Array = PackedInt32Array(_tracks.keys())
	ids.sort()
	return ids


## The drawn pose (the Pose child's world transform: the visual) of prop [param net_id] on this machine: the host's
## simulated pose on the host, the copy's drawn pose on a client. Identity for an unknown id.
func get_prop_pose(net_id: int) -> Transform3D:
	var prop: PushableProp = find_prop(net_id)
	return prop.get_drawn_transform() if prop != null else Transform3D.IDENTITY


## The collider standing for prop [param net_id] on this machine (PushableProp.get_collider_box), {} for an unknown id.
func get_prop_collider(net_id: int) -> Dictionary:
	var prop: PushableProp = find_prop(net_id)
	return prop.get_collider_box() if prop != null else {}


func _flags_of(prop: PushableProp) -> int:
	if prop.is_tumbling():
		return FLAG_TUMBLING | (FLAG_LYING if prop.is_lying() else 0)
	return (FLAG_LYING if prop.is_lying() else 0) | (FLAG_RESTING if prop.is_resting() else 0)


# ---- host: teammates' bodies -------------------------------------------------------------------------------------

func _add_teammate_body(remote: RemotePlayer) -> void:
	if not _is_host or remote == null or _teammate_bodies.has(remote.get_peer_id()):
		return
	var standing: Array = _standing_shape()
	if standing.is_empty():
		_anomaly("no standing player shape in the player scene; teammate %d gets no body for the props" % remote.get_peer_id())
		return
	var body: AnimatableBody3D = AnimatableBody3D.new()
	body.name = "TeammateBody%d" % remote.get_peer_id()
	body.top_level = true
	body.sync_to_physics = true
	body.collision_layer = 0
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = standing[0] as Shape3D
	shape.transform = standing[1] as Transform3D
	body.add_child(shape)
	add_child(body)
	_teammate_bodies[remote.get_peer_id()] = body
	_log("teammate %d: a body for the props" % remote.get_peer_id())


func _remove_teammate_body(peer_id: int) -> void:
	var body: AnimatableBody3D = _teammate_bodies.get(peer_id) as AnimatableBody3D
	_teammate_bodies.erase(peer_id)
	if body != null and is_instance_valid(body):
		body.queue_free()


## The player's standing collision shape (a copy) and its transform under the player, read from the player scene's
## defaults (the scene the local player was instanced from), never from the live player, whose shape a dive may change:
## [Shape3D, Transform3D], or [] when the scene has no CollisionShape3D under its root.
func _standing_shape() -> Array:
	if roster == null or roster.local_player == null or roster.local_player.scene_file_path.is_empty():
		return []
	var scene: PackedScene = load(roster.local_player.scene_file_path) as PackedScene
	if scene == null:
		return []
	var state: SceneState = scene.get_state()
	for i: int in state.get_node_count():
		if state.get_node_name(i) != &"CollisionShape3D" or String(state.get_node_path(i, true)) not in [".", ""]:
			continue
		var shape: Shape3D = null
		var place: Transform3D = Transform3D.IDENTITY
		for k: int in state.get_node_property_count(i):
			var property: StringName = state.get_node_property_name(i, k)
			if property == &"shape":
				shape = state.get_node_property_value(i, k) as Shape3D
			elif property == &"transform":
				place = state.get_node_property_value(i, k)
		if shape != null:
			return [shape.duplicate() as Shape3D, place]
	return []


## Puts each teammate's body where the teammate is drawn; it collides only while the teammate has a state and can be
## targeted (story 053: a downed teammate stops blocking props).
func _move_teammate_bodies() -> void:
	for peer_id: int in _teammate_bodies:
		var body: AnimatableBody3D = _teammate_bodies[peer_id] as AnimatableBody3D
		var remote: RemotePlayer = roster.get_remote_player(peer_id) if roster != null else null
		if body == null or not is_instance_valid(body):
			continue
		var placed: bool = remote != null and remote.is_inside_tree() and remote.has_state()
		if placed:
			# Moved first (also while not live), then its layer toggled: never switched on where it last stood.
			body.global_transform = Transform3D(Basis.IDENTITY, remote.global_position)
		var layer: int = LevelBase.LAYER_TEAMMATE_BODY if placed and remote.is_targetable() else 0
		if body.collision_layer != layer:
			body.collision_layer = layer


## Host (probes): peer id -> the AnimatableBody3D standing for that teammate before the props.
func get_teammate_bodies() -> Dictionary:
	return _teammate_bodies.duplicate()


# ---- host: sending -----------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _is_host or not _active:
		return
	_move_teammate_bodies()
	if _can_send() and Engine.get_physics_frames() % get_ticks_per_send() == 0:
		_send_states()


## Physics ticks between two state packets: send_rate_hz rounded to the physics rate (2 at 60 ticks and 30 Hz).
func get_ticks_per_send() -> int:
	return maxi(1, roundi(float(Engine.physics_ticks_per_second) / maxf(data.send_rate_hz, 0.1)))


func _can_send() -> bool:
	return _active and _session.is_online() and not _session.is_leaving() and _scene_mp.has_multiplayer_peer() \
			and _scene_mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _moved(a: Transform3D, b: Transform3D) -> bool:
	if a.origin.distance_to(b.origin) > data.position_epsilon:
		return true
	var turn: float = a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion())
	return turn > deg_to_rad(data.rotation_epsilon_degrees)


func _send_states() -> void:
	var states: Array[PackedByteArray] = []
	var rests: Array[PackedByteArray] = []
	for id: int in _tracks:
		var track: HostTrack = _tracks[id] as HostTrack
		if not is_instance_valid(track.prop):
			continue
		var prop: PushableProp = track.prop
		if not prop.is_inside_tree():
			continue
		var drawn: Transform3D = prop.get_drawn_transform()
		var pose: Transform3D = prop.get_pose_transform()
		var flags: int = _flags_of(prop)
		var resting: bool = flags & FLAG_RESTING != 0
		var changed: bool = flags != track.last_flags or _moved(drawn, track.last_drawn) or _moved(pose, track.last_pose)
		if changed and not resting:
			track.moving = true
			states.append(_record(id, flags, drawn, pose))
		elif resting and (track.moving or changed):
			# Come to rest: its final pose, reliably, once. Then nothing until it moves again.
			track.moving = false
			rests.append(_record(id, flags, drawn, pose))
		else:
			continue
		track.last_drawn = drawn
		track.last_pose = pose
		track.last_flags = flags
	_send_records(Kind.STATE, states, 0)
	_send_records(Kind.REST, rests, 0)


## Sends [param records] in packets of up to max_records_per_packet: STATE unreliable-ordered to every client, REST
## reliable (to [param peer_id] alone when it is not 0).
func _send_records(kind: Kind, records: Array[PackedByteArray], peer_id: int) -> void:
	var i: int = 0
	while i < records.size():
		var count: int = mini(data.max_records_per_packet, records.size() - i)
		var packet: PackedByteArray = _header(kind)
		packet.append(count)
		for k: int in count:
			packet.append_array(records[i + k])
		if kind == Kind.STATE:
			_broadcast(packet, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
			_state_packets += 1
			_records_sent += count
		elif peer_id != 0:
			_send_packet_to(peer_id, packet)
			_rest_records_sent += count
		else:
			_broadcast(packet, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
			_rest_records_sent += count
		i += count


func _record(net_id: int, flags: int, drawn: Transform3D, pose: Transform3D) -> PackedByteArray:
	var r: PackedByteArray = PackedByteArray()
	r.resize(RECORD_SIZE)
	r.encode_u16(0, net_id)
	r.encode_u8(2, flags)
	r.encode_float(3, drawn.origin.x)
	r.encode_float(7, drawn.origin.y)
	r.encode_float(11, drawn.origin.z)
	_put_quat(r, 15, drawn.basis.get_rotation_quaternion())
	var q: float = maxf(data.pose_offset_quantum, 0.00001)
	r.encode_s16(23, clampi(roundi(pose.origin.x / q), -32767, 32767))
	r.encode_s16(25, clampi(roundi(pose.origin.y / q), -32767, 32767))
	r.encode_s16(27, clampi(roundi(pose.origin.z / q), -32767, 32767))
	_put_quat(r, 29, pose.basis.get_rotation_quaternion())
	return r


func _on_riders_dropped(_count: int, track: HostTrack) -> void:
	track.riders_dropped = true
	if not _is_host or not _can_send():
		return
	var packet: PackedByteArray = _header(Kind.RIDERS)
	packet.append_array(_u16(track.net_id))
	packet.append(0)
	_broadcast(packet, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	_rider_events_sent += 1


## Host: a client reported a level loaded. The first report of the current visit gets the catch-up, then the
## acknowledgement (both reliable, so the acknowledgement arrives after the catch-up).
func _on_level_ready_packet(from_id: int, p: PackedByteArray) -> void:
	if _session.get_player(from_id) == null or p.size() < HEADER_SIZE + 8:
		_anomaly("a LEVEL_READY from peer %d, not a player (or short), was dropped" % from_id)
		return
	var visit: int = mini(p.decode_u16(HEADER_SIZE), _current_visit())
	var before: int = int(_ready_visits.get(from_id, -1))
	_ready_visits[from_id] = maxi(before, visit)
	if visit == _current_visit() and visit > before:
		var count: int = p.decode_u16(HEADER_SIZE + 2)
		var path_hash: int = p.decode_u32(HEADER_SIZE + 4)
		if count != _prop_count or path_hash != _path_hash:
			_hash_mismatches += 1
			_anomaly("peer %d numbers this level's props differently (%d props, hash %08x; here %d, %08x): ids will not match"
					% [from_id, count, path_hash, _prop_count, _path_hash])
		_send_catch_up(from_id)
	var ack: PackedByteArray = _header(Kind.LEVEL_READY)
	ack.append_array(_u16(visit))
	_send_packet_to(from_id, ack)


## Host: every prop not at its level-start pose, reliably and flagged snap, and a RIDERS (catch-up) for every prop whose
## riders have dropped, to [param peer_id] alone.
func _send_catch_up(peer_id: int) -> void:
	var records: Array[PackedByteArray] = []
	var riders: PackedInt32Array = PackedInt32Array()
	for id: int in _tracks:
		var track: HostTrack = _tracks[id] as HostTrack
		if not is_instance_valid(track.prop):
			continue
		var prop: PushableProp = track.prop
		if not prop.is_inside_tree():
			continue
		var drawn: Transform3D = prop.get_drawn_transform()
		var pose: Transform3D = prop.get_pose_transform()
		var flags: int = _flags_of(prop)
		if flags != track.start_flags or _moved(drawn, track.start_drawn) or _moved(pose, track.start_pose):
			records.append(_record(id, flags | FLAG_SNAP, drawn, pose))
		if track.riders_dropped:
			riders.append(id)
	_send_records(Kind.REST, records, peer_id)
	for id: int in riders:
		var packet: PackedByteArray = _header(Kind.RIDERS)
		packet.append_array(_u16(id))
		packet.append(1)
		_send_packet_to(peer_id, packet)
		_rider_events_sent += 1
	_catch_ups_sent += 1
	_log("catch-up to peer %d, visit %d: %d prop(s) off their start pose, %d rider drop(s)" % [peer_id,
			_current_visit(), records.size(), riders.size()])


func _on_player_left(player: SessionPlayer) -> void:
	_ready_visits.erase(player.peer_id)
	_remove_teammate_body(player.peer_id)


func _send_packet_to(peer_id: int, packet: PackedByteArray) -> void:
	if not _is_host or not _can_send() or not _scene_mp.get_peers().has(peer_id):
		return
	if _scene_mp.send_bytes(packet, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE) == OK:
		_sent_bytes_to[peer_id] = int(_sent_bytes_to.get(peer_id, 0)) + packet.size()


func _broadcast(packet: PackedByteArray, mode: MultiplayerPeer.TransferMode) -> void:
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
	@warning_ignore("integer_division")
	h.encode_u32(3, (Engine.get_physics_frames() * TIME_UNITS_PER_SECOND / Engine.physics_ticks_per_second) & 0xFFFFFFFF)
	h.encode_u16(7, _current_visit() & 0xFFFF)
	return h


func _current_visit() -> int:
	return _rotation.get_visit_index() if _rotation != null else 0


# ---- client: level ready -----------------------------------------------------------------------------------------

## Client: this machine finished loading the level of [param visit]: accept its packets and tell the host.
func _on_level_ready(_level_id_name: StringName, visit: int) -> void:
	if _is_host or not _active:
		return
	_watch_level(_rotation.get_level())
	_ready_visit = visit
	_ready_confirmed = false
	_ready_since_msec = Time.get_ticks_msec()
	_level_ready_sends = 0
	_send_level_ready()


func _send_level_ready() -> void:
	_next_ready_send_msec = Time.get_ticks_msec() + roundi(data.level_ready_resend_seconds * 1000.0)
	if not _can_send() or not _scene_mp.get_peers().has(SessionService.HOST_PEER_ID):
		return
	var packet: PackedByteArray = _header(Kind.LEVEL_READY)
	packet.append_array(_u16(_ready_visit & 0xFFFF))
	packet.append_array(_u16(_prop_count))
	var hash_bytes: PackedByteArray = PackedByteArray()
	hash_bytes.resize(4)
	hash_bytes.encode_u32(0, _path_hash)
	packet.append_array(hash_bytes)
	if _scene_mp.send_bytes(packet, SessionService.HOST_PEER_ID, MultiplayerPeer.TRANSFER_MODE_RELIABLE) == OK:
		_level_ready_sends += 1


func _resend_level_ready() -> void:
	if _ready_confirmed or _ready_visit < 0:
		return
	var now: int = Time.get_ticks_msec()
	if now - _ready_since_msec > roundi(data.level_ready_resend_max_seconds * 1000.0):
		_ready_confirmed = true
		_anomaly("visit %d: the host did not acknowledge the props' LEVEL_READY in %.0f s; it is no longer resent"
				% [_ready_visit, data.level_ready_resend_max_seconds])
		return
	if now >= _next_ready_send_msec:
		_send_level_ready()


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
		_anomaly("a prop packet from peer %d, not the host, was dropped" % from_id)
		return
	if packet.size() < HEADER_SIZE or packet.decode_u8(1) != VERSION:
		_rejected_packets += 1
		_anomaly("a prop packet of %d bytes, version %d, was dropped" % [packet.size(),
				packet.decode_u8(1) if packet.size() > 1 else -1])
		return
	_received_bytes += packet.size()
	var kind: int = packet.decode_u8(2)
	if _ready_visit < 0 or packet.decode_u16(7) != (_ready_visit & 0xFFFF):
		# The travel race: a packet of a visit this machine has left, or has not finished loading.
		_stale[kind] = int(_stale.get(kind, 0)) + 1
		return
	var arrival: float = Time.get_ticks_usec() / 1000000.0
	var stamp: int = packet.decode_u32(3)
	var first: int = _first_stamp if _first_stamp >= 0 else stamp
	var t: float = _stamp_diff_seconds(stamp, first)
	if not _decode(packet, t):
		_rejected_packets += 1
		_anomaly("a malformed prop packet (kind %d, %d bytes) was dropped" % [kind, packet.size()])
		return
	_first_stamp = first
	_offsets.append(arrival - t)
	if _offsets.size() > data.clock_window_packets:
		_offsets = _offsets.slice(_offsets.size() - data.clock_window_packets)


func _decode(p: PackedByteArray, t: float) -> bool:
	var at: int = HEADER_SIZE
	match p.decode_u8(2):
		Kind.STATE, Kind.REST:
			if p.size() < at + 1:
				return false
			var count: int = p.decode_u8(at)
			if p.size() != at + 1 + count * RECORD_SIZE:
				return false
			var reliable: bool = p.decode_u8(2) == Kind.REST
			for k: int in count:
				_accept_record(p, at + 1 + k * RECORD_SIZE, t, reliable)
		Kind.RIDERS:
			if p.size() < at + 3:
				return false
			_rider_events_received += 1
			var track: CopyTrack = _tracks.get(p.decode_u16(at)) as CopyTrack
			if track == null or not is_instance_valid(track.prop):
				_unknown_records += 1
			elif p.decode_u8(at + 2) == 1:
				# The catch-up: they fell long ago. Draw the copy at its snap pose (sent just before), then drop them now.
				_draw_newest(track)
				if track.prop.copy_drop_riders() > 0:
					_rider_events_applied += 1
			else:
				track.events.append(t)
				track.idle = false
		Kind.LEVEL_READY:
			if p.size() < at + 2:
				return false
			if _ready_visit >= 0 and p.decode_u16(at) == (_ready_visit & 0xFFFF):
				_ready_confirmed = true
		_:
			return false
	return true


func _accept_record(p: PackedByteArray, at: int, t: float, reliable: bool) -> void:
	var track: CopyTrack = _tracks.get(p.decode_u16(at)) as CopyTrack
	if track == null or not is_instance_valid(track.prop):
		_unknown_records += 1
		return
	var flags: int = p.decode_u8(at + 2)
	var pos: Vector3 = Vector3(p.decode_float(at + 3), p.decode_float(at + 7), p.decode_float(at + 11))
	if not pos.is_finite() or absf(pos.x) > MAX_COORDINATE or absf(pos.y) > MAX_COORDINATE or absf(pos.z) > MAX_COORDINATE:
		_anomaly("prop %d: a state with a garbage position was dropped" % track.net_id)
		return
	var q: float = data.pose_offset_quantum
	var offset: Vector3 = Vector3(p.decode_s16(at + 23), p.decode_s16(at + 25), p.decode_s16(at + 27)) * q
	var sample: Array = [t, Transform3D(Basis(_get_quat(p, at + 15)), pos), Transform3D(Basis(_get_quat(p, at + 29)), offset),
			flags]
	if reliable:
		_rest_records_received += 1
	else:
		_records_received += 1
	track.idle = false
	var samples: Array[Array] = track.samples
	if flags & FLAG_SNAP != 0:
		# The catch-up: jump there (the copy may still stand at its level-start pose).
		samples.clear()
		samples.append(sample)
		return
	var interval: float = float(get_ticks_per_send()) / float(Engine.physics_ticks_per_second)
	if samples.is_empty():
		# It stood still (at its level-start pose, or where it was last drawn) until just before this state.
		samples.append([t - interval, track.prop.get_drawn_transform(), track.prop.get_pose_transform(), track.shown_flags])
	var last: Array = samples[samples.size() - 1]
	if t <= float(last[0]):
		# A reliable final pose overtaken by a later state: put it in time order (the later state stays newest).
		if reliable:
			for i: int in samples.size():
				if float(samples[i][0]) == t:
					samples[i] = sample
					return
				if float(samples[i][0]) > t:
					samples.insert(i, sample)
					return
		return
	if t - float(last[0]) > interval * data.rest_gap_intervals:
		# A prop at rest sends nothing: it lay still until just before this state, it did not glide all along.
		var hold: Array = last.duplicate()
		hold[0] = t - interval
		samples.append(hold)
	samples.append(sample)
	while samples.size() > 2 and float(samples[1][0]) < t - data.buffer_seconds:
		samples.pop_front()


# ---- client: drawing ---------------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _is_host:
		return
	_resend_level_ready()
	if _first_stamp < 0:
		return
	update_draw(Time.get_ticks_usec() / 1000000.0)


## Draws every copy and drops every due rider at this machine's clock [param now_sec] (public for probes).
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
	for id: int in _tracks:
		_draw_track(_tracks[id] as CopyTrack, _render_time)


func _draw_track(track: CopyTrack, t: float) -> void:
	if track.idle or not is_instance_valid(track.prop):
		return
	var samples: Array[Array] = track.samples
	if not samples.is_empty():
		var a: Array = samples[0]
		var b: Array = []
		for i: int in range(samples.size() - 1, -1, -1):
			if float(samples[i][0]) <= t:
				a = samples[i]
				b = samples[i + 1] if i + 1 < samples.size() else []
				break
		var drawn: Transform3D = a[1]
		var velocity: Vector3 = Vector3.ZERO
		var a_drawn: Transform3D = a[1]
		if not b.is_empty():
			var b_drawn: Transform3D = b[1]
			var span: float = float(b[0]) - float(a[0])
			if a_drawn.origin.distance_to(b_drawn.origin) <= data.snap_distance and span > 0.0:
				var f: float = clampf((t - float(a[0])) / span, 0.0, 1.0)
				var turn: Quaternion = a_drawn.basis.get_rotation_quaternion().slerp(b_drawn.basis.get_rotation_quaternion(), f)
				drawn = Transform3D(Basis(turn), a_drawn.origin.lerp(b_drawn.origin, f))
				velocity = (b_drawn.origin - a_drawn.origin) / span
		var flags: int = int(a[3])
		track.prop.copy_set_pose(drawn, a[2] as Transform3D, flags & FLAG_TUMBLING != 0, flags & FLAG_LYING != 0, velocity)
		track.shown_flags = flags
		# Idle once drawn at its newest sample (a drawn time still before the first sample is not idle).
		track.idle = b.is_empty() and t >= float(samples[samples.size() - 1][0])
	while not track.events.is_empty() and track.events[0] <= t:
		track.events.pop_front()
		if track.prop.copy_drop_riders() > 0:
			_rider_events_applied += 1
	if not track.events.is_empty():
		track.idle = false


## Draws [param track]'s copy at its newest sample at once (the catch-up's snap pose), with no draw delay.
func _draw_newest(track: CopyTrack) -> void:
	if track.samples.is_empty():
		return
	var newest: Array = track.samples[track.samples.size() - 1]
	var flags: int = int(newest[3])
	track.prop.copy_set_pose(newest[1] as Transform3D, newest[2] as Transform3D, flags & FLAG_TUMBLING != 0,
			flags & FLAG_LYING != 0, Vector3.ZERO)
	track.shown_flags = flags


func _min_offset() -> float:
	var best: float = INF
	for offset: float in _offsets:
		best = minf(best, offset)
	return best


## Seconds from [param first] to [param stamp] on the host's wrapping 1/10000 s clock. Signed 32-bit, so it is right
## within +-2^31 units of [param first]: about 59.6 hours of host physics time from the first packet, beyond which it
## wraps.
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


static func _put_quat(r: PackedByteArray, at: int, q: Quaternion) -> void:
	var n: Quaternion = q.normalized()
	r.encode_s16(at, clampi(roundi(n.x * QUAT_SCALE), -32767, 32767))
	r.encode_s16(at + 2, clampi(roundi(n.y * QUAT_SCALE), -32767, 32767))
	r.encode_s16(at + 4, clampi(roundi(n.z * QUAT_SCALE), -32767, 32767))
	r.encode_s16(at + 6, clampi(roundi(n.w * QUAT_SCALE), -32767, 32767))


static func _get_quat(p: PackedByteArray, at: int) -> Quaternion:
	var q: Quaternion = Quaternion(p.decode_s16(at) / QUAT_SCALE, p.decode_s16(at + 2) / QUAT_SCALE,
			p.decode_s16(at + 4) / QUAT_SCALE, p.decode_s16(at + 6) / QUAT_SCALE)
	return q.normalized() if q.length_squared() > 0.000001 else Quaternion.IDENTITY


# ---- diagnostics -------------------------------------------------------------------------------------------------

## True on the host (sending), false on a client (drawing).
func is_sender() -> bool:
	return _is_host


## Host: payload bytes sent to [param peer_id] so far.
func get_sent_bytes_to(peer_id: int) -> int:
	return int(_sent_bytes_to.get(peer_id, 0))


## Host: STATE records sent so far (unreliable).
func get_records_sent() -> int:
	return _records_sent


## Client: STATE records received so far (REST records are in get_client_stats).
func get_records_received() -> int:
	return _records_received


## Props moving now: on the host, props sent as moving and not yet at rest; on a client, copies still gliding (or with
## a rider drop due).
func get_moving_count() -> int:
	var n: int = 0
	for id: int in _tracks:
		if _is_host:
			var host_track: HostTrack = _tracks[id] as HostTrack
			if host_track.moving:
				n += 1
		else:
			var copy_track: CopyTrack = _tracks[id] as CopyTrack
			if not copy_track.idle:
				n += 1
	return n


## Host: {state_packets, records, rest_records, rider_events, catch_ups, tracked, moving, hash_mismatches, teammates}.
func get_host_stats() -> Dictionary:
	return {&"state_packets": _state_packets, &"records": _records_sent, &"rest_records": _rest_records_sent,
			&"rider_events": _rider_events_sent, &"catch_ups": _catch_ups_sent, &"tracked": _tracks.size(),
			&"moving": get_moving_count(), &"hash_mismatches": _hash_mismatches, &"teammates": _teammate_bodies.size()}


## Client: {bytes, records, rest_records, unknown_records, rejected, rider_events, riders_applied, copies, moving,
## stale, ready_visit, level_ready_sends, ready_confirmed}. stale counts packets dropped for a visit other than the one
## loaded.
func get_client_stats() -> Dictionary:
	var stale: int = 0
	for k: int in _stale:
		stale += int(_stale[k])
	return {&"bytes": _received_bytes, &"records": _records_received, &"rest_records": _rest_records_received,
			&"unknown_records": _unknown_records, &"rejected": _rejected_packets, &"rider_events": _rider_events_received,
			&"riders_applied": _rider_events_applied, &"copies": _tracks.size(), &"moving": get_moving_count(),
			&"stale": stale, &"ready_visit": _ready_visit, &"level_ready_sends": _level_ready_sends,
			&"ready_confirmed": _ready_confirmed}


## Client: the host-clock time (seconds since the first packet) the copies are drawn at now.
func get_render_time() -> float:
	return _render_time


## The number of props and the hash of their sorted paths for the loaded level ({count, hash}).
func get_level_numbering() -> Dictionary:
	return {&"count": _prop_count, &"hash": _path_hash}


func _log(text: String) -> void:
	if data.log_events:
		print("PROPSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("PROPSYNC anomaly: %s%s" % [text, extra])
