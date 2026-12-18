class_name PauseMenu
extends CanvasLayer
## Solo pause menu. Esc (PauseMenuData.toggle_action, key repeats ignored) pauses the run and opens it; Esc again or
## Resume closes it. Restart fades to black and reloads the run; Main menu fades and goes back to the title screen
## (Session.return_to_menu); Quit to desktop quits (hidden on the web build).
##
## It also opens by itself when the game window loses focus, and on the web build when the browser releases the
## captured mouse (the browser takes Esc for that). It never opens online (CoopMenu is the Esc menu there, and nothing
## pauses), after the run has ended, or while something else holds the tree paused (the upgrade cards, the results).
##
## Esc is read in _input and marked handled, so PlayerController never sees it when the menu opens or closes. Layout
## and look are in pause_menu.tscn; texts and behaviour in pause_menu.tres.

## The menu opened: the tree is paused and the mouse is free.
signal opened
## The menu closed (Resume or Esc); the run goes on.
signal closed

## Group the menu joins (probes find it here).
const GROUP: StringName = &"pause_menu"

## Texts, the toggle action and the auto-pause switches.
@export var data: PauseMenuData
## The run, for the run line and to know when it has ended.
@export var run_state: RunState
## Optional: Restart and Main menu fade to black on it first.
@export var screen_fade: ScreenFade
## The Session autoload. Fetched by path in _ready when not set.
var session: SessionService

@onready var _root: Control = %Root
@onready var _title: Label = %Title
@onready var _run_line: Label = %RunLine
@onready var _resume_button: Button = %ResumeButton
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %MenuButton
@onready var _quit_button: Button = %QuitButton

var _open: bool = false
## Restart, Main menu or Quit was chosen: the menu no longer closes.
var _leaving: bool = false
## Web: the mouse was captured on the last frame (a release while the run goes on opens the menu).
var _was_captured: bool = false


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if data == null:
		push_error("PauseMenu needs data assigned.")
		return
	layer = data.layer
	if session == null:
		session = get_node_or_null(^"/root/Session") as SessionService
	_title.text = data.title
	_resume_button.text = data.resume_text
	_restart_button.text = data.restart_text
	_menu_button.text = data.menu_text
	_quit_button.text = data.quit_text
	_quit_button.visible = not OS.has_feature("web")
	_resume_button.pressed.connect(close)
	_restart_button.pressed.connect(choose_restart)
	_menu_button.pressed.connect(choose_menu)
	_quit_button.pressed.connect(choose_quit)


## True while the menu is open.
func is_open() -> bool:
	return _open


## True when the menu may open now: solo, the run still on, nothing else holding the tree paused, not leaving.
func can_open() -> bool:
	if _open or _leaving or data == null:
		return false
	if session != null and session.is_online():
		return false
	if run_state != null and run_state.has_ended():
		return false
	return not get_tree().paused


## Pauses the run and opens the menu with Resume focused. Does nothing when it cannot open (see can_open()).
func open() -> void:
	if not can_open():
		return
	_open = true
	_fill_run_line()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()
	opened.emit()


## Closes the menu and unpauses the run. Captures the mouse again, except on the web build, where a page may only
## capture it on a click (the next click in the game does). Does nothing when closed or leaving.
func close() -> void:
	if not _open or _leaving:
		return
	_open = false
	_release_focus()
	visible = false
	get_tree().paused = false
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	closed.emit()


## Restart: fades to black, then reloads the run scene with the time scale at 1 and the tree unpaused.
func choose_restart() -> void:
	if not _begin_leaving():
		return
	await _fade_out()
	if not is_inside_tree():
		return
	WorldTimeScale.set_scale(1.0, &"pause_menu")
	get_tree().paused = false
	get_tree().reload_current_scene()


## Main menu: fades to black, then Session.return_to_menu() (it unpauses and resets the time scale).
func choose_menu() -> void:
	if not _begin_leaving():
		return
	await _fade_out()
	if not is_inside_tree():
		return
	if session != null:
		session.return_to_menu()
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene", "") as String)


## Quit to desktop.
func choose_quit() -> void:
	if not _begin_leaving():
		return
	get_tree().quit()


# ---- input and auto-pause --------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if data == null or not event.is_action_pressed(data.toggle_action, true):
		return
	if event.is_echo():
		if _open:
			get_viewport().set_input_as_handled()
		return
	if _open:
		close()
		get_viewport().set_input_as_handled()
	elif can_open():
		open()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if data == null or not data.pause_on_mouse_release_web or not OS.has_feature("web"):
		set_process(false)
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _was_captured and not captured and can_open():
		open()
	_was_captured = captured


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and data != null and data.pause_on_focus_loss and is_inside_tree():
		open()


# ---- internals -------------------------------------------------------------------------------------------------

## Marks the menu as leaving and disables its buttons; false when it is not open or already leaving.
func _begin_leaving() -> bool:
	if not _open or _leaving:
		return false
	_leaving = true
	for button: Button in [_resume_button, _restart_button, _menu_button, _quit_button]:
		button.disabled = true
	return true


## Hides the menu and fades to black on screen_fade (at once without one).
func _fade_out() -> void:
	_release_focus()
	visible = false
	if screen_fade != null:
		await screen_fade.fade_to_black(screen_fade.data.restart_fade_out_seconds)


func _fill_run_line() -> void:
	_run_line.visible = run_state != null
	if run_state == null:
		return
	_run_line.text = data.run_line.format({
		"wave": run_state.get_wave(),
		"time": RunEndScreen.format_time(run_state.get_time_survived()),
		"kills": run_state.get_kills(),
	})


func _release_focus() -> void:
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner != null and _root.is_ancestor_of(focus_owner):
		focus_owner.release_focus()
