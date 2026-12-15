class_name ShiftAbility
extends Node
## Shift ability: slow motion in the slow heart-rate zone, superspeed in the fast zone.
## Timing: durations and cooldown count REAL seconds. _process delta is scaled by Engine.time_scale,
## so real seconds = delta / Engine.time_scale (a time scale of 0 counts as 0 real seconds).
## Story 037: slow motion places a zone of slowed time (TimeZones, zone_data) at the player's feet for slow_seconds;
## only what is inside it slows and the player (the zone's owner) never does. Engine.time_scale is written here only
## for the kill hitstop (story 011). Once started an effect runs to its duration even if the heart rate leaves the zone.

const KIND_SLOW_MOTION: StringName = &"slow_motion"
const KIND_SUPERSPEED: StringName = &"superspeed"
const INPUT_ACTION: StringName = &"shift_ability"

## Emitted when an effect starts; kind is KIND_SLOW_MOTION or KIND_SUPERSPEED.
signal ability_started(kind: StringName)
## Emitted when an effect ends (duration over or run ended).
signal ability_ended(kind: StringName)
## Emitted when the cooldown starts, on every tick while it runs, and with 0.0 when it is over.
signal cooldown_changed(seconds_left: float)

@export var data: ShiftAbilityData
@export var heart_rate: HeartRate
## The slow-motion zone this ability places (radius, time scale inside, look). Story 037.
@export var zone_data: TimeZoneData
## The zone authority (found by group when unset).
@export var time_zones: TimeZones
## The body the zone is placed under and that is never slowed by it (the parent when unset).
@export var caster: Node3D

var _active_kind: StringName = &""
var _effect_left: float = 0.0
var _cooldown_left: float = 0.0
## Hitstop (story 011): this class is the only writer of Engine.time_scale, so the freeze is composed
## here with the slow-motion scale. Timed in real microseconds (Time.get_ticks_usec).
var _hitstop_end_usec: int = 0
var _hitstop_scale: float = 1.0
var _hitstop_cap: float = 0.0
var _clock: RealClock = RealClock.new()
## Id of the zone the running slow motion placed (0 when none).
var _zone_id: int = 0


func _ready() -> void:
	Engine.time_scale = 1.0
	if heart_rate != null:
		heart_rate.run_ended.connect(_on_run_ended)
	if caster == null:
		caster = get_parent() as Node3D


func _exit_tree() -> void:
	_hitstop_end_usec = 0
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _hitstop_end_usec > 0 and Time.get_ticks_usec() >= _hitstop_end_usec:
		_hitstop_end_usec = 0
		_apply_time_scale()
	if Input.is_action_just_pressed(INPUT_ACTION):
		try_activate()
	# Real seconds; RealClock avoids the jump on the frame hitstop changes the time scale.
	tick(_clock.step(delta))


## Advances the effect and cooldown by real_delta unscaled seconds (probes may call it directly).
func tick(real_delta: float) -> void:
	if is_active():
		_effect_left -= real_delta
		if _effect_left <= 0.0:
			_end_effect(true)
	elif _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - real_delta, 0.0)
		cooldown_changed.emit(_cooldown_left)


## Starts the effect that fits the current heart-rate zone. Returns false (and does nothing) during
## an effect or cooldown, after the run ended, or in a zone without an effect.
func try_activate() -> bool:
	if is_active() or _cooldown_left > 0.0 or heart_rate == null or heart_rate.has_ended():
		return false
	if heart_rate.is_slow_motion_available():
		_active_kind = KIND_SLOW_MOTION
		_effect_left = RunUpgrades.apply_to(self, &"shift.slow_seconds", data.slow_seconds)
		_place_zone(_effect_left)
	elif heart_rate.is_superspeed_available():
		_active_kind = KIND_SUPERSPEED
		_effect_left = RunUpgrades.apply_to(self, &"shift.superspeed_seconds", data.superspeed_seconds)
	else:
		return false
	_apply_time_scale()
	ability_started.emit(_active_kind)
	return true


## Freezes the whole game (Engine.time_scale = hitstop_time_scale) for seconds of REAL time; afterwards everything
## runs at its zone's speed again (the zones never touch Engine.time_scale).
## A request while a freeze runs adds to what is left but the total never exceeds max_seconds.
func request_hitstop(seconds: float, max_seconds: float, hitstop_time_scale: float) -> void:
	if seconds <= 0.0 or max_seconds <= 0.0:
		return
	var total: float = minf(get_hitstop_left() + seconds, max_seconds)
	_hitstop_end_usec = Time.get_ticks_usec() + int(total * 1000000.0)
	_hitstop_scale = clampf(hitstop_time_scale, 0.001, 1.0)
	_hitstop_cap = max_seconds
	_apply_time_scale()


## Real seconds of hitstop left (0.0 when none).
func get_hitstop_left() -> float:
	if _hitstop_end_usec <= 0:
		return 0.0
	return maxf(float(_hitstop_end_usec - Time.get_ticks_usec()) / 1000000.0, 0.0)


## The cap passed with the last hitstop request (0.0 before any).
func get_hitstop_cap() -> float:
	return _hitstop_cap


## Move speed multiplier: superspeed_multiplier while superspeed is active, else 1.0.
func get_speed_multiplier() -> float:
	return data.superspeed_multiplier if _active_kind == KIND_SUPERSPEED else 1.0


## True while an effect runs.
func is_active() -> bool:
	return _active_kind != &""


## Kind of the running effect, or an empty name when none.
func get_active_kind() -> StringName:
	return _active_kind


## Real seconds of cooldown left (0.0 when ready or an effect is running).
func get_cooldown_left() -> float:
	return _cooldown_left


## Real seconds left on the running effect (0.0 when none).
func get_effect_left() -> float:
	return maxf(_effect_left, 0.0) if is_active() else 0.0


## Id of the zone the running slow motion placed (0 when none or gone).
func get_zone_id() -> int:
	return _zone_id


## The zone authority this ability places zones with (the scene's, found by group), or null.
func get_time_zones() -> TimeZones:
	if time_zones == null or not is_instance_valid(time_zones):
		time_zones = TimeZones.find_for(self)
	return time_zones


## True while the caster stands inside a zone they placed (the slow-motion look and the dive hang follow this).
func is_caster_in_own_zone() -> bool:
	var zones: TimeZones = get_time_zones()
	return zones != null and caster != null and zones.is_inside_own_zone(caster.global_position, caster)


## The one place Engine.time_scale is written: the kill hitstop only (story 037: slow motion is a zone now).
func _apply_time_scale() -> void:
	Engine.time_scale = _hitstop_scale if _hitstop_end_usec > 0 else 1.0


## Places this ability's zone at the caster's feet for seconds real seconds (story 037).
func _place_zone(seconds: float) -> void:
	var zones: TimeZones = get_time_zones()
	if zones == null or zone_data == null or caster == null:
		push_warning("ShiftAbility: no TimeZones, zone_data or caster; slow motion places no zone.")
		return
	_zone_id = zones.add_zone(caster.global_position, zone_data, seconds, caster)
	if not zones.zone_removed.is_connected(_on_zone_removed):
		zones.zone_removed.connect(_on_zone_removed)


## The zone went away first (level change, run end): the slow motion ends with it, and the cooldown starts.
func _on_zone_removed(zone_id: int) -> void:
	if not is_inside_tree() or zone_id != _zone_id or zone_id == 0:
		return
	_zone_id = 0
	if _active_kind == KIND_SLOW_MOTION:
		_end_effect(heart_rate == null or not heart_rate.has_ended())


func _end_effect(start_cooldown: bool) -> void:
	var kind: StringName = _active_kind
	_active_kind = &""
	_effect_left = 0.0
	if _zone_id != 0:
		var zone_id: int = _zone_id
		_zone_id = 0
		var zones: TimeZones = get_time_zones()
		if zones != null:
			zones.remove_zone(zone_id)
	_apply_time_scale()
	ability_ended.emit(kind)
	if start_cooldown:
		_cooldown_left = RunUpgrades.apply_to(self, &"shift.cooldown_seconds", data.cooldown_seconds)
		cooldown_changed.emit(_cooldown_left)


func _on_run_ended(_reason: StringName) -> void:
	if is_active():
		_end_effect(false)
	_hitstop_end_usec = 0
	Engine.time_scale = 1.0
