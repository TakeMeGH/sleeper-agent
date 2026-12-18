class_name SessionData
extends Resource
## Settings and texts of the Session autoload (story 045): the port, the player cap, the timeouts, the scene paths,
## the colour of each player slot and every word the session shows. Nothing in session.gd is a number or a sentence.

@export_group("Connection")
## UDP port the host listens on and a client dials when the menu gives no other. High and unregistered, so it
## does not clash with Steam's own ports.
@export_range(1024, 65535) var port: int = 24565
## Address the menu's address field starts with.
@export var default_address: String = "127.0.0.1"
## Players in one session, the host included. Slots, colours and the lobby rows go up to 4.
@export_range(1, 4) var max_players: int = 4
## Network version of the session's messages. A client with a different value is refused, so two builds that
## cannot understand each other never share a run. Raise it whenever a message changes.
@export var protocol_version: int = 2

@export_group("Timeouts")
## Seconds a client waits to be connected and accepted before it gives up with a message. Also how long the host
## waits for a connected peer to introduce itself before it drops it.
@export var connect_timeout_seconds: float = 8.0
## Seconds a connected peer may stay silent before it counts as gone (a crash, a pulled cable). A peer that quits
## normally leaves at once; this only decides how long a dead one lingers.
@export var drop_timeout_seconds: float = 5.0
## Longest wait, in seconds, for a leaving host or client to finish telling the others, before the connection is
## closed anyway.
@export var leave_flush_seconds: float = 1.0
## Seconds the host waits after sending a refusal before it cuts that peer off, if the peer has not left itself.
@export var refuse_grace_seconds: float = 0.5

@export_group("Steam and the lobby (story 046)")
## Seconds Steam may take to create or join a lobby before the session gives up with a message. Steam usually answers
## within a second or two; this only catches a Steam that never answers.
@export var open_timeout_seconds: float = 15.0
## The host counts as ready when its lobby opens (it shows its intent by pressing Start). It can still un-ready.
@export var host_starts_ready: bool = true
## The switch Steam puts on the command line when an invite or "Join game" launches the game: "+connect_lobby <id>".
@export var connect_lobby_switch: String = "+connect_lobby"

@export_group("Logging")
## Print one SESSION line for each step (hosting, joined, started, loaded, left, ended).
@export var log_events: bool = true
## Odd things a stranger can cause (a refused join, a peer that says nothing) are warned about at most once per
## this many seconds; the rest are counted into the next line.
@export var anomaly_log_interval_seconds: float = 1.0

@export_group("ENet")
## Connection slots the ENet host opens. Larger than max_players on purpose: a player past the cap must still be
## able to connect to be told why it is refused (ENet would drop it silently if the slots were full).
@export var max_connections: int = 8
## ENet's own timeout limit (the number of unanswered resends that counts as a drop; ENet's default is 32). The
## drop timeout above supplies the minimum and maximum milliseconds.
@export var enet_timeout_limit: int = 32
## Milliseconds over which ENet measures the round trip for its unreliable-packet throttle (ENet's default is 5000).
## Sent to the other end too, so both directions use it.
@export_range(1, 60000) var enet_throttle_interval_ms: int = 5000
## Steps (of 32) the throttle rises by when a round trip comes back no slower than the last one (ENet's default is 2).
@export_range(0, 32) var enet_throttle_acceleration: int = 2
## Steps (of 32) the throttle falls by when a round trip comes back slower than usual (ENet's default is 2). 0 keeps
## the throttle full, so ENet never drops an unreliable packet on purpose. On a short link the round trip moves with
## each frame, and ENet's default read that as congestion: in story 048's hc probe the throttle fell to 2/32 for
## 11 s and the client lost a quarter of the enemy state. Our traffic is about 2.6 KB/s a player, too little to
## congest a link, so the throttle buys nothing.
@export_range(0, 32) var enet_throttle_deceleration: int = 0

@export_group("Players")
## Name of a player who has no Steam name: a format with one %d, filled with the player's colour slot.
@export var default_name_format: String = "Player %d"
## Longest player name kept; the host cuts a longer one.
@export var max_name_length: int = 24
## Colour of slot 1 to 4 (index 0 to 3). Orange, sky blue, green, pink: told apart under the common kinds of
## colour blindness too, and the slot number is always shown beside the colour.
@export var slot_colors: PackedColorArray = PackedColorArray([
	Color(0.90, 0.62, 0.0, 1.0),
	Color(0.34, 0.71, 0.91, 1.0),
	Color(0.0, 0.62, 0.45, 1.0),
	Color(0.80, 0.47, 0.65, 1.0),
])

@export_group("Scenes")
## The menu. The session returns here when it ends while a run is on.
@export_file("*.tscn") var menu_scene: String = "res://src/ui/main_menu/main_menu.tscn"
## The run every player loads when the host starts.
@export_file("*.tscn") var game_scene: String = "res://src/run/game.tscn"
## Covers the load of game_scene (LoadingScreen). Empty: the game scene loads with no loading screen.
@export_file("*.tscn") var loading_screen_scene: String = "res://src/ui/loading/loading_screen.tscn"

@export_group("Texts: messages")
## A refused or failed join, the host leaving, a lost connection. Placeholders: {max}, {reason}, {address}, {port}.
@export var text_host_left: String = "The host left the game."
@export var text_connection_lost: String = "The connection to the host was lost."
@export var text_connect_failed: String = "Could not connect to the host."
@export var text_refused_started: String = "The host has already started the run."
@export var text_refused_full: String = "The game is full ({max} players)."
@export var text_refused_version: String = "The host runs a different version of the game."
@export var text_refused_other: String = "The host refused the connection."
@export var text_host_failed: String = "Could not host a game: {reason}"
@export var text_join_failed: String = "Could not join: {reason}"
@export var text_join_no_address: String = "Type the host's address first."
@export var text_connecting: String = "Connecting to {address}:{port} ..."

@export_group("Texts: lobby")
@export var text_hint_host: String = "Waiting for players. Others join with your address and port {port}."
@export var text_hint_client: String = "Waiting for the host to start the run."
@export var text_hint_connecting: String = "Connecting ..."
@export var text_empty_slot: String = "waiting for a player"
@export var text_tag_host: String = "host"
@export var text_tag_you: String = "you"
@export var text_status_loading: String = "loading"
@export var text_status_ready: String = "ready"

@export_group("Texts: Steam and LAN (story 046)")
## How a session runs, shown in the lobby and over the menu's LAN / direct buttons.
@export var text_transport_steam: String = "Steam lobby (friends only)"
@export var text_transport_lan: String = "LAN / direct (development)"
## Shown while Steam creates or joins a lobby.
@export var text_opening_host: String = "Creating a Steam lobby ..."
@export var text_opening_join: String = "Joining the Steam lobby ..."
## On the menu when Steam is not running (only LAN / direct is offered).
@export var text_menu_steam_off: String = "Steam is not running: Steam lobbies and invites are off."
## The version line at the menu's bottom-right. {version} is application/config/version; an empty version hides it.
@export var text_menu_version: String = "v{version}"
## Failures. Placeholders: {code} is Steam's own result number, for a bug report.
@export var text_steam_not_running: String = "Steam is not running. Start Steam to play with friends."
@export var text_invite_needs_steam: String = "You were invited to a Steam lobby, but Steam is not running. Start Steam and accept the invite again."
@export var text_steam_create_failed: String = "Steam could not create a lobby (code {code})."
@export var text_lobby_full: String = "That lobby is full."
@export var text_lobby_gone: String = "That lobby no longer exists."
@export var text_lobby_join_failed: String = "Could not join the Steam lobby (code {code})."
@export var text_steam_timeout: String = "Steam did not answer. Check that Steam is online and try again."
@export var text_invite_unavailable: String = "Invites need a Steam lobby."
@export var text_overlay_off: String = "If no invite window opened, the Steam overlay is off: invite from your Steam friends list instead."

@export_group("Texts: ready (story 046)")
@export var text_status_not_ready: String = "not ready"
## The Ready toggle shows this player's own state: text_ready_button while not ready (press to ready up), and
## text_ready_button_on, in the green LobbyReadyButton look, while ready (press again to cancel).
@export var text_ready_button: String = "Ready"
@export var text_ready_button_on: String = "Ready ✓"
@export var text_hint_host_steam: String = "Invite friends through Steam. Start opens when everyone is ready."
@export var text_hint_waiting_ready: String = "Start opens when every player is ready."
