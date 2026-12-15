class_name SessionTransport
extends RefCounted
## How the Session reaches other machines (story 045). This base class is ENet over UDP, and it opens at once:
## create_host() and create_client() return the peer straight away.
##
## Story 046 adds asynchronous transports (SteamTransport: a Steam lobby is created or joined first, and Steam answers
## frames later). Such a transport answers is_async() true; the Session then calls begin_host() or begin_client() and
## waits for peer_opened or open_failed. The other methods below have ENet's answers (no lobby, no invites, no
## avatars) and are overridden where a transport has more.
##
## Only the Session talks to a transport. It returns plain MultiplayerPeer objects, so every transport is used
## through the same high-level multiplayer API (RPCs, peer_connected, peer_disconnected).

## An asynchronous open finished: [param peer] is the host's or client's peer, ready to be used.
signal peer_opened(peer: MultiplayerPeer)
## An asynchronous open failed. [param message] is the plain text to show the player.
signal open_failed(message: String)
## A player's avatar arrived. [param platform_id] is the player's Steam ID.
signal avatar_ready(platform_id: int, texture: Texture2D)

## Why the last create_host() or create_client() returned null; "" before any failure.
var last_error: String = ""


## Opens a host on [param port]. Returns the peer, or null (see last_error) when it cannot listen.
func create_host(data: SessionData, port: int) -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, data.max_connections)
	if err != OK:
		last_error = "%s (UDP port %d)" % [error_string(err), port]
		return null
	return peer


## Starts connecting to [param address]:[param port]. Returns the peer, or null (see last_error) when the
## address cannot be used. A returned peer is only connecting: the result arrives as the multiplayer API's
## connected_to_server or connection_failed.
func create_client(_data: SessionData, address: String, port: int) -> MultiplayerPeer:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err != OK:
		last_error = "%s (%s:%d)" % [error_string(err), address, port]
		return null
	return peer


## Applies the drop timeout to the connection with [param peer_id], called once that peer is connected. A
## transport without such a setting does nothing.
func configure_remote_peer(peer: MultiplayerPeer, peer_id: int, data: SessionData) -> void:
	var enet: ENetMultiplayerPeer = peer as ENetMultiplayerPeer
	if enet == null:
		return
	var remote: ENetPacketPeer = enet.get_peer(peer_id)
	if remote == null:
		return
	var milliseconds: int = roundi(data.drop_timeout_seconds * 1000.0)
	remote.set_timeout(data.enet_timeout_limit, milliseconds, milliseconds)
	# ENet sends the throttle settings to the other end as well. See SessionData.enet_throttle_deceleration.
	remote.throttle_configure(data.enet_throttle_interval_ms, data.enet_throttle_acceleration,
			data.enet_throttle_deceleration)


## True when hosting and joining go through begin_host() / begin_client() and the result arrives later as
## peer_opened or open_failed. ENet: false.
func is_async() -> bool:
	return false


## Starts opening a host (asynchronous transports). ENet opens at once with create_host(), so this refuses.
func begin_host(_data: SessionData, _port: int) -> Error:
	last_error = "this transport opens at once (create_host)"
	return ERR_UNAVAILABLE


## Starts joining [param address] (asynchronous transports). ENet uses create_client(), so this refuses.
func begin_client(_data: SessionData, _address: String, _port: int) -> Error:
	last_error = "this transport opens at once (create_client)"
	return ERR_UNAVAILABLE


## The session is over (left, ended, refused, failed): let go of what the transport holds besides the peer, which the
## Session closes itself. ENet holds nothing else.
func close() -> void:
	pass


## The host started the run. ENet: nothing to do (the Session refuses late joiners itself).
func mark_run_started() -> void:
	pass


## Words for the lobby screen and the menu: which way this session runs.
func get_label(data: SessionData) -> String:
	return data.text_transport_lan


## The platform account (Steam ID) behind the remote [param peer_id], read from the connection, never from what the
## peer says. 0 when the transport has none (ENet).
func get_remote_platform_id(_peer: MultiplayerPeer, _peer_id: int) -> int:
	return 0


## This machine's platform account (Steam ID); 0 when the transport has none (ENet).
func get_local_platform_id() -> int:
	return 0


## The name the platform knows for [param platform_id] (Steam: getFriendPersonaName); "" when none (ENet).
func get_platform_name(_platform_id: int) -> String:
	return ""


## True when friends can be invited through the platform (an open Steam lobby). ENet: false.
func can_invite() -> bool:
	return false


## Opens the platform's invite dialog. Returns "" when it opened, otherwise the message to show.
func open_invite_dialog(data: SessionData) -> String:
	return data.text_invite_unavailable


## The avatar of [param platform_id] when loaded; otherwise asks for it (avatar_ready follows) and returns null.
## ENet: always null.
func get_avatar(_platform_id: int) -> Texture2D:
	return null
