class_name ScreenBlood
extends CanvasLayer
## Screen blood: when an enemy is hit or killed close to the camera, a few blood splats appear on the screen,
## gathered toward the side the blood came from and never over the crosshair. Port of Unity ScreenBlood.
## Display only: listens to ImpactEffects.blood_sprayed and never changes game state.
##
## AREA: the splats live in a rect covering the world view above the HUD bar (like HeartRateScreen), so none
## lands on the bar and the clear circle is centred on the crosshair.
## LAYER: data.layer (2): above the world, viewmodel and ability look, below the HUD and crosshair (3).
## POOL: data.pool_size TextureRects built once and used as a ring, oldest first; a new splat takes the next free
## slot, or the oldest when all are in use. All splats live the same time, so they also expire oldest first.
## PLACEMENT: count from ScreenBloodData.splat_count_for (distance, kill). Each splat goes in the edge strip of the
## side the point projects to (alternating within side_tolerance_px of the centre). The seeded generator draws
## size, rotation, x and y for every splat, even a rejected one, so placement is reproducible. A splat whose
## bounding circle would reach the clear circle is pushed outward along its row; one that cannot fit is skipped.
## Sizes are reference pixels scaled by view height / reference_height.

## Half the diagonal of a unit square: the radius of the circle around a square of side 1 turned any way.
const HALF_DIAGONAL: float = 0.70710678

@export var data: ScreenBloodData
## Its ImpactEffects (built at runtime) emits blood_sprayed.
@export var gun_feel: GunFeel
## Player camera the blood point is projected through.
@export var camera: Camera3D
## Gives the bar height ratio so the splats cover exactly the world view.
@export var hud: Hud

var _area: Control
var _splats: Array[TextureRect] = []
var _spawn_times: PackedFloat64Array = []
var _head: int = 0
var _count: int = 0
var _time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_centre_side_is_right: bool = false
var _ready_ok: bool = false


func _ready() -> void:
	if data == null:
		push_error("ScreenBlood needs data.")
		set_process(false)
		return
	var errors: PackedStringArray = data.validate()
	for message: String in errors:
		push_error("ScreenBloodData: %s" % message)
	if not errors.is_empty():
		set_process(false)
		return
	layer = data.layer
	_rng.seed = data.scatter_seed
	_build_pool()
	_ready_ok = true
	_connect_effects.call_deferred()


## Splats currently on screen (holding or fading).
func get_active_count() -> int:
	return _count


## The splat nodes currently on screen, oldest first (for probes).
func get_active_splats() -> Array[TextureRect]:
	var result: Array[TextureRect] = []
	for i: int in _count:
		result.append(_splats[(_head + i) % _splats.size()])
	return result


## The rect the splats are placed in (the world view above the HUD bar).
func get_area_rect() -> Rect2:
	return _area.get_global_rect() if _area != null else Rect2()


func _connect_effects() -> void:
	var effects: ImpactEffects = gun_feel.get_impact_effects() if gun_feel != null else null
	if effects == null:
		push_error("ScreenBlood: no ImpactEffects found on gun_feel, so no blood reaches the screen.")
		return
	effects.blood_sprayed.connect(on_blood_sprayed)


func _build_pool() -> void:
	_area = Control.new()
	_area.name = "BloodArea"
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	if hud != null and hud.data != null:
		_area.anchor_bottom = 1.0 - hud.get_bar_height_ratio()
	else:
		push_warning("ScreenBlood: hud not set, splats may cover the HUD bar.")
	_area.offset_bottom = 0.0
	add_child(_area)
	var textures: Array[Texture2D] = []
	for texture: Texture2D in data.splat_textures:
		textures.append(ImpactEffects.make_alpha_texture(texture))
	# The alpha is fixed per splat (opacity times colour alpha); the fade only changes modulate alpha.
	var tint: Color = data.splat_color
	tint.a *= data.opacity
	for i: int in data.pool_size:
		var splat: TextureRect = TextureRect.new()
		splat.name = "Splat%d" % i
		splat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		splat.texture = textures[i % textures.size()]
		splat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		splat.stretch_mode = TextureRect.STRETCH_SCALE
		splat.self_modulate = tint
		splat.visible = false
		_area.add_child(splat)
		_splats.append(splat)
		_spawn_times.append(0.0)


# Splats expire oldest first, so only the front of the ring can be fading or finished.
func _process(delta: float) -> void:
	_time += delta
	var length: int = _splats.size()
	while _count > 0:
		var fade_age: float = _time - _spawn_times[_head] - data.lifetime
		if fade_age < 0.0:
			break
		if fade_age >= data.fade_time:
			_splats[_head].visible = false
			_head = (_head + 1) % length
			_count -= 1
			continue
		break
	for i: int in _count:
		var slot: int = (_head + i) % length
		var fade_age: float = _time - _spawn_times[slot] - data.lifetime
		if fade_age < 0.0:
			break
		_splats[slot].modulate.a = 1.0 - fade_age / data.fade_time


## Signal receiver for ImpactEffects.blood_sprayed: puts splats on the screen for a spray close to the camera.
func on_blood_sprayed(point: Vector3, killed: bool) -> void:
	if not _ready_ok or not data.enabled or camera == null:
		return
	var size: Vector2 = _area.size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var to_point: Vector3 = point - camera.global_position
	if (-camera.global_basis.z).dot(to_point) <= 0.0:
		return  # beside or behind the camera
	var count: int = data.splat_count_for(to_point.length(), killed)
	if count == 0:
		return
	var scale: float = size.y / data.reference_height
	var view_width: float = camera.get_viewport().get_visible_rect().size.x
	var offset_from_centre: float = (camera.unproject_position(point).x / maxf(view_width, 1.0) - 0.5) * size.x
	var right: bool
	if absf(offset_from_centre) <= data.side_tolerance_px * scale:
		_next_centre_side_is_right = not _next_centre_side_is_right
		right = _next_centre_side_is_right
	else:
		right = offset_from_centre > 0.0
	for n: int in count:
		_place_splat(size, scale, right)


# Draws the four random numbers first so the generator advances the same way whether or not the splat is kept.
func _place_splat(area: Vector2, scale: float, right: bool) -> void:
	var side: float = lerpf(data.size_min, data.size_max, _rng.randf()) * scale
	var rotation_degrees: float = _rng.randf() * 360.0
	var band_width: float = data.side_band * area.x
	var x: float = (area.x - band_width if right else 0.0) + _rng.randf() * band_width
	var y: float = _rng.randf() * area.y
	var centre: Vector2 = area * 0.5
	var clear: float = data.clear_radius * scale + side * HALF_DIAGONAL
	var dx: float = x - centre.x
	var dy: float = y - centre.y
	if dx * dx + dy * dy < clear * clear:
		# Slide outward along the row until the circles just touch.
		var reach: float = sqrt(clear * clear - dy * dy)
		x = centre.x + (reach if right else -reach)
		if x < 0.0 or x > area.x:
			return
	var slot: int
	if _count < _splats.size():
		slot = (_head + _count) % _splats.size()
		_count += 1
	else:
		slot = _head  # all in use: the oldest is reused and becomes the newest
		_head = (_head + 1) % _splats.size()
	var splat: TextureRect = _splats[slot]
	splat.size = Vector2(side, side)
	splat.position = Vector2(x - side * 0.5, y - side * 0.5)
	splat.pivot_offset = Vector2(side * 0.5, side * 0.5)
	splat.rotation_degrees = rotation_degrees
	splat.modulate.a = 1.0
	splat.visible = true
	_spawn_times[slot] = _time
