class_name PlayerNameTag
extends Label3D
## A teammate's name over the head (story 047 part B, D13): the Session's name (Steam name, or "Player N" over ENet) in
## the slot colour (RemotePlayer sets text and colour), with an outline. It follows the body's head (so it drops with a
## dive), and grows with the distance beyond PlayerBodyData.name_constant_size_distance, so it keeps its on-screen size
## and stays readable across the level. It draws without a depth test; every name_check_interval_seconds a ray from
## this machine's camera to the head checks for a wall, and while one is in the way the name fades to
## name_occluded_alpha. All numbers come from PlayerBodyData. It runs on real time (the frame time divided by
## Engine.time_scale), as RemotePlayer, so a local hitstop does not hold the fade or the check.
## Story 053 (D4): an optional status line under the name (set_status, e.g. "DOWN 0:24" while the teammate is down).
## Story 054: the font is PlayerBodyData.name_theme's default font (the HUD theme, as the teammate panel); the size and
## outline stay PlayerBodyData's. Without that theme or font the Label3D keeps its default font.

const DATA_PATH: String = "res://assets/data/net/player_body.tres"

@export var data: PlayerBodyData
## The teammate's body (its head places the name). Without one the name stays where RemotePlayer put it.
@export var body: PlayerBody

var _alpha: float = 1.0
var _target_alpha: float = 1.0
var _check_left: float = 0.0
var _scale: float = 1.0
var _occluded: bool = false
## One ray query, reused: only from and to change per check; exclude is rebuilt when the local player changes.
var _query: PhysicsRayQueryParameters3D
## Instance ids of the bodies in _query.exclude (the "player" group's CollisionObject3Ds).
var _exclude_ids: PackedInt64Array = PackedInt64Array()
## Story 053: the name and the status line the text is made of.
var _display_name: String = ""
var _status: String = ""


func _ready() -> void:
	if data == null:
		data = load(DATA_PATH) as PlayerBodyData
	if data == null:
		push_error("PlayerNameTag: %s is missing or not PlayerBodyData; using the built-in defaults." % DATA_PATH)
		data = PlayerBodyData.new()
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	fixed_size = false
	double_sided = true
	if data.name_theme != null and data.name_theme.default_font != null:
		font = data.name_theme.default_font
	font_size = data.name_font_size
	outline_size = data.name_outline_size
	outline_modulate = data.name_outline_color
	pixel_size = data.name_pixel_size
	render_priority = data.name_render_priority
	outline_render_priority = data.name_render_priority - 1
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = data.name_occlusion_mask


func _process(scaled_delta: float) -> void:
	var delta: float = scaled_delta / maxf(Engine.time_scale, 0.001)
	if body != null:
		position = body.get_head_local_position() + Vector3(0.0, data.name_offset, 0.0)
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var distance: float = camera.global_position.distance_to(global_position)
		var wanted: float = clampf(distance / maxf(data.name_constant_size_distance, 0.01), 1.0, data.name_max_scale)
		# pixel_size rebuilds the text mesh; only touch it when the size moved by more than 2 %.
		if absf(wanted - _scale) > _scale * data.name_resize_threshold:
			_scale = wanted
			pixel_size = data.name_pixel_size * _scale
		_check_left -= delta
		if _check_left <= 0.0:
			_check_left = data.name_check_interval_seconds
			_occluded = _is_blocked(camera)
			_target_alpha = data.name_occluded_alpha if _occluded else 1.0
	_alpha = move_toward(_alpha, _target_alpha, delta / maxf(data.name_fade_seconds, 0.001))
	# Written only when the alpha changed (RemotePlayer sets the colour; this keeps its rgb).
	if not is_equal_approx(modulate.a, _alpha):
		modulate.a = _alpha
	var outline_alpha: float = data.name_outline_color.a * _alpha
	if not is_equal_approx(outline_modulate.a, outline_alpha):
		outline_modulate.a = outline_alpha


## Story 053: the name shown (RemotePlayer sets it); the text is the name, then the status line if there is one.
func set_display_name(display_name: String) -> void:
	_display_name = display_name
	_compose()


## Story 053 (D4): a second line under the name (LifeSync: "DOWN 0:24" while the teammate is down); "" removes it.
func set_status(status_text: String) -> void:
	if status_text == _status:
		return
	_status = status_text
	_compose()


## Story 053: the status line now ("" when none).
func get_status() -> String:
	return _status


func _compose() -> void:
	text = _display_name if _status.is_empty() else "%s\n%s" % [_display_name, _status]


## True when the last wall check found a wall between the camera and the head.
func is_occluded() -> bool:
	return _occluded


## The name's alpha now (1 = in the open, PlayerBodyData.name_occluded_alpha behind a wall, between while fading).
func get_alpha() -> float:
	return _alpha


## The name's size now, times its close-range size.
func get_size_scale() -> float:
	return _scale


func _is_blocked(camera: Camera3D) -> bool:
	var world: World3D = get_world_3d()
	if world == null:
		return false
	if _exclude_stale():
		_rebuild_exclude()
	# The head: the name sits name_offset metres above it (the parent is not scaled).
	_query.from = camera.global_position
	_query.to = global_position - Vector3(0.0, data.name_offset, 0.0)
	return not world.direct_space_state.intersect_ray(_query).is_empty()


# The cached local player bodies are gone (or none were found yet).
func _exclude_stale() -> bool:
	if _exclude_ids.is_empty():
		return true
	for id: int in _exclude_ids:
		if not is_instance_id_valid(id):
			return true
	return false


func _rebuild_exclude() -> void:
	_exclude_ids.clear()
	var rids: Array[RID] = []
	for node: Node in get_tree().get_nodes_in_group(&"player"):
		var body: CollisionObject3D = node as CollisionObject3D
		if body != null:
			rids.append(body.get_rid())
			_exclude_ids.append(body.get_instance_id())
	_query.exclude = rids
