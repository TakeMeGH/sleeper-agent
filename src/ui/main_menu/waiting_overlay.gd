class_name WaitingOverlay
extends CanvasLayer
## "Waiting for players" panel over the run's first moments when the session is online (story 045): each player
## with the colour of their slot and "loading" or "ready". It hides itself when every player has loaded, and when
## the session ends. LevelRotation adds it only while it holds the first wave; in solo it is never created.

@onready var _row_1: LobbyPlayerRow = %Row1
@onready var _row_2: LobbyPlayerRow = %Row2
@onready var _row_3: LobbyPlayerRow = %Row3
@onready var _row_4: LobbyPlayerRow = %Row4

var _rows: Array[LobbyPlayerRow] = []
## The Session autoload, fetched by path (see SessionService for why the autoload is not named).
var _session: SessionService


func _ready() -> void:
	visible = false
	_session = get_node("/root/Session") as SessionService
	if not _session.is_online() or _session.are_all_loaded():
		return
	_rows = [_row_1, _row_2, _row_3, _row_4]
	visible = true
	_session.player_joined.connect(_on_roster_changed)
	_session.player_left.connect(_on_roster_changed)
	_session.player_loaded_changed.connect(_on_roster_changed)
	_session.all_players_loaded.connect(_on_done)
	_session.session_ended.connect(_on_done)
	_refresh()


func _on_roster_changed(_player: SessionPlayer) -> void:
	_refresh()


func _on_done(_reason: String = "") -> void:
	visible = false


func _refresh() -> void:
	var players: Array[SessionPlayer] = _session.get_players()
	for i: int in _rows.size():
		var slot: int = i + 1
		var row: LobbyPlayerRow = _rows[i]
		row.visible = slot <= _session.data.max_players
		var player: SessionPlayer = null
		for candidate: SessionPlayer in players:
			if candidate.slot == slot:
				player = candidate
		if player == null:
			row.show_empty(slot, _session.get_slot_color(slot), _session.data.text_empty_slot)
		else:
			var status: String = _session.data.text_status_ready if player.loaded else _session.data.text_status_loading
			row.show_player(player, _session.get_slot_color(slot), status)
