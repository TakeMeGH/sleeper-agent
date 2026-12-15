class_name TimeZoneLook
extends Node3D
## Story 037: the look of one slow-motion zone (brief feature 39; Abdul's cue, 2026-12-12: a clear glowing edge on the
## sphere and a tint inside, no ring on the floor). Presentation only: it shows what TimeZones says. The authority
## spawns it at the zone's centre, calls configure() and play_place_pulse(), and frees it when the zone ends.
## The sphere's material sits on the one MeshInstance3D `sphere`; this placeholder uses an unshaded transparent
## StandardMaterial3D, and the real edge-and-tint shader replaces it (a ShaderMaterial gets the uniforms
## `viewer_inside` (bool), `edge_color` and `inside_color` (Color) and `pulse` (float, 0..1)).
## Whether the viewer is inside is decided here from the current camera: presentation may depend on the camera,
## the authority may not. All values: TimeZoneLookData (assets/data/player/time_zone_look.tres).

@export var data: TimeZoneLookData
## The sphere mesh (radius 1; scaled to the zone's radius).
@export var sphere: MeshInstance3D
## Plays data.place_sound when the zone is placed.
@export var place_voice: AudioStreamPlayer3D

var _radius: float = 1.0
var _duration: float = 0.0
var _viewer_inside: bool = false
var _has_viewer_state: bool = false
var _pulse: float = 1.0
var _pulse_tween: Tween
var _material: Material


func _init() -> void:
	# Presentation on normal time: the place sound is never re-pitched by the zone it shows.
	add_to_group(TimeZones.EXEMPT_GROUP)


func _ready() -> void:
	if sphere != null:
		_material = sphere.get_surface_override_material(0)
		if _material != null:
			_material = _material.duplicate()
			# Duplicate the whole next_pass chain too, or every instance would share (and fight over) the near skin.
			var link: Material = _material
			while link != null:
				if link.next_pass != null:
					link.next_pass = link.next_pass.duplicate()
				link = link.next_pass
			sphere.set_surface_override_material(0, _material)
	_apply_colors()
	_apply_scale()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera != null:
		set_viewer_inside(camera.global_position.distance_to(global_position) <= _radius)


## Sizes the sphere to the zone's radius (metres); duration is the zone's real seconds (kept for the look's own use).
func configure(radius: float, duration: float) -> void:
	_radius = maxf(radius, 0.01)
	_duration = maxf(duration, 0.0)
	_apply_scale()


## Shows the look as seen from inside (tint) or from outside (the bubble). Called every frame from the camera.
func set_viewer_inside(inside: bool) -> void:
	if _has_viewer_state and inside == _viewer_inside:
		return
	_has_viewer_state = true
	_viewer_inside = inside
	_apply_colors()


## The placing pulse: the sphere grows from data.pulse_start_fraction of the radius to all of it over
## data.pulse_seconds, and the place sound plays.
func play_place_pulse() -> void:
	if data == null:
		return
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse = 0.0
	_apply_scale()
	_pulse_tween = create_tween()
	_pulse_tween.tween_method(_set_pulse, 0.0, 1.0, maxf(data.pulse_seconds, 0.01)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if place_voice != null and data.place_sound != null:
		place_voice.stream = data.place_sound
		place_voice.volume_db = data.place_sound_volume_db
		place_voice.unit_size = data.place_sound_unit_size
		place_voice.play()


## Radius the look was configured with (metres).
func get_radius() -> float:
	return _radius


## Seconds the zone lasts (as configured).
func get_duration() -> float:
	return _duration


## True when the current camera was inside the sphere at the last check.
func is_viewer_inside() -> bool:
	return _viewer_inside


## Pulse progress 0..1 (1 = the sphere at its full radius).
func get_pulse() -> float:
	return _pulse


func _set_pulse(value: float) -> void:
	_pulse = value
	_apply_scale()


func _apply_scale() -> void:
	if sphere == null:
		return
	var start: float = data.pulse_start_fraction if data != null else 1.0
	sphere.scale = Vector3.ONE * _radius * lerpf(start, 1.0, _pulse)
	for shader_material: ShaderMaterial in _shader_passes():
		shader_material.set_shader_parameter(&"pulse", _pulse)


## Every ShaderMaterial in the sphere material's pass chain (the far wall, then the near skin).
func _shader_passes() -> Array[ShaderMaterial]:
	var passes: Array[ShaderMaterial] = []
	var link: Material = _material
	while link != null:
		if link is ShaderMaterial:
			passes.append(link as ShaderMaterial)
		link = link.next_pass
	return passes


func _apply_colors() -> void:
	if data == null or _material == null:
		return
	if _material is StandardMaterial3D:
		(_material as StandardMaterial3D).albedo_color = data.inside_color if _viewer_inside else data.outside_color
	for shader_material: ShaderMaterial in _shader_passes():
		shader_material.set_shader_parameter(&"viewer_inside", _viewer_inside)
		shader_material.set_shader_parameter(&"edge_color", data.outside_color)
		shader_material.set_shader_parameter(&"inside_color", data.inside_color)
		shader_material.set_shader_parameter(&"rim_power", data.rim_power)
		shader_material.set_shader_parameter(&"edge_brightness", data.edge_brightness)
		shader_material.set_shader_parameter(&"wall_base", data.wall_base)
		shader_material.set_shader_parameter(&"far_wall_share", data.far_wall_share)
		shader_material.set_shader_parameter(&"pattern_strength", data.pattern_strength)
		shader_material.set_shader_parameter(&"band_speed", data.band_speed)
		shader_material.set_shader_parameter(&"band_density", data.band_density)
		shader_material.set_shader_parameter(&"pulse_brightness", data.pulse_brightness)
		shader_material.set_shader_parameter(&"pulse_width", data.pulse_width)
