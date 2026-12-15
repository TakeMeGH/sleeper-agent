class_name PlayerTime
extends Node
## The player's own time scale (story 016). Story 037 retires the 0.7 player scale: slow motion is a zone now
## (TimeZones) and the player who placed it is never slowed, so the multiplier is always 1.0 and player systems run on
## the engine delta (which holds only the kill hitstop). The node stays as the one place player systems ask, so a
## later player-only time effect has a home. What stays from story 016 is the dive hang inside the player's own zone
## (is_in_own_zone). Nothing here writes Engine.time_scale.
## Story 049 (D7): that later effect is the online kill hitstop. Online the hitstop leaves Engine.time_scale at 1.0 and
## the multiplier is ShiftAbility.get_view_time_scale() instead, so only this machine's player systems (camera kick and
## shake, viewmodel, gun timers, movement, dive, substance timers, footsteps) pause; the shared world keeps running.

## Group every PlayerTime joins so player systems can find it without wiring (see find_for).
const GROUP: StringName = &"player_time"

## Engine processing order, not gameplay: PlayerTime must update before every node that reads it.
const PROCESS_PRIORITY: int = -1000
## Smallest multiplier ever returned, so callers can divide by it safely.
const MIN_MULTIPLIER: float = 0.001

## Source of the active effect and the scales (injected in the scene; no autoload).
@export var shift_ability: ShiftAbility


## Multiplier latched once per frame (_process and _physics_process) so every node sees one value.
var _m: float = 1.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_priority = PROCESS_PRIORITY
	process_physics_priority = PROCESS_PRIORITY
	_m = get_live_delta_multiplier()


func _process(_delta: float) -> void:
	_m = get_live_delta_multiplier()


func _physics_process(_delta: float) -> void:
	_m = get_live_delta_multiplier()


## The PlayerTime of the running scene as seen from from_node, or null when there is none.
static func find_for(from_node: Node) -> PlayerTime:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as PlayerTime


## Delta multiplier of the scene's PlayerTime as seen from from_node; 1.0 when there is none.
static func multiplier_for(from_node: Node) -> float:
	var player_time: PlayerTime = find_for(from_node)
	return 1.0 if player_time == null else player_time.get_delta_multiplier()


## True while the player stands inside a slow-motion zone they placed (story 037; the dive hang uses this).
func is_in_own_zone() -> bool:
	return shift_ability != null and shift_ability.is_caster_in_own_zone()


## True while the slow-motion effect runs (its zone is up), wherever the player stands.
func is_slow_motion_active() -> bool:
	return shift_ability != null and shift_ability.data != null \
			and shift_ability.get_active_kind() == ShiftAbility.KIND_SLOW_MOTION


## The player's time scale: always 1.0 (story 037: the caster is never slowed).
func get_time_scale() -> float:
	return 1.0


## Factor from engine delta to player delta, latched at the start of the frame: 1.0 in solo (story 037; the hitstop is
## already inside the engine delta), the local hitstop's scale online while it runs (story 049, D7).
func get_delta_multiplier() -> float:
	return _m


## The same factor computed now (for probes): 1.0 in solo, since the world no longer slows through Engine.time_scale
## and the player is never slowed by their own zone (story 037); online, ShiftAbility.get_view_time_scale() (D7).
func get_live_delta_multiplier() -> float:
	if shift_ability == null:
		return 1.0
	return maxf(shift_ability.get_view_time_scale(), MIN_MULTIPLIER)


## delta (engine, scaled) converted to player time (uses the latched multiplier).
func scale_delta(delta: float) -> float:
	return delta * _m
