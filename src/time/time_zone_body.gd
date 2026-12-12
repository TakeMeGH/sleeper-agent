class_name TimeZoneBody
extends RefCounted
## Story 037: puts one RigidBody3D on a zone's time from outside, since Jolt has no per-body time scale. One instance per
## body (the tumbling PushableProp's, each FallenRider's); call update() from the owner's _physics_process.
## - A scale change multiplies linear and angular velocity by new/old (the old scale is undone exactly, so leaving a zone
##   gives the speed back), with the speeds capped in the body's own time units (so speed picked up from an unslowed
##   contact while slowed is not blown up by 1/scale on the way out). gravity_scale = scale^2, damping = base x scale:
##   the same arc, only slower.
## - Below FREEZE_BELOW (a zone of scale ~0) the velocities are stored in own units and the body is frozen kinematic: at a
##   tiny scale Jolt would put it to sleep and zero its velocity. Rising above the threshold unfreezes it and restores
##   the stored velocities x the new scale.
## - While the scale is not 1 the body may not sleep (can_sleep = false); at 1 its own can_sleep comes back.

## Scales below this freeze the body (kinematic) instead of scaling its velocities.
const FREEZE_BELOW: float = 0.01

## The body this instance drives.
var body: RigidBody3D
## The scale the body's velocities are in now (0 = frozen, 1 = normal time).
var time_scale: float = 1.0
## Damping of the body at normal time, and its own-unit speed caps (0 = none; spin in rad/s).
var linear_damp: float = 0.0
var angular_damp: float = 0.0
var speed_cap: float = 0.0
var spin_cap: float = 0.0

var _own_can_sleep: bool = true
var _frozen: bool = false
var _stored_linear: Vector3 = Vector3.ZERO
var _stored_angular: Vector3 = Vector3.ZERO


## rigid: the body; its current damping and can_sleep are taken as the normal-time values.
func _init(rigid: RigidBody3D, own_speed_cap: float = 0.0, own_spin_cap: float = 0.0) -> void:
	body = rigid
	linear_damp = rigid.linear_damp
	angular_damp = rigid.angular_damp
	_own_can_sleep = rigid.can_sleep
	speed_cap = own_speed_cap
	spin_cap = own_spin_cap


## Puts the body on new_scale (0..1). Returns true when the applied scale changed.
func update(new_scale: float) -> bool:
	var target: float = clampf(new_scale, 0.0, 1.0)
	if target < FREEZE_BELOW:
		target = 0.0
	if is_equal_approx(target, time_scale):
		return false
	var own_linear: Vector3 = own_linear_velocity()
	var own_angular: Vector3 = own_angular_velocity()
	_set_state(target, own_linear, own_angular)
	return true


## Takes over a body that starts in a zone: own-unit velocities, applied at time_scale_now (frozen below FREEZE_BELOW).
func adopt(time_scale_now: float, own_linear: Vector3, own_angular: Vector3) -> void:
	var target: float = clampf(time_scale_now, 0.0, 1.0)
	_set_state(0.0 if target < FREEZE_BELOW else target, own_linear, own_angular)


## Adds own-unit velocity (an impulse / mass in the body's own time), then caps at the given own-unit caps (0 = none).
func add_own_velocity(linear: Vector3, angular: Vector3, linear_cap: float = 0.0, angular_cap: float = 0.0) -> void:
	var own_linear: Vector3 = own_linear_velocity() + linear
	var own_angular: Vector3 = own_angular_velocity() + angular
	if linear_cap > 0.0:
		own_linear = own_linear.limit_length(linear_cap)
	if angular_cap > 0.0:
		own_angular = own_angular.limit_length(angular_cap)
	_write(own_linear, own_angular)


## Sets new normal-time damping (a tumble that switched to its settle damping) and re-applies the scale.
func set_damping(linear: float, angular: float) -> void:
	linear_damp = linear
	angular_damp = angular
	_apply_time()


## Linear velocity in the body's own time units (stored while frozen).
func own_linear_velocity() -> Vector3:
	return _stored_linear if _frozen else body.linear_velocity / maxf(time_scale, FREEZE_BELOW)


## Angular velocity in the body's own time units (stored while frozen).
func own_angular_velocity() -> Vector3:
	return _stored_angular if _frozen else body.angular_velocity / maxf(time_scale, FREEZE_BELOW)


## True while a zone of scale ~0 holds the body frozen.
func is_frozen() -> bool:
	return _frozen


func _set_state(target: float, own_linear: Vector3, own_angular: Vector3) -> void:
	if speed_cap > 0.0:
		own_linear = own_linear.limit_length(speed_cap)
	if spin_cap > 0.0:
		own_angular = own_angular.limit_length(spin_cap)
	time_scale = target
	if target <= 0.0:
		if not _frozen:
			_frozen = true
			body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			body.freeze = true
	elif _frozen:
		_frozen = false
		body.freeze = false
	_write(own_linear, own_angular)
	_apply_time()


func _write(own_linear: Vector3, own_angular: Vector3) -> void:
	if _frozen:
		_stored_linear = own_linear
		_stored_angular = own_angular
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		return
	body.linear_velocity = own_linear * time_scale
	body.angular_velocity = own_angular * time_scale


func _apply_time() -> void:
	var s: float = time_scale
	body.gravity_scale = s * s
	body.linear_damp = linear_damp * s
	body.angular_damp = angular_damp * s
	body.can_sleep = _own_can_sleep if is_equal_approx(s, 1.0) else false
