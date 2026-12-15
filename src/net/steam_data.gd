class_name SteamData
extends Resource
## Steam settings read by the SteamService autoload (story 044). The App ID lives here, never in a
## script.

## Steam App ID that SteamService starts Steam with. GodotSteam writes it to the SteamAppId and
## SteamGameId environment variables before init, so no steam_appid.txt is needed. 0 or less means
## "not set": SteamService then stays unavailable and never calls Steam.
@export var app_id: int = 0
