# GodotSteam — Plugin Reference

Last verified: 2026-12-13 | Engine: Godot 4.7.2 | Plugin: GodotSteam GDExtension 4.24 | Story: 044

This is the project's only source for the Steam binding. Every name below was read
from the release itself (its files, its source at the release tag, and its bundled
class docs) on 2026-12-13. Nothing here comes from memory. A call not listed here is
**NOT SOURCEABLE** until it is read from the same sources and added.

## The build in use

| Field | Value | Source (checked 2026-12-13) |
|---|---|---|
| Release | **GodotSteam GDExtension 4.24**, tag `v4.24-gde`, published 2026-11-07 | https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24-gde |
| Download | `godotsteam-4.24-gdextension-plugin-4.4.zip`, 27 431 841 bytes, sha256 `d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7` | the same release page |
| Engine support | "Works on any Godot version 4.4 and up." The `.gdextension` file says `compatibility_minimum = "4.4"` | release notes; `addons/godotsteam/godotsteam.gdextension` |
| Steamworks SDK | **1.65** (release title "Godot 4.4+ - Steamworks 1.65 - GodotSteam GDExtension 4.24"). The readme's table: SDK 1.65 needs GodotSteam 4.21 or newer | release page; `readme.md` at the tag |
| Source | tag `v4.24-gde`, commit `8b03b3afb88e4d750711caafcc127f546f9bf9ba` (2026-11-06) | https://codeberg.org/godotsteam/godotsteam/src/tag/v4.24-gde |
| Licence | **MIT**, "Copyright (c) 2015-Current \| GP Garcia, Chris Ridenour, and Contributors" (`addons/godotsteam/license.md`). The Steam API libraries are Valve's redistributables from the Steamworks SDK | `license.md` in the zip |
| Home | Moved from GitHub to Codeberg. The GitHub repository's readme now says only "This repository has been moved to Codeberg" | https://github.com/GodotSteam/GodotSteam (tag `v4.24`) |

**Loads in 4.7.2, checked:**
- Linux x86_64, headless, in the cloud on 2026-12-13 (`.scratch/probes/p044load.gd`):
  - `Engine.has_singleton("Steam")` is true;
  - `ClassDB.class_exists("SteamMultiplayerPeer")` is true;
  - `get_godotsteam_version()` returns `"4.24"`.
- Windows x86_64: not checkable from the cloud. Abdul's PC is the check (story 044).

**Other builds on the same page, not used:**
- `v4.24`: a pre-compiled *editor* with GodotSteam built in as a module, for Godot 4.7.2 (`win64-g472-s165-gs424-editor.tar.xz`). It would replace the project's editor.
- The older GDExtension zips (4.20.1 to 4.23.2) all say "Godot 4.4+".

**The separate MultiplayerPeer project** (https://codeberg.org/godotsteam/multiplayerpeer/releases) has only module builds. The newest, `v4.16.2`, is for Godot 4.5.1, with no GDExtension. It is **not** needed: the GDExtension 4.24 carries its own `SteamMultiplayerPeer` (below).

### What is installed in `addons/godotsteam/`

Only the Windows x86_64 and Linux x86_64 files of the zip:
- `godotsteam.gdextension`, trimmed to those two platforms;
- `win64/`: `libgodotsteam.windows.template_debug.x86_64.dll`, `…template_release.x86_64.dll`, `steam_api64.dll`;
- `linux64/`: `libgodotsteam.linux.template_debug.x86_64.so`, `…template_release.x86_64.so`, `libsteam_api.so`;
- `license.md`, `readme.md`.

**Left out:**
- the 32-bit, ARM64, Android and macOS libraries;
- the optional updater editor plugin (`plugin.cfg`, `godotsteam_plugin.gd`, `editor/`). Its `plugin.cfg` says it "is not required to use Steamworks functionality". When enabled, it calls the Asset Library over the network on every editor start and can overwrite the addon.

`.gitignore` ignores `*.dll` and `*.so` project-wide. Two negations keep `addons/godotsteam/**` libraries in git.

**Updating:** download the next `-gde` zip from the releases page. Copy the same files over and keep the trimmed `.gdextension`. Then re-run the load probe and update this page.

## How the game reaches Steam

- GodotSteam registers two engine singletons, `Steam` and `SteamProjectSettings`, at `MODULE_INITIALIZATION_LEVEL_CORE` (`register_types.cpp`).
- `SteamMultiplayerPeer` and `SteamPacketPeer` are registered at the SCENE level.
- **Project rule (story 044):** game code reaches Steam only through the `SteamService` autoload. `SteamService` uses `Engine.has_singleton("Steam")` and `Engine.get_singleton("Steam")`, never the bare `Steam` identifier. A script naming `Steam` directly would fail to parse wherever the extension did not load (macOS, a missing DLL).
- Every caller asks `SteamService.is_available()` first.

## Calls this epic needs

Signatures as `doc_classes/Steam.xml` gives them at the tag, with its own words where they matter.

### Start, callbacks, stop

| Call | Signature | Notes from the source |
|---|---|---|
| `steamInitEx` | `steamInitEx(app_id: int = 0, embed_callbacks: bool = false) -> Dictionary` | Returns `{"status": int, "verbal": String}`. Status is `STEAM_API_INIT_RESULT_OK` 0, `_FAILED_GENERIC` 1, `_NO_STEAM_CLIENT` 2, `_VERSION_MISMATCH` 3. A non-zero `app_id` is written to the `SteamAppId` and `SteamGameId` environment variables before `SteamAPI_InitEx`, so no `steam_appid.txt` is needed (`godotsteam.cpp`). With `app_id` 0 it uses the project setting below. A second call after a success is an engine error ("Steam is already initialized.") |
| `steamInit` | `steamInit(app_id: int = 0, embed_callbacks: bool = false) -> bool` | The same, without the reason. Not used: the reason is what `SteamService` logs |
| `isSteamRunning` | `isSteamRunning() -> bool` | "Check if the Steam client is running." Answers before init: false in the cloud, with no SDK output |
| `run_callbacks` | `run_callbacks() -> void` | "Must be placed in your _process function." Does nothing before a successful init or when callbacks are embedded (`godotsteam.cpp`) |
| `steamShutdown` | `steamShutdown() -> void` | "Shuts down the Steamworks API, releases pointers and frees memory." |
| `restartAppIfNecessary` | `restartAppIfNecessary(app_id: int) -> bool` | Relaunches through Steam when not started by Steam. Not used in development: it would relaunch every editor run |
| `get_godotsteam_version` | `get_godotsteam_version() -> String` | `"4.24"` |

**Without Steam:** in the cloud (no client), `steamInitEx` returned `status` 1 with `verbal` "Failed to load module '/root/.steam/sdk64/steamclient.so'". Before that, the SDK printed its own `[S_API]` and `dlopen` lines to stdout. `SteamService` asks `isSteamRunning()` first, so it never reaches that path without a client.

### The user, the app, the overlay

| Call | Signature | Notes |
|---|---|---|
| `getPersonaName` | `getPersonaName() -> String` | The current user's display name |
| `getSteamID` | `getSteamID() -> int` | The current user's Steam ID (ID64) |
| `getFriendPersonaName` | `getFriendPersonaName(steam_id: int) -> String` | Another user's name; known only for friends, lobby members and similar |
| `getAppID` | `getAppID() -> int` | "Gets the App ID of the current process." |
| `isSubscribed` | `isSubscribed() -> bool` | "True if the active user owns the current app ID" |
| `loggedOn` | `loggedOn() -> bool` | Whether the client is connected to Steam's servers |
| `isOverlayEnabled` | `isOverlayEnabled() -> bool` | "The overlay process could take a few seconds to start and hook the game process, so this function will initially return false while the overlay is loading." |
| `activateGameOverlay` | `activateGameOverlay(type: String = "") -> void` | Optional dialog: "Friend, Community, Players, Settings, OfficialGameGroup, Stats, Achievements, or LobbyInvite" |
| `activateGameOverlayInviteDialog` | `activateGameOverlayInviteDialog(lobby_id: int) -> void` | Opens the invite dialog for that lobby |
| signal `overlay_toggled` | `overlay_toggled(active: bool, user_initiated: bool, app_id: int)` | "Posted when the Steam Overlay activates or deactivates." |

### Lobbies and invites (story 046)

| Call | Signature | Notes |
|---|---|---|
| `createLobby` | `createLobby(lobby_type: int, max_members: int = 2) -> void` | Fires `lobby_created`, `lobby_joined` and `lobby_data_update`. Types: `LOBBY_TYPE_PRIVATE` 0, `LOBBY_TYPE_FRIENDS_ONLY` 1 (enum `LobbyType`) |
| `joinLobby` | `joinLobby(steam_lobby_id: int) -> void` | |
| `leaveLobby` | `leaveLobby(steam_lobby_id: int) -> void` | Others get `lobby_chat_update` |
| `inviteUserToLobby` | `inviteUserToLobby(steam_lobby_id: int, steam_id_invitee: int) -> bool` | An invite accepted while the game is closed launches it with the command line parameter `+connect_lobby <64-bit lobby ID>` |
| `getNumLobbyMembers` | `getNumLobbyMembers(steam_lobby_id: int) -> int` | Call before `getLobbyMemberByIndex` |
| `getLobbyMemberByIndex` | `getLobbyMemberByIndex(steam_lobby_id: int, member: int) -> int` | |
| `getLobbyOwner` | `getLobbyOwner(steam_lobby_id: int) -> int` | Ownership passes on automatically when the owner leaves |
| `setLobbyData` / `getLobbyData` | `setLobbyData(steam_lobby_id: int, key: String, value: String) -> bool` / `getLobbyData(steam_lobby_id: int, key: String) -> String` | Only the owner sets |
| `setLobbyJoinable` | `setLobbyJoinable(steam_lobby_id: int, joinable: bool) -> bool` | |
| signal `lobby_created` | `lobby_created(connect: int, lobby_id: int)` | |
| signal `lobby_joined` | `lobby_joined(lobby: int, permissions: int, locked: bool, response: int)` | |
| signal `join_requested` | `join_requested(lobby_id: int, steam_id: int)` | A friend's invite or "Join game" while the game runs |
| signal `lobby_chat_update` | `lobby_chat_update(lobby_id: int, changed_id: int, making_change_id: int, chat_state: int)` | Joins and leaves |
| signal `lobby_data_update` | `lobby_data_update(success: int, lobby_id: int, member_id: int)` | |
| signal `lobby_invite` | `lobby_invite(inviter: int, lobby: int, game: int)` | Steam's own UI also shows the invite |

### The multiplayer peer: `SteamMultiplayerPeer` (`inherits="MultiplayerPeer"`)

"Provides a bridge between Steam Networking Sockets and Godot's high level [MultiplayerAPI]." It is set as `multiplayer.multiplayer_peer` like any other peer (`doc_classes/SteamMultiplayerPeer.xml`).

| Method | Signature | Notes |
|---|---|---|
| `host_with_lobby` | `host_with_lobby(lobby_id: int) -> int` | "You must have created a lobby with Steam.createLobby prior to calling this." Calls `create_host`, then `add_peer` for every member |
| `connect_to_lobby` | `connect_to_lobby(lobby_id: int) -> int` | Finds the owner, then `create_client` to the host, then `add_peer` for the other members. `ERR_ALREADY_IN_USE` unless disconnected |
| `create_host` | `create_host(virtual_port: int = 0) -> int` | Unique ID 1 |
| `create_client` | `create_client(steam_id: int, virtual_port: int = 0) -> int` | |
| `add_peer` | `add_peer(steam_id: int, virtual_port: int = 0) -> int` | Runs `Steam.connectP2P` |
| `get_peer` | `get_peer(peer_id: int) -> SteamPacketPeer` | |
| `get_peer_id_for_steam_id` | `get_peer_id_for_steam_id(steam_id: int) -> int` | |
| `get_steam_id_for_peer_id` | `get_steam_id_for_peer_id(peer_id: int) -> int` | |

Members: `debug_level` (int, 0), `no_delay` (bool, false), `no_nagle` (bool, false), `server_relay` (bool, false). It declares no signals of its own; Godot's `MultiplayerAPI` signals apply.

The `v4.24` changelog line in the readme: "Fixed: peer ID claim during setup and bad peer rejection".

### Project settings GodotSteam adds

From `godotsteam_project_settings.cpp`, all off or 0 by default. The project leaves them unset: `SteamService` owns the start.

| Setting | Meaning |
|---|---|
| `steam/initialization/app_data/app_id` (and `app_type`, `demo_id`, `playtest_id`, `tool_id`) | The App ID used when `steamInitEx` is given 0 |
| `steam/initialization/processes/initialize_on_startup` | "Initialize Steamworks early in the boot-up chain. Can fix Steam overlay issues when running the project from the editor for some people." It calls `steamInitEx()` at CORE level, before any scene, and never in the editor itself (`register_types.cpp`) |
| `steam/initialization/processes/embed_callbacks` | Runs the callbacks internally, with no `run_callbacks` needed |
| `steam/multiplayer_peer/max_channels` | Default 4 |
| `steam/settings/enable_debug` | Turns on Steam's warning-message hook |

## The Steam overlay, and owning the App ID

From GodotSteam's documentation source, https://codeberg.org/godotsteam/godotsteam-docs at commit `c77457986932ce15a0f8a7e7ddeb39b62f75265a` (2026-12-12). It is published at godotsteam.com, which did not resolve from the cloud on 2026-12-13.

**Overlay** (`docs/issues/common_issues.md`, "Steam Overlay"):
- "Since Godot 4 alpha, when Vulkan got introduced, people have found that Steam Overlay just does not work or will flicker when running the project from the Godot 4.x editor". This holds for both the GDExtension and the custom editors. "There does not seem to be any clear, singluar fix", and for some people nothing works from the editor.
- "For some people", it "sometimes" works with the Compatibility / OpenGL renderer, with the right GPU and driver, or with auto-initialization (the project setting above). Auto-initialization "is not guaranteed to work and may cause issues if you also use restartAppIfNecessary()".
- "Steam Overlay should work fine when the exported game is run through the Steam client as it injects overlay during the boot process. This should also work when the game is run as a non-Steam game."

For this project, the overlay check is therefore run with the game launched by the Steam client: a non-Steam-game shortcut to Godot with `--path <project>`, or an exported build. A run from the editor's play button is not a fair test of it. The project uses `d3d12` on Windows (`rendering/rendering_device/driver.windows` in `project.godot`).

**Owning the app** (`docs/issues/common_issues.md`, "Initialization" and "Game Does Not Appear In Steam Library"):
- Error "steam ConnectToGlobalUser failed." has two named causes: "Steam is not started", or "The currently signed-in user does not have access to the game (i.e. it's not in the users Steam Library)".
- An account that created the app "should have received an autogrant". To check: the Steamworks dashboard, **Users & Permissions**, **Overview**: the `Developer Comp` package must be listed. If it is not, add it with **Add/Manage Groups** to the app's group that holds your account, likely "Everyone".
- Error 79 at init: often "not having your depots or packages set up correctly".
- `SteamService` logs `isSubscribed()` after a successful start, so the log shows an ownership problem.

**Init guidance** (`docs/tutorials/initializing.md`):
- Passing the App ID to `steamInitEx` "just sets the SteamAppId and SteamGameId environment variables under-the-hood". `steam_appid.txt` is "not recommended", and Valve recommends not shipping it.
- On callbacks: "if their run_callbacks() sits in a script or node that can be paused, said callbacks will fail to trigger". So `SteamService` processes always.

## Changelog notes, GDExtension 4.20 to 4.24

From the same docs source, `docs/changelog/gdextension.md`:
- **4.24:** "Fixed: peer ID claim during setup and bad peer rejection".
- **4.23.2:** "Removed: set_auto_init() and set_embed_callbacks() as they are useless".
- **4.23:**
  - "reworked initialization and auto-initialization processes";
  - "SteamProjectSettings now a class with properties and functions";
  - "Fixed: Godot version prior to 4.7 failing to compile due to missing or renamed core files".
- **4.22:** "merged GDExtension branch into Godot 4". One source tree now builds both.
- **4.21:**
  - "updated for Steamworks SDK 1.65";
  - "**sendMessages()** now has **delete_failed_messages** parameter";
  - "ControllerPad enum changed to SteamControllerPad";
  - "Removed: **isSteamRunningOnSteamDeck()**".
- **4.20:** "**lobby_data_update** callback now returns bool for success parameter". The class docs at the 4.24 tag still list `success: int`. Check the value's type when story 046 uses it.

## Known issues the release names

From `readme.md` at the tag:
- "Steam Overlay ***may not*** work when running your game from Godot but the exported project should work perfectly fine in the Steam client." The readme links https://godotsteam.com/issues/common_issues/#steam-overlay
- "If using the Steam version of Godot on Windows, you may need to manually update Godot's steam_api64.dll … with GodotSteam's version."
- "4.20 | Godot 4.7 changed callable_method_pointer.h to callable_mp.h which will break backwards compatibility". This is in the module's compatibility table; the GDExtension says 4.4 and up.
- "No LLMs are allowed to be used for issues, patches, or pull-requests." This project never files upstream anyway (coordination rule 7).

## Story 046 additions (sourced 2026-12-13)

Two sources for each row:
- **Docs:** the local clone of godotsteam-docs (`/home/user/godotsteam-docs`), commit `c77457986932ce15a0f8a7e7ddeb39b62f75265a` (2026-12-12), the same commit cited above. Paths are relative to its `docs/docs/`.
- **Build:** the installed GDExtension 4.24's own `get_method_list()`, `get_signal_list()` and `ClassDB` constants, read on Linux by `.scratch/probes/p046_api.gd`. Output: `production/qa/evidence/story-046-steam-lobbies-and-invites/steam_api_installed_build.txt`.

### Avatars, launch command line, join results

| Call | Signature (installed build) | Docs source | Notes |
|---|---|---|---|
| `getPlayerAvatar` | `getPlayerAvatar(size: int = 2, steam_id: int = 0) -> void` | `classes/friends.md` "getPlayerAvatar"; `tutorials/avatars.md` | "a unique function to GodotSteam". Size 1 small (32), 2 medium (64), 3 large. Triggers `avatar_loaded`. "This only works for users that the local user knows about", lobby members included (`avatars.md`) |
| signal `avatar_loaded` | `avatar_loaded(avatar_id: int, size: int, data: PackedByteArray)` | `classes/friends.md` "avatar_loaded"; `tutorials/avatars.md` | `avatar_id` is the Steam ID. The tutorial builds the picture with `Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, buffer)`. `SteamTransport` checks `data.size() == size * size * 4` first |
| `getLaunchCommandLine` | `getLaunchCommandLine() -> String` | `classes/apps.md` "getLaunchCommandLine" | For a `steam://run/<appid>//<command line>/` launch. "In order for rich presence joins to go through this and not be placed on the OS command line, you must enable 'Use launch command line' from the Installation > General page on your app." The game reads both |
| `+connect_lobby <id>` (OS command line) | read with Godot's `OS.get_cmdline_args()` | `tutorials/lobbies.md` "From Invite Without Game Running"; `classes/matchmaking.md` "inviteUserToLobby" | "Steam will launch the game with an additional command line attached which will look something like: `+connect_lobby <Steam Lobby ID>`". Checked on 4.7.2: given before `--`, both words arrive in `OS.get_cmdline_args()`, not in `get_cmdline_user_args()`. The tutorial's own snippet is broken (it reads `these_arguments`, which it never sets), so `Session.parse_connect_lobby` scans the whole list instead |
| signal `join_requested` | `join_requested(lobby_id: int, steam_id: int)` | `classes/friends.md` "join_requested" | "Called when the user tries to join a lobby from their friends list or after a user accepts an invite". `steam_id` "will be invalid if not directly via a friend" |
| signal `lobby_created` | `lobby_created(connect: int, lobby_id: int)` | `classes/matchmaking.md` "lobby_created" | `connect` is enum Result: `RESULT_OK` 1, `RESULT_FAIL` 2, `RESULT_NO_CONNECTION` 3, `RESULT_TIMEOUT` 16, `RESULT_LIMIT_EXCEEDED` 25 (`classes/main.md` "Result"). `lobby` is 0 on failure |
| signal `lobby_joined` | `lobby_joined(lobby: int, permissions: int, locked: bool, response: int)` | `classes/matchmaking.md` "lobby_joined"; `tutorials/lobbies.md` "Into The Lobby" | `response` is enum ChatRoomEnterResponse (`classes/main.md`): SUCCESS 1, DOESNT_EXIST 2 ("probably closed"), NOT_ALLOWED 3, FULL 4, ERROR 5, BANNED 6, LIMITED 7, CLAN_DISABLED 8, COMMUNITY_BAN 9, MEMBER_BLOCKED_YOU 10, YOU_BLOCKED_MEMBER 11, RATE_LIMIT_EXCEEDED 15 |
| `setLobbyMemberData` / `getLobbyMemberData` | per `classes/matchmaking.md` | `classes/matchmaking.md`; `tutorials/lobbies.md` | Sourced but **not used**. Story 046 keeps "ready" in the Session, so LAN and Steam share one path |
| `setLobbyData` / `getLobbyData` | `setLobbyData(steam_lobby_id: int, key: String, value: String) -> bool` / `getLobbyData(steam_lobby_id: int, key: String) -> String` | `classes/matchmaking.md` | Used for the key `last_dose_run` = `started`, set by the host at Start. A joiner reads it after `lobby_joined` and leaves (D2) |
| `isOverlayEnabled`, `activateGameOverlayInviteDialog`, `createLobby`, `joinLobby`, `leaveLobby`, `getLobbyOwner`, `getSteamID` | as in the tables above; the build's lists match | (above) | `createLobby` returns `void`; the result comes only as `lobby_created` |

Constants read from the build (`ClassDB.class_get_integer_constant("Steam", …)`):
- `AVATAR_MEDIUM` 2
- `LOBBY_TYPE_FRIENDS_ONLY` 1
- `CHAT_ROOM_ENTER_RESPONSE_SUCCESS` 1, `CHAT_ROOM_ENTER_RESPONSE_DOESNT_EXIST` 2, `CHAT_ROOM_ENTER_RESPONSE_FULL` 4
- `RESULT_OK` 1

`SteamTransport` keeps these as its own named constants, so it needs no bare `Steam` identifier.

**SteamMultiplayerPeer from GDScript without its class name:**
- `ClassDB.class_exists(&"SteamMultiplayerPeer")`, then `ClassDB.instantiate(&"SteamMultiplayerPeer")`, then `call(&"host_with_lobby", id)` or `call(&"connect_to_lobby", id)`.
- The build lists `host_with_lobby`, `connect_to_lobby` and `get_steam_id_for_peer_id`, each with 1 argument returning `int`.

**Not sourceable, and not used:**
- The `lobby_joined` response a joiner gets from a lobby set with `setLobbyJoinable(false)`. A lobby data key is used instead.
- Whether SteamMultiplayerPeer raises `server_disconnected` or `peer_disconnected` promptly when the host's Steam client quits or leaves the lobby. The docs say only that Godot's MultiplayerAPI signals apply. The Session's lost-connection path relies on them; this is untested until two Steam accounts try it.
