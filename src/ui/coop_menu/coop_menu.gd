class_name CoopMenu
extends CanvasLayer
## Story 054: the Esc menu online. Esc (CoopMenuData.toggle_action, key repeats ignored) opens and closes it; Resume
## closes it; Leave run leaves the session (a client leaves alone; the host ends the session for everyone, D3).
##
## Nothing pauses and the time scale is never touched: the run, the teammates and this machine's streams go on. Only
## this machine's player is held, through PlayerController.set_menu_hold, a flag of its own: the menu never writes
## input_locked, which the death collapse, DownState, PlayerStateSync and CardSync own. CoopMenuData.blocked_actions
## (Shift, the two consume holds, the spectate click), which other systems poll from Input, are released when the
## menu opens and on each of their presses while it is open. The mouse is free while the menu is open (set again every
## frame: a stand-up, a heart restart or the cards may capture it), and the full-screen Root takes every click.
##
## Esc is read here in _input and marked handled, so PlayerController never sees it while the menu opens or closes.
## When the menu cannot open (see can_open()), the event is left alone, so the cards still swallow it. The menu closes
## by itself when a card round opens on this machine, when the run ends, and when the session is no longer online.
##
## Made by PlayerRoster only when the Session is online, with player and roster set before it is added. Solo has no
## CoopMenu, so Esc frees the mouse as before. Not meant to be removed and added again (its signals connect in _ready).

## The menu opened: the player is held and the mouse is free.
signal opened
## The menu closed (Resume, Esc, or by itself).
signal closed
## Leave run was chosen; Session.leave() follows at once.
signal leave_chosen

## This scene, for PlayerRoster to instantiate.
const SCENE_PATH: String = "res://src/ui/coop_menu/coop_menu.tscn"
## Where the menu's texts and actions live.
const DATA_PATH: String = "res://assets/data/ui/coop_menu.tres"
## Group the menu joins (probes find it here).
const GROUP: StringName = &"coop_menu"

## Texts, the toggle action and the blocked actions.
@export var data: CoopMenuData
## This machine's player (set before adding the menu).
var player: PlayerController
## The roster that made the menu (set before adding it); CardSync and RunState are found through it.
var roster: PlayerRoster
## The Session autoload. Fetched by path in _ready when not set (see SessionService for why it is not named).
var session: SessionService

@onready var _root: Control = %Root
@onready var _title: Label = %Title
@onready var _note: Label = %Note
@onready var _leave_note: Label = %LeaveNote
@onready var _resume_button: Button = %ResumeButton
@onready var _leave_button: Button = %LeaveButton

var _open: bool = false
## Leave run was chosen and the session has not ended yet: Esc no longer closes the menu.
var _leaving: bool = false
var _blocked_actions: Array[StringName] = []
var _cards: CardSync = null
var _run_state: RunState = null


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	if data == null:
		data = load(DATA_PATH) as CoopMenuData
	if data == null:
		push_error("CoopMenu: %s is missing or not CoopMenuData; using the built-in defaults." % DATA_PATH)
		data = CoopMenuData.new()
	for action: StringName in data.blocked_actions:
		if InputMap.has_action(action):
			_blocked_actions.append(action)
		else:
			push_warning("CoopMenu: input action %s (CoopMenuData.blocked_actions) is not in the input map; not blocked."
					% action)
	if session == null:
		session = get_node_or_null(^"/root/Session") as SessionService
	_title.text = data.title_text
	_note.text = data.running_note_text
	_leave_note.text = data.client_note_text
	_resume_button.text = data.resume_text
	_leave_button.text = data.leave_text
	_resume_button.pressed.connect(close)
	_leave_button.pressed.connect(choose_leave)
	if session != null:
		session.session_ended.connect(_on_session_ended)
	_find_cards()
	if roster != null and roster.level_rotation != null:
		_run_state = roster.level_rotation.run_state
	if _run_state != null:
		_run_state.run_ended.connect(_on_run_ended)


func _exit_tree() -> void:
	if _open:
		_open = false
		_hold_player(false)
	if session != null and session.session_ended.is_connected(_on_session_ended):
		session.session_ended.disconnect(_on_session_ended)


# ---- public ----------------------------------------------------------------------------------------------------

## True while the menu is open.
func is_open() -> bool:
	return _open


## True when Esc may open the menu now: the session is online and not leaving, the run has not ended, the tree is not
## paused, and this machine's cards do not hold the input.
func can_open() -> bool:
	if not is_inside_tree():
		return false
	if session == null or not session.is_online() or session.is_leaving():
		return false
	if _run_state != null and is_instance_valid(_run_state) and _run_state.has_ended():
		return false
	if get_tree().paused:
		return false
	var cards: CardSync = _find_cards()
	return cards == null or not cards.is_blocking_input()


## Opens the menu: holds this machine's player (set_menu_hold), frees the mouse, releases the blocked actions and
## focuses Resume. Never pauses and never touches the time scale. Does nothing when already open.
func open() -> void:
	if _open:
		return
	_open = true
	_leaving = false
	_leave_note.text = data.host_note_text if session != null and session.is_host() else data.client_note_text
	_leave_button.text = data.leave_text
	_resume_button.disabled = false
	_leave_button.disabled = false
	visible = true
	_hold_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_release_blocked_actions()
	set_process(true)
	_resume_button.grab_focus()
	opened.emit()


## Closes the menu (Resume, Esc): lets go of the player and captures the mouse again, unless the player is still
## input-locked (down, rising, the cards: that owner keeps the mouse) or this is the web build (the next click
## captures it there). Does nothing when closed.
func close() -> void:
	_close(true)


## Leave run: both buttons are disabled, leave_chosen is emitted and the session is left. The menu stays open with
## the leaving text until the session ends. Does nothing when closed or already leaving.
func choose_leave() -> void:
	if not _open or _leaving:
		return
	_leaving = true
	_resume_button.disabled = true
	_leave_button.disabled = true
	_leave_button.text = data.leaving_text
	leave_chosen.emit()
	if session != null:
		session.leave()


## The menu's texts as shown, top to bottom (heading, notes, buttons); empty while closed. For probes.
func get_visible_lines() -> Array[String]:
	var lines: Array[String] = []
	if not _open:
		return lines
	for label: Label in [_title, _note, _leave_note]:
		if label.visible and label.text != "":
			lines.append(label.text)
	for button: Button in [_resume_button, _leave_button]:
		if button.visible:
			lines.append(button.text)
	return lines


# ---- input -----------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _open:
		_release_pressed(event)
	if not event.is_action_pressed(data.toggle_action, true):
		return
	if event.is_echo():
		# A held Esc never toggles; while open it is swallowed all the same.
		if _open:
			get_viewport().set_input_as_handled()
		return
	if _open:
		if not _leaving:
			close()
		get_viewport().set_input_as_handled()
	elif can_open():
		open()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _open:
		set_process(false)
		return
	if session == null or not session.is_online():
		_close(false)
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---- internals -------------------------------------------------------------------------------------------------

## [param recapture]: apply close()'s mouse rule; false leaves the mouse to whoever comes next (the results, the menu).
func _close(recapture: bool) -> void:
	if not _open:
		return
	_open = false
	set_process(false)
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner != null and _root.is_ancestor_of(focus_owner):
		focus_owner.release_focus()
	visible = false
	_hold_player(false)
	if recapture and _may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _may_capture() -> bool:
	if OS.has_feature("web"):
		return false
	return player != null and is_instance_valid(player) and not player.input_locked


func _hold_player(held: bool) -> void:
	if player != null and is_instance_valid(player):
		player.set_menu_hold(held)


func _release_blocked_actions() -> void:
	for action: StringName in _blocked_actions:
		if Input.is_action_pressed(action):
			Input.action_release(action)


## Releases a blocked action the moment [param event] presses it (Input already holds the press when _input runs).
## The event itself goes on, so a click still reaches the buttons.
func _release_pressed(event: InputEvent) -> void:
	for action: StringName in _blocked_actions:
		if event.is_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


## This machine's CardSync (null when the scene has none); looked up again until found, and connected once.
func _find_cards() -> CardSync:
	if _cards != null and is_instance_valid(_cards):
		return _cards
	_cards = roster.get_node_or_null(^"CardSync") as CardSync if roster != null else null
	if _cards != null and not _cards.round_opened.is_connected(_on_round_opened):
		_cards.round_opened.connect(_on_round_opened)
	return _cards


## The cards take over. close()'s mouse rule holds: on the host the cards have locked the player already (no capture);
## on a client the round opens before its cards do, which then free the mouse and capture it back after the pick.
func _on_round_opened(_round_id: int, _peers: Array[int]) -> void:
	_close(true)


## The results take over the mouse.
func _on_run_ended(_reason: StringName) -> void:
	_close(false)


## Back to the menu scene, which owns the mouse.
func _on_session_ended(_reason: String) -> void:
	_close(false)
