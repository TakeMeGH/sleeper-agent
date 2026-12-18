class_name SteamTransport
extends SessionTransport
## Steam's transport (story 046). The session runs in a friends-only Steam lobby and its packets go through
## GodotSteam's SteamMultiplayerPeer (Steam Networking Sockets): no addresses, no port forwarding.
##
## Host: createLobby(friends only, the data's max players) -> lobby_created -> SteamMultiplayerPeer.host_with_lobby.
## Join: joinLobby(id) -> lobby_joined -> checks (full, gone, run already started) -> connect_to_lobby.
## From then on the Session runs exactly as over ENet: the client introduces itself, the host accepts or refuses it.
##
## Lobby creation and joining are asynchronous, so is_async() is true: the Session calls begin_host() or
## begin_client() and waits for peer_opened or open_failed. Steam's callbacks reach this object because SteamService
## (story 044) runs run_callbacks() every frame.
##
## Every Steam name used here is listed in docs/engine-reference/godot/plugins/godotsteam.md with its source.
## GodotSteam is reached through the object given to _init() (the Steam singleton, or a probe's stand-in that has the
## same methods and signals), by name with call() and connect(): no bare `Steam` or `SteamMultiplayerPeer`
## identifier, so this script compiles where the extension is not loaded. The two peer makers can be replaced (a
## probe hands back ENet peers on localhost, because SteamMultiplayerPeer needs a running Steam client).

## createLobby lobby type, enum LobbyType: "Shows for friends or invitees, but not in lobby list".
const LOBBY_TYPE_FRIENDS_ONLY: int = 1
## lobby_created result for success, enum Result RESULT_OK.
const RESULT_OK: int = 1
## lobby_joined responses, enum ChatRoomEnterResponse.
const ENTER_SUCCESS: int = 1
const ENTER_DOESNT_EXIST: int = 2
const ENTER_FULL: int = 4
## getPlayerAvatar size, enum AvatarSizes: 2 is medium (64 x 64).
const AVATAR_MEDIUM: int = 2
## Lobby data key and value the host sets when the run starts, so a late joiner is turned away before it connects
## (D2). Part of the network protocol, not a tuning value.
const KEY_RUN: String = "sleeper_agent_run"
const VALUE_RUN_STARTED: String = "started"
const SINGLETON_PEER_CLASS: StringName = &"SteamMultiplayerPeer"

enum State { IDLE, CREATING, JOINING, OPEN }

## Makes the host's peer once the lobby exists: (lobby_id: int) -> MultiplayerPeer, or null with last_error set.
var make_host_peer: Callable
## Makes a client's peer once the lobby is joined: (lobby_id: int) -> MultiplayerPeer, or null with last_error set.
var make_client_peer: Callable
## Reads the Steam ID behind a connected peer: (peer: MultiplayerPeer, peer_id: int) -> int. Default: ask
## SteamMultiplayerPeer (get_steam_id_for_peer_id). A probe replaces it, because its ENet stand-in cannot tell.
var read_peer_steam_id: Callable

var _steam: Object
var _state: State = State.IDLE
var _lobby_id: int = 0
var _is_host: bool = false
var _data: SessionData
## Steam ID -> loaded avatar texture.
var _avatars: Dictionary = {}
## Steam IDs whose avatar was already asked for.
var _avatar_asked: Dictionary = {}
## Creates the Session gave up on (Leave, timeout) whose lobby_created has not arrived yet. Each late answer is
## swallowed (and its lobby left), never taken as the lobby being created now.
var _abandoned_creates: int = 0
## Lobbies Steam reported joined while a create was under way: one may be the new lobby's own join arriving before
## lobby_created. Held until then; every other one is left.
var _early_joins: Array[int] = []


## [param steam] is the GodotSteam singleton (Engine.get_singleton("Steam")) or a stand-in with the same names.
func _init(steam: Object) -> void:
	_steam = steam
	make_host_peer = _make_steam_host_peer
	make_client_peer = _make_steam_client_peer
	read_peer_steam_id = _read_steam_peer_id
	_steam.connect(&"lobby_created", _on_lobby_created)
	_steam.connect(&"lobby_joined", _on_lobby_joined)
	_steam.connect(&"avatar_loaded", _on_avatar_loaded)


func is_async() -> bool:
	return true


## Asks Steam for a friends-only lobby for the data's max players. The result is peer_opened or open_failed.
func begin_host(data: SessionData, _port: int) -> Error:
	if _state != State.IDLE:
		last_error = "a Steam lobby is already being opened"
		return ERR_BUSY
	_data = data
	_is_host = true
	_lobby_id = 0
	_state = State.CREATING
	_steam.call(&"createLobby", LOBBY_TYPE_FRIENDS_ONLY, data.max_players)
	return OK


## Asks Steam to join the lobby whose 64-bit ID is [param address] (as text). The result is peer_opened or
## open_failed.
func begin_client(data: SessionData, address: String, _port: int) -> Error:
	if _state != State.IDLE:
		last_error = "a Steam lobby is already being opened"
		return ERR_BUSY
	var text: String = address.strip_edges()
	var lobby_id: int = text.to_int() if text.is_valid_int() else 0
	if lobby_id <= 0:
		last_error = "\"%s\" is not a Steam lobby" % text
		return ERR_INVALID_PARAMETER
	_data = data
	_is_host = false
	_lobby_id = lobby_id
	_state = State.JOINING
	_steam.call(&"joinLobby", lobby_id)
	return OK


## Leaves the Steam lobby when this machine is in one. A create or join still under way is dropped here, and the lobby
## it would have produced is left as soon as Steam reports it (see the two callbacks).
func close() -> void:
	if _state == State.OPEN and _lobby_id != 0:
		_steam.call(&"leaveLobby", _lobby_id)
	if _state == State.CREATING:
		_abandoned_creates += 1
		for joined: int in _early_joins:
			_steam.call(&"leaveLobby", joined)
		_early_joins.clear()
	_lobby_id = 0
	_state = State.IDLE
	_is_host = false


## The host marks the lobby as running, so a player who joins it later is told before connecting (D2).
func mark_run_started() -> void:
	if _is_host and _state == State.OPEN and _lobby_id != 0:
		_steam.call(&"setLobbyData", _lobby_id, KEY_RUN, VALUE_RUN_STARTED)


func get_label(data: SessionData) -> String:
	return data.text_transport_steam


## The Steam ID behind [param peer_id], read from SteamMultiplayerPeer (never from what the peer says); 0 when the
## peer cannot tell (a probe's ENet stand-in).
func get_remote_platform_id(peer: MultiplayerPeer, peer_id: int) -> int:
	return int(read_peer_steam_id.call(peer, peer_id))


## The name Steam knows for [param platform_id] (getFriendPersonaName); "" for 0 or when Steam does not know it.
func get_platform_name(platform_id: int) -> String:
	if platform_id == 0:
		return ""
	return str(_steam.call(&"getFriendPersonaName", platform_id))


func get_local_platform_id() -> int:
	return int(_steam.call(&"getSteamID"))


func can_invite() -> bool:
	return _state == State.OPEN and _lobby_id != 0


## Opens Steam's invite dialog over the game. Returns "" when the overlay is up; otherwise the dialog is still asked
## for and the returned text tells the player to invite from the friends list (the overlay can be off, or still
## starting, or not hooked when the game runs from the editor).
func open_invite_dialog(data: SessionData) -> String:
	if not can_invite():
		return data.text_invite_unavailable
	_steam.call(&"activateGameOverlayInviteDialog", _lobby_id)
	if not bool(_steam.call(&"isOverlayEnabled")):
		return data.text_overlay_off
	return ""


func get_avatar(platform_id: int) -> Texture2D:
	if platform_id == 0:
		return null
	if _avatars.has(platform_id):
		return _avatars[platform_id]
	if not _avatar_asked.has(platform_id):
		_avatar_asked[platform_id] = true
		_steam.call(&"getPlayerAvatar", AVATAR_MEDIUM, platform_id)
	return null


## The lobby this transport is in or opening; 0 when none.
func get_lobby_id() -> int:
	return _lobby_id


## Steam's own launch command line (a steam://run URL launch), "" when there is none.
func get_launch_command_line() -> String:
	if _steam.has_method(&"getLaunchCommandLine"):
		return str(_steam.call(&"getLaunchCommandLine"))
	return ""


## Disconnects this transport from the Steam object's signals. The Session calls it when it is freed, since the
## Steam singleton outlives it at exit.
func detach() -> void:
	for pair: Array in [[&"lobby_created", _on_lobby_created], [&"lobby_joined", _on_lobby_joined],
			[&"avatar_loaded", _on_avatar_loaded]]:
		if _steam.is_connected(pair[0], pair[1]):
			_steam.disconnect(pair[0], pair[1])


# ---- Steam callbacks ----------------------------------------------------------------------------------------

func _on_lobby_created(result: int, lobby_id: int) -> void:
	if _abandoned_creates > 0 or _state != State.CREATING:
		# The answer to a create the Session gave up on, or one nobody asked for: never taken as the lobby being
		# created now, and not kept open. Assumed (not documented): Steam answers creates in the order asked.
		_abandoned_creates = maxi(_abandoned_creates - 1, 0)
		if result == RESULT_OK and lobby_id != 0:
			_steam.call(&"leaveLobby", lobby_id)
		return
	for joined: int in _early_joins:
		if joined != lobby_id:
			_steam.call(&"leaveLobby", joined)
	_early_joins.clear()
	if result != RESULT_OK or lobby_id == 0:
		_state = State.IDLE
		open_failed.emit(_data.text_steam_create_failed.format({"code": result}))
		return
	_lobby_id = lobby_id
	var peer: MultiplayerPeer = make_host_peer.call(lobby_id)
	if peer == null:
		_fail_open(_data.text_steam_create_failed.format({"code": last_error}))
		return
	_state = State.OPEN
	peer_opened.emit(peer)


func _on_lobby_joined(lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _state != State.JOINING or lobby_id != _lobby_id:
		_on_other_lobby_joined(lobby_id, response)
		return
	if response != ENTER_SUCCESS:
		_state = State.IDLE
		_lobby_id = 0
		match response:
			ENTER_FULL:
				open_failed.emit(_data.text_lobby_full)
			ENTER_DOESNT_EXIST:
				open_failed.emit(_data.text_lobby_gone)
			_:
				open_failed.emit(_data.text_lobby_join_failed.format({"code": response}))
		return
	if str(_steam.call(&"getLobbyData", lobby_id, KEY_RUN)) == VALUE_RUN_STARTED:
		_fail_open(_data.text_refused_started)
		return
	if int(_steam.call(&"getLobbyOwner", lobby_id)) == 0:
		_fail_open(_data.text_lobby_gone)
		return
	var peer: MultiplayerPeer = make_client_peer.call(lobby_id)
	if peer == null:
		_fail_open(_data.text_lobby_join_failed.format({"code": last_error}))
		return
	_state = State.OPEN
	peer_opened.emit(peer)


## A lobby_joined that is not the answer to the join under way. Kept only when it is the host's own join of the
## lobby it has (OPEN, same ID); while a create is under way it is held, since it may be the new lobby's own join
## arriving before lobby_created. Any other lobby this machine finds itself in is left at once: never half-joined.
func _on_other_lobby_joined(lobby_id: int, response: int) -> void:
	if response != ENTER_SUCCESS or lobby_id == 0:
		return
	if _state == State.OPEN and lobby_id == _lobby_id:
		return
	if _state == State.CREATING:
		_early_joins.append(lobby_id)
		return
	_steam.call(&"leaveLobby", lobby_id)


func _on_avatar_loaded(avatar_id: int, size: int, data: PackedByteArray) -> void:
	if size <= 0 or data.size() != size * size * 4:
		# Unusable: forget that it was asked for, so the next refresh asks again.
		_avatar_asked.erase(avatar_id)
		return
	var image: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_avatars[avatar_id] = texture
	avatar_ready.emit(avatar_id, texture)


func _fail_open(message: String) -> void:
	if _lobby_id != 0:
		_steam.call(&"leaveLobby", _lobby_id)
	_lobby_id = 0
	_state = State.IDLE
	open_failed.emit(message)


# ---- the real peers -------------------------------------------------------------------------------------------

func _make_steam_host_peer(lobby_id: int) -> MultiplayerPeer:
	var peer: MultiplayerPeer = _new_steam_peer()
	if peer == null:
		return null
	var err: int = int(peer.call(&"host_with_lobby", lobby_id))
	if err != OK:
		last_error = error_string(err)
		return null
	return peer


func _make_steam_client_peer(lobby_id: int) -> MultiplayerPeer:
	var peer: MultiplayerPeer = _new_steam_peer()
	if peer == null:
		return null
	var err: int = int(peer.call(&"connect_to_lobby", lobby_id))
	if err != OK:
		last_error = error_string(err)
		return null
	return peer


func _read_steam_peer_id(peer: MultiplayerPeer, peer_id: int) -> int:
	if peer != null and peer.has_method(&"get_steam_id_for_peer_id"):
		return int(peer.call(&"get_steam_id_for_peer_id", peer_id))
	return 0


func _new_steam_peer() -> MultiplayerPeer:
	if not ClassDB.class_exists(SINGLETON_PEER_CLASS):
		last_error = "SteamMultiplayerPeer is not loaded"
		return null
	return ClassDB.instantiate(SINGLETON_PEER_CLASS) as MultiplayerPeer
