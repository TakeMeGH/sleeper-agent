class_name PlayerController
extends CharacterBody3D
## Bare first-person controller: WASD movement, mouse look, dive (Space, via the optional DiveState node).
##
## Input hold (story 054): two separate flags stop this player's own input. input_locked is the gameplay lock (death
## collapse, DownState, PlayerStateSync, CardSync write it); the menu hold is the online Esc menu's (CoopMenu calls
## set_menu_hold). is_input_blocked() is true while either is set: look, movement, dive, Esc, firing, the weapon keys,
## buying and reviving stop, and nothing pauses. Each owner clears only its own flag, so closing the menu never unlocks
## a downed player and a stand-up never frees a player inside the menu. Solo nothing sets the menu hold.
## Story 070: a third flag, the debug hold (the F1 debug panel calls set_debug_hold), works the same way and is counted
## by is_input_blocked() too; releasing it leaves input_locked and the menu hold in force.

## Emitted by take_hit. source_position is a Vector3 (attacker world position) or null when unknown.
signal hit_taken(damage: float, source_position: Variant)

@export var move_speed: float = 5.0
## Steepest slope in degrees the player walks up and down (the plaza escalators are 46 degrees).
@export_range(30.0, 60.0, 0.5) var max_walk_slope_degrees: float = 50.0
@export var mouse_sensitivity: float = 0.0025
@export var max_pitch_degrees: float = 89.0

@onready var head: Node3D = $Head
@onready var heart_rate: HeartRate = $HeartRate
@onready var shift_ability: ShiftAbility = get_node_or_null("ShiftAbility")
@onready var dive_state: DiveState = get_node_or_null("DiveState")
@onready var player_time: PlayerTime = get_node_or_null("PlayerTime")
@onready var weapon_holder: WeaponHolder = $Head/Camera3D/WeaponHolder


## True after death (story 018): mouse look, movement input, dive and firing no longer act. Also written by DownState,
## PlayerStateSync and CardSync. To ask whether this player's input acts now, use is_input_blocked() (story 054), which
## also counts the menu hold.
var input_locked: bool = false
## Story 053: see is_targetable().
var _targetable: bool = true
## Story 054: see set_menu_hold().
var _menu_held: bool = false
## Story 070: see set_debug_hold().
var _debug_held: bool = false


func _ready() -> void:
	floor_max_angle = deg_to_rad(max_walk_slope_degrees)
	# Browsers only allow pointer lock after a user click; on web the first click captures
	# (see _unhandled_input), so capturing here would only fail with a console error.
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Locks or unlocks player input (death collapse, DownState, PlayerStateSync, CardSync). Also stops the weapon holder
## firing. The menu hold is separate: unlocking here leaves a menu hold in force.
func set_input_locked(locked: bool) -> void:
	input_locked = locked
	_apply_input_state()


## Story 054 (online Esc menu, CoopMenu): holds ([param held] true) or releases this player's own input, as
## input_locked does, without touching input_locked. Nothing pauses. Releasing leaves a lock set by another system in
## force. The mouse mode is the menu's to set; this does not change it.
func set_menu_hold(held: bool) -> void:
	_menu_held = held
	_apply_input_state()


## Story 054: true while set_menu_hold(true) is in force.
func is_menu_held() -> bool:
	return _menu_held


## Story 070 (the debug panel, DebugPanel): holds ([param held] true) or releases this player's own input as
## set_menu_hold does, with a flag of its own, so closing the panel never releases the online Esc menu's hold or
## input_locked, and the other way round. Nothing pauses. The mouse mode is the panel's to set; this does not change it.
func set_debug_hold(held: bool) -> void:
	_debug_held = held
	_apply_input_state()


## Story 070: true while set_debug_hold(true) is in force.
func is_debug_held() -> bool:
	return _debug_held


## Story 054: true while this player's own input does not act: input_locked, the menu hold, or (story 070) the debug
## hold.
func is_input_blocked() -> bool:
	return input_locked or _menu_held or _debug_held


## Story 054: the weapon holder fires and takes its keys (switch, reload) only while nothing blocks input.
func _apply_input_state() -> void:
	var free: bool = not is_input_blocked()
	weapon_holder.set_physics_process(free)
	weapon_holder.set_process_unhandled_input(free)


func _unhandled_input(event: InputEvent) -> void:
	if is_input_blocked():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x - motion.relative.y * mouse_sensitivity,
			-deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Hit contract: lowers heart rate by the hit's damage. direction (pushback) is not used yet.
## source_position is the attacker's world position (Vector3) or null when unknown; it is passed on
## through hit_taken so the HUD can show a direction arc. No source: no arc, no warning.
func take_hit(damage: float, _direction: Vector3, source_position: Variant = null) -> void:
	heart_rate.apply_hit(damage)
	hit_taken.emit(damage, source_position)


## Story 048 part B (D4): whether enemies may pick this player. True unless set_targetable(false) (story 053: down or
## out online). The host's enemies drop a target that turns false at once.
func is_targetable() -> bool:
	return _targetable


## Story 053 (D4): marks this player targetable or not (false while down or bled out; solo never changes it).
func set_targetable(value: bool) -> void:
	_targetable = value


func _physics_process(delta: float) -> void:
	# Player time (story 016): pd is the player's delta. move_and_slide moves by velocity x the engine
	# (world-scaled) delta, so the velocity handed to it is multiplied by m, then divided back. The stored
	# velocity is therefore always in player-time units and never compounds from frame to frame.
	var m: float = 1.0 if player_time == null else maxf(player_time.get_delta_multiplier(), PlayerTime.MIN_MULTIPLIER)
	var pd: float = delta * m
	weapon_holder.aim_spread_multiplier = heart_rate.get_aim_spread_multiplier()
	weapon_holder.aim_tremor_degrees = heart_rate.get_aim_tremor()
	var speed_multiplier: float = heart_rate.get_speed_multiplier()
	if shift_ability != null:
		speed_multiplier *= shift_ability.get_speed_multiplier()
	var speed: float = RunUpgrades.apply_to(self, &"player.move_speed", move_speed) * speed_multiplier
	var blocked: bool = is_input_blocked()
	var input_dir: Vector2 = Vector2.ZERO
	if not blocked:
		input_dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if dive_state != null:
		if not blocked and Input.is_action_just_pressed(&"dive"):
			dive_state.try_start(input_dir, speed_multiplier)
		if dive_state.is_diving():
			# Normal WASD movement is suspended; the dive owns the velocity until IDLE.
			velocity = dive_state.compute_velocity(pd) * m
			move_and_slide()
			velocity /= m
			dive_state.finish_step(pd)
			return
	if not is_on_floor():
		velocity += get_gravity() * pd
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity *= m
	move_and_slide()
	velocity /= m
