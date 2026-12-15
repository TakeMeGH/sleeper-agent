class_name LobbyPlayerRow
extends HBoxContainer
## One row of the player list (story 045): a colour swatch, the colour slot number, the name and a short status.
## Used four times by the lobby panel in the menu and four times by the "waiting for players" panel in the run.
## It only shows what it is given; the screens decide the words.

## Opacity of a row with nobody in it.
const EMPTY_ALPHA: float = 0.45

@onready var _swatch: ColorRect = %Swatch
@onready var _slot_label: Label = %SlotLabel
@onready var _name_label: Label = %NameLabel
@onready var _status_label: Label = %StatusLabel


## Shows [param player] with the colour of the player's slot and [param status] at the right ("" = nothing).
func show_player(player: SessionPlayer, color: Color, status: String) -> void:
	modulate = Color.WHITE
	_swatch.color = color
	_slot_label.text = str(player.slot)
	_name_label.text = player.display_name
	_status_label.text = status


## Shows an empty slot: its number and colour dimmed, and [param text] where the name goes.
func show_empty(slot: int, color: Color, text: String) -> void:
	modulate = Color(1.0, 1.0, 1.0, EMPTY_ALPHA)
	_swatch.color = color
	_slot_label.text = str(slot)
	_name_label.text = text
	_status_label.text = ""
