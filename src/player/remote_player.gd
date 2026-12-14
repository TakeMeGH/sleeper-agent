class_name RemotePlayer
extends Node3D
## A teammate as this machine sees them (story 047; D1: each player moves themselves, D13: how players look). One per
## other player in the session, a child of the game scene's `Players` node (PlayerRoster), named by peer id: its path
## is Players/<peer id> on every machine. Not in the "player" group, so every lookup of "the player" keeps finding this
## machine's own Player. It has no camera, HUD, screen look or sound of its own.
##
## It draws the snapshots PlayerRoster hands it PlayerSyncData.interpolation_delay_seconds behind the sender's clock:
## linear between the two snapshots around the drawn time (the clock is the smallest arrival - sent offset over a
## window, eased in). If the drawn time ever runs past the newest snapshot (the sender's clock stepped back against
## this one, e.g. a hitch on the sender that cost it physics time, while the window still holds the older, smaller
## offsets), the offset is moved back at once by the overrun plus PlayerSyncData.starve_backoff_seconds and the
## window restarts from it, so the teammate does not freeze until the window forgets (story 047 fix round 2). A teleport (the placement counter changed, or a
## jump above snap_distance) is jumped, never glided. It has no collider: players pass through each other, and in
## story 047 nothing else (enemies, props, bullets) touches a teammate.
##
## Part B: Body is a PlayerBody (the story 020 rig with the player skin tinted in the slot colour, its locomotion, gun
## prop, poses, muzzle flash and 3D footsteps), driven by the getters and signals below; NameLabel is a PlayerNameTag
## (the name over the head, readable across the level, faded behind walls). Their numbers are in player_body.tres.
##
## Story 053 (D4): set_life() shows the teammate's life state as the host decides it: PLAYING (standing, targetable),
## DOWN (the body lies where it fell, the name stays, not targetable), OUT (hidden, not targetable).

## Emitted every frame after the body moved to the drawn state (part B animates here).
signal pose_updated
## The teammate fired [param count] shots since the last drawn state (part B: the muzzle flash).
signal shots_fired(count: int)
## Story 049: the teammate took [param count] hits since the last drawn state (PlayerBody flinches).
signal hits_taken(count: int)
## Story 049 part B2: one of the teammate's shots (or grenade launches) is heard here, fired with [param gun_id]
## (PlayerBody plays that gun's shot sound in 3D). Sent by ShotSync once per shot.
signal shot_heard(gun_id: StringName)
## The gun in the teammate's hand changed (&"" = unknown).
signal gun_changed(gun_id: StringName)
## The teammate's dive phase changed (a DiveState.Phase value; 0 = IDLE).
signal dive_phase_changed(phase: int)
## The teammate started or stopped consuming ([param item] is &"" when they stopped).
signal consuming_changed(item: StringName)
## A frame starved: the drawn time had run [param overrun] seconds past the newest snapshot, and the clock offset
## moved from [param offset_before] to [param offset_after] seconds (PlayerRoster logs it, rate-limited).
signal stream_starved(overrun: float, offset_before: float, offset_after: float)

const GROUP: StringName = &"remote_players"
## Story 053: life states for set_life(), the values of RunState.Life (PLAYING, DOWN, OUT).
const LIFE_PLAYING: int = 0
const LIFE_DOWN: int = 1
const LIFE_OUT: int = 2
const DATA_PATH: String = "res://assets/data/net/player_sync.tres"

@export var data: PlayerSyncData
## The teammate's body (the rig), tinted with the slot colour.
@export var body: PlayerBody
## The name over the head.
@export var name_label: PlayerNameTag

var _peer_id: int = 0
var _display_name: String = ""
var _slot: int = 0
var _color: Color = Color.WHITE
var _buffer: Array[PlayerSnapshot] = []
var _offsets: PackedFloat64Array = PackedFloat64Array()
var _first_stamp: int = -1
var _render_time: float = 0.0
var _last_now: float = 0.0
var _has_clock: bool = false
var _last_arrival: float = -1.0
var _shown: PlayerSnapshot = null
var _yaw: float = 0.0
var _pitch: float = 0.0
var _speed: float = 0.0
var _placements: int = 0
## Frames drawn while the newest snapshot was already behind the drawn time (the stream starved: the body held still).
var _starved_frames: int = 0
var _seen_place: int = -1
var _seen_shots: int = -1
## Story 049: the hit counter last drawn (-1 before the first state), and hits drawn so far.
var _seen_hits: int = -1
var _hits_shown: int = 0
var _seen_gun: StringName = &""
var _seen_phase: int = 0
var _seen_item: StringName = &""
## Story 048 part B: see is_targetable().
var _targetable: bool = true
## Story 053: see set_life().
var _life: int = LIFE_PLAYING


func _ready() -> void:
	if data == null:
		data = load(DATA_PATH) as PlayerSyncData
	if data == null:
		data = PlayerSyncData.new()
	add_to_group(GROUP)
	_apply_look()


## Says who this teammate is. PlayerRoster calls it before adding the node; the name becomes the peer id.
func setup(peer_id: int, display_name: String, slot: int, color: Color) -> void:
	_peer_id = peer_id
	_display_name = display_name
	_slot = slot
	_color = color
	name = str(peer_id)
	if is_node_ready():
		_apply_look()


func _apply_look() -> void:
	if name_label != null:
		name_label.set_display_name(_display_name)
		name_label.modulate = _color
	if body != null:
		body.set_slot_color(_color)
	# Hidden until the first snapshot, so a teammate never shows at the world origin (story 053: and while out).
	visible = (_shown != null or not _buffer.is_empty()) and _life != LIFE_OUT


## Hands a received snapshot over. [param arrival_sec] is this machine's clock (Time.get_ticks_usec() / 1e6) at its
## arrival. A snapshot not newer than the newest one is ignored.
func push_snapshot(snapshot: PlayerSnapshot, arrival_sec: float) -> void:
	if _first_stamp < 0:
		_first_stamp = snapshot.time_stamp
	snapshot.time_sec = float(_wrapped_diff(snapshot.time_stamp, _first_stamp)) / float(PlayerSnapshot.TIME_UNITS_PER_SECOND)
	if not _buffer.is_empty() and snapshot.time_sec <= _buffer[_buffer.size() - 1].time_sec:
		return
	_buffer.append(snapshot)
	_last_arrival = arrival_sec
	_offsets.append(arrival_sec - snapshot.time_sec)
	if _offsets.size() > data.clock_window_snapshots:
		_offsets = _offsets.slice(_offsets.size() - data.clock_window_snapshots)
	var keep_after: float = snapshot.time_sec - data.buffer_seconds
	while _buffer.size() > 2 and _buffer[1].time_sec < keep_after:
		_buffer.pop_front()
	visible = _life != LIFE_OUT


func _process(_delta: float) -> void:
	if not _buffer.is_empty():
		update_pose(Time.get_ticks_usec() / 1000000.0)


## Moves the body to the state drawn at this machine's clock [param now_sec] (called each frame; public for tests).
## Real elapsed time drives the drawn clock, not the frame delta, so a changed Engine.time_scale does not slow it.
func update_pose(now_sec: float) -> void:
	if _buffer.is_empty():
		return
	var target: float = now_sec - _min_offset() - data.interpolation_delay_seconds
	if not _has_clock or absf(target - _render_time) > data.clock_snap_seconds:
		_render_time = target
		_has_clock = true
	else:
		var step: float = maxf(now_sec - _last_now, 0.0)
		_render_time += step
		_render_time += (target - _render_time) * minf(1.0, data.clock_correction_rate * step)
	_last_now = now_sec
	var overrun: float = _render_time - _buffer[_buffer.size() - 1].time_sec
	if overrun > 0.0:
		_starved_frames += 1
		var before: float = _min_offset()
		var back: float = overrun + data.starve_backoff_seconds
		_offsets = PackedFloat64Array([before + back])
		_render_time -= back
		stream_starved.emit(overrun, before, before + back)
	_sample(_render_time)
	pose_updated.emit()


func _sample(t: float) -> void:
	var a: PlayerSnapshot = _buffer[0]
	var b: PlayerSnapshot = null
	if t > a.time_sec:
		for i: int in range(_buffer.size() - 1, -1, -1):
			if _buffer[i].time_sec <= t:
				a = _buffer[i]
				b = _buffer[i + 1] if i + 1 < _buffer.size() else null
				break
	var pos: Vector3 = a.position
	var yaw: float = a.yaw
	var pitch: float = a.pitch
	var speed: float = 0.0
	if b != null:
		var span: float = b.time_sec - a.time_sec
		var jump: bool = a.place_counter != b.place_counter or a.position.distance_to(b.position) > data.snap_distance
		if not jump and span > 0.0:
			var f: float = clampf((t - a.time_sec) / span, 0.0, 1.0)
			pos = a.position.lerp(b.position, f)
			yaw = lerp_angle(a.yaw, b.yaw, f)
			pitch = lerpf(a.pitch, b.pitch, f)
			speed = Vector2(b.position.x - a.position.x, b.position.z - a.position.z).length() / span
	if is_inside_tree():
		global_position = pos
	else:
		position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	_yaw = yaw
	_pitch = pitch
	_speed = speed
	_show_state(a)


## Discrete state comes from the snapshot at or before the drawn time; changes raise the signals.
func _show_state(s: PlayerSnapshot) -> void:
	_shown = s
	if _seen_place >= 0 and s.place_counter != _seen_place:
		_placements += 1
	_seen_place = s.place_counter
	var gun: StringName = get_gun_id()
	if gun != _seen_gun:
		_seen_gun = gun
		gun_changed.emit(gun)
	if s.dive_phase != _seen_phase:
		_seen_phase = s.dive_phase
		dive_phase_changed.emit(s.dive_phase)
	var item: StringName = get_consuming_item()
	if item != _seen_item:
		_seen_item = item
		consuming_changed.emit(item)
	if _seen_shots >= 0:
		var fired: int = (s.shot_counter - _seen_shots) & 0xFF
		if fired > 0 and fired < PlayerSnapshot.SHOT_COUNTER_HALF_RANGE:
			shots_fired.emit(fired)
	_seen_shots = s.shot_counter
	if _seen_hits >= 0:
		var struck: int = (s.hit_counter - _seen_hits) & 0xFF
		if struck > 0 and struck < PlayerSnapshot.SHOT_COUNTER_HALF_RANGE:
			_hits_shown += struck
			hits_taken.emit(struck)
	_seen_hits = s.hit_counter


func _min_offset() -> float:
	var best: float = INF
	for offset: float in _offsets:
		best = minf(best, offset)
	return best


static func _wrapped_diff(a: int, b: int) -> int:
	var d: int = (a - b) & 0xFFFFFFFF
	return d - 0x100000000 if d >= 0x80000000 else d


# ---- what part B reads ---------------------------------------------------------------------------------------

## Peer id of this teammate (also the node's name).
func get_peer_id() -> int:
	return _peer_id


## The name the Session gives the player (Steam name, or "Player N" over ENet).
func get_display_name() -> String:
	return _display_name


## Colour slot 1-4.
func get_slot() -> int:
	return _slot


## Story 049 part B2: the teammate fired one shot (or launched a grenade) with [param gun_id]; ShotSync calls it once
## per shot from the host's events. Emits shot_heard, which the body plays.
func hear_shot(gun_id: StringName) -> void:
	shot_heard.emit(gun_id)


## The slot's colour from the Session (SessionData.slot_colors).
func get_slot_color() -> Color:
	return _color


## True once at least one snapshot was drawn.
func has_state() -> bool:
	return _shown != null


## Story 048 part B: where this teammate is now as far as this machine knows: the newest received snapshot's position
## (the drawn body is PlayerSyncData.interpolation_delay_seconds behind it); the node's own position before any.
func get_latest_position() -> Vector3:
	if not _buffer.is_empty():
		return _buffer[_buffer.size() - 1].position
	return global_position if is_inside_tree() else position


## Story 048 part B (D4): whether enemies may pick this teammate. True until story 053 adds the down state; that story
## (and probes) set it with set_targetable(). The host's enemies drop a target that turns false at once.
func is_targetable() -> bool:
	return _targetable


## Story 048 part B: marks this teammate targetable or not (story 053: false while downed or bled out).
func set_targetable(targetable: bool) -> void:
	_targetable = targetable


## Story 053 (D4): the teammate's life state, LIFE_PLAYING (0), LIFE_DOWN (1) or LIFE_OUT (2), as the host decided it.
## DOWN lays the body down where it is (PlayerBody.set_down) with the name kept; OUT hides the teammate; PLAYING stands
## them up and clears the name's status line. Targetable only while PLAYING.
func set_life(state: int) -> void:
	_life = state
	set_targetable(state == LIFE_PLAYING)
	if body != null:
		body.set_down(state == LIFE_DOWN)
	if name_label != null and state == LIFE_PLAYING:
		name_label.set_status("")
	visible = (_shown != null or not _buffer.is_empty()) and state != LIFE_OUT


## Story 053: the life state set_life() last set (LIFE_PLAYING before any).
func get_life() -> int:
	return _life


## Body yaw in radians (also the node's rotation y).
func get_yaw() -> float:
	return _yaw


## Look pitch in radians (negative looks down).
func get_pitch() -> float:
	return _pitch


## Horizontal speed (m/s) of the drawn motion, constant between two snapshots; 0 while the stream stalls.
func get_speed() -> float:
	return _speed


func is_walking() -> bool:
	return _shown != null and _shown.walking


func is_diving() -> bool:
	return _shown != null and _shown.diving


## A DiveState.Phase value (0 = IDLE).
func get_dive_phase() -> int:
	return 0 if _shown == null else _shown.dive_phase


func is_on_floor() -> bool:
	return _shown == null or _shown.on_floor


func is_reloading() -> bool:
	return _shown != null and _shown.reloading


## The substance being consumed (&"coffee", &"cigarette"), or &"" when none.
func get_consuming_item() -> StringName:
	if _shown == null or _shown.consume_index <= 0 or _shown.consume_index > data.consume_kinds.size():
		return &""
	return data.consume_kinds[_shown.consume_index - 1]


func is_consuming() -> bool:
	return get_consuming_item() != &""


## Id of the gun in hand (GunData.gun_id), or &"" when unknown.
func get_gun_id() -> StringName:
	if _shown == null or _shown.gun_index <= 0 or _shown.gun_index > data.gun_ids.size():
		return &""
	return data.gun_ids[_shown.gun_index - 1]


## Story 049: hits this teammate took that were drawn here (hits_taken emitted), since the body was made.
func get_hits_shown() -> int:
	return _hits_shown


## The sender's shot counter (0-255, wraps); shots_fired reports the steps.
func get_shot_counter() -> int:
	return 0 if _shown == null else _shown.shot_counter


## Times the drawn teammate jumped to a new placement (a level load) instead of gliding.
func get_placement_count() -> int:
	return _placements


## Seconds since the last snapshot arrived (INF before the first).
func get_seconds_since_update() -> float:
	if _last_arrival < 0.0:
		return INF
	return Time.get_ticks_usec() / 1000000.0 - _last_arrival


## Frames in which the drawn time had run past the newest snapshot (each one moved the offset back at once).
func get_starved_frame_count() -> int:
	return _starved_frames


## The clock offset in use (seconds; this machine's clock minus the sender's): the smallest over the window.
func get_clock_offset() -> float:
	return _min_offset()


## Snapshots in the buffer (diagnostics).
func get_buffered_count() -> int:
	return _buffer.size()
