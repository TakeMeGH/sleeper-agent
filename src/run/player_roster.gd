class_name PlayerRoster
extends Node3D
## The game scene's `Players` node (story 047): the teammates on this machine, and the stream of player states.
##
## The local player is always the scene's own `Player` (in solo and online alike), so the HUD, crosshair, upgrade
## offer and every other node wired to it by NodePath keep working unchanged. Every other player in the session gets
## a RemotePlayer child here, named by peer id (Players/<peer id> on every machine). These live outside the level
## holder, so a level change does not free them; a player who leaves or drops is removed at once (no stale name).
##
## D1, each player moves themselves: every machine samples its own Player at PlayerSyncData.send_rate_hz and sends
## the 32-byte PlayerSnapshot unreliable and ordered: a client to the host, the host to every client. The host also
## forwards each client's snapshot to the other clients, with the origin overwritten by the real sender (a client can
## only ever move its own body). The packets are raw (SceneMultiplayer.send_bytes / peer_packet), not RPCs: an RPC
## needs the same node path on the receiver, and a machine still loading, back in the menu or running a stand-in
## scene would log an engine error for each one; a raw packet nobody listens to is simply dropped.
##
## Solo (no Session, or no peer): nothing is spawned, sent or received.

## A teammate's body was added (part B hooks its rig here if it needs to).
signal remote_player_added(remote: RemotePlayer)
## A teammate's body was removed (the player left or dropped, or the session ended).
signal remote_player_removed(peer_id: int)

const DATA_PATH: String = "res://assets/data/net/player_sync.tres"

@export var data: PlayerSyncData
## This machine's player: the scene's Player.
@export var local_player: PlayerController
## The Game root; its level_loaded marks a placement in the stream (the receiver jumps instead of gliding).
@export var level_rotation: LevelRotation
@export var remote_player_scene: PackedScene

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _inventory: SubstanceInventory = null
var _active: bool = false
var _shot_counter: int = 0
var _hit_counter: int = 0
var _place_counter: int = 0
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _sent_packets: int = 0
var _sent_bytes: int = 0
var _forwarded_packets: int = 0
var _received_packets: int = 0
var _rejected_packets: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


func _ready() -> void:
	# Teammates keep moving while this machine's game is paused (an online run does not stop for one player).
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		data = load(DATA_PATH) as PlayerSyncData
	if data == null:
		push_error("PlayerRoster: %s is missing or not PlayerSyncData; using the built-in defaults." % DATA_PATH)
		data = PlayerSyncData.new()
	if local_player != null:
		if local_player.weapon_holder != null:
			local_player.weapon_holder.shot_fired.connect(_on_shot_fired)
		_inventory = local_player.get_node_or_null("SubstanceInventory") as SubstanceInventory
	if level_rotation != null:
		level_rotation.level_loaded.connect(_on_level_loaded)
	_session = get_node_or_null("/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_active = _session != null and _session.is_online() and _scene_mp != null
	set_process(_active)
	set_physics_process(_active)
	if not _active:
		return
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.player_joined.connect(_on_player_joined)
	_session.player_left.connect(_on_player_left)
	_session.session_ended.connect(_on_session_ended)
	for player: SessionPlayer in _session.get_players():
		_spawn(player)
	_log("%d teammate(s); sending %d-byte snapshots at %.0f Hz" % [get_child_count(), PlayerSnapshot.SIZE,
			data.send_rate_hz])
	if local_player != null:
		# Story 049: the hit counter teammates flinch on (every hit this player takes: bullets, swings, blasts).
		local_player.hit_taken.connect(func(_damage: float, _source: Variant) -> void:
			_hit_counter = (_hit_counter + 1) & 0xFF)
	# Story 049: the shot stream (host-run bullets and hits). Online only, so solo keeps today's shooting path.
	var shots: ShotSync = ShotSync.new()
	shots.name = "ShotSync"
	shots.roster = self
	add_child(shots)
	# Story 050: the zone stream (the host decides every slow-motion zone). Online only, so solo keeps TimeZones' path.
	var zone_sync: ZoneSync = ZoneSync.new()
	zone_sync.name = "ZoneSync"
	zone_sync.roster = self
	add_child(zone_sync)
	# Story 051: the teammate state stream (heart, substances, gun, Shift) and a failing heart reported to the host.
	# Online only, so solo keeps the heart ending the run.
	var player_states: PlayerStateSync = PlayerStateSync.new()
	player_states.name = "PlayerStateSync"
	player_states.roster = self
	add_child(player_states)
	# Story 050: the prop stream (host-run tables, railings and bins). Online only, so solo props are unchanged.
	var props: PropSync = PropSync.new()
	props.name = "PropSync"
	props.roster = self
	add_child(props)
	# Story 051: the pickup stream (the host decides every drop and who takes it). Online only, so solo drops are unchanged.
	var pickups: PickupSync = PickupSync.new()
	pickups.name = "PickupSync"
	pickups.roster = self
	add_child(pickups)
	# Story 052 part C (D8): the card stream (each player picks their own cards with no pause; the host's next wave waits
	# for every pick or the timer). Online only, so solo keeps the paused offer.
	var cards: CardSync = CardSync.new()
	cards.name = "CardSync"
	cards.roster = self
	add_child(cards)
	# Story 052: the economy stream (the host checks every buy and keeps each player's ledger; doors are shared). Online
	# only, so solo buys are unchanged.
	var economy: EconomySync = EconomySync.new()
	economy.name = "EconomySync"
	economy.roster = self
	add_child(economy)
	# Story 052 part B (D10): the slot stream (one player at a time; the host decides each pull and every machine plays
	# it; the gun goes to the puller; the luck levels are the machine's). After EconomySync, which it pays through.
	# Online only, so solo pulls are unchanged.
	var slots: SlotSync = SlotSync.new()
	slots.name = "SlotSync"
	slots.roster = self
	add_child(slots)
	# Story 054: the short co-op messages ("left", "is down", "revived"). Before LifeSync, which posts to it. Online
	# only, so solo shows no message stack.
	var message_scene: PackedScene = load(NetMessages.SCENE_PATH) as PackedScene
	var messages: NetMessages = message_scene.instantiate() as NetMessages if message_scene != null else null
	if messages != null:
		messages.name = "NetMessages"
		add_child(messages)
	else:
		push_error("PlayerRoster: %s is missing or not NetMessages; no co-op messages." % NetMessages.SCENE_PATH)
	# Story 053 (D4): the life stream (down, revive, bleed out, return, the shared run end and travelling together; the
	# host decides every life state). It makes the online-only DownState, Revive, SpectateCamera and CoopOverlay. Online
	# only, so solo keeps story 018's death flow.
	var lives: LifeSync = LifeSync.new()
	lives.name = "LifeSync"
	lives.roster = self
	add_child(lives)
	# Story 054: the Esc menu (Resume, Leave run; holds this machine's player, never pauses). After CardSync and
	# LifeSync, which it reads. Online only, so solo's Esc frees the mouse as before.
	var menu_scene: PackedScene = load(CoopMenu.SCENE_PATH) as PackedScene
	var menu: CoopMenu = menu_scene.instantiate() as CoopMenu if menu_scene != null else null
	if menu != null:
		menu.name = "CoopMenu"
		menu.player = local_player
		menu.roster = self
		menu.session = _session
		add_child(menu)
	else:
		push_error("PlayerRoster: %s is missing or not a CoopMenu; no Esc menu online." % CoopMenu.SCENE_PATH)


func _exit_tree() -> void:
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null:
		if _session.player_joined.is_connected(_on_player_joined):
			_session.player_joined.disconnect(_on_player_joined)
		if _session.player_left.is_connected(_on_player_left):
			_session.player_left.disconnect(_on_player_left)
		if _session.session_ended.is_connected(_on_session_ended):
			_session.session_ended.disconnect(_on_session_ended)


# ---- teammates ------------------------------------------------------------------------------------------------

## The body of the player with [param peer_id], or null (also for this machine's own id).
func get_remote_player(peer_id: int) -> RemotePlayer:
	return get_node_or_null(NodePath(str(peer_id))) as RemotePlayer


## Every teammate body on this machine.
func get_remote_players() -> Array[RemotePlayer]:
	var list: Array[RemotePlayer] = []
	for child: Node in get_children():
		if child is RemotePlayer:
			list.append(child as RemotePlayer)
	return list


func _on_player_joined(player: SessionPlayer) -> void:
	_spawn(player)


func _on_player_left(player: SessionPlayer) -> void:
	_despawn(player.peer_id)


func _on_session_ended(_reason: String) -> void:
	for remote: RemotePlayer in get_remote_players():
		_despawn(remote.get_peer_id())
	_active = false
	_held.clear()
	set_process(false)
	set_physics_process(false)


func _spawn(player: SessionPlayer) -> void:
	if player == null or player.peer_id == _session.get_local_peer_id() or get_remote_player(player.peer_id) != null:
		return
	if remote_player_scene == null:
		push_error("PlayerRoster: no remote_player_scene; teammate %d is not shown" % player.peer_id)
		return
	var remote: RemotePlayer = remote_player_scene.instantiate() as RemotePlayer
	remote.data = data
	remote.setup(player.peer_id, player.display_name, player.slot, _session.get_slot_color(player.slot))
	remote.stream_starved.connect(func(overrun: float, before: float, after: float) -> void:
		_anomaly("teammate %d starved: drawn %.1f ms past the newest snapshot; clock offset %.4f -> %.4f s"
				% [player.peer_id, overrun * 1000.0, before, after]))
	add_child(remote)
	_log("teammate added: %s (slot %d, id %d)" % [player.display_name, player.slot, player.peer_id])
	remote_player_added.emit(remote)


## Removes the body at once (out of the tree now, freed at the end of the frame): no stale name, no error.
func _despawn(peer_id: int) -> void:
	var remote: RemotePlayer = get_remote_player(peer_id)
	if remote == null:
		return
	remove_child(remote)
	remote.queue_free()
	_log("teammate removed: id %d" % peer_id)
	remote_player_removed.emit(peer_id)


# ---- sending ---------------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if not _can_send():
		return
	# A whole number of physics ticks between two snapshots, so they are evenly spaced (a wall-clock timer against
	# 60 Hz ticks alternates gaps, which eats the receiver's interpolation margin).
	if Engine.get_physics_frames() % get_ticks_per_snapshot() == 0:
		send_local_state()


## Physics ticks between two snapshots: send_rate_hz rounded to the physics rate (2 at 60 ticks and 30 Hz).
func get_ticks_per_snapshot() -> int:
	return maxi(1, roundi(float(Engine.physics_ticks_per_second) / maxf(data.send_rate_hz, 0.1)))


func _can_send() -> bool:
	return _active and _session.is_online() and _session.is_run_started() and not _session.is_leaving() \
			and is_instance_valid(local_player) \
			and _scene_mp.has_multiplayer_peer() \
			and _scene_mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Sends this machine's player state now: a client to the host, the host to every connected client.
func send_local_state() -> void:
	var bytes: PackedByteArray = build_local_snapshot().encode()
	var connected: PackedInt32Array = _scene_mp.get_peers()
	if _session.is_host():
		for player: SessionPlayer in _session.get_players():
			if player.peer_id != SessionService.HOST_PEER_ID and connected.has(player.peer_id):
				_send(bytes, player.peer_id)
	elif connected.has(SessionService.HOST_PEER_ID):
		_send(bytes, SessionService.HOST_PEER_ID)


## This machine's player as a snapshot, read through the player's public API (nothing in the player is changed).
func build_local_snapshot() -> PlayerSnapshot:
	var s: PlayerSnapshot = PlayerSnapshot.new()
	s.origin_peer = _session.get_local_peer_id() if _session != null else SessionService.HOST_PEER_ID
	s.time_stamp = (Engine.get_physics_frames() * PlayerSnapshot.TIME_UNITS_PER_SECOND / Engine.physics_ticks_per_second) & 0xFFFFFFFF
	s.position = local_player.global_position
	s.yaw = local_player.global_rotation.y
	s.pitch = local_player.head.rotation.x if local_player.head != null else 0.0
	s.on_floor = local_player.is_on_floor()
	var dive: DiveState = local_player.dive_state
	s.diving = dive != null and dive.is_diving()
	s.dive_phase = int(dive.get_phase()) if dive != null else 0
	var horizontal: float = Vector2(local_player.velocity.x, local_player.velocity.z).length()
	s.walking = not s.diving and s.on_floor and horizontal > data.walk_speed_threshold
	var holder: WeaponHolder = local_player.weapon_holder
	var gun: Gun = holder.get_current_gun() if holder != null else null
	if gun != null:
		s.reloading = gun.is_reloading()
		s.gun_index = data.gun_ids.find(gun.data.gun_id) + 1 if gun.data != null else 0
		if s.gun_index == 0:
			_anomaly("gun %s is not in player_sync.tres gun_ids; sent as unknown" % (gun.data.gun_id if gun.data else &"?"))
	if _inventory != null:
		for i: int in data.consume_kinds.size():
			if _inventory.is_consuming(data.consume_kinds[i]):
				s.consume_index = i + 1
				break
	s.shot_counter = _shot_counter & 0xFF
	s.hit_counter = _hit_counter & 0xFF
	s.place_counter = _place_counter & 0xFF
	return s


func _send(bytes: PackedByteArray, peer_id: int) -> void:
	var err: Error = _scene_mp.send_bytes(bytes, peer_id, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
	if err != OK:
		_anomaly("sending a snapshot to peer %d failed: %s" % [peer_id, error_string(err)])
		return
	_sent_packets += 1
	_sent_bytes += bytes.size()


func _on_shot_fired(_gun: GunData) -> void:
	_shot_counter = (_shot_counter + 1) & 0xFF


func _on_level_loaded(_level_id: StringName, _visit: int) -> void:
	_place_counter = (_place_counter + 1) & 0xFF


## Story 053: this machine's player was just placed somewhere else (returning at its start after bleeding out): the
## next snapshot marks a placement, so teammates show the body there at once instead of gliding it across the level.
func mark_placement() -> void:
	_place_counter = (_place_counter + 1) & 0xFF


# ---- receiving -------------------------------------------------------------------------------------------------

func _on_peer_packet(from_id: int, packet: PackedByteArray) -> void:
	if not _active or not PlayerSnapshot.is_player_packet(packet):
		return
	var now: float = _now_sec()
	if _session.is_host():
		_forward(from_id, packet)
	if data.debug_incoming_delay_seconds > 0.0:
		_held.append([now + data.debug_incoming_delay_seconds, from_id, packet])
		return
	_accept(from_id, packet, now)


func _process(_delta: float) -> void:
	# Debug lag: a held snapshot arrives in the first frame at or after its release time, stamped with that frame's
	# clock, as a packet from a slower network would be (the game sees a packet when the frame polls it).
	var now: float = _now_sec()
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray, now)


## Host: passes a client's snapshot on to every other client, stamped with the real sender.
func _forward(from_id: int, packet: PackedByteArray) -> void:
	if _session.get_player(from_id) == null or PlayerSnapshot.decode(packet) == null:
		return
	var out: PackedByteArray = packet.duplicate()
	PlayerSnapshot.set_origin(out, from_id)
	var connected: PackedInt32Array = _scene_mp.get_peers()
	for player: SessionPlayer in _session.get_players():
		var id: int = player.peer_id
		if id != SessionService.HOST_PEER_ID and id != from_id and connected.has(id):
			_send(out, id)
			_forwarded_packets += 1


func _accept(from_id: int, packet: PackedByteArray, arrival_sec: float) -> void:
	if not _active:
		return
	var snapshot: PlayerSnapshot = PlayerSnapshot.decode(packet)
	if snapshot == null:
		_rejected_packets += 1
		_anomaly("a malformed player packet from peer %d (%d bytes, version %d) was dropped" % [from_id, packet.size(),
				packet.decode_u8(1) if packet.size() > 1 else -1])
		return
	var origin: int = from_id
	if not _session.is_host():
		if from_id != SessionService.HOST_PEER_ID:
			_rejected_packets += 1
			_anomaly("a player packet from peer %d, not the host, was dropped" % from_id)
			return
		origin = snapshot.origin_peer
	if origin == _session.get_local_peer_id():
		return
	var remote: RemotePlayer = get_remote_player(origin)
	if remote == null:
		# A player who just left, or one this list does not know yet: nothing to move.
		_rejected_packets += 1
		return
	_received_packets += 1
	remote.push_snapshot(snapshot, arrival_sec)


# ---- diagnostics -----------------------------------------------------------------------------------------------

## Snapshots this machine sent (forwards included) and their payload bytes.
func get_sent_packet_count() -> int:
	return _sent_packets


func get_sent_bytes() -> int:
	return _sent_bytes


## Host only: snapshots passed on from one client to the others.
func get_forwarded_packet_count() -> int:
	return _forwarded_packets


## Snapshots handed to a teammate body.
func get_received_packet_count() -> int:
	return _received_packets


## Snapshots dropped (malformed, from an unknown player, not from the host).
func get_rejected_packet_count() -> int:
	return _rejected_packets


func _now_sec() -> float:
	return Time.get_ticks_usec() / 1000000.0


func _log(text: String) -> void:
	if data.log_events:
		print("PLAYERS %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("PLAYERS anomaly: %s%s" % [text, extra])
