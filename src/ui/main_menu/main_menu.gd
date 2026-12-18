class_name MainMenu
extends Control
## The main scene (stories 045 and 046): Solo; with Steam running, "Host on Steam" (a friends-only lobby that friends
## join by invite or "Join game"); always the LAN / direct block for development (Host, an address and a port, Join);
## Quit. Without Steam the Steam block is hidden and a line says why. The LAN / direct block stays folded behind its
## toggle until opened. After a host or join the lobby screen (src/ui/lobby/lobby_screen.tscn, the same for Steam and
## LAN) takes the main page's place, on its own card. Messages (a failure, the host left, the connection was lost) show
## on the line under the menu.
##
## The project version (application/config/version) shows at the bottom-right, through SessionData.text_menu_version.
##
## Solo-only builds (the export presets with the SOLO_ONLY_FEATURE custom feature: Web, Windows Shipping) show Host on
## Steam and LAN / direct grayed out and unreachable by keyboard or gamepad, and no Steam-off line: Solo and Quit only.
##
## The layout is in main_menu.tscn; this script finds the nodes by their unique names and fills in values. It never
## touches a network peer: it asks the Session autoload and listens to its signals.

## The custom feature of the export presets without online play (no GodotSteam, no LAN).
const SOLO_ONLY_FEATURE: String = "solo_only"

@onready var _title_block: Control = %TitleBlock
@onready var _main_page: Control = %MainPage
@onready var _solo_button: Button = %SoloButton
@onready var _steam_section: Control = %SteamSection
@onready var _steam_host_button: Button = %SteamHostButton
@onready var _steam_off_label: Label = %SteamOffLabel
@onready var _lan_label: Label = %LanLabel
@onready var _lan_toggle: Button = %LanToggle
@onready var _lan_box: Control = %LanBox
@onready var _host_button: Button = %HostButton
@onready var _address_field: LineEdit = %AddressField
@onready var _port_field: SpinBox = %PortField
@onready var _join_button: Button = %JoinButton
@onready var _quit_button: Button = %QuitButton
@onready var _lobby: LobbyScreen = %LobbyScreen
@onready var _lobby_panel: Control = %LobbyPanel
@onready var _message_label: Label = %MessageLabel
@onready var _version_label: Label = %VersionLabel


func _ready() -> void:
	# Coming back from a run, the mouse is still captured.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var data: SessionData = Session.data
	_address_field.text = data.default_address
	_port_field.value = data.port
	_lan_label.text = data.text_transport_lan
	_steam_off_label.text = data.text_menu_steam_off
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	_version_label.text = data.text_menu_version.format({"version": version})
	_version_label.visible = not version.is_empty()
	var steam: bool = Session.has_steam()
	_steam_section.visible = steam
	_steam_off_label.visible = not steam
	set_solo_only(OS.has_feature(SOLO_ONLY_FEATURE))
	_solo_button.pressed.connect(_on_solo_pressed)
	_steam_host_button.pressed.connect(_on_steam_host_pressed)
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_lan_toggle.toggled.connect(_on_lan_toggled)
	_lan_box.visible = _lan_toggle.button_pressed
	_address_field.text_submitted.connect(_on_address_submitted)
	_lobby.message_requested.connect(_on_lobby_message)
	Session.session_opening.connect(_on_session_opening)
	Session.session_opened.connect(_on_session_opened)
	Session.session_ended.connect(_on_session_ended)
	_message_label.text = Session.take_pending_message()
	_show_lobby(Session.is_online() or Session.is_opening())


## Solo-only (true): Host on Steam and the LAN / direct toggle stay on the menu, grayed out (disabled, no focus), the
## LAN block is folded, and the Steam-off line is hidden. Called from _ready with the build's SOLO_ONLY_FEATURE.
func set_solo_only(on: bool) -> void:
	if not on:
		return
	_steam_section.visible = true
	_steam_off_label.visible = false
	_lan_toggle.button_pressed = false
	_lan_box.visible = false
	for button: Button in [_steam_host_button, _lan_toggle]:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE


func _on_solo_pressed() -> void:
	Session.start_run()


func _on_steam_host_pressed() -> void:
	var err: Error = Session.host_steam()
	if err == ERR_ALREADY_IN_USE:
		return
	if err == ERR_UNAVAILABLE:
		_message_label.text = Session.get_last_error()
	elif err != OK:
		_message_label.text = Session.data.text_host_failed.format({"reason": Session.get_last_error()})


func _on_host_pressed() -> void:
	var port: int = int(_port_field.value)
	_lobby.lan_port = port
	var err: Error = Session.host_lan(port)
	if err == ERR_ALREADY_IN_USE:
		return
	if err != OK:
		_message_label.text = Session.data.text_host_failed.format({"reason": Session.get_last_error()})
		return
	_message_label.text = ""


func _on_join_pressed() -> void:
	var address: String = _address_field.text.strip_edges()
	if address.is_empty():
		_message_label.text = Session.data.text_join_no_address
		return
	var port: int = int(_port_field.value)
	var err: Error = Session.join_lan(address, port)
	if err == ERR_ALREADY_IN_USE:
		return
	if err != OK:
		_message_label.text = Session.data.text_join_failed.format({"reason": Session.get_last_error()})
		return
	_message_label.text = Session.data.text_connecting.format({"address": address, "port": port})
	_show_lobby(true)


func _on_address_submitted(_text: String) -> void:
	_on_join_pressed()


func _on_quit_pressed() -> void:
	get_tree().quit()


## Opens or folds the LAN / direct block; opening it puts the focus on its Host button.
func _on_lan_toggled(on: bool) -> void:
	_lan_box.visible = on
	if on:
		_host_button.grab_focus()


func _on_session_opening(message: String) -> void:
	_message_label.text = message
	_show_lobby(true)


func _on_session_opened() -> void:
	_message_label.text = ""
	_show_lobby(true)


func _on_session_ended(reason: String) -> void:
	_message_label.text = reason
	_show_lobby(false)


func _on_lobby_message(text: String) -> void:
	_message_label.text = text


## Switches between the title and main page and the lobby card, and puts the keyboard / gamepad focus on the first
## button. The title hides with the lobby up so the column stays clear of the join and leave messages (top-left).
func _show_lobby(lobby: bool) -> void:
	_title_block.visible = not lobby
	_main_page.visible = not lobby
	_lobby_panel.visible = lobby
	_lobby.visible = lobby
	if lobby:
		_lobby.reset_buttons()
		_lobby.focus_first()
	else:
		_solo_button.grab_focus()
