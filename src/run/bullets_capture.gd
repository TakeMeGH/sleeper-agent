extends Node
## Debug-only capture driver for story 042 (projectile bullets), child of a capture scene that instances game.tscn.
## Not used by the game. It stops the waves (spawner.stop(), so no wave or card interferes), freezes the heart in a band
## where the run cannot end (the slow band for the zone modes, `calm_bpm` otherwise; the HUD shows the frozen rate),
## gives the player `gun` through the real holder (Overdosed: the JACKPOT grade with the announce the slot machine uses,
## so the glow, banner and tint are real) and places the zone through the REAL ShiftAbility path (heart set to
## `slow_bpm`, then ShiftAbility.try_activate(): the zone at the player's feet, owned by the player). Shots are fired with
## the real gun (Gun.try_fire); the enemy comes from WaveSpawner.spawn_enemy and fires with its own fire_once(). The
## driver only arranges the view (the player's position, yaw and the head's pitch) and the timing, and pauses the tree a
## set number of physics frames after the shot so the streaks freeze mid-flight in the movie frames. CAPTURE lines carry
## the physics frame, the movie frame (Engine.get_frames_drawn()), Bullets.get_live_count() and, per bullet, its
## position, its world speed (speed x time scale) and its time scale.
##
## Modes (canteen):
## - &"player": `shots` shots of `gun` at `aim_distance` ahead, out of any zone; the tree pauses `pause_after_last`
##   physics frames after the last shot. With `side_view_after` above 0 the player steps `side_offset` metres aside
##   that many frames after the last shot and looks at the line of fire `side_look_ahead` metres out, so the streaks
##   are seen side-on instead of end-on.
## - &"zone": the same shots from inside the player's own zone (scale 0.3: 120 m/s becomes 36 m/s, a short streak).
## - &"shotgun": one shot of the shotgun out of a zone; pauses `pause_after_last` frames after it.
## - &"overdose": `gun` given Overdosed; `shots` shots, the streaks in the Overdose colour.
## - &"enemy": the zone at the player; a ranged enemy (`enemy_data`) spawned `enemy_distance` away and
##   `enemy_angle_degrees` off the view fires once with fire_once() (or its own AI, whichever is first). `dodge_after`
##   frames after that shot the player steps `dodge_side` metres aside and looks at a point of its path `look_along`
##   metres out, so the slowed bullet is seen side-on as it passes; the tree pauses `pause_after_enter` frames after the
##   bullet enters the zone.

## Engine processing order, not gameplay: the pause is applied after every other node's _process.
const PAUSE_PRIORITY: int = 1000

@export var mode: StringName = &"player"
## The gun given to the player (null = keep the pistol).
@export var gun: GunData
## Physics frames after the level is ready: gun given, zone placed, first shot.
@export var give_after: int = 4
@export var zone_after: int = 20
@export var fire_after: int = 70
## Heart rate (bpm) set before Shift so slow motion is available (the slow band is 10-60 bpm).
@export var slow_bpm: float = 45.0
## Heart rate (bpm) the heart is frozen at in the modes without a zone.
@export var calm_bpm: float = 80.0
## Shots fired (one every time the gun allows), aim point metres ahead of the player and above the floor, and physics
## frames after the last shot at which the tree pauses.
@export var shots: int = 3
@export var aim_distance: float = 20.0
@export var aim_height: float = 1.4
@export var pause_after_last: int = 3
## Frames after the last shot at which the player steps aside to see the line of fire side-on (0 = stay in first
## person), how far aside, and the point of the line looked at (metres out from the start).
@export var side_view_after: int = 0
@export var side_offset: float = 3.0
@export var side_look_ahead: float = 8.0

@export_group("Enemy")
@export var enemy_data: EnemyData
@export var enemy_distance: float = 14.0
## Degrees to the right of the view the enemy is spawned at.
@export var enemy_angle_degrees: float = 30.0
@export var dodge_after: int = 2
@export var dodge_side: float = 2.5
@export var look_along: float = 5.0
@export var pause_after_enter: int = 6

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _holder: WeaponHolder
var _shift: ShiftAbility
var _zones: TimeZones
var _bullets: Bullets
var _start: Vector3 = Vector3.ZERO
var _aim_dir: Vector3 = Vector3.FORWARD
var _fired: int = 0
var _last_shot_at: int = -1
var _paused: bool = false
var _pause_pending: bool = false
var _enemy: EnemyBase
var _enemy_bullet: Bullets.Bullet
var _enemy_shot_at: int = -1
var _entered_at: int = -1


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_holder = _game.get_node("Player/Head/Camera3D/WeaponHolder") as WeaponHolder
	_shift = _game.get_node("Player/ShiftAbility") as ShiftAbility
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Last in each frame's _process, so the pause comes after Bullets drew the streaks.
	process_priority = PAUSE_PRIORITY


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
		print("CAPTURE waves stopped (spawner.stop) at physics frame 2")
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		_zones = TimeZones.find_for(self)
		_bullets = Bullets.find_for(self)
		_start = (_game.player as Node3D).global_position
		(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
		if mode != &"zone" and mode != &"enemy":
			_freeze_heart(calm_bpm)
		print("CAPTURE mode %s, level ready at physics frame %d, movie frame %d" % [mode, _frame, Engine.get_frames_drawn()])
	var age: int = _frame - _ready_at
	if age == give_after and gun != null:
		var overdosed: bool = mode == &"overdose"
		var slot: int = _holder.give_gun(gun, overdosed, Gun.Grade.JACKPOT if overdosed else Gun.Grade.PLAIN)
		_holder.switch_to(slot)
		print("CAPTURE gave %s (%s) in slot %d at physics frame %d" % [gun.gun_id, "JACKPOT" if overdosed else "PLAIN", slot,
			_frame])
	if age == zone_after and (mode == &"zone" or mode == &"enemy"):
		_place_zone()
	if mode == &"enemy":
		_drive_enemy(age)
	else:
		_drive_shots(age)
	_log_bullets()


func _drive_shots(age: int) -> void:
	if age == fire_after - 1:
		_aim_dir = _forward()
		_aim_at(_start + _aim_dir * aim_distance + Vector3.UP * aim_height)
	if age >= fire_after and _fired < shots:
		var exclude: Array[RID] = [(_game.player as CollisionObject3D).get_rid()]
		if _holder.get_current_gun().try_fire(_holder.camera, exclude):
			_fired += 1
			_last_shot_at = _frame
			print("CAPTURE shot %d/%d of %s at physics frame %d, movie frame %d" % [_fired, shots,
				_holder.get_current_gun().data.gun_id, _frame, Engine.get_frames_drawn()])
	if side_view_after > 0 and _fired >= shots and _frame - _last_shot_at == side_view_after:
		_move_player(_nav(_start + _aim_dir.cross(Vector3.UP).normalized() * side_offset))
		_aim_at(_start + Vector3.UP * aim_height + _aim_dir * side_look_ahead)
		print("CAPTURE side-on view from %s at the line %.1f m out (physics frame %d, movie frame %d)" % [
			(_game.player as Node3D).global_position, side_look_ahead, _frame, Engine.get_frames_drawn()])
	if _fired >= shots and _frame - _last_shot_at == pause_after_last:
		_pause()


func _drive_enemy(age: int) -> void:
	var player: Node3D = _game.player as Node3D
	if age == zone_after + 2:
		var dir: Vector3 = _forward().rotated(Vector3.UP, -deg_to_rad(enemy_angle_degrees))
		_enemy = _game.spawner.spawn_enemy(enemy_data, _nav(_start + dir * enemy_distance), 1)
		_enemy.shot_fired.connect(_on_enemy_shot)
		print("CAPTURE enemy %s spawned at %s, %.1f m from the player (physics frame %d)" % [enemy_data.id,
			_enemy.global_position, _flat(_enemy.global_position - _start).length(), _frame])
	if age == fire_after and _enemy_bullet == null and is_instance_valid(_enemy):
		var launched: int = (_enemy as RangedEnemy).fire_once()
		print("CAPTURE enemy fire_once launched %d at physics frame %d, movie frame %d" % [launched, _frame,
			Engine.get_frames_drawn()])
	if _enemy_bullet == null:
		return
	if _frame - _enemy_shot_at == dodge_after:
		var path: Vector3 = _enemy_bullet.direction
		var side: Vector3 = _flat(path).cross(Vector3.UP).normalized()
		_move_player(_nav(player.global_position + side * dodge_side))
		_aim_at(_start + Vector3.UP * 1.1 - path * look_along)
		print("CAPTURE player stepped %.1f m aside to %s, looking at the path %.1f m out (physics frame %d, movie frame %d)"
			% [dodge_side, player.global_position, look_along, _frame, Engine.get_frames_drawn()])
	if _entered_at < 0 and not _enemy_bullet.done and _enemy_bullet.time_scale < 1.0:
		_entered_at = _frame
		print("CAPTURE enemy bullet entered the zone at %s (x%.2f) at physics frame %d, movie frame %d" % [
			_enemy_bullet.position, _enemy_bullet.time_scale, _frame, Engine.get_frames_drawn()])
	if _entered_at >= 0 and _frame - _entered_at == pause_after_enter:
		_pause()


func _on_enemy_shot() -> void:
	if _enemy_bullet != null or _bullets == null or _bullets.get_live_count() == 0:
		return
	_enemy_bullet = _bullets._live.back()
	_enemy_shot_at = _frame
	print("CAPTURE enemy shot from %s along %s at %.1f m/s at physics frame %d, movie frame %d" % [_enemy_bullet.origin,
		_enemy_bullet.direction, _enemy_bullet.shot.speed, _frame, Engine.get_frames_drawn()])


## Real path: heart into the slow band, then ShiftAbility.try_activate() (the zone at the player's feet, owned by them).
func _place_zone() -> void:
	_freeze_heart(slow_bpm)
	_game.heart.set_frozen(false)
	var placed: bool = _shift.try_activate()
	_game.heart.set_frozen(true)
	var zone: TimeZones.Zone = _zones.get_zone(_shift.get_zone_id()) if _zones != null else null
	if zone == null:
		print("CAPTURE zone NOT placed (try_activate=%s) at physics frame %d" % [placed, _frame])
		return
	print("CAPTURE zone placed via ShiftAbility at %s radius %.1f scale %.2f for %.1f s, physics frame %d, movie frame %d"
		% [zone.center, zone.radius, zone.time_scale, _zones.get_time_left(zone.id), _frame, Engine.get_frames_drawn()])


func _freeze_heart(bpm: float) -> void:
	var heart: HeartRate = _game.heart
	heart.set_frozen(false)
	heart.change_rate(bpm - heart.get_rate())
	heart.set_frozen(true)


## Every physics frame with bullets in flight: each bullet's position, world speed (speed x scale) and time scale.
func _log_bullets() -> void:
	if _bullets == null or _bullets.get_live_count() == 0:
		return
	var parts: PackedStringArray = PackedStringArray()
	for bullet: Bullets.Bullet in _bullets._live:
		if bullet.done:
			continue
		parts.append("%s (%.1f, %.1f, %.1f) %.1f m/s x%.2f" % ["E" if bullet.shot.rules == Bullets.Rules.ENEMY else "P",
			bullet.position.x, bullet.position.y, bullet.position.z, bullet.shot.speed * bullet.time_scale, bullet.time_scale])
	print("CAPTURE bullets at physics frame %d, movie frame %d: live %d: %s" % [_frame, Engine.get_frames_drawn(),
		_bullets.get_live_count(), "; ".join(parts)])


func _forward() -> Vector3:
	var forward: Vector3 = -_holder.camera.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized()


func _nav(point: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point((_game.player as Node3D).get_world_3d().navigation_map, point)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _move_player(spot: Vector3) -> void:
	var player: CharacterBody3D = _game.player
	player.global_position = spot
	player.velocity = Vector3.ZERO


## Turns the player (yaw) and the head (pitch) so the view centres on `point`.
func _aim_at(point: Vector3) -> void:
	var player: Node3D = _game.player as Node3D
	var head: Node3D = player.get_node("Head") as Node3D
	var to: Vector3 = point - head.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())


## Asks for the pause; _process applies it after every other node's _process of this frame, so Bullets draws the
## streaks of this physics frame's positions once before the tree stops.
func _pause() -> void:
	if _paused:
		return
	_paused = true
	_pause_pending = true
	print("CAPTURE pausing at physics frame %d (movie frame %d), live %d" % [_frame, Engine.get_frames_drawn(),
		_bullets.get_live_count() if _bullets != null else 0])


func _process(_delta: float) -> void:
	if not _pause_pending:
		return
	_pause_pending = false
	get_tree().paused = true
	print("CAPTURE paused after the streaks were drawn, movie frame %d" % Engine.get_frames_drawn())
