class_name LobbyScreen
extends VBoxContainer
## The lobby (story 046): one screen for a Steam lobby and for LAN / direct alike, so there is one lobby to keep in
## step. Four member rows (colour slot, Steam avatar, name, host / you, ready), the Ready toggle, Invite friends
## (Steam only), Start (the host only, enabled once every member is ready; it starts the run as story 045 does) and
## Leave (which also cancels a Steam lobby still being created or joined). It updates when a player joins, leaves,
## readies up, or when an avatar arrives.
##
## The layout is lobby_screen.tscn; this script fills values. It never touches a network peer: it asks the Session.

## The screen wants the menu to show [param text] on its message line ("" clears it): an invite problem.
signal message_requested(text: String)

## The session shown. Null means the Session autoload, fetched by path in _ready (a script that names the autoload
## cannot be compiled by the -s probes); a probe may set another before adding the screen to the tree.
var session: SessionService = null
## The LAN / direct port the host opened, for the host's hint.
var lan_port: int = 0

var _members: Array[LobbyMember] = []

@onready var _mode_label: Label = %ModeLabel
@onready var _hint: Label = %LobbyHint
@onready var _ready_button: Button = %ReadyButton
@onready var _invite_button: Button = %InviteButton
@onready var _start_button: Button = %StartButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_members = [%Member1, %Member2, %Member3, %Member4]
	if session == null:
		session = get_node_or_null("/root/Session") as SessionService
	if session == null:
		return
	_ready_button.toggled.connect(_on_ready_toggled)
	_invite_button.pressed.connect(_on_invite_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	_leave_button.pressed.connect(_on_leave_pressed)
	session.session_opened.connect(refresh)
	session.player_joined.connect(_on_player_changed)
	session.player_left.connect(_on_player_changed)
	session.player_ready_changed.connect(_on_player_changed)
	session.avatar_ready.connect(_on_avatar_ready)
	refresh()


## True when this machine hosts, the run has not started and every member is ready: Start is enabled.
func can_start() -> bool:
	return session != null and session.is_host() and not session.is_run_started() and session.are_all_ready()


## Re-enables Leave (a press disables it until the session answers); the menu calls this each time it shows the lobby.
func reset_buttons() -> void:
	_leave_button.disabled = false
	refresh()


## Puts the keyboard / gamepad focus on the first button that can be used.
func focus_first() -> void:
	for button: Button in [_start_button, _ready_button, _leave_button]:
		if button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			return


## Fills the rows, the buttons and the hint from the session.
func refresh() -> void:
	if session == null or _members.is_empty():
		return
	var data: SessionData = session.data
	var online: bool = session.is_online()
	var local: SessionPlayer = session.get_local_player() if online else null
	var players: Array[SessionPlayer] = session.get_players() if online else ([] as Array[SessionPlayer])
	_mode_label.text = session.get_transport_label()
	for i: int in _members.size():
		var slot: int = i + 1
		var row: LobbyMember = _members[i]
		row.visible = slot <= data.max_players
		var player: SessionPlayer = null
		for candidate: SessionPlayer in players:
			if candidate.slot == slot:
				player = candidate
		if player == null:
			row.show_empty(slot, session.get_slot_color(slot), data.text_empty_slot)
			continue
		var tags: Array[String] = []
		if player.peer_id == SessionService.HOST_PEER_ID:
			tags.append(data.text_tag_host)
		if player == local:
			tags.append(data.text_tag_you)
		var ready_text: String = data.text_status_ready if player.is_ready else data.text_status_not_ready
		row.show_member(player, session.get_slot_color(slot), ", ".join(tags), ready_text, session.get_avatar(player.steam_id))
	_ready_button.visible = local != null and not session.is_run_started()
	if local != null:
		_ready_button.set_pressed_no_signal(local.is_ready)
		_ready_button.text = data.text_ready_button_on if local.is_ready else data.text_ready_button
	_invite_button.visible = session.can_invite()
	_start_button.visible = session.is_host()
	_start_button.disabled = not can_start()
	if session.is_opening() or local == null:
		_hint.text = data.text_hint_connecting
	elif session.is_host():
		if session.can_invite():
			_hint.text = data.text_hint_host_steam
		else:
			var hint: String = data.text_hint_host.format({"port": lan_port})
			_hint.text = hint if session.are_all_ready() else "%s %s" % [hint, data.text_hint_waiting_ready]
	else:
		_hint.text = data.text_hint_client
	_keep_focus_usable()


## A refresh can disable or hide the focused button (Start, when a player joins not ready). Focus then moves to the
## first usable button (Ready, or Leave), so the keyboard / gamepad never rests on a dead one.
func _keep_focus_usable() -> void:
	if not is_inside_tree():
		return
	var button: Button = get_viewport().gui_get_focus_owner() as Button
	if button != null and is_ancestor_of(button) and (button.disabled or not button.is_visible_in_tree()):
		focus_first()


func _on_player_changed(_player: SessionPlayer) -> void:
	refresh()


func _on_avatar_ready(steam_id: int, texture: Texture2D) -> void:
	for row: LobbyMember in _members:
		if row.steam_id == steam_id:
			row.set_avatar(texture)


func _on_ready_toggled(pressed: bool) -> void:
	session.set_ready(pressed)
	refresh()


func _on_invite_pressed() -> void:
	message_requested.emit(session.invite_friends())


func _on_start_pressed() -> void:
	_start_button.disabled = true
	session.start_run()


func _on_leave_pressed() -> void:
	_leave_button.disabled = true
	session.leave()
