class_name MeleeEnemy
extends EnemyBase
## Chases the player and swings a baseball bat when close: chase -> windup -> swing -> recover.

## Emitted when a swing lands on the player (after the hit is applied); position is this enemy's world position.
signal melee_hit_landed(position: Vector3)

const STATE_CHASE: StringName = &"chase"
const STATE_WINDUP: StringName = &"windup"
const STATE_SWING: StringName = &"swing"
const STATE_RECOVER: StringName = &"recover"

## Bat pivot rotation (degrees about X) at rest, wound up and at the end of the swing.
const BAT_REST_DEGREES: float = 20.0
const BAT_WINDUP_DEGREES: float = 110.0
const BAT_SWING_END_DEGREES: float = -80.0

var _timer: float = 0.0
var _cooldown: float = 0.0
var _hit_done: bool = false
var _bat_pivot: Node3D
## Story 048 part B: instance id of the player the current swing was aimed at (its windup started on them).
var _swing_target_id: int = 0


func _ready() -> void:
	super._ready()
	if data == null:
		return
	_state = STATE_CHASE
	if _visual != null:
		_visual.attach_prop(data.visual.held_prop_scene, data.visual.held_prop_position,
			data.visual.held_prop_rotation_degrees, data.visual.held_prop_scale)
		return
	var s: float = data.body_scale
	_bat_pivot = Node3D.new()
	_bat_pivot.position = Vector3(0.5 * s, 1.1 * s, -0.1 * s)
	_body_root.add_child(_bat_pivot)
	_add_box(_bat_pivot, Vector3(0.0, 0.4 * s, 0.0), Vector3(0.1, 0.8, 0.1) * s, Color(0.55, 0.38, 0.2))
	_bat_pivot.rotation_degrees.x = BAT_REST_DEGREES


func _think(delta: float) -> void:
	if _target == null:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	var dist: float = _flat_distance_to(_target_position())
	match _state:
		STATE_CHASE:
			if dist <= data.reach * 0.8 and _within_reach_height():
				if _cooldown <= 0.0:
					_swing_target_id = _target.get_instance_id()
					_timer = _windup_time()
					if _visual != null:
						_visual.play_attack()
					_set_state(STATE_WINDUP)
			else:
				_desired_velocity = _nav_velocity(_target_position(), get_move_speed(), delta)
			_face_walking(_target_position(), data.face_player_distance, delta)
		STATE_WINDUP:
			_face(_target_position(), delta)
			_timer -= delta
			if _bat_pivot != null:
				_bat_pivot.rotation_degrees.x = lerpf(BAT_REST_DEGREES, BAT_WINDUP_DEGREES,
					1.0 - clampf(_timer / maxf(data.windup_seconds, 0.001), 0.0, 1.0))
			if _timer <= 0.0:
				_timer = 0.0
				_hit_done = false
				_set_state(STATE_SWING)
		STATE_SWING:
			_timer += delta
			var t: float = clampf(_timer / maxf(_swing_time(), 0.001), 0.0, 1.0)
			if _bat_pivot != null:
				_bat_pivot.rotation_degrees.x = lerpf(BAT_WINDUP_DEGREES, BAT_SWING_END_DEGREES, t)
			# With the model the hit lands the moment the windup (= clip hit time) ends.
			var hit_fraction: float = data.swing_hit_fraction if _visual == null else 0.0
			if not _hit_done and t >= hit_fraction:
				_hit_done = true
				_try_hit(dist)
			if t >= 1.0:
				_cooldown = maxf(data.attack_interval - _windup_time() - _swing_time(), 0.0)
				_set_state(STATE_RECOVER)
		STATE_RECOVER:
			if _bat_pivot != null:
				_bat_pivot.rotation_degrees.x = lerpf(_bat_pivot.rotation_degrees.x, BAT_REST_DEGREES,
					clampf(8.0 * delta, 0.0, 1.0))
			if _cooldown <= 0.0:
				_set_state(STATE_CHASE)


## Seconds from the start of the attack to the hit: the swing clip's hit time with the model, else the windup.
func _windup_time() -> float:
	return _visual.get_attack_hit_time() if _visual != null else data.windup_seconds


## Seconds from the hit to the end of the attack: rest of the swing clip with the model, else the swing.
func _swing_time() -> float:
	if _visual != null:
		return maxf(_visual.get_attack_clip_length() - _visual.get_attack_hit_time(), 0.01)
	return data.swing_seconds


## True when the player's feet are within data.reach_height of this enemy's feet (vertical gap only).
func _within_reach_height() -> bool:
	return absf(_target_position().y - global_position.y) <= data.reach_height


## Applies the swing: hurts the player it was aimed at when still within reach (flat and vertical) and not behind
## cover. Story 048 part B: reach is judged from a teammate's newest position (_target_position); a teammate's body
## has no take_hit, so hit_teammate is raised and EnemySync delivers the hit to that player's machine. If the aimed-at
## player left or went down during the swing (the target was replaced), the swing misses.
func _try_hit(flat_distance: float) -> void:
	if _target.get_instance_id() != _swing_target_id:
		return
	if flat_distance > data.reach * 1.25 or not _within_reach_height() or not has_line_of_fire():
		return
	var dir: Vector3 = (_target_position() - global_position)
	dir.y = 0.0
	if _target is RemotePlayer:
		hit_teammate.emit(_target, get_damage(), dir.normalized(), global_position)
		melee_hit_landed.emit(global_position)
	elif _target.has_method("take_hit"):
		_target.call("take_hit", get_damage(), dir.normalized(), global_position)
		melee_hit_landed.emit(global_position)


## Story 048 part B: a swing under way (windup or swing) keeps its target; the periodic re-check waits until it ends.
func _can_recheck_target() -> bool:
	return _state != STATE_WINDUP and _state != STATE_SWING
