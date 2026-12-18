class_name RunEndScreen
extends CanvasLayer
## Results screen shown when the run ends: how it ended, time survived, wave, kills, points, the session best, then
## Play again (or the `restart_run` action) and Main menu. Runs in PROCESS_MODE_ALWAYS so it works while the tree is
## paused. Layout and look are in run_end_screen.tscn (menu_theme.tres); texts and timing in run_end.tres.
##
## Online (story 053): set_team_results() before the shared run end turns the same screen into the team results: the
## online title, time and wave as solo, then RunEndTeamPanel in TeamSlot (one row per player, the host's Restart and
## Menu or a client's "Waiting for the host" and Leave). Those choices only emit restart_chosen, menu_chosen and
## leave_chosen; the session acts on them, the screen never reloads online. Solo never calls it.

## Group the screen joins, so online code can find it.
const GROUP: StringName = &"run_end_screen"

## Emitted the moment the run ends, before the optional delay (story 018 plays its collapse/fade sequence
## between this and `results_shown`; raise `RunEndData.show_delay_seconds` to make room for it).
signal run_end_requested(reason: StringName)
## Emitted when the screen becomes visible and the tree is paused.
signal results_shown(reason: StringName)
## Emitted just before the run scene reloads.
signal restart_started
## Solo: Main menu was chosen (after the input guard), just before the fade and the change to the title screen.
signal menu_started
## Online (story 053): the host chose Restart on the team results (after the restart input guard).
signal restart_chosen
## Online: the host chose Menu on the team results (after the guard).
signal menu_chosen
## Online: a client chose Leave on the team results (after the guard).
signal leave_chosen

@export var data: RunEndData
@export var run_state: RunState
## Optional fade layer (story 018): a restart or Main menu fades fully to black first.
@export var screen_fade: ScreenFade
## False when RunFlow (story 018) shows the results at the end of the death sequence instead.
@export var show_on_run_end: bool = true
## Online (story 053): the team results, instanced into TeamSlot by set_team_results().
@export var team_panel_scene: PackedScene
## The Session autoload, for Main menu. Fetched by path in _ready when not set.
var session: SessionService

@onready var _root: Control = %Root
@onready var _reason_label: Label = %ReasonLabel
@onready var _title_label: Label = %TitleLabel
@onready var _time_value: Label = %TimeValue
@onready var _wave_value: Label = %WaveValue
@onready var _kills_value: Label = %KillsValue
@onready var _points_value: Label = %PointsValue
@onready var _best_label: Label = %BestLabel
@onready var _new_best_label: Label = %NewBestLabel
@onready var _team_slot: Control = %TeamSlot
@onready var _play_again_button: Button = %PlayAgainButton
@onready var _menu_button: Button = %MenuButton
## What the team results hide: the reason line, kills, points, the session best and the solo choices.
@onready var _solo_only: Array[Control] = [%ReasonLabel as Control, %KillsStat as Control,
	%PointsStat as Control, %BestRow as Control, %ChoicesGap as Control, %Choices as Control]

var _shown: bool = false
## Restart or Main menu has begun: the choices no longer answer.
var _restarting: bool = false
var _shown_at_msec: int = 0
## Process frame in which show_results() ran: restart input of that same frame is ignored, so the
## Enter or click that skipped the death tip can never also restart, whatever the node order.
var _shown_frame: int = -1
## Online: the team results in TeamSlot (null in solo).
var _team_panel: RunEndTeamPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	add_to_group(GROUP)
	if data == null or run_state == null:
		push_error("RunEndScreen needs data and run_state assigned.")
		return
	layer = data.layer
	if session == null:
		session = get_node_or_null(^"/root/Session") as SessionService
	_title_label.text = data.title
	(%TimeCaption as Label).text = data.time_label
	(%WaveCaption as Label).text = data.wave_label
	(%KillsCaption as Label).text = data.kills_label
	(%PointsCaption as Label).text = data.points_label
	_new_best_label.text = data.new_best_text
	_play_again_button.text = data.restart_button
	_menu_button.text = data.menu_button
	_play_again_button.pressed.connect(_on_play_again_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	run_state.run_ended.connect(_on_run_ended)


func _input(event: InputEvent) -> void:
	# Online the team results' buttons take the choice (the focused one answers Enter / A); the key never reloads.
	if not _shown or _team_panel != null or not event.is_action_pressed(&"restart_run") or event.is_echo():
		return
	# Enter / A on another focused choice (Main menu) presses that one through the GUI instead.
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner != null and focus_owner != _play_again_button and _root.is_ancestor_of(focus_owner):
		return
	get_viewport().set_input_as_handled()
	if _guard_passed():
		restart_run()


## Online (story 053): shows the team results when the run ends, instead of this machine's own. [param rows] has
## one entry per player: {peer_id: int, name: String, color: Color, kills: int, points: int, reason: StringName,
## bled_out: bool, is_local: bool}. The host ([param local_is_host]) gets Restart and Menu, a client "Waiting for the
## host" and Leave. Call it before RunState ends the run; calling it again refills the rows.
func set_team_results(rows: Array[Dictionary], local_is_host: bool) -> void:
	if _team_slot == null or data == null:
		return
	if _team_panel == null:
		_team_panel = team_panel_scene.instantiate() as RunEndTeamPanel
		_team_slot.add_child(_team_panel)
		_team_panel.restart_pressed.connect(_on_team_pressed.bind(restart_chosen))
		_team_panel.menu_pressed.connect(_on_team_pressed.bind(menu_chosen))
		_team_panel.leave_pressed.connect(_on_team_pressed.bind(leave_chosen))
	_title_label.text = data.online_title
	for node: Control in _solo_only:
		node.visible = false
	_team_slot.visible = true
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


## Solo: fades to black, then goes back to the title screen (Session.return_to_menu unpauses and resets the time
## scale). The Main menu button goes through the input guard first.
func go_to_menu() -> void:
	if _restarting:
		return
	_restarting = true
	menu_started.emit()
	if screen_fade != null:
		await screen_fade.fade_to_black(screen_fade.data.restart_fade_out_seconds)
		if not is_inside_tree():
			return
	WorldTimeScale.set_scale(1.0, &"run_end_screen")
	if session != null:
		session.return_to_menu()
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene", "") as String)


## Shows the results now (normally called from the run-end signal).
func show_results() -> void:
	if _shown:
		return
	_fill()
	_shown = true
	_shown_at_msec = Time.get_ticks_msec()
	_shown_frame = Engine.get_process_frames()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _team_panel != null:
		_team_panel.focus_first_choice()
	else:
		_play_again_button.grab_focus()
	results_shown.emit(run_state.get_end_reason())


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


func _on_play_again_pressed() -> void:
	if _guard_passed():
		restart_run()


func _on_menu_pressed() -> void:
	if _guard_passed():
		go_to_menu()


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
	_best_label.text = "%s   %s" % [data.best_label, data.best_line.format({
		"time": format_time(float(best.get("time", 0.0))),
		"wave": int(best.get("wave", 0)),
		"kills": int(best.get("kills", 0)),
	})]
	_new_best_label.visible = run_state.was_new_best() and _team_panel == null


## Formats seconds as m:ss.
static func format_time(seconds: float) -> String:
	var whole: int = int(seconds)
	return "%d:%02d" % [floori(seconds / 60.0), whole % 60]
