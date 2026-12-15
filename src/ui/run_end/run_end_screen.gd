class_name RunEndScreen
extends CanvasLayer
## Results screen shown over the frozen game when the run ends: how it ended, time survived, wave, kills,
## session best, and a PLAY AGAIN button (or the `restart_run` action). Runs in PROCESS_MODE_ALWAYS so it
## works while the tree is paused.
##
## Online (story 053): set_team_results() before the shared run end turns the same panel into the team results: the
## online title, time and wave as solo, then RunEndTeamPanel (one row per player, the host's Restart and Menu or a
## client's "Waiting for the host" and Leave). Those choices only emit restart_chosen, menu_chosen and leave_chosen;
## the session acts on them, the screen never reloads online. Solo never calls it, so nothing above changes.

## Group the screen joins, so online code can find it.
const GROUP: StringName = &"run_end_screen"

## Emitted the moment the run ends, before the optional delay (story 018 plays its collapse/fade sequence
## between this and `results_shown`; raise `RunEndData.show_delay_seconds` to make room for it).
signal run_end_requested(reason: StringName)
## Emitted when the screen becomes visible and the tree is paused.
signal results_shown(reason: StringName)
## Emitted just before the run scene reloads.
signal restart_started
## Online (story 053): the host chose Restart on the team results (after the restart input guard).
signal restart_chosen
## Online: the host chose Menu on the team results (after the guard).
signal menu_chosen
## Online: a client chose Leave on the team results (after the guard).
signal leave_chosen

@export var data: RunEndData
@export var run_state: RunState
## Optional fade layer (story 018): a restart fades fully to black before the scene reloads.
@export var screen_fade: ScreenFade
## False when RunFlow (story 018) shows the results at the end of the death sequence instead.
@export var show_on_run_end: bool = true
## Online (story 053): the team results, instanced into the panel by set_team_results().
@export var team_panel_scene: PackedScene

var _shown: bool = false
var _restarting: bool = false
var _shown_at_msec: int = 0
## Process frame in which show_results() ran: restart input of that same frame is ignored, so the
## Enter or click that skipped the death tip can never also restart, whatever the node order.
var _shown_frame: int = -1
var _scale: float = 1.0
var _panel: PanelContainer
var _reason_label: Label
var _time_value: Label
var _wave_value: Label
var _kills_value: Label
var _points_value: Label
var _best_label: Label
var _new_best_label: Label
var _button: Button
var _box: VBoxContainer
var _title_label: Label
## What the team results hide: the reason line, kills, points, session best, NEW BEST, PLAY AGAIN and its prompt.
var _solo_only: Array[Control] = []
## Online: the team results in the panel (null in solo).
var _team_panel: RunEndTeamPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group(GROUP)
	if data == null or run_state == null:
		push_error("RunEndScreen needs data and run_state assigned.")
		return
	layer = data.layer
	_build_ui()
	run_state.run_ended.connect(_on_run_ended)


func _input(event: InputEvent) -> void:
	# Online the team results' buttons take the choice (the focused one answers Enter / A); the key never reloads.
	if _shown and _team_panel == null and event.is_action_pressed(&"restart_run") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _guard_passed():
			restart_run()


## Online (story 053): shows the team results when the run ends, instead of this machine's own. [param rows] has
## one entry per player: {peer_id: int, name: String, color: Color, kills: int, points: int, reason: StringName,
## bled_out: bool, is_local: bool}. The host ([param local_is_host]) gets Restart and Menu, a client "Waiting for the
## host" and Leave. Call it before RunState ends the run; calling it again refills the rows.
func set_team_results(rows: Array[Dictionary], local_is_host: bool) -> void:
	if _box == null:
		return
	if _team_panel == null:
		_team_panel = team_panel_scene.instantiate() as RunEndTeamPanel
		_box.add_child(_team_panel)
		_team_panel.restart_pressed.connect(_on_team_pressed.bind(restart_chosen))
		_team_panel.menu_pressed.connect(_on_team_pressed.bind(menu_chosen))
		_team_panel.leave_pressed.connect(_on_team_pressed.bind(leave_chosen))
	_title_label.text = data.online_title
	for node: Control in _solo_only:
		node.visible = false
	_team_panel.show_results(data, rows, local_is_host)


## True while the results screen is visible.
func is_shown() -> bool:
	return _shown


## Starts a fresh run now: time scale 1, unpause, reload the run scene (the player recaptures the mouse).
## Probes call this directly; the button and the `restart_run` action go through the input guard first.
func restart_run() -> void:
	if _restarting:
		return
	_restarting = true
	restart_started.emit()
	if screen_fade != null:
		await screen_fade.fade_to_black(screen_fade.data.restart_fade_out_seconds)
		if not is_inside_tree():
			return
	WorldTimeScale.set_scale(1.0, &"run_end_screen")
	get_tree().paused = false
	get_tree().reload_current_scene()


## Shows the results now (normally called from the run-end signal).
func show_results() -> void:
	if _shown:
		return
	_fill()
	_fit_panel()
	_shown = true
	_shown_at_msec = Time.get_ticks_msec()
	_shown_frame = Engine.get_process_frames()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _team_panel != null:
		_team_panel.focus_first_choice()
	results_shown.emit(run_state.get_end_reason())


## Safety net: shrinks the panel (never enlarges) so it stays inside 90% of the viewport.
func _fit_panel() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var need: Vector2 = _panel.get_combined_minimum_size()
	var fit: float = minf(1.0, minf(view.x * 0.9 / need.x, view.y * 0.9 / need.y))
	_panel.pivot_offset = need * 0.5
	_panel.scale = Vector2(fit, fit)


func _on_run_ended(reason: StringName) -> void:
	run_end_requested.emit(reason)
	if not show_on_run_end:
		return
	if data.show_delay_seconds > 0.0:
		# process_always = true, ignore_time_scale = true: real seconds, not game time.
		await get_tree().create_timer(data.show_delay_seconds, true, false, true).timeout
		if not is_inside_tree():
			return
	show_results()


func _guard_passed() -> bool:
	if Engine.get_process_frames() == _shown_frame:
		return false
	return float(Time.get_ticks_msec() - _shown_at_msec) / 1000.0 >= data.restart_input_guard


func _on_button_pressed() -> void:
	if _guard_passed():
		restart_run()


func _on_team_pressed(chosen: Signal) -> void:
	if _guard_passed():
		chosen.emit()


func _fill() -> void:
	var reason: StringName = run_state.get_end_reason()
	_reason_label.text = data.reason_heart_attack if reason == HeartRate.REASON_HEART_ATTACK else data.reason_passed_out
	_time_value.text = format_time(run_state.get_time_survived())
	_wave_value.text = str(run_state.get_wave())
	_kills_value.text = str(run_state.get_kills())
	_points_value.text = str(run_state.get_points_earned())
	var best: Dictionary = run_state.get_session_best()
	_best_label.text = "%s: %s" % [data.best_label, data.best_line.format({
		"time": format_time(float(best.get("time", 0.0))),
		"wave": int(best.get("wave", 0)),
		"kills": int(best.get("kills", 0)),
	})]
	_new_best_label.visible = run_state.was_new_best() and _team_panel == null


## Formats seconds as m:ss.
static func format_time(seconds: float) -> String:
	var whole: int = int(seconds)
	return "%d:%02d" % [floori(seconds / 60.0), whole % 60]


func _build_ui() -> void:
	_scale = get_viewport().get_visible_rect().size.y / data.reference_height
	var overlay: ColorRect = ColorRect.new()
	overlay.color = data.overlay_color
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(_s(data.panel_width), 0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = data.panel_color
	style.border_color = data.panel_border_color
	style.set_border_width_all(_s(data.panel_border_width))
	style.set_corner_radius_all(_s(data.panel_corner_radius))
	style.set_content_margin_all(_s(data.panel_padding))
	_panel.add_theme_stylebox_override(&"panel", style)
	center.add_child(_panel)
	# A container resets its child's scale each time it lays out (also after a resize), so the fit is applied
	# again after every layout (story 024's fourth stat made the panel taller than 90% of a 720p view).
	center.sort_children.connect(_fit_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", _s(data.row_spacing))
	_panel.add_child(box)
	_box = box

	_title_label = _make_label(data.title, _s(data.title_font_size), data.title_color)
	box.add_child(_title_label)
	_reason_label = _make_label("", _s(data.reason_font_size), data.reason_color)
	box.add_child(_reason_label)
	box.add_child(_spacer(_s(data.section_spacing) - _s(data.row_spacing)))
	_time_value = _add_stat(box, data.time_label)
	_wave_value = _add_stat(box, data.wave_label)
	_kills_value = _add_stat(box, data.kills_label, true)
	_points_value = _add_stat(box, data.points_label, true)
	box.add_child(_spacer(_s(data.section_spacing) - _s(data.row_spacing)))
	_best_label = _make_label("", _s(data.best_font_size), data.best_color)
	box.add_child(_best_label)
	_new_best_label = _make_label(data.new_best_text, _s(data.new_best_font_size), data.new_best_color)
	box.add_child(_new_best_label)
	var button_gap: Control = _spacer(_s(data.section_spacing) - _s(data.row_spacing))
	box.add_child(button_gap)

	_button = Button.new()
	_button.text = data.restart_button
	_button.custom_minimum_size = Vector2(_s(data.button_width), _s(data.button_height))
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.add_theme_font_size_override(&"font_size", _s(data.button_font_size))
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		_button.add_theme_color_override(color_name, data.button_text_color)
	_button.add_theme_stylebox_override(&"normal", _button_style(data.button_color, data.button_border_color))
	_button.add_theme_stylebox_override(&"hover", _button_style(data.button_highlight_color, data.button_border_color))
	_button.add_theme_stylebox_override(&"pressed", _button_style(data.button_border_color, data.button_border_color))
	_button.add_theme_stylebox_override(&"focus", _button_style(data.button_highlight_color, data.button_focus_border_color, false))
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect(_on_button_pressed)
	box.add_child(_button)
	var prompt: Label = _make_label(data.restart_prompt, _s(data.prompt_font_size), data.prompt_color)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(prompt)
	_solo_only.append_array([_reason_label, _best_label, _new_best_label, button_gap, _button, prompt])


## Scales a reference-canvas size (Unity 1080p) to the current viewport height.
func _s(value: int) -> int:
	return maxi(roundi(float(value) * _scale), 1)


## Adds a caption and its value line; [param solo_only]: the team results hide both.
func _add_stat(box: VBoxContainer, label_text: String, solo_only: bool = false) -> Label:
	var caption: Label = _make_label(label_text, _s(data.label_font_size), data.label_color)
	box.add_child(caption)
	var value: Label = _make_label("", _s(data.value_font_size), data.value_color)
	box.add_child(value)
	if solo_only:
		_solo_only.append_array([caption, value])
	return value


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _spacer(height: int) -> Control:
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, maxi(height, 0))
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _button_style(fill: Color, border: Color, filled: bool = true) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.draw_center = filled
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(_s(data.button_border_width))
	style.set_corner_radius_all(_s(data.panel_corner_radius))
	return style
