class_name ShotSync
extends Node
## Story 049 part A (D1, the host decides): every bullet is the host's, and so is every hit.
##
## Made by PlayerRoster only when the Session is online (solo has no ShotSync, and Bullets keeps its solo path). It
## sets Bullets.observed and listens to Bullets' signals.
## - A client's trigger pull is drawn at once as this machine's prediction (Bullets.predict_player_shots: a DRAWN
##   shot, muzzle flash, recoil and sound as in solo) and sent to the host as a REQUEST: gun, shot id, start, muzzle
##   and one direction per bullet. The host checks it (gun carried and in hand, fire rate, start near the shooter,
##   sizes), fires it as a PLAYER shot with the gun's rules, and broadcasts it as a SHOT. A refused shot is counted,
##   logged and answered with REFUSED (the client closes it with no hits); nothing is drawn elsewhere.
## - Handover: the host fires the client's own start and directions, so its copy flies the client's line. When the
##   SHOT echo reaches the shooter, the local bullets are bound to the host's key and from then end where the host's
##   ended (END). The local bullet keeps its own timing on that line (it is ahead of the host's copy by half a round
##   trip of flight), so there is no snap; the lateral distance between the two lines is measured (get_stats).
## - Hits: the host sends each hit of a teammate's bullet to that shooter alone (RESULT, with its own shot id and the
##   enemy's stream id), and LANDED when the shot's last bullet ended. The shooter relays them through
##   WeaponHolder.relay_bullet_hit / land_shot, so gun_feel, points, sounds and Overdose hear them as in solo, a round
##   trip later. The host's own player hears nothing of a teammate's shot (no holder on the host's copy).
## - Impacts are events (IMPACT: the host's point, normal and kind), drawn by every machine but the shooter, whose
##   gun_feel draws the same point from RESULT. The host draws a teammate's hits itself.
## - Every bullet the host runs (its player's, a teammate's, an enemy's) is drawn on the clients as a DRAWN streak with
##   no sweep, from the SHOT's arrival, and ends at the END's travel (both one way late, so it ends where it did).
## - Enemy bullets on the host also test the teammates' bodies (Bullets.teammate_test: a capsule per RemotePlayer,
##   which has no collider). A hit goes to that player's machine only (STRUCK), whose own player takes it at once
##   (take_hit: heart-rate drop, hit arc, hit sound). The flinch teammates see rides the player snapshot's hit counter.
## - No friendly fire (D12): a teammate is a RemotePlayer with no collider on every machine, and the host's copy of a
##   teammate's shot excludes the host's own player.
## - Grenades (part B1): a client's launcher pull launches a DRAWN grenade at once (WeaponHolder.predict_grenades: it
##   flies and draws, holds where it touches something, applies nothing) and sends the same REQUEST, with the launch
##   point as start, the camera as muzzle and the launch direction. The host checks it as a shot, launches the real
##   grenade from the client's own start and velocity (so both arcs are the same parabola), spared from its own player
##   (D12), and broadcasts GRENADE. The shooter binds its drawn grenade to the host's key (the handover, measured as the
##   distance to the host's arc at the drawn grenade's age); every other machine draws the grenade from GRENADE. The
##   host's grenade explodes and applies damage, push, thrown bodies and armour; each target goes to every machine but
##   the shooter as an IMPACT (the host draws a client's), and to the shooter in one BLAST_RESULT, relayed through
##   WeaponHolder.relay_blast_hit and close_blast (one blast id: shot_hit, points, blast_landed as in solo). BLAST then
##   ends every machine's drawn grenade at the host's centre and plays the explosion there (each machine shakes by its
##   own player's distance, Explosion._shake); on the shooter's machine only, its own player takes its own share of the
##   blast (Grenade.finish_drawn; D12). The host's own grenade takes the solo path and is broadcast the same way.
## - Part B2, the kill hitstop (D7): online this machine's ShiftAbility is set to local_hitstop, so a kill pauses only
##   its own player's view and gun (PlayerTime) and never Engine.time_scale; set back to solo when the stream ends.
## - Part B2, teammates' shots heard: each teammate shot is heard once, from the event that starts its streak or
##   grenade here (the host: a teammate's PLAYER shot it fires, a teammate's grenade it launches; a client: a SHOT or
##   GRENADE of another slot). RemotePlayer.hear_shot hands the gun to its PlayerBody, which plays the gun's own shot
##   take in 3D at the teammate. Not the snapshot's shot counter: SHOT and GRENADE are one reliable event per accepted
##   shot with the gun that fired it; the counter can merge shots in one snapshot and only knows the gun in hand.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as PlayerRoster and EnemySync: a raw packet
## nobody listens to is dropped, where an RPC needs the same node path on a machine that may still be loading. Every
## kind is reliable (hits, refusals and the streak's start and end must not be lost; the streaks are a few packets
## per shot), on channel 0, so a LOADOUT sent at a switch arrives before the REQUEST that follows it.
##
## Packet (little-endian), version 1: 0 u8 magic 0x53 | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   LOADOUT  (client to host) u8 gun in hand | u8 n | n x u8 carried guns. Gun = ShotSyncData.guns index + 1.
##   REQUEST  (client to host) u32 shot id | u8 gun | u8 flags (1 Overdosed) | f32 damage | u8 pierce count |
##            f32 pierce damage multiplier | 3 x f32 start | 3 x f32 muzzle | u8 n | n x 3 x f32 direction
##   SHOT     (host to all) u8 shooter slot (0 an enemy) | u32 key | u32 shooter's shot id | u8 gun | u8 flags |
##            f32 speed | f32 range | u32 RGBA8 | f32 width | 3 x f32 start | 3 x f32 muzzle | u8 n | n x 3 x f32
##   END      (host to all) u32 key | u8 bullet | f32 travelled
##   IMPACT   (host to all but the shooter) u8 kind (Impact) | 3 x f32 point | 3 x f32 normal | 3 x f32 direction
##   RESULT   (host to the shooter) u32 shot id | u8 bullet | u8 flags (1 damageable, 2 killed, 4 pierces) |
##            u16 enemy stream id (0 none) | 3 x f32 point | 3 x f32 normal | 3 x f32 direction
##   LANDED   (host to the shooter) u32 shot id          REFUSED (host to the shooter) u32 shot id | u8 Refusal
##   STRUCK   (host to the struck player) f32 damage | 3 x f32 direction | 3 x f32 enemy position
##   GRENADE  (host to all) u8 shooter slot | u32 key | u32 shooter's shot id (0 the host's) | u8 gun | u8 flags |
##            3 x f32 launch point | 3 x f32 velocity | 3 x f32 camera origin
##   BLAST    (host to all) u32 key | u8 gun | u8 flags | 3 x f32 centre | 3 x f32 normal | f32 the host grenade's flight
##            age (s) at the blast (radius and tint follow from the gun's GrenadeData and the Overdosed flag, on every
##            machine alike). A drawn grenade ends when its own flight reaches that age (Grenade.finish_drawn_at), as a
##            drawn bullet ends at END's travel: the shooter's, ahead, at once; one drawn from GRENADE when it gets there.
##   BLAST_RESULT (host to the shooter) u32 shot id | 3 x f32 centre | u8 n | n x (u16 enemy stream id | u8 flags
##            (1 damageable, 2 killed) | 3 x f32 point | 3 x f32 direction | f32 push); sent before BLAST
## A receiver drops another magic or version, a wrong size, a kind it does not take, a sender other than the host (on a
## client) or outside the session (on the host), and a packet of another visit; each is counted and logged,
## rate-limited.

## Client: the host's result for one bullet of this machine's shot arrived (probes measure the hit point with it).
signal result_received(shot_id: int, pellet: int, position: Vector3, enemy_id: int, damageable: bool, killed: bool)
## Client: this machine's shot was bound to the host's copy. lateral: the largest distance (m) from a local bullet in
## flight to the host's line at the same travel; seconds: request to echo.
signal handed_over(shot_id: int, lateral: float, seconds: float)
## Host: a teammate's shot request was refused.
signal request_refused(peer_id: int, shot_id: int, reason: int)
## Every machine: an impact was drawn from the host's hit (IMPACT here, or a teammate's hit on the host).
signal impact_drawn(kind: int, position: Vector3)
## Client: this machine's drawn grenade was bound to the host's. lateral: its distance (m) from the host's arc at its
## age; seconds: request to echo.
signal grenade_handed_over(shot_id: int, lateral: float, seconds: float)
## Client: a host blast was drawn here at [param center]. own: this machine's launch. drawn_at: where this machine's drawn
## grenade was when the blast arrived (centre when there was none).
signal blast_drawn(key: int, center: Vector3, own: bool, drawn_at: Vector3)
## Client: the host's result of this machine's blast (hits: [enemy id, flags, point, direction, push] each).
signal blast_result_received(shot_id: int, center: Vector3, hits: Array)
## Host: a grenade went off (peer_id 0: the host's player's).
signal blast_sent(peer_id: int, shot_id: int, center: Vector3)

const DATA_PATH: String = "res://assets/data/net/shot_sync.tres"
const MAGIC: int = 0x53
const VERSION: int = 1
const HEADER_SIZE: int = 9
const TIME_UNITS_PER_SECOND: int = 10000
const MAX_COORDINATE: float = 100000.0
const FLAG_OVERDOSED: int = 1
const RESULT_DAMAGEABLE: int = 1
const RESULT_KILLED: int = 2
const RESULT_PIERCES: int = 4
## Payload bytes before the directions (REQUEST, SHOT), and of the fixed-size kinds.
const REQUEST_FIXED: int = 40
const SHOT_FIXED: int = 52
const END_SIZE: int = 9
const IMPACT_SIZE: int = 37
const RESULT_SIZE: int = 44
const LANDED_SIZE: int = 4
const REFUSED_SIZE: int = 5
const STRUCK_SIZE: int = 28
const GRENADE_SIZE: int = 47
const BLAST_SIZE: int = 34
const BLAST_RESULT_FIXED: int = 17
const BLAST_HIT_SIZE: int = 31

enum Kind { LOADOUT = 1, REQUEST = 2, SHOT = 3, END = 4, IMPACT = 5, RESULT = 6, LANDED = 7, REFUSED = 8, STRUCK = 9,
		GRENADE = 10, BLAST = 11, BLAST_RESULT = 12 }
enum Impact { WALL = 0, BLOOD = 1, KILL = 2, CORPSE = 3 }
enum Refusal { RATE = 1, GUN = 2, ORIGIN = 3, MALFORMED = 4 }

## The kinds each side takes (read-only, so nothing is built per packet).
const HOST_TAKES: Array[int] = [Kind.LOADOUT, Kind.REQUEST]
const CLIENT_TAKES: Array[int] = [Kind.SHOT, Kind.END, Kind.IMPACT, Kind.RESULT, Kind.LANDED, Kind.REFUSED, Kind.STRUCK,
		Kind.GRENADE, Kind.BLAST, Kind.BLAST_RESULT]
## _teammate_test's answer when no teammate is reached (read-only: no Dictionary per enemy bullet step).
const NO_HIT: Dictionary = {}


## Host: what it knows of one teammate's guns, and their fire-rate allowance.
class PeerGuns:
	var hand: int = 0
	var carried: PackedByteArray = PackedByteArray()
	var credit: float = 0.0
	var last_usec: int = 0


## Client: one of this machine's shots, waiting for the host.
class Pending:
	var shot: Bullets.Shot
	var origin: Vector3 = Vector3.ZERO
	var sent_usec: int = 0


## One grenade on the wire (host: one it runs; client: its own launch, or one it draws for the host).
class NetGrenade:
	var grenade: Grenade
	var key: int = 0
	## Host: the peer that launched it (0 = the host's player).
	var peer: int = 0
	## The shooter's shot id (0 for the host's own grenade).
	var shot_id: int = 0
	var gun: int = 0
	var flags: int = 0
	var gun_data: GunData
	var from: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var started_usec: int = 0
	## Host: the blast's targets for a teammate shooter, [enemy id, flags, point, direction, push] each.
	var hits: Array[Array] = []
	## Client: this machine's own launch.
	var own: bool = false


@export var data: ShotSyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _bullets: Bullets = null
var _holder: WeaponHolder = null
## Part B2 (D7): this machine's player's ShiftAbility, put on the local hitstop while the stream is up.
var _shift: ShiftAbility = null
var _rotation: LevelRotation = null
var _active: bool = false
var _is_host: bool = false
var _next_key: int = 1
var _peers: Dictionary = {}
var _pending: Dictionary = {}
var _drawn: Dictionary = {}
## Client: this machine's grenade launches by shot id, and every grenade drawn here by the host's key (NetGrenade).
var _grenade_requests: Dictionary = {}
var _grenades: Dictionary = {}
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _sent_bytes_to: Dictionary = {}
var _received_bytes: int = 0
var _stats: Dictionary = {}
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0
## Client: a packet of the host's stream has arrived (its first one re-sends the LOADOUT).
var _heard_host: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		data = load(DATA_PATH) as ShotSyncData
	if data == null:
		push_error("ShotSync: %s is missing or not ShotSyncData; using the built-in defaults." % DATA_PATH)
		data = ShotSyncData.new()
	for key: String in ["requests", "accepted", "refused_rate", "refused_gun", "refused_origin", "refused_malformed",
			"shots_sent", "ends_sent", "impacts_sent", "results_sent", "landed_sent", "struck_sent", "requests_sent",
			"handovers", "handover_lateral_max", "handover_seconds_max", "results", "landed", "refused", "timed_out",
			"impacts_drawn", "struck_applied", "drawn_shots", "ends", "rejected", "stale", "grenades_sent", "blasts_sent",
			"blast_results_sent", "blast_hits_dropped", "grenade_requests_sent", "grenade_handovers",
			"grenade_handover_max", "drawn_grenades", "blasts_drawn", "blast_results", "grenades_timed_out",
			"teammate_shots_heard", "loadout_resends"]:
		_stats[key] = 0
	_session = get_node_or_null("/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_bullets = Bullets.find_or_create(self)
	_rotation = roster.level_rotation if roster != null else null
	if roster != null and roster.local_player != null:
		_holder = roster.local_player.weapon_holder
	_active = _session != null and _session.is_online() and _scene_mp != null and _bullets != null and roster != null
	set_process(_active)
	if not _active:
		return
	_is_host = _session.is_host()
	_bullets.observed = true
	_bullets.predict_player_shots = not _is_host
	_bullets.fired.connect(_on_fired)
	_bullets.bullet_ended.connect(_on_bullet_ended)
	_bullets.shot_ended.connect(_on_shot_ended)
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	if _holder != null:
		_holder.grenade_observer = _on_grenade_launching
		_holder.predict_grenades = not _is_host
	if roster.local_player != null:
		_shift = roster.local_player.shift_ability
		if _shift == null:
			_shift = roster.local_player.get_node_or_null("ShiftAbility") as ShiftAbility
		if _shift != null:
			_shift.local_hitstop = true
	if _is_host:
		_bullets.teammate_test = _teammate_test
		_bullets.player_hit.connect(_on_player_hit)
		_bullets.teammate_hit.connect(_on_teammate_hit)
		_session.player_left.connect(func(player: SessionPlayer) -> void: _peers.erase(player.peer_id))
	elif _holder != null:
		_holder.slots_changed.connect(_send_loadout)
		_holder.gun_switched.connect(func(_data: GunData) -> void: _send_loadout())
		_send_loadout.call_deferred()
	_log("%s: host-run bullets, %d guns on the wire" % ["host" if _is_host else "client", data.guns.size()])


func _exit_tree() -> void:
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null and _session.session_ended.is_connected(_on_session_ended):
		_session.session_ended.disconnect(_on_session_ended)
	if _bullets != null and is_instance_valid(_bullets):
		_bullets.observed = false
		_bullets.predict_player_shots = false
		_bullets.teammate_test = Callable()
	_release_holder()


func _on_session_ended(_reason: String) -> void:
	_active = false
	set_process(false)
	if is_instance_valid(_bullets):
		_bullets.observed = false
		_bullets.predict_player_shots = false
		_bullets.teammate_test = Callable()
	_release_holder()


## The local holder goes back to solo grenades, and the local player's hitstop back to Engine.time_scale (D7).
func _release_holder() -> void:
	if _holder != null and is_instance_valid(_holder):
		_holder.grenade_observer = Callable()
		_holder.predict_grenades = false
	if _shift != null and is_instance_valid(_shift):
		_shift.local_hitstop = false


## Part B2: a teammate's shot or grenade launch is heard once, on their body here (RemotePlayer.hear_shot).
func _hear_teammate(remote: RemotePlayer, gun: GunData) -> void:
	if remote == null or not is_instance_valid(remote) or gun == null:
		return
	remote.hear_shot(gun.gun_id)
	_stats["teammate_shots_heard"] += 1


## The teammate body of colour slot [param slot] on this machine, or null (slot 0 is an enemy).
func _remote_by_slot(slot: int) -> RemotePlayer:
	if slot == 0 or roster == null:
		return null
	for remote: RemotePlayer in roster.get_remote_players():
		if remote.get_slot() == slot:
			return remote
	return null


# ---- both: Bullets' signals --------------------------------------------------------------------------------------

func _on_fired(shot: Bullets.Shot, origin: Vector3, directions: Array[Vector3], drawn_from: Vector3) -> void:
	if not _is_host:
		if shot.net_key == 0 and shot.rules == Bullets.Rules.DRAWN and shot.holder == _holder and _holder != null:
			_send_request(shot, origin, directions, drawn_from)
		return
	shot.net_key = _next_key
	_next_key = _next_key % 0xFFFFFFFF + 1
	var slot: int = 0
	var shooter_id: int = 0
	var gun: int = 0
	if shot.rules == Bullets.Rules.PLAYER:
		var who: SessionPlayer = _session.get_player(shot.net_peer) if shot.net_peer != 0 else _session.get_local_player()
		slot = who.slot if who != null else 0
		shooter_id = shot.shot_id
		gun = _gun_index(shot.gun_data)
	var p: PackedByteArray = PackedByteArray()
	p.resize(SHOT_FIXED + directions.size() * 12)
	p.encode_u8(0, slot)
	p.encode_u32(1, shot.net_key)
	p.encode_u32(5, shooter_id & 0xFFFFFFFF)
	p.encode_u8(9, gun)
	p.encode_u8(10, FLAG_OVERDOSED if shot.overdosed else 0)
	p.encode_float(11, shot.speed)
	p.encode_float(15, shot.max_range)
	p.encode_u32(19, shot.color.to_rgba32())
	p.encode_float(23, shot.width)
	_put_vec3(p, 27, origin)
	_put_vec3(p, 39, drawn_from)
	p.encode_u8(51, directions.size())
	for i: int in directions.size():
		_put_vec3(p, SHOT_FIXED + i * 12, directions[i])
	_broadcast(Kind.SHOT, p, 0)
	_stats["shots_sent"] += 1
	if shot.rules == Bullets.Rules.PLAYER and shot.net_peer != 0 and roster != null:
		_hear_teammate(roster.get_remote_player(shot.net_peer), shot.gun_data)


func _on_bullet_ended(shot: Bullets.Shot, pellet: int, travelled: float) -> void:
	if not _is_host or shot.net_key == 0:
		return
	var p: PackedByteArray = PackedByteArray()
	p.resize(END_SIZE)
	p.encode_u32(0, shot.net_key)
	p.encode_u8(4, pellet)
	p.encode_float(5, travelled)
	_broadcast(Kind.END, p, 0)
	_stats["ends_sent"] += 1


func _on_shot_ended(shot: Bullets.Shot) -> void:
	if not _is_host:
		if shot.rules == Bullets.Rules.DRAWN and shot.net_key != 0:
			_drawn.erase(shot.net_key)
		return
	if shot.net_peer != 0:
		var p: PackedByteArray = PackedByteArray()
		p.resize(LANDED_SIZE)
		p.encode_u32(0, shot.shot_id & 0xFFFFFFFF)
		_send(shot.net_peer, Kind.LANDED, p)
		_stats["landed_sent"] += 1


# ---- host --------------------------------------------------------------------------------------------------------

## Host: one hit of a PLAYER bullet. A teammate's: its RESULT to them, its impact drawn here. Any: IMPACT to the others.
func _on_player_hit(shot: Bullets.Shot, pellet: int, position: Vector3, normal: Vector3, collider: Object,
		damageable: bool, killed: bool, pierces: bool, direction: Vector3) -> void:
	var kind: int = Impact.WALL
	if damageable:
		kind = Impact.KILL if killed else Impact.BLOOD
	else:
		var node: Node = collider as Node
		if node != null and not node.has_method(&"corpse_hit"):
			node = node.get_parent()
		if node != null and node.has_method(&"corpse_hit") and node.has_method(&"is_dead") and bool(node.call(&"is_dead")):
			kind = Impact.CORPSE
	var impact: PackedByteArray = PackedByteArray()
	impact.resize(IMPACT_SIZE)
	impact.encode_u8(0, kind)
	_put_vec3(impact, 1, position)
	_put_vec3(impact, 13, normal)
	_put_vec3(impact, 25, direction)
	_broadcast(Kind.IMPACT, impact, shot.net_peer)
	_stats["impacts_sent"] += 1
	if shot.net_peer == 0:
		return
	_draw_impact(kind, position, normal, direction)
	var flags: int = (RESULT_DAMAGEABLE if damageable else 0) | (RESULT_KILLED if killed else 0) \
			| (RESULT_PIERCES if pierces else 0)
	var p: PackedByteArray = PackedByteArray()
	p.resize(RESULT_SIZE)
	p.encode_u32(0, shot.shot_id & 0xFFFFFFFF)
	p.encode_u8(4, pellet)
	p.encode_u8(5, flags)
	p.encode_u16(6, EnemySync.net_id_of(collider) & 0xFFFF)
	_put_vec3(p, 8, position)
	_put_vec3(p, 20, normal)
	_put_vec3(p, 32, direction)
	_send(shot.net_peer, Kind.RESULT, p)
	_stats["results_sent"] += 1


## Host: an enemy bullet reached teammate [param teammate]'s body. The hit goes to that player's machine only.
func _on_teammate_hit(shot: Bullets.Shot, teammate: Node3D, _position: Vector3, direction: Vector3) -> void:
	var remote: RemotePlayer = teammate as RemotePlayer
	if remote == null:
		return
	var p: PackedByteArray = PackedByteArray()
	p.resize(STRUCK_SIZE)
	p.encode_float(0, shot.damage)
	_put_vec3(p, 4, direction)
	_put_vec3(p, 16, shot.source_position)
	_send(remote.get_peer_id(), Kind.STRUCK, p)
	_stats["struck_sent"] += 1
	_log("an enemy bullet struck teammate %d for %.2f" % [remote.get_peer_id(), shot.damage])


## Host: the first teammate body (a capsule of ShotSyncData's size at each RemotePlayer's drawn position) the segment
## from [param from] to [param to] enters, as {"node", "position"}; {} for none.
func _teammate_test(from: Vector3, to: Vector3) -> Dictionary:
	var segment: Vector3 = to - from
	var length: float = segment.length()
	if length <= 0.0 or roster == null:
		return NO_HIT
	var r: float = data.teammate_hit_radius
	var half_height: float = maxf(data.teammate_hit_height * 0.5, r)
	var middle: Vector3 = (from + to) * 0.5
	var best_t: float = INF
	var best_node: RemotePlayer = null
	for remote: RemotePlayer in roster.get_remote_players():
		if not remote.has_state() or not remote.is_targetable():
			continue
		var base: Vector3 = remote.global_position
		# Bounding spheres first: the segment's (half its length) and the capsule's (half its height).
		if middle.distance_to(base + Vector3.UP * half_height) > length * 0.5 + half_height:
			continue
		var points: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to,
				base + Vector3.UP * r, base + Vector3.UP * maxf(data.teammate_hit_height - r, r))
		var d: float = points[0].distance_to(points[1])
		if d > r:
			continue
		var t: float = clampf(from.distance_to(points[0]) - sqrt(maxf(r * r - d * d, 0.0)), 0.0, length)
		if t < best_t:
			best_t = t
			best_node = remote
	if best_node == null:
		return NO_HIT
	return {"node": best_node, "position": from + segment / length * best_t}


func _on_loadout(from_id: int, p: PackedByteArray) -> bool:
	var at: int = HEADER_SIZE
	if p.size() < at + 2 or p.size() != at + 2 + p.decode_u8(at + 1):
		return false
	var guns: PeerGuns = _peer_guns(from_id)
	guns.hand = p.decode_u8(at)
	guns.carried = p.slice(at + 2)
	return true


func _peer_guns(peer_id: int) -> PeerGuns:
	var guns: PeerGuns = _peers.get(peer_id) as PeerGuns
	if guns == null:
		guns = PeerGuns.new()
		guns.credit = data.rate_burst_shots
		guns.last_usec = Time.get_ticks_usec()
		_peers[peer_id] = guns
	return guns


## Host: a teammate's trigger pull. Checked, then fired as a PLAYER shot (or refused, counted and answered).
func _on_request(from_id: int, p: PackedByteArray) -> bool:
	var at: int = HEADER_SIZE
	if p.size() < at + REQUEST_FIXED:
		return false
	_stats["requests"] += 1
	var shot_id: int = p.decode_u32(at)
	var gun_index: int = p.decode_u8(at + 4)
	var count: int = p.decode_u8(at + 39)
	var gun: GunData = data.guns[gun_index - 1] if gun_index >= 1 and gun_index <= data.guns.size() else null
	# A launcher's request is one grenade (each grenade of a pull is its own request).
	var expected: int = (1 if gun.projectile != null else gun.pellets) if gun != null else count
	# clampf passes NaN through, so a non-finite damage or pierce multiplier would leave an enemy at NaN health.
	if p.size() != at + REQUEST_FIXED + count * 12 or count < 1 or count > data.max_pellets or count != expected \
			or not is_finite(p.decode_float(at + 6)) or not is_finite(p.decode_float(at + 11)):
		_refuse(from_id, shot_id, Refusal.MALFORMED)
		return true
	var origin: Vector3 = _get_vec3(p, at + 15)
	var muzzle: Vector3 = _get_vec3(p, at + 27)
	var directions: Array[Vector3] = []
	for i: int in count:
		var direction: Vector3 = _get_vec3(p, at + REQUEST_FIXED + i * 12)
		if not direction.is_finite() or direction.length() < 0.5:
			_refuse(from_id, shot_id, Refusal.MALFORMED)
			return true
		directions.append(direction.normalized())
	if not _sane(origin) or not _sane(muzzle):
		_refuse(from_id, shot_id, Refusal.MALFORMED)
		return true
	var guns: PeerGuns = _peer_guns(from_id)
	if gun == null or guns.hand != gun_index or not guns.carried.has(gun_index):
		_refuse(from_id, shot_id, Refusal.GUN)
		return true
	var now: int = Time.get_ticks_usec()
	guns.credit = minf(data.rate_burst_shots,
			guns.credit + float(now - guns.last_usec) / 1000000.0 * gun.fire_rate * (1.0 + data.rate_tolerance))
	guns.last_usec = now
	# A pull costs one shot: a launcher's pull of n grenades is n requests at 1/n each.
	var cost: float = 1.0 / float(maxi(gun.pellets, 1)) if gun.projectile != null else 1.0
	if guns.credit < cost - 0.0001:
		_refuse(from_id, shot_id, Refusal.RATE)
		return true
	var remote: RemotePlayer = roster.get_remote_player(from_id)
	if remote != null and remote.has_state() \
			and origin.distance_to(remote.global_position + Vector3.UP * data.eye_height) > data.max_origin_offset:
		_refuse(from_id, shot_id, Refusal.ORIGIN)
		return true
	guns.credit -= cost
	_stats["accepted"] += 1
	if gun.projectile != null:
		_launch_for(from_id, shot_id, gun, gun_index, p.decode_u8(at + 5) & FLAG_OVERDOSED,
				clampf(p.decode_float(at + 6), 0.0, gun.damage * data.max_damage_factor), origin, directions[0], muzzle)
		return true
	var shot: Bullets.Shot = Bullets.Shot.new()
	shot.rules = Bullets.Rules.PLAYER
	shot.damage = clampf(p.decode_float(at + 6), 0.0, gun.damage * data.max_damage_factor)
	shot.pushback = gun.pushback
	shot.pierce_count = clampi(p.decode_u8(at + 10), 0, data.max_pierce_count)
	shot.pierce_damage_multiplier = clampf(p.decode_float(at + 11), 0.0, data.max_damage_factor)
	shot.collision_mask = Gun.bullet_mask()
	# A teammate has no collider here, but the host's own player has: a teammate's bullet passes through it (D12).
	var exclude: Array[RID] = []
	if roster.local_player != null:
		exclude.append(roster.local_player.get_rid())
	shot.exclude = exclude
	shot.speed = gun.bullet_speed
	shot.max_range = gun.max_range
	shot.color = gun.bullet_color
	shot.width = gun.bullet_width
	shot.overdosed = p.decode_u8(at + 5) & FLAG_OVERDOSED != 0
	if shot.overdosed and _holder != null and _holder.slots_data != null and _holder.slots_data.overdose_feel != null:
		shot.color = _holder.slots_data.overdose_feel.color
	shot.gun_data = gun
	shot.shot_id = shot_id
	shot.net_peer = from_id
	_bullets.fire(shot, origin, directions, muzzle)
	return true


func _refuse(peer_id: int, shot_id: int, reason: int) -> void:
	var key: String = "refused_%s" % String(Refusal.find_key(reason)).to_lower()
	_stats[key] = int(_stats.get(key, 0)) + 1
	_anomaly("refused shot %d of peer %d: %s" % [shot_id, peer_id, Refusal.find_key(reason)])
	request_refused.emit(peer_id, shot_id, reason)
	var p: PackedByteArray = PackedByteArray()
	p.resize(REFUSED_SIZE)
	p.encode_u32(0, shot_id & 0xFFFFFFFF)
	p.encode_u8(4, reason)
	_send(peer_id, Kind.REFUSED, p)


# ---- client ------------------------------------------------------------------------------------------------------

## Client: the guns this machine's player carries and holds, to the host (at start, each switch and each new gun).
func _send_loadout() -> void:
	if _holder == null or not _active:
		return
	var carried: PackedByteArray = PackedByteArray()
	for id: StringName in _holder.get_carried_ids():
		var index: int = _gun_index_by_id(id)
		if index > 0:
			carried.append(index)
	var gun: Gun = _holder.get_current_gun()
	var p: PackedByteArray = PackedByteArray()
	p.resize(2)
	p.encode_u8(0, _gun_index(gun.data) if gun != null else 0)
	p.encode_u8(1, carried.size())
	p.append_array(carried)
	_send(SessionService.HOST_PEER_ID, Kind.LOADOUT, p)


## Client: this machine's trigger pull (already drawn as its prediction) goes to the host.
func _send_request(shot: Bullets.Shot, origin: Vector3, directions: Array[Vector3], drawn_from: Vector3) -> void:
	var p: PackedByteArray = PackedByteArray()
	p.resize(REQUEST_FIXED + directions.size() * 12)
	p.encode_u32(0, shot.shot_id & 0xFFFFFFFF)
	p.encode_u8(4, _gun_index(shot.gun_data))
	p.encode_u8(5, FLAG_OVERDOSED if shot.overdosed else 0)
	p.encode_float(6, shot.damage)
	p.encode_u8(10, clampi(shot.pierce_count, 0, 255))
	p.encode_float(11, shot.pierce_damage_multiplier)
	_put_vec3(p, 15, origin)
	_put_vec3(p, 27, drawn_from)
	p.encode_u8(39, directions.size())
	for i: int in directions.size():
		_put_vec3(p, REQUEST_FIXED + i * 12, directions[i])
	var pending: Pending = Pending.new()
	pending.shot = shot
	pending.origin = origin
	pending.sent_usec = Time.get_ticks_usec()
	_pending[shot.shot_id] = pending
	_send(SessionService.HOST_PEER_ID, Kind.REQUEST, p)
	_stats["requests_sent"] += 1


## Client: a SHOT of the host. This machine's own: the handover. Anyone else's (or an enemy's): a DRAWN streak.
func _on_shot(p: PackedByteArray) -> bool:
	var at: int = HEADER_SIZE
	if p.size() < at + SHOT_FIXED:
		return false
	var count: int = p.decode_u8(at + 51)
	if p.size() != at + SHOT_FIXED + count * 12 or count < 1 or count > data.max_pellets:
		return false
	var origin: Vector3 = _get_vec3(p, at + 27)
	var muzzle: Vector3 = _get_vec3(p, at + 39)
	var speed: float = p.decode_float(at + 11)
	var max_range: float = p.decode_float(at + 15)
	if not _sane(origin) or not _sane(muzzle) or not is_finite(speed) or speed <= 0.0 or not is_finite(max_range) \
			or max_range <= 0.0:
		return false
	var directions: Array[Vector3] = []
	for i: int in count:
		var direction: Vector3 = _get_vec3(p, at + SHOT_FIXED + i * 12)
		if not direction.is_finite() or direction.length() < 0.5:
			return false
		directions.append(direction.normalized())
	var key: int = p.decode_u32(at + 1)
	var me: SessionPlayer = _session.get_local_player()
	var shot_id: int = p.decode_u32(at + 5)
	if me != null and p.decode_u8(at) == me.slot and p.decode_u8(at) != 0:
		var pending: Pending = _pending.get(shot_id) as Pending
		if pending == null:
			return true
		pending.shot.net_key = key
		_drawn[key] = pending.shot
		var lateral: float = 0.0
		for flight: Array in _bullets.get_flight(pending.shot):
			var pellet: int = flight[0]
			if pellet < directions.size():
				var host_point: Vector3 = origin + directions[pellet] * float(flight[2])
				lateral = maxf(lateral, host_point.distance_to(flight[1] as Vector3))
		var seconds: float = float(Time.get_ticks_usec() - pending.sent_usec) / 1000000.0
		_stats["handovers"] += 1
		_stats["handover_lateral_max"] = maxf(float(_stats["handover_lateral_max"]), lateral)
		_stats["handover_seconds_max"] = maxf(float(_stats["handover_seconds_max"]), seconds)
		handed_over.emit(shot_id, lateral, seconds)
		return true
	var shot: Bullets.Shot = Bullets.Shot.new()
	shot.rules = Bullets.Rules.DRAWN
	shot.collision_mask = 0
	shot.speed = speed
	shot.max_range = max_range
	shot.color = Color.hex(p.decode_u32(at + 19))
	shot.width = p.decode_float(at + 23)
	shot.overdosed = p.decode_u8(at + 10) & FLAG_OVERDOSED != 0
	var gun_index: int = p.decode_u8(at + 9)
	shot.gun_data = data.guns[gun_index - 1] if gun_index >= 1 and gun_index <= data.guns.size() else null
	shot.net_key = key
	_drawn[key] = shot
	_stats["drawn_shots"] += 1
	_bullets.fire(shot, origin, directions, muzzle)
	_hear_teammate(_remote_by_slot(p.decode_u8(at)), shot.gun_data)
	return true


## Client: one of this machine's shots, closed by the host (LANDED) or refused (REFUSED): the shot lands, as in solo.
## A refused grenade launch is taken back with no blast.
func _land(shot_id: int, refused: bool) -> void:
	var net: NetGrenade = _grenade_requests.get(shot_id) as NetGrenade
	if net != null:
		_grenade_requests.erase(shot_id)
		_grenades.erase(net.key)
		_stats["refused" if refused else "landed"] += 1
		if is_instance_valid(net.grenade):
			net.grenade.cancel_drawn()
		return
	var pending: Pending = _pending.get(shot_id) as Pending
	if pending == null:
		return
	_pending.erase(shot_id)
	_stats["refused" if refused else "landed"] += 1
	if is_instance_valid(pending.shot.holder):
		pending.shot.holder.land_shot(pending.shot.gun_data, shot_id)


# ---- grenades (part B1) ------------------------------------------------------------------------------------------

## Both: a gun of this machine's player launches [param grenade] (WeaponHolder.grenade_observer, before its launch).
## Host: the solo grenade, broadcast. Client: a drawn prediction (Gun set it drawn), asked of the host as a REQUEST.
func _on_grenade_launching(grenade: Grenade, from: Vector3, velocity: Vector3, camera_origin: Vector3) -> void:
	if not _active or grenade == null:
		return
	var net: NetGrenade = NetGrenade.new()
	net.grenade = grenade
	net.gun = _gun_index(grenade.gun_data)
	net.gun_data = grenade.gun_data
	var gun: Gun = _holder.get_current_gun() if _holder != null else null
	net.flags = FLAG_OVERDOSED if gun != null and gun.data == grenade.gun_data and gun.is_overdosed() else 0
	net.from = from
	net.velocity = velocity
	net.started_usec = Time.get_ticks_usec()
	if _is_host:
		_host_track(net, camera_origin)
		return
	net.own = true
	net.shot_id = _holder.new_shot_id()
	_grenade_requests[net.shot_id] = net
	var p: PackedByteArray = PackedByteArray()
	p.resize(REQUEST_FIXED + 12)
	p.encode_u32(0, net.shot_id & 0xFFFFFFFF)
	p.encode_u8(4, net.gun)
	p.encode_u8(5, net.flags)
	p.encode_float(6, grenade.damage)
	p.encode_u8(10, 0)
	p.encode_float(11, 1.0)
	_put_vec3(p, 15, from)
	_put_vec3(p, 27, camera_origin)
	p.encode_u8(39, 1)
	_put_vec3(p, REQUEST_FIXED, velocity.normalized())
	_send(SessionService.HOST_PEER_ID, Kind.REQUEST, p)
	_stats["grenade_requests_sent"] += 1


## Host: a teammate's accepted launch. The real grenade flies the client's own start and velocity, carries no holder
## (the host's player hears nothing of it) and spares the host's player (D12).
func _launch_for(peer_id: int, shot_id: int, gun: GunData, gun_index: int, flags: int, damage: float, from: Vector3,
		direction: Vector3, camera_origin: Vector3) -> void:
	var g: GrenadeData = gun.projectile
	var grenade: Grenade = g.grenade_scene.instantiate() as Grenade if g.grenade_scene != null else null
	if grenade == null:
		_anomaly("gun %s has no grenade scene; peer %d's launch %d was dropped" % [gun.gun_id, peer_id, shot_id])
		return
	grenade.setup(g, damage, gun.pushback, _radius_scale(gun, flags), null, gun, null, _tint(flags))
	if roster != null and roster.local_player != null:
		grenade.spare(roster.local_player)
	_grenade_parent().add_child(grenade)
	var net: NetGrenade = NetGrenade.new()
	net.grenade = grenade
	net.peer = peer_id
	net.shot_id = shot_id
	net.gun = gun_index
	net.flags = flags
	net.gun_data = gun
	net.from = from
	net.velocity = direction * g.launch_speed
	net.started_usec = Time.get_ticks_usec()
	_host_track(net, camera_origin)
	grenade.launch(net.from, net.velocity, camera_origin)
	if roster != null:
		_hear_teammate(roster.get_remote_player(peer_id), gun)


## Host: gives a grenade its key, broadcasts GRENADE (before its launch, so a blast at the muzzle follows it) and
## listens to its blast.
func _host_track(net: NetGrenade, camera_origin: Vector3) -> void:
	net.key = _next_key
	_next_key = _next_key % 0xFFFFFFFF + 1
	var who: SessionPlayer = _session.get_player(net.peer) if net.peer != 0 else _session.get_local_player()
	var p: PackedByteArray = PackedByteArray()
	p.resize(GRENADE_SIZE)
	p.encode_u8(0, who.slot if who != null else 0)
	p.encode_u32(1, net.key)
	p.encode_u32(5, net.shot_id & 0xFFFFFFFF)
	p.encode_u8(9, net.gun)
	p.encode_u8(10, net.flags)
	_put_vec3(p, 11, net.from)
	_put_vec3(p, 23, net.velocity)
	_put_vec3(p, 35, camera_origin)
	_broadcast(Kind.GRENADE, p, 0)
	_stats["grenades_sent"] += 1
	net.grenade.target_hit.connect(_on_blast_target.bind(net))
	net.grenade.exploded.connect(_on_blast.bind(net))


## Host: one target of a grenade's blast: an IMPACT to every machine but the shooter's; a teammate's is drawn here
## and kept for its BLAST_RESULT.
func _on_blast_target(point: Vector3, direction: Vector3, collider: Object, damageable: bool, killed: bool,
		push: float, net: NetGrenade) -> void:
	var kind: int = (Impact.KILL if killed else Impact.BLOOD) if damageable else Impact.CORPSE
	var impact: PackedByteArray = PackedByteArray()
	impact.resize(IMPACT_SIZE)
	impact.encode_u8(0, kind)
	_put_vec3(impact, 1, point)
	_put_vec3(impact, 13, -direction)
	_put_vec3(impact, 25, direction)
	_broadcast(Kind.IMPACT, impact, net.peer)
	_stats["impacts_sent"] += 1
	if net.peer == 0:
		return
	_draw_impact(kind, point, -direction, direction)
	if net.hits.size() >= data.max_blast_hits:
		_stats["blast_hits_dropped"] += 1
		_anomaly("a blast of peer %d reached more than %d targets; the rest are not credited" % [net.peer,
				data.max_blast_hits])
		return
	net.hits.append([EnemySync.net_id_of(collider), (RESULT_DAMAGEABLE if damageable else 0)
			| (RESULT_KILLED if killed else 0), point, direction, push])


## Host: a grenade went off. A teammate's result goes to them (BLAST_RESULT), then BLAST to every client.
func _on_blast(center: Vector3, _result: Blast.Result, net: NetGrenade) -> void:
	if net.peer != 0:
		var r: PackedByteArray = PackedByteArray()
		r.resize(BLAST_RESULT_FIXED + net.hits.size() * BLAST_HIT_SIZE)
		r.encode_u32(0, net.shot_id & 0xFFFFFFFF)
		_put_vec3(r, 4, center)
		r.encode_u8(16, net.hits.size())
		for i: int in net.hits.size():
			var h: Array = net.hits[i]
			var at: int = BLAST_RESULT_FIXED + i * BLAST_HIT_SIZE
			r.encode_u16(at, int(h[0]) & 0xFFFF)
			r.encode_u8(at + 2, int(h[1]))
			_put_vec3(r, at + 3, h[2] as Vector3)
			_put_vec3(r, at + 15, h[3] as Vector3)
			r.encode_float(at + 27, float(h[4]))
		_send(net.peer, Kind.BLAST_RESULT, r)
		_stats["blast_results_sent"] += 1
	var p: PackedByteArray = PackedByteArray()
	p.resize(BLAST_SIZE)
	p.encode_u32(0, net.key)
	p.encode_u8(4, net.gun)
	p.encode_u8(5, net.flags)
	_put_vec3(p, 6, center)
	_put_vec3(p, 18, net.grenade.blast_normal if is_instance_valid(net.grenade) else Vector3.UP)
	p.encode_float(30, net.grenade.get_age() if is_instance_valid(net.grenade) else 0.0)
	_broadcast(Kind.BLAST, p, 0)
	_stats["blasts_sent"] += 1
	blast_sent.emit(net.peer, net.shot_id, center)


## Client: a GRENADE of the host. This machine's own: the handover. Anyone else's: drawn from the host's launch.
func _on_grenade(p: PackedByteArray) -> bool:
	var at: int = HEADER_SIZE
	if p.size() != at + GRENADE_SIZE:
		return false
	var gun: GunData = _grenade_gun(p.decode_u8(at + 9))
	var from: Vector3 = _get_vec3(p, at + 11)
	var velocity: Vector3 = _get_vec3(p, at + 23)
	var camera_origin: Vector3 = _get_vec3(p, at + 35)
	if gun == null or not _sane(from) or not _sane(velocity) or not _sane(camera_origin):
		return false
	var key: int = p.decode_u32(at + 1)
	var shot_id: int = p.decode_u32(at + 5)
	var flags: int = p.decode_u8(at + 10)
	var me: SessionPlayer = _session.get_local_player()
	if me != null and p.decode_u8(at) == me.slot and shot_id != 0:
		var own: NetGrenade = _grenade_requests.get(shot_id) as NetGrenade
		if own == null:
			return true
		own.key = key
		_grenades[key] = own
		var lateral: float = 0.0
		if is_instance_valid(own.grenade):
			var age: float = own.grenade.get_age()
			var step: float = 1.0 / float(Engine.physics_ticks_per_second)
			var g: float = gun.projectile.gravity
			var here: Vector3 = own.grenade.global_position
			lateral = here.distance_to(Geometry3D.get_closest_point_to_segment(here,
					_arc(from, velocity, g, maxf(age - step, 0.0)), _arc(from, velocity, g, age)))
		var seconds: float = float(Time.get_ticks_usec() - own.started_usec) / 1000000.0
		_stats["grenade_handovers"] += 1
		_stats["grenade_handover_max"] = maxf(float(_stats["grenade_handover_max"]), lateral)
		grenade_handed_over.emit(shot_id, lateral, seconds)
		return true
	var data_g: GrenadeData = gun.projectile
	var grenade: Grenade = data_g.grenade_scene.instantiate() as Grenade if data_g.grenade_scene != null else null
	if grenade == null:
		return true
	grenade.setup(data_g, 0.0, 0.0, _radius_scale(gun, flags), null, gun, null, _tint(flags))
	grenade.drawn = true
	# As on the host, where teammates have no collider: a teammate's grenade flies through this machine's player (D12).
	if roster != null and roster.local_player != null:
		grenade.spare(roster.local_player)
	_grenade_parent().add_child(grenade)
	var net: NetGrenade = NetGrenade.new()
	net.grenade = grenade
	net.key = key
	net.gun = p.decode_u8(at + 9)
	net.flags = flags
	net.gun_data = gun
	net.from = from
	net.velocity = velocity
	net.started_usec = Time.get_ticks_usec()
	_grenades[key] = net
	_stats["drawn_grenades"] += 1
	grenade.launch(from, velocity, camera_origin)
	if me == null or p.decode_u8(at) != me.slot:
		_hear_teammate(_remote_by_slot(p.decode_u8(at)), gun)
	return true


## Client: the host's blast. The drawn grenade ends at the host's centre (with this machine's player's own share when
## it was this machine's launch); with no drawn grenade left, the explosion is played there alone.
func _on_blast_packet(p: PackedByteArray) -> bool:
	var at: int = HEADER_SIZE
	if p.size() != at + BLAST_SIZE:
		return false
	var gun: GunData = _grenade_gun(p.decode_u8(at + 4))
	var center: Vector3 = _get_vec3(p, at + 6)
	var normal: Vector3 = _get_vec3(p, at + 18)
	var age: float = p.decode_float(at + 30)
	if gun == null or not _sane(center) or not normal.is_finite() or not is_finite(age) or age < 0.0:
		return false
	var key: int = p.decode_u32(at)
	var net: NetGrenade = _grenades.get(key) as NetGrenade
	_grenades.erase(key)
	_stats["blasts_drawn"] += 1
	if net != null and net.own:
		_grenade_requests.erase(net.shot_id)
	if net != null and is_instance_valid(net.grenade) and not net.grenade.has_exploded():
		var own: bool = net.own
		net.grenade.drawn_ended.connect(func(drawn_at: Vector3, at_center: Vector3) -> void:
			blast_drawn.emit(key, at_center, own, drawn_at), CONNECT_ONE_SHOT)
		net.grenade.finish_drawn_at(age, center, normal)
		return true
	blast_drawn.emit(key, center, false, center)
	var g: GrenadeData = gun.projectile
	var explosion: Explosion = g.explosion_scene.instantiate() as Explosion if g.explosion_scene != null else null
	if explosion != null:
		_grenade_parent().add_child(explosion)
		explosion.play(center, normal, _radius_scale(gun, p.decode_u8(at + 5)), _tint(p.decode_u8(at + 5)), g)
	return true


## Client: the host's result of this machine's blast, relayed through the holder as in solo: one shot_hit per target,
## then blast_landed (one blast id for all of them).
func _on_blast_result(p: PackedByteArray) -> bool:
	var at: int = HEADER_SIZE
	if p.size() < at + BLAST_RESULT_FIXED:
		return false
	var count: int = p.decode_u8(at + 16)
	var center: Vector3 = _get_vec3(p, at + 4)
	if p.size() != at + BLAST_RESULT_FIXED + count * BLAST_HIT_SIZE or count > data.max_blast_hits or not _sane(center):
		return false
	var hits: Array[Array] = []
	for i: int in count:
		var h: int = at + BLAST_RESULT_FIXED + i * BLAST_HIT_SIZE
		var point: Vector3 = _get_vec3(p, h + 3)
		var direction: Vector3 = _get_vec3(p, h + 15)
		var push: float = p.decode_float(h + 27)
		if not _sane(point) or not direction.is_finite() or not is_finite(push):
			return false
		hits.append([p.decode_u16(h), p.decode_u8(h + 2), point, direction, push])
	var shot_id: int = p.decode_u32(at)
	_stats["blast_results"] += 1
	blast_result_received.emit(shot_id, center, hits)
	var net: NetGrenade = _grenade_requests.get(shot_id) as NetGrenade
	if net == null or _holder == null or not is_instance_valid(_holder):
		return true
	var sync: EnemySync = get_tree().get_first_node_in_group(EnemySync.GROUP) as EnemySync
	for h: Array in hits:
		var collider: Object = sync.find_enemy(int(h[0])) if sync != null and int(h[0]) != 0 else null
		var direction: Vector3 = h[3]
		_holder.relay_blast_hit(h[2] as Vector3, -direction, collider, int(h[1]) & RESULT_DAMAGEABLE != 0,
				int(h[1]) & RESULT_KILLED != 0, direction, float(h[4]), net.gun_data)
	_holder.close_blast(net.gun_data, center)
	return true


## Client: drawn grenades the host never ended are taken back (a level change already freed theirs, silently).
func _expire_grenades(now_usec: int) -> void:
	var limit: int = roundi(data.grenade_timeout_seconds * 1000000.0)
	# One late grenade at a time (nothing is built on a frame with none). This machine's own launch sits in both
	# tables once the host's echo bound it, so it leaves both and is counted once.
	while true:
		var late: NetGrenade = null
		for k: int in _grenade_requests:
			if now_usec - (_grenade_requests[k] as NetGrenade).started_usec > limit:
				late = _grenade_requests[k]
				break
		if late == null:
			for k: int in _grenades:
				if now_usec - (_grenades[k] as NetGrenade).started_usec > limit:
					late = _grenades[k]
					break
		if late == null:
			return
		if late.own:
			_grenade_requests.erase(late.shot_id)
		if _grenades.get(late.key) == late:
			_grenades.erase(late.key)
		if is_instance_valid(late.grenade) and not late.grenade.has_exploded():
			late.grenade.cancel_drawn()
			_stats["grenades_timed_out"] += 1
			_anomaly("grenade %d (shot %d) had no blast from the host in %.1f s; taken back" % [late.key, late.shot_id,
					data.grenade_timeout_seconds])


## A launcher on the wire (index into data.guns), or null when the index names none.
func _grenade_gun(index: int) -> GunData:
	var gun: GunData = data.guns[index - 1] if index >= 1 and index <= data.guns.size() else null
	return gun if gun != null and gun.projectile != null else null


## The blast radius multiplier of [param gun] (Gun.get_blast_radius_scale): its Overdose factor when the flag is set.
func _radius_scale(gun: GunData, flags: int) -> float:
	return gun.projectile.overdose_radius_multiplier if flags & FLAG_OVERDOSED != 0 and gun.projectile != null else 1.0


## The Overdose colour of a grenade (Gun._launch_grenade), or none.
func _tint(flags: int) -> Color:
	if flags & FLAG_OVERDOSED != 0 and _holder != null and _holder.slots_data != null \
			and _holder.slots_data.overdose_feel != null:
		return _holder.slots_data.overdose_feel.color
	return Color(0.0, 0.0, 0.0, 0.0)


func _grenade_parent() -> Node:
	var parent: Node = _holder.get_grenade_parent() if _holder != null and is_instance_valid(_holder) else null
	return parent if parent != null else get_tree().current_scene


## A grenade's point after [param t] seconds of flight (Grenade._physics_process integrates this exactly).
static func _arc(from: Vector3, velocity: Vector3, gravity: float, t: float) -> Vector3:
	return from + velocity * t + Vector3.DOWN * (0.5 * gravity * t * t)


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_usec() / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if not _is_host and (not _grenade_requests.is_empty() or not _grenades.is_empty()):
		_expire_grenades(Time.get_ticks_usec())
	if _is_host or _pending.is_empty():
		return
	# One late shot at a time, so nothing is built on a frame with none (the common case).
	while true:
		var late: int = -1
		for shot_id: int in _pending:
			if now - float((_pending[shot_id] as Pending).sent_usec) / 1000000.0 > data.pending_timeout_seconds:
				late = shot_id
				break
		if late < 0:
			return
		_stats["timed_out"] += 1
		_anomaly("shot %d had no answer from the host in %.1f s; landed with no more hits" % [late,
				data.pending_timeout_seconds])
		_land(late, false)


# ---- transport ---------------------------------------------------------------------------------------------------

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
		_reject("a shot packet of %d bytes, version %d, from peer %d" % [p.size(), p.decode_u8(1) if p.size() > 1 else -1,
				from_id])
		return
	var kind: int = p.decode_u8(2)
	var allowed: bool = _session.get_player(from_id) != null if _is_host else from_id == SessionService.HOST_PEER_ID
	var takes: bool = kind in HOST_TAKES if _is_host else kind in CLIENT_TAKES
	if not allowed or not takes:
		_reject("a shot packet of kind %d from peer %d (not taken here, or not from %s)" % [kind, from_id,
				"a player" if _is_host else "the host"])
		return
	var visit: int = _rotation.get_visit_index() & 0xFFFF if _rotation != null else 0
	if p.decode_u16(7) != visit and kind != Kind.LOADOUT and kind != Kind.LANDED and kind != Kind.REFUSED:
		_stats["stale"] += 1
		if kind == Kind.REQUEST:
			# A pull from the level this machine has left: closed with no hits, so its points and sounds release.
			_refuse(from_id, p.decode_u32(HEADER_SIZE) if p.size() >= HEADER_SIZE + 4 else 0, Refusal.MALFORMED)
		return
	_received_bytes += p.size()
	if not _is_host and not _heard_host:
		# The host's stream is listening now: the LOADOUT sent at this machine's start may have arrived before it was.
		_heard_host = true
		_stats["loadout_resends"] += 1
		_send_loadout()
	var ok: bool = true
	var at: int = HEADER_SIZE
	match kind:
		Kind.LOADOUT:
			ok = _on_loadout(from_id, p)
		Kind.REQUEST:
			ok = _on_request(from_id, p)
		Kind.SHOT:
			ok = _on_shot(p)
		Kind.END:
			ok = p.size() == at + END_SIZE
			if ok:
				_stats["ends"] += 1
				var shot: Bullets.Shot = _drawn.get(p.decode_u32(at)) as Bullets.Shot
				var travelled: float = p.decode_float(at + 5)
				if shot != null and is_finite(travelled):
					_bullets.end_drawn(shot, p.decode_u8(at + 4), travelled)
		Kind.IMPACT:
			ok = p.size() == at + IMPACT_SIZE and p.decode_u8(at) <= Impact.CORPSE and _sane(_get_vec3(p, at + 1)) \
					and _get_vec3(p, at + 13).is_finite() and _get_vec3(p, at + 25).is_finite()
			if ok:
				_draw_impact(p.decode_u8(at), _get_vec3(p, at + 1), _get_vec3(p, at + 13), _get_vec3(p, at + 25))
		Kind.RESULT:
			ok = p.size() == at + RESULT_SIZE and _sane(_get_vec3(p, at + 8)) and _get_vec3(p, at + 20).is_finite() \
					and _get_vec3(p, at + 32).is_finite()
			if ok:
				_on_result(p)
		Kind.LANDED, Kind.REFUSED:
			ok = p.size() == at + (LANDED_SIZE if kind == Kind.LANDED else REFUSED_SIZE)
			if ok:
				_land(p.decode_u32(at), kind == Kind.REFUSED)
				if kind == Kind.REFUSED and p.decode_u8(at + 4) == Refusal.GUN:
					# The host has no loadout of this player, or an old one (the first LOADOUT can be lost while the
					# host's game is still loading): send it again, so the next pull is checked against the real guns.
					_stats["loadout_resends"] += 1
					_send_loadout()
		Kind.STRUCK:
			ok = p.size() == at + STRUCK_SIZE and is_finite(p.decode_float(at)) and _sane(_get_vec3(p, at + 16))
			if ok:
				var player: Node = _rotation.player if _rotation != null else null
				if player == null or not player.has_method(&"take_hit"):
					_anomaly("an enemy bullet's hit arrived with no local player to take it")
				else:
					player.call(&"take_hit", p.decode_float(at), _get_vec3(p, at + 4), _get_vec3(p, at + 16))
					_stats["struck_applied"] += 1
		Kind.GRENADE:
			ok = _on_grenade(p)
		Kind.BLAST:
			ok = _on_blast_packet(p)
		Kind.BLAST_RESULT:
			ok = _on_blast_result(p)
	if not ok:
		_reject("a malformed shot packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])


## Client: the host's hit of one of this machine's bullets, relayed as the hit of the local shot it belongs to.
func _on_result(p: PackedByteArray) -> void:
	var at: int = HEADER_SIZE
	var shot_id: int = p.decode_u32(at)
	var flags: int = p.decode_u8(at + 5)
	var enemy_id: int = p.decode_u16(at + 6)
	var position: Vector3 = _get_vec3(p, at + 8)
	_stats["results"] += 1
	result_received.emit(shot_id, p.decode_u8(at + 4), position, enemy_id, flags & RESULT_DAMAGEABLE != 0,
			flags & RESULT_KILLED != 0)
	var pending: Pending = _pending.get(shot_id) as Pending
	if pending == null or not is_instance_valid(pending.shot.holder):
		return
	var sync: EnemySync = get_tree().get_first_node_in_group(EnemySync.GROUP) as EnemySync
	var collider: Object = sync.find_enemy(enemy_id) if sync != null and enemy_id != 0 else null
	pending.shot.holder.relay_bullet_hit(pending.shot, flags & RESULT_PIERCES != 0, position, _get_vec3(p, at + 20),
			collider, flags & RESULT_DAMAGEABLE != 0, flags & RESULT_KILLED != 0, _get_vec3(p, at + 32))


func _draw_impact(kind: int, position: Vector3, normal: Vector3, direction: Vector3) -> void:
	var feel: GunFeel = roster.local_player.get_node_or_null("Head/Camera3D/GunFeel") as GunFeel \
			if roster != null and roster.local_player != null else null
	var effects: ImpactEffects = feel.get_impact_effects() if feel != null else null
	if effects != null:
		match kind:
			Impact.WALL:
				effects.spawn_wall_impact(position, normal)
			Impact.CORPSE:
				effects.spawn_blood_hit(position, normal, direction, false)
			_:
				effects.spawn_blood_hit(position, normal, direction, kind == Impact.KILL)
				effects.spawn_splats(position, direction, kind == Impact.KILL)
	_stats["impacts_drawn"] += 1
	impact_drawn.emit(kind, position)


## Host: to every connected client but [param except_peer] (0 = none).
func _broadcast(kind: Kind, payload: PackedByteArray, except_peer: int) -> void:
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID and player.peer_id != except_peer:
			_send(player.peer_id, kind, payload)


func _send(peer_id: int, kind: Kind, payload: PackedByteArray) -> void:
	if not _active or _session.is_leaving() or not _scene_mp.has_multiplayer_peer() \
			or not _scene_mp.get_peers().has(peer_id):
		return
	var packet: PackedByteArray = PackedByteArray()
	packet.resize(HEADER_SIZE)
	packet.encode_u8(0, MAGIC)
	packet.encode_u8(1, VERSION)
	packet.encode_u8(2, kind)
	# Whole 1/10000 s units of the physics clock: the integer division is meant.
	@warning_ignore("integer_division")
	packet.encode_u32(3, (Engine.get_physics_frames() * TIME_UNITS_PER_SECOND / Engine.physics_ticks_per_second) & 0xFFFFFFFF)
	packet.encode_u16(7, (_rotation.get_visit_index() if _rotation != null else 0) & 0xFFFF)
	packet.append_array(payload)
	var err: Error = _scene_mp.send_bytes(packet, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	if err != OK:
		_anomaly("sending a %s packet to peer %d failed: %s" % [Kind.find_key(kind), peer_id, error_string(err)])
		return
	_sent_bytes_to[peer_id] = int(_sent_bytes_to.get(peer_id, 0)) + packet.size()


# ---- helpers and diagnostics -------------------------------------------------------------------------------------

func _gun_index(gun_data: GunData) -> int:
	return _gun_index_by_id(gun_data.gun_id) if gun_data != null else 0


func _gun_index_by_id(gun_id: StringName) -> int:
	for i: int in data.guns.size():
		if data.guns[i] != null and data.guns[i].gun_id == gun_id:
			return i + 1
	return 0


static func _sane(v: Vector3) -> bool:
	return v.is_finite() and absf(v.x) <= MAX_COORDINATE and absf(v.y) <= MAX_COORDINATE and absf(v.z) <= MAX_COORDINATE


static func _put_vec3(p: PackedByteArray, at: int, v: Vector3) -> void:
	p.encode_float(at, v.x)
	p.encode_float(at + 4, v.y)
	p.encode_float(at + 8, v.z)


static func _get_vec3(p: PackedByteArray, at: int) -> Vector3:
	return Vector3(p.decode_float(at), p.decode_float(at + 4), p.decode_float(at + 8))


## Counters by name (host: requests, accepted, refused_*, *_sent, blast_hits_dropped; client: requests_sent,
## grenade_requests_sent, handovers, handover_lateral_max (m), handover_seconds_max, grenade_handovers,
## grenade_handover_max (m), results, blast_results, landed, refused, timed_out, grenades_timed_out, drawn_shots,
## drawn_grenades, blasts_drawn, ends, impacts_drawn, struck_applied; both: rejected, stale), plus pending (client
## shots waiting), pending_grenades (client grenades the host has not ended) and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["pending"] = _pending.size()
	out["pending_grenades"] = _grenade_requests.size() + _grenades.size()
	out["received_bytes"] = _received_bytes
	return out


## Bytes sent to [param peer_id] so far (headers included).
func get_sent_bytes_to(peer_id: int) -> int:
	return int(_sent_bytes_to.get(peer_id, 0))


## True on the host.
func is_host_side() -> bool:
	return _is_host


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("SHOTSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("SHOTSYNC anomaly: %s%s" % [text, extra])
