extends Node
## Autoload `SteamService` (story 044). Starts Steam once through the GodotSteam GDExtension and offers
## the player's Steam name and ID. Steam is optional: callers ask is_available() first, and the game
## plays solo exactly the same without it.
##
## GodotSteam is reached only through Engine.get_singleton("Steam") and call(), never the bare `Steam`
## identifier, so this script parses and runs where the extension did not load (macOS, a failed library
## load, a future platform).
##
## Failed start: one line "Steam not available: <reason>", processing off, and nothing calls Steam
## again. Successful start: run_callbacks() every frame, also while the tree is paused (upgrade cards),
## and steamShutdown() once when this node is freed at exit.

const DATA_PATH: String = "res://assets/data/net/steam.tres"
const SINGLETON_NAME: StringName = &"Steam"
## steamInitEx "status" value for a successful init.
const INIT_OK: int = 0

## The GodotSteam singleton after a successful start; null otherwise, so nothing can reach it.
var _steam: Object = null
var _started: bool = false
var _available: bool = false
var _shut_down: bool = false
var _reason: String = ""
var _user_name: String = ""
var _steam_id: int = 0
var _app_id: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var steam: Object = Engine.get_singleton(SINGLETON_NAME) if Engine.has_singleton(SINGLETON_NAME) else null
	start(load(DATA_PATH) as SteamData, steam)
	# NOTIFICATION_READY turns processing on for every script with _process; keep it only while Steam runs.
	set_process(_available)


func _process(_delta: float) -> void:
	if _available:
		_steam.call(&"run_callbacks")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _available and not _shut_down:
		_shut_down = true
		_steam.call(&"steamShutdown")


## Starts Steam with the App ID in [param data] through [param steam], the GodotSteam singleton (null
## when the extension is not loaded). Runs once: any later call does nothing and returns the first
## result, so Steam is never initialised twice and never called again after a failure.
## Returns true when Steam is available.
func start(data: SteamData, steam: Object) -> bool:
	if _started:
		return _available
	_started = true
	if steam == null:
		return _fail("GodotSteam is not loaded")
	if data == null:
		return _fail("no SteamData (%s is missing or not SteamData)" % DATA_PATH)
	if data.app_id <= 0:
		return _fail("no App ID set in the Steam data (app_id = %d)" % data.app_id)
	var running: bool = steam.call(&"isSteamRunning")
	if not running:
		return _fail("Steam is not running")
	var init: Dictionary = steam.call(&"steamInitEx", data.app_id, false)
	var status: int = init.get("status", -1)
	if status != INIT_OK:
		return _fail("steamInitEx failed with status %d: %s" % [status, init.get("verbal", "")])
	_steam = steam
	_available = true
	_user_name = steam.call(&"getPersonaName")
	_steam_id = steam.call(&"getSteamID")
	_app_id = steam.call(&"getAppID")
	var subscribed: bool = steam.call(&"isSubscribed")
	print("Steam available: user \"%s\", Steam ID %d, App ID %d, subscribed to this App ID: %s"
			% [_user_name, _steam_id, _app_id, subscribed])
	set_process(true)
	return true


## True when Steam started. Ask this before any other call.
func is_available() -> bool:
	return _available


## Why Steam is not available; "" when it is (or before the start).
func get_unavailable_reason() -> String:
	return _reason


## The player's Steam name (persona name), read once at start; "" when Steam is not available.
func get_user_name() -> String:
	return _user_name if _available else ""


## The player's 64-bit Steam ID, read once at start; 0 when Steam is not available.
func get_steam_id() -> int:
	return _steam_id if _available else 0


## The App ID Steam reports as in use (getAppID), read once at start; 0 when Steam is not available.
func get_app_id() -> int:
	return _app_id if _available else 0


func _fail(reason: String) -> bool:
	_reason = reason
	_available = false
	_steam = null
	set_process(false)
	print("Steam not available: %s" % reason)
	return false
