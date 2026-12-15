class_name RunEndTeamPanel
extends VBoxContainer
## The online part of the shared results (story 053): one row per player, then the host's Restart and Menu, or a
## client's "Waiting for the host" line and Leave. RunEndScreen instances it into its results panel. It only shows
## what it is given and reports button presses; RunEndScreen guards them and emits its own signals.

## The host pressed Restart.
signal restart_pressed
## The host pressed Menu.
signal menu_pressed
## A client pressed Leave.
signal leave_pressed

## Item scene of one player row.
@export var row_scene: PackedScene

@onready var _player_caption: Label = %PlayerCaption
@onready var _kills_caption: Label = %KillsCaption
@onready var _points_caption: Label = %PointsCaption
@onready var _went_down_caption: Label = %WentDownCaption
@onready var _rows: VBoxContainer = %Rows
@onready var _host_choices: HBoxContainer = %HostChoices
@onready var _restart_button: Button = %RestartButton
@onready var _menu_button: Button = %QuitToMenuButton
@onready var _client_choices: VBoxContainer = %ClientChoices
@onready var _waiting_label: Label = %WaitingLabel
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	# The editor shows placeholder rows; show_results builds the real ones.
	_clear_rows()
	_restart_button.pressed.connect(restart_pressed.emit)
	_menu_button.pressed.connect(menu_pressed.emit)
	_leave_button.pressed.connect(leave_pressed.emit)


## Fills the panel: the words from [param data], one row per entry of [param rows] (the keys of
## RunEndScreen.set_team_results), and the host's choices when [param local_is_host], else the client's.
func show_results(data: RunEndData, rows: Array[Dictionary], local_is_host: bool) -> void:
	_player_caption.text = data.team_player_caption
	_kills_caption.text = data.team_kills_caption
	_points_caption.text = data.team_points_caption
	_went_down_caption.text = data.team_went_down_caption
	_restart_button.text = data.restart_choice_text
	_menu_button.text = data.menu_choice_text
	_waiting_label.text = data.waiting_for_host_text
	_leave_button.text = data.leave_choice_text
	_clear_rows()
	for row: Dictionary in rows:
		var went_down: String = data.went_down_passed_out
		if bool(row.get("bled_out", false)):
			went_down = data.went_down_bled_out
		elif StringName(row.get("reason", &"")) == HeartRate.REASON_HEART_ATTACK:
			went_down = data.went_down_heart_attack
		var color: Color = row.get("color", Color.WHITE)
		var item: RunEndPlayerRow = row_scene.instantiate() as RunEndPlayerRow
		_rows.add_child(item)
		item.show_player(String(row.get("name", "")), color, int(row.get("kills", 0)), int(row.get("points", 0)),
				went_down, bool(row.get("is_local", false)))
	_host_choices.visible = local_is_host
	_client_choices.visible = not local_is_host


## Gives keyboard and gamepad focus to the first choice shown (Restart for the host, Leave for a client).
func focus_first_choice() -> void:
	if _host_choices.visible:
		_restart_button.grab_focus()
	else:
		_leave_button.grab_focus()


func _clear_rows() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
