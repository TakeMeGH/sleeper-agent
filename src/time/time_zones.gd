class_name TimeZones
extends Node
## Story 037 (brief MVP feature 39): the one authority on slowed time. It holds the slow-motion zones (centre, radius,
## time scale, end time, owner) and answers time_scale_at(position): the slowest scale of the zones whose sphere holds
## the position, else 1.0. A zone's owner (the caster) is never slowed by it. Every world-time system asks this node
## (through scale_for) and scales its own delta; none decides for itself.
## The answer depends only on the zones and the position, never on a camera or a screen effect.
##
## Story 050 (online, ZoneSync): the host owns the answer. The host's TimeZones (Authority.HOST) places every zone, its
## own player's and, on request, a teammate's (owner: that teammate's RemotePlayer), and ZoneSync sends each to every
## client. A client's TimeZones (Authority.MIRROR) never decides: add_zone refuses there, and the host's zones are shown
## with mirror_zone (Zone.host_id, Zone.owner_peer), so every world system on a client is slowed by the same zones.
## D6: online a zone never slows a player. No player system asks the zones, and an exclude_owner that is a player (this
## machine's Player or a teammate's RemotePlayer) gets 1.0 from every zone, so no player's voice is pitched either.
## Solo (Authority.SOLO) is unchanged: the caster is skipped by their own zone only.
##
## A node in the game scene, found by group (no autoload). Zones are removed when they expire (real seconds, so a
## hitstop does not stretch them), when the run ends, when the level changes, and with the scene on a restart.
## Engine.time_scale is never written here (it stays the solo kill hitstop's: ShiftAbility, through WorldTimeScale).

## Group the authority joins so world systems can find it without wiring (see find_for).
const GROUP: StringName = &"time_zones"
## Nodes in this group (and everything under them) never have their voices re-pitched: the slot machine and the buy
## stations run on normal time.
const EXEMPT_GROUP: StringName = &"time_zone_exempt"
## Smallest scale ever returned by safe_scale_at, so callers can divide by it.
const MIN_SCALE: float = 0.001
## Engine processing order, not gameplay: expiry runs before the nodes that ask.
const PROCESS_PRIORITY: int = -1100
## Engine processing order: voices are re-pitched after every other node ran, so a voice started this tick (the
## explosion's boom, a shot) gets its zone pitch the same tick it plays.
const VOICE_PRIORITY: int = 1000000
## Group of this machine's own Player (a teammate's body is a RemotePlayer, which is not in it).
const PLAYER_GROUP: StringName = &"player"

## Who decides the zones (story 050): SOLO decides alone; HOST decides and ZoneSync sends; MIRROR only shows the host's.
enum Authority { SOLO, HOST, MIRROR }

## Emitted when a zone is placed.
signal zone_added(zone_id: int)
## Emitted when a zone is removed (expired, removed by its owner, or cleared).
signal zone_removed(zone_id: int)

## Optional: the run's heart rate; its run_ended clears every zone.
@export var heart: HeartRate
## Optional: the level rotation; a level change (travel_started, level_loaded) clears every zone.
@export var level_rotation: LevelRotation
## Optional: where zone looks are added (the authority's parent when unset).
@export var look_parent: Node3D


## One zone. Read-only for callers; created by add_zone.
class Zone:
	extends RefCounted
	var id: int = 0
	var center: Vector3 = Vector3.ZERO
	var radius: float = 0.0
	var time_scale: float = 1.0
	## Authority clock second (real seconds) at which the zone expires.
	var end_time: float = 0.0
	var start_time: float = 0.0
	## The caster: never slowed by this zone. May be null.
	var owner: Node
	var data: TimeZoneData
	var look: Node3D
	## Story 050: the host's id of this zone (the same as id on the host and in solo).
	var host_id: int = 0
	## Story 050: the peer id of the player who placed it (0 in solo, or unknown).
	var owner_peer: int = 0
	## Story 050, a mirror: real seconds past end_time it waits for the host's REMOVE before it expires here.
	var expiry_grace: float = 0.0


var _zones: Array[Zone] = []
var _next_id: int = 1
## Real seconds since this authority started (hitstop does not slow it).
var _clock: float = 0.0
var _real: RealClock = RealClock.new()
var _voices: TimeZoneVoices = TimeZoneVoices.new()
var _authority: Authority = Authority.SOLO
## Local add_zone calls refused because this TimeZones mirrors the host (probes expect 0).
var _refused_local_adds: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_priority = PROCESS_PRIORITY
	process_physics_priority = PROCESS_PRIORITY
	if heart != null:
		heart.run_ended.connect(_on_run_ended)
	if level_rotation != null:
		level_rotation.travel_started.connect(_on_level_changing)
		level_rotation.level_loaded.connect(_on_level_loaded)
	_voices.attach(get_tree())
	var updater: VoiceUpdater = VoiceUpdater.new()
	updater.name = "VoiceUpdater"
	updater.zones = self
	updater.process_priority = VOICE_PRIORITY
	updater.process_physics_priority = VOICE_PRIORITY
	add_child(updater)


func _exit_tree() -> void:
	clear()
	_voices.detach()


func _process(delta: float) -> void:
	advance(_real.step(delta))


## Re-pitches the voices from the zones (the late VoiceUpdater calls it every physics and idle tick).
func update_voices() -> void:
	_voices.update(self)


## The TimeZones of the running scene as seen from from_node, or null when there is none.
static func find_for(from_node: Node) -> TimeZones:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as TimeZones


## Time scale at position as seen from from_node's scene: 1.0 when the scene has no authority. Callers that ask every
## frame should keep the TimeZones from find_for instead.
static func scale_for(from_node: Node, position: Vector3, exclude_owner: Node = null) -> float:
	var zones: TimeZones = find_for(from_node)
	return 1.0 if zones == null else zones.time_scale_at(position, exclude_owner)


## The time scale that applies at position: the slowest scale of the zones containing it, else 1.0. A position is in a
## zone while its distance to the centre is at most the radius. Zones owned by exclude_owner are skipped (the caster is
## never slowed by their own zone). Online (story 050, D6) every zone is skipped when exclude_owner is a player.
func time_scale_at(position: Vector3, exclude_owner: Node = null) -> float:
	if exclude_owner != null and _authority != Authority.SOLO and is_player(exclude_owner):
		return 1.0
	var result: float = 1.0
	for zone: Zone in _zones:
		if exclude_owner != null and zone.owner == exclude_owner:
			continue
		if position.distance_squared_to(zone.center) <= zone.radius * zone.radius:
			result = minf(result, zone.time_scale)
	return result


## time_scale_at, never below MIN_SCALE (safe to divide by).
func safe_scale_at(position: Vector3, exclude_owner: Node = null) -> float:
	return maxf(time_scale_at(position, exclude_owner), MIN_SCALE)


## The zone (or null) that sets the scale at position: the slowest one containing it. Online (D6) none for a player.
func zone_at(position: Vector3, exclude_owner: Node = null) -> Zone:
	if exclude_owner != null and _authority != Authority.SOLO and is_player(exclude_owner):
		return null
	var best: Zone = null
	for zone: Zone in _zones:
		if exclude_owner != null and zone.owner == exclude_owner:
			continue
		if position.distance_squared_to(zone.center) <= zone.radius * zone.radius \
				and (best == null or zone.time_scale < best.time_scale):
			best = zone
	return best


## True when position is inside a zone owned by zone_owner (the caster's own zone; used for the look and the dive hang).
func is_inside_own_zone(position: Vector3, zone_owner: Node) -> bool:
	for zone: Zone in _zones:
		if zone.owner == zone_owner and zone_owner != null \
				and position.distance_squared_to(zone.center) <= zone.radius * zone.radius:
			return true
	return false


## True when node is a player: this machine's Player (PLAYER_GROUP) or a teammate's body (RemotePlayer). Story 050, D6.
static func is_player(node: Node) -> bool:
	return node != null and (node.is_in_group(PLAYER_GROUP) or node is RemotePlayer)


## Story 050: who decides the zones here. ZoneSync sets HOST or MIRROR online and SOLO when the stream stops. Going into
## or out of MIRROR clears every zone (mirrors and local zones never mix).
func set_authority(mode: Authority) -> void:
	if mode == _authority:
		return
	if mode == Authority.MIRROR or _authority == Authority.MIRROR:
		clear()
	_authority = mode


## Story 050: who decides the zones here (SOLO, HOST or MIRROR).
func get_authority() -> Authority:
	return _authority


## Story 050: local add_zone calls refused because this TimeZones mirrors the host (for probes; 0 expected).
func get_refused_local_adds() -> int:
	return _refused_local_adds


## Places a zone of zone_data at center for duration real seconds, owned by zone_owner (never slowed by it).
## Returns its id (0 when nothing was placed: no data or a duration of 0, or a client online, story 050: a mirror never
## decides, so its zones come from the host through mirror_zone).
func add_zone(center: Vector3, zone_data: TimeZoneData, duration: float, zone_owner: Node = null) -> int:
	if _authority == Authority.MIRROR:
		_refused_local_adds += 1
		push_warning("TimeZones: add_zone on a client online; zones come from the host (ZoneSync).")
		return 0
	if zone_data == null or duration <= 0.0 or zone_data.radius <= 0.0:
		return 0
	return _place(center + Vector3.UP * zone_data.center_height, zone_data.radius, zone_data.time_scale_inside, zone_data,
			duration, zone_owner, 0, 0, 0.0)


## Story 050, a client online (ZoneSync): shows the host's zone host_id here, with the centre, radius and scale the host
## placed it with (zone_data gives the voice and look values), for duration real seconds, owned by zone_owner
## (owner_peer on the wire). It also expires here expiry_grace real seconds after that, should the host's REMOVE never
## come. Returns its local id (0 when nothing was placed: not a mirror, no data, no radius or no time left).
func mirror_zone(host_id: int, center: Vector3, radius: float, time_scale: float, zone_data: TimeZoneData,
		duration: float, zone_owner: Node, owner_peer: int, expiry_grace: float) -> int:
	if _authority != Authority.MIRROR or zone_data == null or duration <= 0.0 or radius <= 0.0:
		return 0
	return _place(center, radius, time_scale, zone_data, duration, zone_owner, host_id, owner_peer, maxf(expiry_grace, 0.0))


func _place(center: Vector3, radius: float, time_scale: float, zone_data: TimeZoneData, duration: float,
		zone_owner: Node, host_id: int, owner_peer: int, expiry_grace: float) -> int:
	var zone: Zone = Zone.new()
	zone.id = _next_id
	_next_id += 1
	zone.center = center
	zone.radius = radius
	zone.time_scale = clampf(time_scale, 0.0, 1.0)
	zone.start_time = _clock
	zone.end_time = _clock + duration
	zone.owner = zone_owner
	zone.data = zone_data
	zone.host_id = host_id if host_id != 0 else zone.id
	zone.owner_peer = owner_peer
	zone.expiry_grace = expiry_grace
	_zones.append(zone)
	zone.look = _spawn_look(zone, duration)
	zone_added.emit(zone.id)
	return zone.id


## Removes the zone with this id (no-op when it is already gone).
func remove_zone(zone_id: int) -> void:
	for i: int in _zones.size():
		if _zones[i].id == zone_id:
			var zone: Zone = _zones[i]
			_zones.remove_at(i)
			_free_look(zone)
			zone_removed.emit(zone_id)
			return


## Removes every zone (run end, level change, restart). Voices it re-pitched get their pitch back.
func clear() -> void:
	while not _zones.is_empty():
		remove_zone(_zones[_zones.size() - 1].id)
	_voices.restore_all()


## Advances the authority clock by real_delta real seconds and expires the zones whose time is up (probes may call it).
## A mirrored zone (story 050) waits its expiry_grace longer for the host's REMOVE.
func advance(real_delta: float) -> void:
	_clock += maxf(real_delta, 0.0)
	var expired: Array[int] = []
	for zone: Zone in _zones:
		if _clock >= zone.end_time + zone.expiry_grace:
			expired.append(zone.id)
	for zone_id: int in expired:
		remove_zone(zone_id)


## True while at least one zone is up.
func has_zones() -> bool:
	return not _zones.is_empty()


## Number of zones up.
func get_zone_count() -> int:
	return _zones.size()


## The zone with this id, or null.
func get_zone(zone_id: int) -> Zone:
	for zone: Zone in _zones:
		if zone.id == zone_id:
			return zone
	return null


## Every zone up (a copy).
func get_zones() -> Array[Zone]:
	return _zones.duplicate()


## Real seconds left on the zone with this id (0.0 when gone).
func get_time_left(zone_id: int) -> float:
	var zone: Zone = get_zone(zone_id)
	return 0.0 if zone == null else maxf(zone.end_time - _clock, 0.0)


## Real seconds left on the longest-lasting zone containing position (0.0 when none).
func get_time_left_at(position: Vector3) -> float:
	var left: float = 0.0
	for zone: Zone in _zones:
		if position.distance_squared_to(zone.center) <= zone.radius * zone.radius:
			left = maxf(left, zone.end_time - _clock)
	return left


## Voices currently re-pitched by the zones (for probes).
func get_repitched_voice_count() -> int:
	return _voices.get_changed_count()


## The authority clock (real seconds).
func get_clock() -> float:
	return _clock


## Pitch multiplier for a positional voice at position (1.0 outside every zone); see TimeZoneData voice values.
func voice_pitch_at(position: Vector3, exclude_owner: Node = null) -> float:
	var zone: Zone = zone_at(position, exclude_owner)
	if zone == null:
		return 1.0
	var follow: float = lerpf(1.0, zone.time_scale, clampf(zone.data.voice_pitch_follow, 0.0, 1.0))
	return clampf(follow, minf(zone.data.voice_min_pitch, 1.0), 1.0)


func _spawn_look(zone: Zone, duration: float) -> Node3D:
	if zone.data.look_scene == null:
		return null
	var parent: Node = look_parent if look_parent != null else get_parent()
	if parent == null:
		return null
	var look: Node3D = zone.data.look_scene.instantiate() as Node3D
	if look == null:
		return null
	parent.add_child(look)
	look.global_position = zone.center
	if look.has_method(&"configure"):
		look.call(&"configure", zone.radius, duration)
	if look.has_method(&"play_place_pulse"):
		look.call(&"play_place_pulse")
	return look


func _free_look(zone: Zone) -> void:
	if zone.look != null and is_instance_valid(zone.look):
		zone.look.queue_free()
	zone.look = null


func _on_run_ended(_reason: StringName) -> void:
	clear()


func _on_level_changing(_from_level_id: StringName) -> void:
	clear()


func _on_level_loaded(_level_id: StringName, _visit_index: int) -> void:
	clear()


## Story 037: runs last in every physics and idle tick (VOICE_PRIORITY) and re-pitches the voices then, after the
## sound sources have started this tick's sounds.
class VoiceUpdater extends Node:
	var zones: TimeZones

	func _physics_process(_delta: float) -> void:
		zones.update_voices()

	func _process(_delta: float) -> void:
		zones.update_voices()
