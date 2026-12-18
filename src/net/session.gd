class_name SessionService
extends Node
## Autoload `Session` (story 045). The one place that owns the connection and the player list. Nothing else in the
## game creates or reads a network peer: the rest asks this node who is playing, which player is this machine,
## and whether this machine decides (is_authority()).
##
## Solo is a session with no peers. It has one player (id 1, slot 1), is_online() is false and is_authority() is
## true, so the game runs the same code with the host's rights and nothing is sent anywhere. This node answers
## that itself and never asks Godot: the engine's offline peer answers is_server() == true with unique id 1
## (checked on 4.7.2), but once a peer is closed the API has no peer at all, so only this node's answer is safe.
##
## Online, the host (peer id 1) decides. A client connects, introduces itself (protocol version, name), and is
## either accepted into the lobby or refused with a reason (the run has started, the game is full, a different
## version). The host owns the list and sends it whole to every client after each change (at most four small
## entries), so a client never works out the list from single events. The host's Start loads the game scene on
## every machine; each machine reports "loaded" once its level is ready, the host marks it and releases the first
## wave (all_players_loaded) when everybody has. Joining is only possible in the lobby (D2). A client that leaves
## or drops is removed and the run goes on; when the host leaves, or the connection to it is lost, every other
## machine ends the session, returns to the menu with a message and is solo again (D3).
##
## The transport is swappable: `transport` builds the peers. Story 046: `lan_transport` is ENet (LAN / direct) and
## `steam_transport` is Steam's (null without Steam); host_steam() / host_lan() and the joins pick one. Steam opens
## asynchronously (a lobby is created or joined first): session_opening, then session_opened or session_ended. Each
## player toggles Ready in the lobby; the host keeps the flags and sends them with the list, on LAN and Steam alike.
##
## The class name exists so other scripts can type a reference to the autoload without naming the autoload: a
## script that says `Session.` or `SteamService.` cannot be compiled by a `-s` probe (which compiles before the
## autoloads exist), and LevelRotation, which every capture scene and probe loads, must stay compilable there.
## Scripts the game scene pulls in fetch it with get_node("/root/Session") as SessionService.

## The session is open: the host's lobby is up, or this client has been accepted into the host's lobby.
signal session_opened
## A player is in the list (every player already in it, on a client's first list). Not emitted for the solo player.
signal player_joined(player: SessionPlayer)
## A player left or dropped. The record is the one the list had.
signal player_left(player: SessionPlayer)
## A player's loaded flag changed (after the host started the run).
signal player_loaded_changed(player: SessionPlayer)
## Every player has loaded the run; the first wave may start. Emitted on every machine.
signal all_players_loaded
## The host started the run; this machine is about to load the game scene.
signal run_started
## The online session is over and this machine is solo again. [param reason] is the message to show: the host
## left, the connection was lost, a join was refused or failed; "" when this machine left on purpose.
signal session_ended(reason: String)
## An asynchronous transport (Steam) started creating or joining a lobby. [param message] says so, for the menu.
signal session_opening(message: String)
## A player's ready flag changed in the lobby.
signal player_ready_changed(player: SessionPlayer)
## A player's Steam avatar arrived (see get_avatar()).
signal avatar_ready(steam_id: int, texture: Texture2D)

const DATA_PATH: String = "res://assets/data/net/session.tres"
## Peer id of the host. Also the id of the one player in a solo session.
const HOST_PEER_ID: int = 1
const REFUSE_FULL: String = "full"
const REFUSE_STARTED: String = "started"
const REFUSE_VERSION: String = "version"
const STEAM_SINGLETON: StringName = &"Steam"

## The settings and texts; loaded from DATA_PATH, replaceable before use (tests).
var data: SessionData
## Builds the peers. ENet by default; story 046 assigns the Steam transport here before host() or join().
var transport: SessionTransport = SessionTransport.new()
## LAN / direct: ENet (story 045). Always there.
var lan_transport: SessionTransport = null
## Steam lobbies (story 046); null when Steam is not running, and then only LAN / direct is offered.
var steam_transport: SteamTransport = null
## The Steam object attach_steam() hooked (its join_requested); let go of when this node is freed.
var _steam_object: Object = null

## The connection; null in solo. Never handed out.
var _peer: MultiplayerPeer = null
var _is_host: bool = false
## Client only: connecting or waiting to be accepted.
var _joining: bool = false
## An asynchronous transport is creating or joining a lobby; there is no peer yet.
var _opening: bool = false
## The lobby is open (host) or this client has been accepted (client).
var _opened: bool = false
var _leaving: bool = false
var _run_started: bool = false
## Story 053: from restart_run (or the host's restart reaching a client) until the new run's level has loaded here.
var _restarting: bool = false
## True when nobody is still loading. Solo: always true. Online: false from the moment the session opens until the
## host has seen every player loaded.
var _all_loaded: bool = true
## peer id -> SessionPlayer, in joining order.
var _players: Dictionary = {}
## Host only: peers connected but not yet introduced (peer id -> true).
var _pending: Dictionary = {}
## Changes with every session start and end, so a timer from an earlier session does nothing.
var _epoch: int = 0
var _pending_message: String = ""
var _last_error: String = ""
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0
## The loading screen covering the current load of the game scene, or null.
var _loading_screen: LoadingScreen = null


func _init() -> void:
	# A scene started directly (game.tscn, a capture scene) enters the tree before this autoload's _ready, and
	# asks for the data in its own _enter_tree: so the data is loaded here, not later.
	data = load(DATA_PATH) as SessionData
	lan_transport = transport


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		push_error("Session: %s is missing or not SessionData; using the built-in defaults." % DATA_PATH)
		data = SessionData.new()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_reset_to_solo()
	var steam: Object = _running_steam()
	if steam != null:
		attach_steam(steam)
	join_from_command_line(OS.get_cmdline_args() + OS.get_cmdline_user_args())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_detach_steam()
		return
	# The window was closed while hosting: tell the others (best effort) before the sockets go.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _peer != null and _is_host and _opened:
		for id: int in _client_ids():
			_rpc_host_left.rpc_id(id)
		_peer.poll()
		_peer.close()


# ---- questions the rest of the game asks ---------------------------------------------------------------

## True when this machine decides: solo, and the host online. Gameplay that changes shared state runs only here.
func is_authority() -> bool:
	return _peer == null or _is_host


## True while connected to a session (hosting or joined or joining); false in solo.
func is_online() -> bool:
	return _peer != null


## True from leave() until the session has ended (story 047): the connection is closing, so nothing more is sent on
## it (the player stream checks this; ENet logs an error for a packet sent to a peer that is disconnecting).
func is_leaving() -> bool:
	return _leaving


## True when this machine hosts an online session. False in solo (use is_authority() to ask who decides).
func is_host() -> bool:
	return _peer != null and _is_host


## True from the host's Start until the session ends or the game returns to the menu.
func is_run_started() -> bool:
	return _run_started


## True when no player is still loading (always true in solo). The first wave waits for this online.
func are_all_loaded() -> bool:
	return _all_loaded


## Peer id of this machine's player: 1 in solo and for the host, the connection's own id for a client.
func get_local_peer_id() -> int:
	if _peer == null or _is_host:
		return HOST_PEER_ID
	return multiplayer.get_unique_id()


## This machine's player. Null for a client that has not been accepted yet.
func get_local_player() -> SessionPlayer:
	return get_player(get_local_peer_id())


## The player with [param peer_id], or null.
func get_player(peer_id: int) -> SessionPlayer:
	return _players.get(peer_id) as SessionPlayer


## Everyone in the session ordered by colour slot (one player in solo).
func get_players() -> Array[SessionPlayer]:
	var list: Array[SessionPlayer] = []
	for player: SessionPlayer in _players.values():
		list.append(player)
	list.sort_custom(func(a: SessionPlayer, b: SessionPlayer) -> bool: return a.slot < b.slot)
	return list


## Number of players in the session.
func get_player_count() -> int:
	return _players.size()


## The colour of slot 1-4; white for a slot outside the data's colours.
func get_slot_color(slot: int) -> Color:
	if slot < 1 or slot > data.slot_colors.size():
		return Color.WHITE
	return data.slot_colors[slot - 1]


## Why the last host() or join() failed, as text; "" if none did.
func get_last_error() -> String:
	return _last_error


## Returns the message left for the menu (the host left, the connection was lost) and forgets it.
func take_pending_message() -> String:
	var message: String = _pending_message
	_pending_message = ""
	return message


# ---- commands ----------------------------------------------------------------------------------------------

## Opens a session on [param port] (0 = the data's port) with this machine as the host and only player. Returns
## OK, ERR_ALREADY_IN_USE when a session is open, or ERR_CANT_CREATE (see get_last_error()).
## An asynchronous transport (Steam) returns OK at once and the result follows as session_opened or session_ended.
func host(port: int = 0) -> Error:
	if _peer != null or _opening:
		return ERR_ALREADY_IN_USE
	var use_port: int = port if port > 0 else data.port
	if transport.is_async():
		return _begin_opening(true, "", use_port)
	var peer: MultiplayerPeer = transport.create_host(data, use_port)
	if peer == null:
		_last_error = transport.last_error
		return ERR_CANT_CREATE
	_open_as_host(peer, "port %d" % use_port)
	return OK


func _open_as_host(peer: MultiplayerPeer, where: String) -> void:
	_last_error = ""
	_epoch += 1
	_peer = peer
	_is_host = true
	_opened = true
	_all_loaded = false
	var me: SessionPlayer = get_local_player()
	me.is_ready = data.host_starts_ready
	me.steam_id = transport.get_local_platform_id()
	multiplayer.multiplayer_peer = peer
	_log("hosting on %s" % where)
	session_opened.emit()
	player_joined.emit(me)


## Starts connecting to the host at [param address]:[param port] (0 = the data's port). Returns at once: the
## result is session_opened, or session_ended with the reason. Returns OK, ERR_ALREADY_IN_USE, or
## ERR_CANT_CONNECT when the address cannot be used (see get_last_error()).
func join(address: String, port: int = 0) -> Error:
	if _peer != null or _opening:
		return ERR_ALREADY_IN_USE
	var use_port: int = port if port > 0 else data.port
	if transport.is_async():
		return _begin_opening(false, address.strip_edges(), use_port)
	var peer: MultiplayerPeer = transport.create_client(data, address.strip_edges(), use_port)
	if peer == null:
		_last_error = transport.last_error
		return ERR_CANT_CONNECT
	_open_as_client(peer, "%s:%d" % [address, use_port])
	return OK


func _open_as_client(peer: MultiplayerPeer, where: String) -> void:
	_last_error = ""
	_epoch += 1
	_peer = peer
	_is_host = false
	_joining = true
	_opened = false
	_all_loaded = false
	_players.clear()
	multiplayer.multiplayer_peer = peer
	_log("joining %s" % where)
	_give_up_joining(_epoch)


## Starts the run. Solo: loads the game scene. The host: tells every player, then loads it too. Returns OK,
## ERR_ALREADY_IN_USE when a run has started, or ERR_UNAUTHORIZED for a client (only the host starts).
func start_run() -> Error:
	if _run_started:
		return ERR_ALREADY_IN_USE
	if _peer != null and not (_is_host and _opened and not _leaving):
		return ERR_UNAUTHORIZED
	_run_started = true
	_all_loaded = _peer == null
	if _peer != null:
		transport.mark_run_started()
	for player: SessionPlayer in _players.values():
		player.loaded = false
	for id: int in _client_ids():
		_rpc_begin_run.rpc_id(id)
	_log("run started with %d player(s)" % _players.size())
	run_started.emit()
	_change_to_game()
	return OK


## Story 053 (online, the host only): restarts the run for everyone from the team results. Every machine unpauses
## and reloads the game scene, and the first wave waits for every player to load it again (all_players_loaded), as
## at the Start. A repeat (the results' buttons re-emit on each press) is ignored until the new run has loaded.
## Returns OK, ERR_BUSY for a repeat, or ERR_UNAUTHORIZED (solo, a client, no run, or leaving).
func restart_run() -> Error:
	if _peer == null or not _is_host or not _opened or not _run_started or _leaving:
		return ERR_UNAUTHORIZED
	if _restarting:
		return ERR_BUSY
	_begin_restart()
	for id: int in _client_ids():
		_rpc_restart_run.rpc_id(id)
	_log("run restarted with %d player(s)" % _players.size())
	_reload_game()
	return OK


## The host restarted the run: this client reloads the game scene too.
@rpc("authority", "call_remote", "reliable")
func _rpc_restart_run() -> void:
	if _peer == null or _is_host or not _run_started or _restarting:
		return
	_begin_restart()
	_log("run restarted by the host")
	_reload_game()


func _begin_restart() -> void:
	_restarting = true
	_all_loaded = false
	for player: SessionPlayer in _players.values():
		player.loaded = false


func _reload_game() -> void:
	get_tree().paused = false
	WorldTimeScale.set_scale(1.0, &"session")
	_change_to_game()


## The run's level is loaded on this machine (the game scene calls this once its level is ready). Online it tells
## the host; solo it does nothing.
func report_loaded() -> void:
	if _peer == null or not _run_started:
		return
	_restarting = false
	var me: SessionPlayer = get_local_player()
	if me == null or me.loaded:
		return
	if _is_host:
		_mark_loaded(HOST_PEER_ID)
	else:
		_rpc_loaded.rpc_id(HOST_PEER_ID)


## Leaves the session (a client) or closes it (the host, which sends everyone back to the menu). Waits for the
## goodbye to be acknowledged, at most the data's leave_flush_seconds, then session_ended is emitted with "".
## No-op in solo.
func leave() -> void:
	if _opening:
		_fail_opening("")
		return
	if _peer == null or _leaving:
		return
	_leaving = true
	if _opened:
		var waiting_for: Array[int] = []
		if _is_host:
			# The message ends each client's session by itself and the client closes its side; the host does not
			# cut anyone off, because a disconnect that arrives with the message can make ENet drop the message.
			waiting_for = _client_ids()
			for id: int in waiting_for:
				_rpc_host_left.rpc_id(id)
		else:
			# A client's connection reaches only the host, although get_peers() also lists the other clients.
			waiting_for = [HOST_PEER_ID]
			_peer.disconnect_peer(HOST_PEER_ID)
		await _wait_for_peers_to_go(waiting_for)
	_end_session("")


## Goes back to the menu: unpauses, restores the time scale, and (when no session is open) forgets that a run
## started. Called by the session itself when it ends during a run; a run's own "back to menu" can call it too.
func return_to_menu() -> void:
	if is_instance_valid(_loading_screen):
		_loading_screen.cancel()
	_loading_screen = null
	get_tree().paused = false
	WorldTimeScale.set_scale(1.0, &"session")
	if _peer == null:
		_run_started = false
		_all_loaded = true
	var err: Error = get_tree().change_scene_to_file(data.menu_scene)
	if err != OK:
		push_error("Session: cannot load the menu %s (%s)" % [data.menu_scene, error_string(err)])


# ---- host: peers coming and going -------------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	if _peer == null or not _is_host:
		return
	transport.configure_remote_peer(_peer, peer_id, data)
	_pending[peer_id] = true
	_drop_if_silent(peer_id, _epoch)


func _on_peer_disconnected(peer_id: int) -> void:
	if _peer == null or not _is_host or _leaving:
		return
	_pending.erase(peer_id)
	var player: SessionPlayer = get_player(peer_id)
	if player == null:
		return
	_players.erase(peer_id)
	_log("player left: %s (slot %d)" % [player.display_name, player.slot])
	player_left.emit(player)
	_broadcast_players()
	if _run_started:
		_check_all_loaded()


## A peer that connected and never introduced itself is cut off after the connect timeout.
func _drop_if_silent(peer_id: int, epoch: int) -> void:
	await _wait(data.connect_timeout_seconds)
	if epoch != _epoch or _peer == null or not _pending.has(peer_id):
		return
	_pending.erase(peer_id)
	_log_anomaly("peer %d connected and said nothing for %.1f s, dropped" % [peer_id, data.connect_timeout_seconds])
	_peer.disconnect_peer(peer_id, true)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(protocol_version: int, requested_name: String) -> void:
	if _peer == null or not _is_host or _leaving:
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	if not _pending.has(peer_id):
		return
	_pending.erase(peer_id)
	if protocol_version != data.protocol_version:
		_refuse(peer_id, REFUSE_VERSION)
		return
	if _run_started:
		_refuse(peer_id, REFUSE_STARTED)
		return
	if _players.size() >= data.max_players:
		_refuse(peer_id, REFUSE_FULL)
		return
	var slot: int = _lowest_free_slot()
	var steam_id: int = transport.get_remote_platform_id(_peer, peer_id)
	var player: SessionPlayer = SessionPlayer.new(peer_id, _player_name(steam_id, requested_name, slot), slot)
	player.steam_id = steam_id
	_players[peer_id] = player
	_log("player joined: %s (slot %d, id %d)" % [player.display_name, slot, peer_id])
	player_joined.emit(player)
	_broadcast_players()


func _refuse(peer_id: int, code: String) -> void:
	_log_anomaly("refused peer %d: %s" % [peer_id, code])
	_rpc_refused.rpc_id(peer_id, code)
	_cut_off_after_grace(peer_id, _epoch)


## The refused client closes its own connection on receiving the refusal; this only tidies up if it does not.
func _cut_off_after_grace(peer_id: int, epoch: int) -> void:
	await _wait(data.refuse_grace_seconds)
	if epoch != _epoch or _peer == null:
		return
	if multiplayer.get_peers().has(peer_id):
		_peer.disconnect_peer(peer_id, true)


func _lowest_free_slot() -> int:
	var taken: Array[int] = []
	for player: SessionPlayer in _players.values():
		taken.append(player.slot)
	for slot: int in range(1, data.max_players + 1):
		if not taken.has(slot):
			return slot
	return data.max_players


## A name a client asked for, cleaned: no control characters, cut to the data's length, a default when empty.
func _clean_name(raw: String, slot: int) -> String:
	var cleaned: String = raw.strip_edges().strip_escapes()
	if cleaned.length() > data.max_name_length:
		cleaned = cleaned.substr(0, data.max_name_length).strip_edges()
	if cleaned.is_empty():
		return data.default_name_format % slot
	return cleaned


## The name the host gives a player: on Steam, the name Steam reports for the Steam ID read from the connection;
## otherwise (LAN, or Steam does not know it) the name the player asked for. Cleaned and cut either way.
func _player_name(steam_id: int, requested_name: String, slot: int) -> String:
	var platform_name: String = transport.get_platform_name(steam_id) if steam_id != 0 else ""
	if not platform_name.strip_edges().is_empty():
		return _clean_name(platform_name, slot)
	return _clean_name(requested_name, slot)


func _client_ids() -> Array[int]:
	var ids: Array[int] = []
	if _peer == null or not _is_host:
		return ids
	for id: int in _players.keys():
		if id != HOST_PEER_ID:
			ids.append(id)
	return ids


## Sends the whole list to every accepted client.
func _broadcast_players() -> void:
	var snapshot: Array = []
	for player: SessionPlayer in get_players():
		snapshot.append({"id": player.peer_id, "name": player.display_name, "slot": player.slot, "loaded": player.loaded,
				"ready": player.is_ready, "steam_id": player.steam_id})
	for id: int in _client_ids():
		_rpc_player_list.rpc_id(id, snapshot)


# ---- host: loading ------------------------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_loaded() -> void:
	if _peer == null or not _is_host or not _run_started:
		return
	_mark_loaded(multiplayer.get_remote_sender_id())


func _mark_loaded(peer_id: int) -> void:
	var player: SessionPlayer = get_player(peer_id)
	if player == null or player.loaded:
		return
	player.loaded = true
	_log("loaded: %s" % player.display_name)
	player_loaded_changed.emit(player)
	_broadcast_players()
	_check_all_loaded()


func _check_all_loaded() -> void:
	if _all_loaded or not _run_started:
		return
	for player: SessionPlayer in _players.values():
		if not player.loaded:
			return
	_all_loaded = true
	_log("all %d player(s) loaded" % _players.size())
	for id: int in _client_ids():
		_rpc_all_loaded.rpc_id(id)
	all_players_loaded.emit()


# ---- client -------------------------------------------------------------------------------------------------

func _on_connected_to_server() -> void:
	if _peer == null or _is_host:
		return
	transport.configure_remote_peer(_peer, HOST_PEER_ID, data)
	_rpc_hello.rpc_id(HOST_PEER_ID, data.protocol_version, _requested_name())


func _on_connection_failed() -> void:
	if _peer != null and not _is_host:
		_end_session_later(data.text_connect_failed)


func _on_server_disconnected() -> void:
	if _peer == null or _is_host or _leaving:
		return
	if not _opened:
		_end_session_later(data.text_connect_failed)
	else:
		_end_session_later(data.text_connection_lost)


## Gives up on a join that has not been accepted within the connect timeout.
func _give_up_joining(epoch: int) -> void:
	await _wait(data.connect_timeout_seconds)
	if epoch == _epoch and _joining:
		_end_session(data.text_connect_failed)


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(code: String) -> void:
	if _peer == null or _is_host or not _joining:
		return
	var text: String = data.text_refused_other
	match code:
		REFUSE_FULL:
			text = data.text_refused_full.format({"max": data.max_players})
		REFUSE_STARTED:
			text = data.text_refused_started
		REFUSE_VERSION:
			text = data.text_refused_version
	_end_session_later(text)


## The host is closing the session on purpose. Ends this session at once with the "host left" message, so it does
## not depend on the disconnect that follows.
@rpc("authority", "call_remote", "reliable")
func _rpc_host_left() -> void:
	if _peer == null or _is_host or _leaving:
		return
	_end_session_later(data.text_host_left)


## The host's list. Replaces this client's list and raises the signals for what changed.
@rpc("authority", "call_remote", "reliable")
func _rpc_player_list(entries: Array) -> void:
	if _peer == null or _is_host:
		return
	var incoming: Dictionary = {}
	for entry: Variant in entries:
		var parsed: SessionPlayer = _player_from_entry(entry)
		if parsed == null:
			_log_anomaly("a malformed entry in the host's player list was skipped")
			continue
		incoming[parsed.peer_id] = parsed
	var before: Dictionary = _players
	var first_list: bool = not _opened
	_players = {}
	var joined: Array[SessionPlayer] = []
	var left: Array[SessionPlayer] = []
	var loaded_changed: Array[SessionPlayer] = []
	var ready_changed: Array[SessionPlayer] = []
	for id: int in incoming.keys():
		var player: SessionPlayer = incoming[id]
		_players[id] = player
		if not before.has(id):
			joined.append(player)
		else:
			if (before[id] as SessionPlayer).loaded != player.loaded:
				loaded_changed.append(player)
			if (before[id] as SessionPlayer).is_ready != player.is_ready:
				ready_changed.append(player)
	for id: int in before.keys():
		if not incoming.has(id):
			left.append(before[id])
	if first_list:
		_opened = true
		_joining = false
		_log("accepted: %d player(s), this machine is id %d" % [_players.size(), multiplayer.get_unique_id()])
		session_opened.emit()
	for player: SessionPlayer in left:
		player_left.emit(player)
	for player: SessionPlayer in joined:
		player_joined.emit(player)
	for player: SessionPlayer in loaded_changed:
		player_loaded_changed.emit(player)
	for player: SessionPlayer in ready_changed:
		player_ready_changed.emit(player)


## One entry of the host's list as a player; null when a field is missing or of the wrong type. The slot is kept in
## 1..max_players and the name is cleaned and cut like any other.
func _player_from_entry(entry: Variant) -> SessionPlayer:
	if not entry is Dictionary:
		return null
	var fields: Dictionary = entry
	var id: Variant = fields.get("id")
	var raw_name: Variant = fields.get("name")
	var raw_slot: Variant = fields.get("slot")
	var loaded: Variant = fields.get("loaded")
	var is_ready: Variant = fields.get("ready")
	var steam_id: Variant = fields.get("steam_id")
	if typeof(id) != TYPE_INT or typeof(raw_name) != TYPE_STRING or typeof(raw_slot) != TYPE_INT \
			or typeof(loaded) != TYPE_BOOL or typeof(is_ready) != TYPE_BOOL or typeof(steam_id) != TYPE_INT:
		return null
	if int(id) <= 0:
		return null
	var slot: int = clampi(int(raw_slot), 1, data.max_players)
	var player: SessionPlayer = SessionPlayer.new(int(id), _clean_name(str(raw_name), slot), slot)
	player.loaded = bool(loaded)
	player.is_ready = bool(is_ready)
	player.steam_id = int(steam_id)
	return player


@rpc("authority", "call_remote", "reliable")
func _rpc_begin_run() -> void:
	if _peer == null or _is_host or _run_started:
		return
	_run_started = true
	_all_loaded = false
	for player: SessionPlayer in _players.values():
		player.loaded = false
	_log("run started by the host")
	run_started.emit()
	_change_to_game()


@rpc("authority", "call_remote", "reliable")
func _rpc_all_loaded() -> void:
	if _peer == null or _is_host or _all_loaded:
		return
	_all_loaded = true
	all_players_loaded.emit()


# ---- ending ---------------------------------------------------------------------------------------------

## Ends the session once the engine callback that noticed the end has returned. Swapping the multiplayer peer and
## changing scene from inside SceneMultiplayer's own dispatch (an RPC handler, the disconnect signals) pulls the
## peer out from under the poll that is still running, so the four callbacks that reach the end of a session call
## this, not _end_session(). The epoch guard makes a deferred end that lands after the session was already ended, or
## after a new host() or join() began, do nothing.
func _end_session_later(reason: String) -> void:
	_end_session_if_current.call_deferred(reason, _epoch)


func _end_session_if_current(reason: String, epoch: int) -> void:
	if epoch == _epoch:
		_end_session(reason)

## Closes the connection, goes back to solo and tells everyone listening. [param reason] "" = this machine left on
## purpose. During a run, or when the current scene is not the menu, the game returns to the menu with the message.
func _end_session(reason: String) -> void:
	if _peer == null:
		return
	var was_running: bool = _run_started
	var peer: MultiplayerPeer = _peer
	_peer = null
	_epoch += 1
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer.close()
	transport.close()
	_reset_to_solo()
	_log("session ended: \"%s\"" % reason)
	session_ended.emit(reason)
	var scene: Node = get_tree().current_scene
	var in_menu: bool = scene != null and scene.scene_file_path == data.menu_scene
	if was_running or not in_menu:
		_pending_message = reason
		return_to_menu()


## Back to a solo session: one local player, nothing pending, nothing waiting.
func _reset_to_solo() -> void:
	_players.clear()
	_pending.clear()
	_is_host = false
	_joining = false
	_opening = false
	_opened = false
	_leaving = false
	_run_started = false
	_restarting = false
	_all_loaded = true
	_players[HOST_PEER_ID] = SessionPlayer.new(HOST_PEER_ID, _local_name(1), 1)
	# A plain host() / join() after a Steam session is LAN / direct again.
	if lan_transport != null:
		transport = lan_transport


## Waits until none of [param ids] is connected any more, at most leave_flush_seconds of real time.
func _wait_for_peers_to_go(ids: Array[int]) -> void:
	var deadline: int = Time.get_ticks_msec() + roundi(data.leave_flush_seconds * 1000.0)
	while _peer != null and Time.get_ticks_msec() < deadline:
		var connected: PackedInt32Array = multiplayer.get_peers()
		var any: bool = false
		for id: int in ids:
			any = any or connected.has(id)
		if not any:
			return
		await get_tree().process_frame


# ---- story 046: Steam, LAN / direct, ready ------------------------------------------------------------------

## True while Steam is creating or joining a lobby: no connection yet, and Leave cancels it.
func is_opening() -> bool:
	return _opening


## True when Steam is running, so the menu can offer a Steam lobby and invites.
func has_steam() -> bool:
	return steam_transport != null


## Which way the current (or last) session runs, for the lobby screen: a Steam lobby or LAN / direct.
func get_transport_label() -> String:
	return transport.get_label(data)


## True when friends can be invited to this session through Steam (a Steam lobby is open).
func can_invite() -> bool:
	return _peer != null and transport.can_invite()


## Opens Steam's invite dialog for this lobby. Returns "" when it opened, otherwise the message to show.
func invite_friends() -> String:
	if _peer == null:
		return data.text_invite_unavailable
	return transport.open_invite_dialog(data)


## The Steam avatar of [param steam_id] once loaded; null before that (it is asked for, and avatar_ready follows),
## for 0, and without Steam.
func get_avatar(steam_id: int) -> Texture2D:
	if steam_id == 0 or steam_transport == null:
		return null
	return steam_transport.get_avatar(steam_id)


## True when every player has pressed Ready (always true in solo). The lobby's Start waits for it; start_run()
## itself does not, so solo and the story 045 probes start without a ready step.
func are_all_ready() -> bool:
	if _peer == null:
		return true
	if not _opened:
		return false
	for player: SessionPlayer in _players.values():
		if not player.is_ready:
			return false
	return true


## Marks this machine's player ready or not. Only in the lobby: online, accepted, before the run. The host keeps the
## flags and sends them with the list, so every screen shows the same, on LAN and Steam alike.
func set_ready(is_ready: bool) -> void:
	if _peer == null or not _opened or _run_started or _leaving:
		return
	if _is_host:
		_apply_ready(HOST_PEER_ID, is_ready)
	else:
		_rpc_set_ready.rpc_id(HOST_PEER_ID, is_ready)


## Hosts a friends-only Steam lobby for the data's max players. Returns OK at once: session_opening now, then
## session_opened or session_ended with the reason. ERR_UNAVAILABLE when Steam is not running (see get_last_error()).
func host_steam() -> Error:
	if steam_transport == null:
		_last_error = data.text_steam_not_running
		return ERR_UNAVAILABLE
	if _peer != null or _opening:
		return ERR_ALREADY_IN_USE
	transport = steam_transport
	return host()


## Joins the Steam lobby [param lobby_id] (an invite, "Join game", a +connect_lobby launch). Like host_steam().
func join_steam_lobby(lobby_id: int) -> Error:
	if steam_transport == null:
		_last_error = data.text_steam_not_running
		return ERR_UNAVAILABLE
	if _peer != null or _opening:
		return ERR_ALREADY_IN_USE
	transport = steam_transport
	return join(str(lobby_id))


## Hosts over LAN / direct (ENet, story 045) on [param port].
func host_lan(port: int = 0) -> Error:
	if _peer != null or _opening:
		return ERR_ALREADY_IN_USE
	transport = lan_transport
	return host(port)


## Joins over LAN / direct (ENet, story 045).
func join_lan(address: String, port: int = 0) -> Error:
	if _peer != null or _opening:
		return ERR_ALREADY_IN_USE
	transport = lan_transport
	return join(address, port)


## Uses [param steam] (the GodotSteam singleton, or a probe's stand-in with the same names) for Steam lobbies,
## invites and "Join game". Called at start when SteamService has Steam running. Runs once: a second call is ignored.
func attach_steam(steam: Object) -> void:
	if steam_transport != null:
		_log("attach_steam: Steam is already attached, the second call is ignored")
		return
	_steam_object = steam
	steam_transport = SteamTransport.new(steam)
	steam_transport.avatar_ready.connect(_on_transport_avatar_ready)
	_bind_transport(steam_transport)
	if steam.has_signal(&"join_requested"):
		steam.connect(&"join_requested", _on_join_requested)


## Joins the lobby named by "+connect_lobby <id>" in [param args] (Steam launches the game this way when an invite or
## "Join game" is accepted while it is closed), or else in Steam's own launch command line. The join starts once the
## first scene is up. Without Steam, the menu is left a message instead. Returns the lobby ID found, 0 for none.
func join_from_command_line(args: PackedStringArray) -> int:
	var lobby_id: int = parse_connect_lobby(args, data.connect_lobby_switch)
	if lobby_id == 0 and steam_transport != null:
		lobby_id = parse_connect_lobby(steam_transport.get_launch_command_line().split(" ", false), data.connect_lobby_switch)
	if lobby_id == 0:
		return 0
	_log("launched to join Steam lobby %d" % lobby_id)
	if steam_transport == null:
		_pending_message = data.text_invite_needs_steam
		return lobby_id
	_join_launch_lobby.call_deferred(lobby_id)
	return lobby_id


## The lobby ID after [param switch_name] in [param args]; 0 when the switch is missing or not followed by a positive
## whole number.
static func parse_connect_lobby(args: PackedStringArray, switch_name: String) -> int:
	for i: int in range(args.size() - 1):
		if args[i] != switch_name:
			continue
		var value: String = args[i + 1].strip_edges()
		if value.is_valid_int() and value.to_int() > 0:
			return value.to_int()
	return 0


func _join_launch_lobby(lobby_id: int) -> void:
	_join_or_report(lobby_id, "the +connect_lobby launch")


## A friend's invite accepted, or "Join game" from the friends list, while the game runs. Ignored (and logged) in a run
## (joins happen in the lobby, D2) and while a leave or an open is under way; in another open lobby, that one is
## left first.
func _on_join_requested(lobby_id: int, friend_id: int) -> void:
	_log("Steam join request: lobby %d (through %d)" % [lobby_id, friend_id])
	if _run_started:
		_log_anomaly("Steam join request for lobby %d during a run, ignored (joins happen in the lobby)" % lobby_id)
		return
	if _leaving or _opening:
		_log("Steam join request for lobby %d ignored: a leave or an open is under way" % lobby_id)
		return
	if _peer != null and transport == steam_transport and steam_transport.get_lobby_id() == lobby_id:
		return
	if _peer != null:
		await leave()
	_join_or_report(lobby_id, "the join request")


## Joins [param lobby_id]. A failure with a reason ends the attempt with that message; finding another session open
## or opening (ERR_ALREADY_IN_USE, which sets no reason) is only logged, never shown as a failure.
func _join_or_report(lobby_id: int, what: String) -> void:
	var err: Error = join_steam_lobby(lobby_id)
	if err == OK:
		return
	if err == ERR_ALREADY_IN_USE:
		_log("%s for lobby %d ignored: a session is open or opening" % [what, lobby_id])
		return
	session_ended.emit(_last_error)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_ready(is_ready: bool) -> void:
	if _peer == null or not _is_host or _run_started or _leaving:
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	var player: SessionPlayer = get_player(peer_id)
	if player == null:
		_log_anomaly("ready from peer %d, which is not in the lobby, ignored" % peer_id)
		return
	if player.is_ready == is_ready:
		return
	_apply_ready(peer_id, is_ready)


func _apply_ready(peer_id: int, is_ready: bool) -> void:
	var player: SessionPlayer = get_player(peer_id)
	if player == null or player.is_ready == is_ready:
		return
	player.is_ready = is_ready
	_log("%s: %s" % [player.display_name, "ready" if is_ready else "not ready"])
	player_ready_changed.emit(player)
	_broadcast_players()


func _begin_opening(as_host: bool, address: String, port: int) -> Error:
	_bind_transport(transport)
	var err: Error = transport.begin_host(data, port) if as_host else transport.begin_client(data, address, port)
	if err != OK:
		_last_error = transport.last_error
		return ERR_CANT_CREATE if as_host else ERR_CANT_CONNECT
	_last_error = ""
	_epoch += 1
	_opening = true
	_is_host = as_host
	_log("opening (%s): %s" % [transport.get_label(data), "new lobby" if as_host else "lobby " + address])
	session_opening.emit(data.text_opening_host if as_host else data.text_opening_join)
	_give_up_opening(_epoch)
	return OK


func _bind_transport(t: SessionTransport) -> void:
	if not t.peer_opened.is_connected(_on_transport_opened):
		t.peer_opened.connect(_on_transport_opened)
		t.open_failed.connect(_on_transport_failed)


func _on_transport_opened(peer: MultiplayerPeer) -> void:
	if not _opening or _peer != null:
		peer.close()
		return
	_opening = false
	if _is_host:
		_open_as_host(peer, transport.get_label(data))
	else:
		_open_as_client(peer, transport.get_label(data))


func _on_transport_failed(message: String) -> void:
	if _opening:
		_fail_opening(message)


func _on_transport_avatar_ready(steam_id: int, texture: Texture2D) -> void:
	avatar_ready.emit(steam_id, texture)


## Gives up on a lobby Steam has not created or joined within the data's open timeout.
func _give_up_opening(epoch: int) -> void:
	await _wait(data.open_timeout_seconds)
	if epoch == _epoch and _opening:
		_fail_opening(data.text_steam_timeout)


## An open that never became a session: the transport lets go of its lobby, this machine is solo again, and the
## menu shows [param reason] ("" = the player cancelled). Nothing is left half-joined.
func _fail_opening(reason: String) -> void:
	_opening = false
	_epoch += 1
	transport.close()
	_reset_to_solo()
	_last_error = reason
	_log("session not opened: \"%s\"" % reason)
	session_ended.emit(reason)
	var scene: Node = get_tree().current_scene
	if scene == null or scene.scene_file_path != data.menu_scene:
		_pending_message = reason
		return_to_menu()


## Lets go of the Steam object's signals (the Steam singleton outlives this node at exit).
func _detach_steam() -> void:
	if steam_transport != null:
		steam_transport.detach()
	if _steam_object != null and _steam_object.is_connected(&"join_requested", _on_join_requested):
		_steam_object.disconnect(&"join_requested", _on_join_requested)


## The GodotSteam singleton when SteamService (story 044) has Steam running; null otherwise. SteamService owns the
## start; this only reaches the same singleton by name, as SteamService does.
func _running_steam() -> Object:
	var service: Node = get_node_or_null("/root/SteamService")
	if service == null or not service.is_available():
		return null
	return Engine.get_singleton(STEAM_SINGLETON) if Engine.has_singleton(STEAM_SINGLETON) else null


# ---- names, scenes, logging ---------------------------------------------------------------------------

## This machine's player name: the Steam name when Steam runs, otherwise "Player <slot>".
func _local_name(slot: int) -> String:
	var steam_name: String = _steam_name()
	return steam_name if steam_name != "" else data.default_name_format % slot


## The name a client sends: its Steam name, or "" so the host names it by its slot.
func _requested_name() -> String:
	return _steam_name()


## The Steam name when the SteamService autoload (story 044) has Steam running, otherwise "". Reached by path, not
## by the autoload's name, for the compile reason in the header.
func _steam_name() -> String:
	var steam: Node = get_node_or_null("/root/SteamService")
	if steam != null and steam.is_available():
		return steam.get_user_name()
	return ""


## Loads the game scene under the loading screen (data.loading_screen_scene), which lives on the root so it outlives
## the scene change. A load already under way is left to finish: it loads the same scene. Without a loading screen the
## scene changes directly.
func _change_to_game() -> void:
	if is_instance_valid(_loading_screen) and _loading_screen.is_loading():
		return
	var packed: PackedScene = load(data.loading_screen_scene) as PackedScene if data.loading_screen_scene != "" else null
	_loading_screen = packed.instantiate() as LoadingScreen if packed != null else null
	if _loading_screen != null:
		get_tree().root.add_child(_loading_screen)
		_loading_screen.load_scene(data.game_scene)
		return
	var err: Error = get_tree().change_scene_to_file(data.game_scene)
	if err != OK:
		push_error("Session: cannot load the game %s (%s)" % [data.game_scene, error_string(err)])


## Real seconds (the tree's pause and the game's time scale do not stretch a network timeout).
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _log(text: String) -> void:
	if data.log_events:
		print("SESSION %s" % text)


## Odd things a stranger can cause (refusals, silent peers): one line per interval, the rest counted.
func _log_anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var more: String = " (and %d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	push_warning("Session: %s%s" % [text, more])
