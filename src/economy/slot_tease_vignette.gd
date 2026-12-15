class_name SlotTeaseVignette
extends CanvasLayer
## The light screen vignette of the slot machine's tease (story 031). Its own small overlay, owned by the machine's
## SlotCues: a full-rect ColorRect with a radial shader whose opacity follows SlotCues.get_tease_strength(). It sits
## on a canvas layer below story 014's heart-rate vignette and gives way to it: its opacity is scaled down to nothing
## as the heart vignette's intensity (HeartRateScreen.get_vignette_intensity, no second heart source) rises. Every
## value is in SlotCuesData. Only processes while the tease runs.

var _d: SlotCuesData
var _cues: SlotCues
var _rect: ColorRect
var _material: ShaderMaterial
var _heart_screen: HeartRateScreen
var _hud: Hud
var _level: float = 0.0


## Builds the rect once and listens to the cues' tease_changed.
func setup(cues: SlotCues, data: SlotCuesData) -> void:
	_cues = cues
	_d = data
	layer = _d.tease_vignette_layer
	_material = ShaderMaterial.new()
	_material.shader = _d.tease_vignette_shader
	_material.set_shader_parameter(&"vignette_color", Vector3(_d.tease_vignette_color.r, _d.tease_vignette_color.g, _d.tease_vignette_color.b))
	_material.set_shader_parameter(&"inner_radius", _d.tease_vignette_inner_radius)
	_material.set_shader_parameter(&"outer_radius", _d.tease_vignette_outer_radius)
	_material.set_shader_parameter(&"intensity", 0.0)
	_rect = ColorRect.new()
	_rect.name = "TeaseVignetteRect"
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)
	_cues.tease_changed.connect(_on_tease_changed)
	set_process(false)
	_bind_and_prewarm.call_deferred()


## The opacity (0-1, before the colour's alpha and the peak) the vignette should have for a tease strength and the
## heart-rate vignette's intensity: the strength above the threshold, scaled down to 0 as the heart vignette grows.
static func level_for(data: SlotCuesData, tease_strength: float, heart_intensity: float) -> float:
	var span: float = maxf(1.0 - data.tease_vignette_threshold, 0.001)
	var tease: float = clampf((tease_strength - data.tease_vignette_threshold) / span, 0.0, 1.0)
	var gap: float = maxf(data.tease_vignette_heart_fade_end - data.tease_vignette_heart_fade_start, 0.001)
	var heart_gone: float = clampf((heart_intensity - data.tease_vignette_heart_fade_start) / gap, 0.0, 1.0)
	return tease * (1.0 - heart_gone)


## The opacity shown now (0 when hidden).
func get_level() -> float:
	return _level


func _process(_delta: float) -> void:
	_apply()


func _on_tease_changed(active: bool) -> void:
	if active:
		_place()
		set_process(true)
	else:
		set_process(false)
		_level = 0.0
		_rect.visible = false


func _apply() -> void:
	var heart_intensity: float = 0.0
	if _heart_screen != null and is_instance_valid(_heart_screen):
		heart_intensity = _heart_screen.get_vignette_intensity()
	_level = level_for(_d, _cues.get_tease_strength(), heart_intensity)
	_rect.visible = _level > 0.0
	_material.set_shader_parameter(&"intensity", _level * _d.tease_vignette_max_alpha * _d.tease_vignette_color.a)


## Looks the heart-rate screen and the HUD up once (deferred from setup), then draws the rect once at intensity 0 so
## the shader is compiled before the first tease.
func _bind_and_prewarm() -> void:
	if not is_inside_tree():
		return
	var screens: Array[Node] = get_tree().root.find_children("*", "HeartRateScreen", true, false)
	_heart_screen = screens[0] as HeartRateScreen if not screens.is_empty() else null
	var huds: Array[Node] = get_tree().root.find_children("*", "Hud", true, false)
	_hud = huds[0] as Hud if not huds.is_empty() else null
	_place()
	_rect.visible = true
	await get_tree().process_frame
	if is_inside_tree() and _cues.get_tease_strength() <= 0.0:
		_rect.visible = false


## Keeps the rect above the HUD bar.
func _place() -> void:
	if _hud != null and is_instance_valid(_hud) and _hud.data != null:
		_rect.anchor_bottom = 1.0 - _hud.get_bar_height_ratio()
	else:
		_rect.anchor_bottom = 1.0
	_rect.offset_bottom = 0.0
