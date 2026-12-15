class_name SessionPlayer
extends RefCounted
## One player in the session (story 045): the peer id, a name, the colour slot 1-4 and whether this player has
## finished loading the run. Plain data: the Session creates and changes these; everyone else only reads them.

## Network id of the player. The host is always 1; solo is a session whose only player is id 1.
var peer_id: int = 0
## Name shown over the player and in the lobby.
var display_name: String = ""
## Colour slot 1-4, the lowest free one at the time of joining.
var slot: int = 0
## True once this player's machine has loaded the run's level (the first wave waits for every player).
var loaded: bool = false
## True once this player pressed Ready in the lobby (story 046). The host's Start opens when every player is ready.
var is_ready: bool = false
## The player's 64-bit Steam ID in a Steam lobby (the host reads it from the connection); 0 on LAN / direct.
var steam_id: int = 0


func _init(id: int = 0, player_name: String = "", player_slot: int = 0) -> void:
	peer_id = id
	display_name = player_name
	slot = player_slot
