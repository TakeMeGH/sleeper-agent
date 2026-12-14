class_name NetMessagesData
extends Resource
## Story 054: timing, limit, words and colours of the short co-op messages (NetMessages). The look (font, size,
## outline, the 440x24 line, the stack's place) is in net_messages.tscn, net_message_item.tscn and the NetMessage
## variation of hud_theme.tres; the appear (0.15 s) and the fade's curve are the item scene's AnimationPlayer.

@export_group("Timing")
## Real seconds a message stays fully shown; its 0.15 s appear is part of it. It is gone at hold + fade.
@export var hold_seconds: float = 2.5
## Real seconds the fade-out takes after the hold (the item's 0.5 s "fade" animation is played at this length).
@export var fade_seconds: float = 0.5
## Most messages on screen at once. A new message past it removes the oldest at once.
@export_range(1, 8) var max_visible: int = 4

@export_group("Texts")
## A player came into the lobby (Session.player_joined). {name}: the player.
@export var joined_text: String = "{name} joined"
## A player left or dropped (Session.player_left). {name}: the player.
@export var left_text: String = "{name} left"

@export_group("Colours")
## Text colour of each kind (NetMessages.KIND_*). A kind not listed uses default_color.
@export var kind_colors: Dictionary[StringName, Color] = {
	&"joined": Color(0.55, 1.0, 0.45, 1.0),
	&"left": Color(0.85, 0.85, 0.82, 1.0),
	&"down": Color(1.0, 0.25, 0.22, 1.0),
	&"revived": Color(0.55, 1.0, 0.45, 1.0),
	&"lost": Color(1.0, 0.84, 0.4, 1.0),
}
## Text colour of a kind kind_colors does not list.
@export var default_color: Color = Color(1.0, 1.0, 1.0, 1.0)

@export_group("Debug")
## Prints every message posted ("NETMSG <kind>: <text>").
@export var log_events: bool = false
