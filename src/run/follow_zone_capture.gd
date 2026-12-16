extends Node
## Debug-only capture driver for story 069 (the slow-motion zone follows its placer and stays on the floor), child of a
## capture scene that instances game_carpark.tscn. Not used by the game. It stops the waves, freezes the heart, and
## places the zone through the REAL ShiftAbility (heart set to `slow_bpm`, then try_activate(), so the zone is the
## player's own, with the real pulse and look). The player has no body of its own (first person), so a capture-only
## camera looks from `camera_offset` beside the view target (the HUD's world view is pointed at it and the first-person
## arms and crosshair hidden), an orange capsule marks where the player stands, a red disc marks where Shift was pressed, and a yellow
## cone floats over the enemy. The tree pauses at the moment the mode is about, renders `hold_frames` frames and
## quits (Movie Maker keeps the last). CAPTURE lines log the zone, the player and the enemy at the pause.
##
## Modes (carpark, upper deck, west half):
## - &"placed": the zone just placed: paused `placed_hold` frames after Shift (the pulse done).
## - &"ran": a melee enemy starts `enemy_offset` from the player; the player runs along `walk_dir` and the zone goes with
##   them; paused once the player is `ran_distance` from the press and the enemy is outside, at full speed.
## - &"reached": a melee enemy starts `enemy_offset` ahead; the player runs at it; paused once it is `reached_depth`
##   inside the edge, slowed.
## - &"fall" / &"landed": a probe platform (`platform_center`, `platform_size`, a storey high) stands on the deck; the
##   zone is placed on it and the player walks off its edge. fall: paused when the feet are `fall_drop` below the top
##   (the zone still on the platform's floor); landed: paused `landed_after` frames after the landing (settled).
## - &"dive": the player dives along `walk_dir`; paused at the top of the dive (the zone on the deck under them).

@export var mode: StringName = &"placed"
@export var stand: Vector3 = Vector3(-22.0, 0.0, -8.0)
@export var walk_dir: Vector3 = Vector3(1.0, 0.0, 0.0)
## Camera position relative to the view target (the target is looked at, 1 m up).
@export var camera_offset: Vector3 = Vector3(4.0, 11.0, 11.0)
@export var slow_bpm: float = 45.0
## Physics frames after the level is ready at which the zone is placed.
@export var zone_after: int = 20
## Frames rendered after the pause before the capture quits.
@export var hold_frames: int = 12

@export_group("Modes")
@export var placed_hold: int = 30
@export var enemy_offset: Vector3 = Vector3(-3.0, 0.0, 0.0)
@export var ran_distance: float = 9.0
@export var reached_depth: float = 1.5
@export var platform_center: Vector3 = Vector3(-16.0, 1.75, 0.0)
@export var platform_size: Vector3 = Vector3(5.0, 3.5, 5.0)
@export var fall_drop: float = 1.8
@export var landed_after: int = 30

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _shift: ShiftAbility
var _zones: TimeZones
var _camera: Camera3D
var _player_marker: MeshInstance3D
var _press: Vector3 = Vector3.INF
var _enemy: EnemyBase
var _paused_at: int = -1
var _left_floor: bool = false
var _landed_at: int = -1
var _last_y: float = 0.0
var _rising: bool = false


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_shift = _game.get_node("Player/ShiftAbility") as ShiftAbility
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _paused_at >= 0:
		_paused_at += 1
		if _paused_at > hold_frames:
			get_tree().quit()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	_frame += 1
	if _frame <= 3:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	var player: CharacterBody3D = _game.player as CharacterBody3D
	if _ready_at < 0:
		_ready_at = _frame
		_setup(player)
		return
	var age: int = _frame - _ready_at
	if age == zone_after:
		_place_zone(player)
	if _press == Vector3.INF:
		_aim_camera(player.global_position)
		return
	match mode:
		&"placed":
			_aim_camera(player.global_position)
			if age == zone_after + placed_hold:
				_pause(player)
		&"ran":
			_drive_ran(player, age)
		&"reached":
			_drive_reached(player, age)
		&"fall", &"landed":
			_drive_fall(player, age)
		&"dive":
			_drive_dive(player, age)


func _setup(player: CharacterBody3D) -> void:
	_game.heart.set_frozen(true)
	_game.spawner.stop()
	_game.debug_kill_enemies()
	(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
	_zones = TimeZones.find_for(self)
	var at: Vector3 = stand
	if mode == &"fall" or mode == &"landed":
		_add_platform()
		at = Vector3(platform_center.x + platform_size.x * 0.5 - 1.0, platform_center.y + platform_size.y * 0.5,
				platform_center.z)
	player.global_position = at + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(-walk_dir.x, -walk_dir.z)
	(player.get_node("Head") as Node3D).rotation.x = 0.0
	_player_marker = _mesh(CapsuleMesh.new(), Color(1.0, 0.45, 0.1))
	(_player_marker.mesh as CapsuleMesh).radius = 0.35
	(_player_marker.mesh as CapsuleMesh).height = 1.8
	player.add_child(_player_marker)
	_player_marker.position = Vector3(0.0, 0.9, 0.0)
	_camera = Camera3D.new()
	_camera.name = "CaptureCamera"
	_game.add_child(_camera)
	_camera.make_current()
	# The HUD draws the world through its own camera copied from Hud.camera each frame; point it at this one, and hide
	# the first-person arms (their own overlay viewport).
	(_game.get_node("StatusBar") as Hud).camera = _camera
	(_game.get_node("Player/Head/Camera3D/Viewmodel/ViewLayer") as CanvasLayer).visible = false
	(_game.get_node("Hud") as CanvasLayer).visible = false
	print("CAPTURE mode %s, level ready at physics frame %d; player at %s" % [mode, _frame, at])


func _place_zone(player: CharacterBody3D) -> void:
	var heart: HeartRate = _game.heart
	heart.set_frozen(false)
	heart.change_rate(slow_bpm - heart.get_rate())
	var placed: bool = _shift.try_activate()
	heart.set_frozen(true)
	var zone: TimeZones.Zone = _zones.get_zone(_shift.get_zone_id()) if _zones != null else null
	if zone == null:
		print("CAPTURE zone NOT placed (try_activate=%s)" % placed)
		return
	_press = player.global_position
	var disc: MeshInstance3D = _mesh(CylinderMesh.new(), Color(0.9, 0.1, 0.1))
	(disc.mesh as CylinderMesh).top_radius = 0.6
	(disc.mesh as CylinderMesh).bottom_radius = 0.6
	(disc.mesh as CylinderMesh).height = 0.04
	_game.add_child(disc)
	disc.global_position = _press + Vector3.UP * 0.03
	print("CAPTURE zone placed via ShiftAbility at %s (feet %s), radius %.1f, follows %s, physics frame %d"
			% [zone.center, _press, zone.radius, zone.follows, _frame])
	if mode == &"ran" or mode == &"reached":
		var melee: EnemyData = load("res://assets/data/enemies/melee.tres") as EnemyData
		_enemy = _game.spawner.spawn_enemy(melee, player.global_position + enemy_offset, 1)
		if _enemy != null:
			var tag: MeshInstance3D = _mesh(CylinderMesh.new(), Color(1.0, 0.9, 0.1))
			(tag.mesh as CylinderMesh).top_radius = 0.4
			(tag.mesh as CylinderMesh).bottom_radius = 0.0
			(tag.mesh as CylinderMesh).height = 0.7
			_enemy.add_child(tag)
			tag.position = Vector3(0.0, 2.6, 0.0)


func _drive_ran(player: CharacterBody3D, age: int) -> void:
	_aim_camera((_press + player.global_position) * 0.5)
	if age == zone_after + 20:
		Input.action_press(&"move_forward")
	var zone: TimeZones.Zone = _zone()
	if age > zone_after + 20 and zone != null and is_instance_valid(_enemy) \
			and _flat(player.global_position - _press).length() >= ran_distance \
			and _enemy.global_position.distance_to(zone.center) > zone.radius + 0.5:
		Input.action_release(&"move_forward")
		_pause(player)


func _drive_reached(player: CharacterBody3D, age: int) -> void:
	if is_instance_valid(_enemy):
		_aim_camera((player.global_position + _enemy.global_position) * 0.5)
	if age == zone_after + 5:
		Input.action_press(&"move_forward")
	var zone: TimeZones.Zone = _zone()
	if zone != null and is_instance_valid(_enemy) and _enemy.get_time_scale() < 1.0 \
			and (_enemy.global_position + Vector3.UP * 0.9).distance_to(zone.center) <= zone.radius - reached_depth:
		Input.action_release(&"move_forward")
		_pause(player)


func _drive_fall(player: CharacterBody3D, age: int) -> void:
	_aim_camera(Vector3(platform_center.x + platform_size.x * 0.5 + 1.0, 0.8, platform_center.z))
	if age == zone_after + 10:
		Input.action_press(&"move_forward")
	var top: float = platform_center.y + platform_size.y * 0.5
	if not player.is_on_floor():
		_left_floor = true
	if mode == &"fall" and _left_floor and player.global_position.y <= top - fall_drop:
		Input.action_release(&"move_forward")
		_pause(player)
	elif mode == &"landed" and _left_floor and player.is_on_floor() and player.global_position.y < top - 1.0:
		Input.action_release(&"move_forward")
		if _landed_at < 0:
			_landed_at = _frame
		if _frame - _landed_at >= landed_after:
			_pause(player)


func _drive_dive(player: CharacterBody3D, age: int) -> void:
	_aim_camera(player.global_position)
	if age == zone_after + 10:
		Input.action_press(&"move_forward")
		Input.action_press(&"dive")
	if age == zone_after + 11:
		Input.action_release(&"dive")
	var y: float = player.global_position.y
	if age > zone_after + 11:
		if y > _last_y + 0.0001:
			_rising = true
		elif _rising and y < _last_y - 0.0001:
			Input.action_release(&"move_forward")
			_pause(player)
	_last_y = y


func _pause(player: CharacterBody3D) -> void:
	var zone: TimeZones.Zone = _zone()
	var text: String = "CAPTURE paused at physics frame %d (movie frame %d): player feet %s on_floor %s; " % [_frame,
			Engine.get_frames_drawn(), player.global_position, player.is_on_floor()]
	if zone != null:
		text += "zone centre %s (%.2f m from the press at %s), look at %s; " % [zone.center,
				_flat(zone.center - _press).length(), _press, zone.look.global_position if zone.look != null else Vector3.INF]
	if is_instance_valid(_enemy):
		text += "enemy at %s, %.2f m from the centre, time scale %.2f" % [_enemy.global_position,
				(_enemy.global_position + Vector3.UP * 0.9).distance_to(zone.center) if zone != null else -1.0,
				_enemy.get_time_scale()]
	print(text)
	_paused_at = 0
	get_tree().paused = true


func _zone() -> TimeZones.Zone:
	return _zones.get_zone(_shift.get_zone_id()) if _zones != null else null


func _aim_camera(target: Vector3) -> void:
	if _camera == null:
		return
	_camera.global_position = target + camera_offset
	_camera.look_at(target + Vector3.UP, Vector3.UP)


func _add_platform() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "CapturePlatform"
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = platform_size
	shape.shape = box
	body.add_child(shape)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = platform_size
	mesh.mesh = box_mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.82, 0.7)
	mesh.material_override = mat
	body.add_child(mesh)
	_game.get_level().add_child(body)
	body.global_position = platform_center


func _mesh(mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	instance.material_override = mat
	return instance


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
