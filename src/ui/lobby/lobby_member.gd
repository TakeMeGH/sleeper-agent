class_name LobbyMember
extends HBoxContainer
## One member row of the lobby screen (story 046): the colour swatch and slot number, the Steam avatar (none on
## LAN / direct), the name, the tags (host, you) and the ready state. Four of these sit in lobby_screen.tscn. It only
## shows what it is given; the lobby screen decides the words.

## Opacity of a row with nobody in it.
@export var empty_alpha: float = 0.45
## Theme type variation of the ready label while the member is ready, and while not (menu_theme.tres).
@export var ready_variation: StringName = &"LobbyReady"
@export var not_ready_variation: StringName = &"MenuHint"

## Steam ID of the member shown (0 = none or LAN), so an avatar that arrives later finds its row.
var steam_id: int = 0

@onready var _swatch: ColorRect = %Swatch
@onready var _slot_label: Label = %SlotLabel
@onready var _avatar: TextureRect = %Avatar
@onready var _name_label: Label = %NameLabel
@onready var _tag_label: Label = %TagLabel
@onready var _ready_label: Label = %ReadyLabel


## Shows [param player] in its slot [param color], with [param tags] ("host, you"), [param ready_text] and the
## [param avatar] (null = none yet, or LAN).
func show_member(player: SessionPlayer, color: Color, tags: String, ready_text: String, avatar: Texture2D) -> void:
	modulate = Color.WHITE
	steam_id = player.steam_id
	_swatch.color = color
	_slot_label.text = str(player.slot)
	_name_label.text = player.display_name
	_tag_label.text = tags
	_ready_label.text = ready_text
	_ready_label.theme_type_variation = ready_variation if player.is_ready else not_ready_variation
	set_avatar(avatar)


## Shows an empty slot: its number and colour dimmed, and [param text] where the name goes.
func show_empty(slot: int, color: Color, text: String) -> void:
	modulate = Color(1.0, 1.0, 1.0, empty_alpha)
	steam_id = 0
	_swatch.color = color
	_slot_label.text = str(slot)
	_name_label.text = text
	_tag_label.text = ""
	_ready_label.text = ""
	set_avatar(null)


## Puts [param texture] in the avatar box. The box keeps its place for a Steam member whose avatar is still loading
## and is hidden for a member with no Steam ID (LAN / direct).
func set_avatar(texture: Texture2D) -> void:
	_avatar.texture = texture
	_avatar.visible = texture != null or steam_id != 0
