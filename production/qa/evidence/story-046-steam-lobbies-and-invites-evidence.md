# Story 046: Steam lobbies and invites — evidence

> **Story**: `production/epics/multiplayer/story-046-steam-lobbies-and-invites.md`
> **Type**: UI
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build), xvfb, Compatibility renderer, 1280x720. The cloud has no Steam client: the Steam logic runs against a fake Steam object, and Steam's own parts wait for Abdul.
> **Built by**: `/build-all-stories 44-55`, typed by Abdul on 2026-12-13.
> **Depends on**: story 044 (open: its Windows check waits on Abdul's PC) and story 045 (Complete). Every Steam call comes from `docs/engine-reference/godot/plugins/godotsteam.md`, which now has a "Story 046 additions (sourced 2026-12-13)" section citing the official docs.
> **Status**: built and checked in the cloud. **The story's three Steam screenshots wait on Abdul's two Steam accounts** (below).

## What the cloud shows

| Shot | What it shows |
|---|---|
| [01_menu_no_steam_lan_direct.png](story-046-steam-lobbies-and-invites/01_menu_no_steam_lan_direct.png) | The menu without Steam: Solo, "Steam is not running: Steam lobbies and invites are off.", the "LAN / direct (development)" block (Host, address and port, Join), Quit. |
| [02_lan_lobby_two_players_one_ready_start_disabled.png](story-046-steam-lobbies-and-invites/02_lan_lobby_two_players_one_ready_start_disabled.png) | The new lobby screen on LAN with two copies: Player 1 "host, you", ready (green); Player 2 not ready. The Ready toggle is the green "Ready ✓" and has the focus. Start is greyed out until everyone is ready. |
| [03_failure_invite_without_steam.png](story-046-steam-lobbies-and-invites/03_failure_invite_without_steam.png) | Launched with `+connect_lobby 109775241021923456` and no Steam: "You were invited to a Steam lobby, but Steam is not running. Start Steam and accept the invite again." |

Logs: [capture_a.log](story-046-steam-lobbies-and-invites/capture_a.log), [capture_b.log](story-046-steam-lobbies-and-invites/capture_b.log) with [the second copy](story-046-steam-lobbies-and-invites/capture_b_client.log) (`start visible=true disabled=true, slot 1 ready, slot 2 not ready`), [capture_c.log](story-046-steam-lobbies-and-invites/capture_c.log).

## The Steam logic against a fake Steam: probe p046

**[probe_p046.txt](story-046-steam-lobbies-and-invites/probe_p046.txt): 112 PASS, 0 FAIL, 0 engine errors.**
- Script: [p046.gd.txt](story-046-steam-lobbies-and-invites/p046.gd.txt); driver: [p046_run.sh.txt](story-046-steam-lobbies-and-invites/p046_run.sh.txt).
- The installed build's own method and signal list, read at runtime: [steam_api_installed_build.txt](story-046-steam-lobbies-and-invites/steam_api_installed_build.txt), via [p046_api.gd.txt](story-046-steam-lobbies-and-invites/p046_api.gd.txt).

- **Unit (77 checks):**
  - Steam transport:
    - creating a lobby: success, failure, and Leave while it is being made;
    - late answers from abandoned lobbies are left, never taken;
    - join answers: success, gone, full, and a run already started (the lobby's `last_dose_run` key);
    - a lobby with no owner; the open timeout.
  - Joining:
    - `join_requested`, including leaving an old lobby for a new one, and requests that arrive while a lobby opens (ignored);
    - `+connect_lobby` parsing, from `OS.get_cmdline_args()`, from `getLaunchCommandLine` and in 9 malformed cases.
  - Session housekeeping:
    - Steam is attached once and detached when the Session is freed;
    - names come from `getFriendPersonaName` for the Steam ID read from the connection;
    - malformed list entries are skipped, the slot clamped and the name cut;
    - a ready message that changes nothing is ignored;
    - the connection goes back to LAN after a Steam session.
  - The screens:
    - the invite dialog call, and the message when the overlay is off;
    - an avatar buffer becomes a texture; a bad buffer is asked for again;
    - the menu and lobby screen with and without Steam; the Ready toggle's two looks; focus never on a disabled button.
- **Host and client (20 + 15 checks):**
  - a Steam-path lobby whose packets travel over ENet on localhost: host on Steam, then `join_requested`, then accepted;
  - the host names the client by its (fake) Steam name;
  - ready, un-ready and ready again, with Start enabled or disabled each time;
  - Start: the lobby is marked running and both copies load;
  - the host quits with no goodbye: the client reads "The connection to the host was lost.", leaves the lobby and is on the menu, solo.
- **Not covered here:**
  - `SteamMultiplayerPeer.host_with_lobby` and `connect_to_lobby` against real Steam;
  - Steam's real callback order and timing, its full-lobby limit and the overlay;
  - a real launch by Steam;
  - remote members' avatars, because the ENet stand-in has no Steam IDs;
  - how fast Steam's sockets notice a lost host.

## Story 045 is unchanged

- Story 045's probe, one round on this code: [probe_p045_regression.txt](story-046-steam-lobbies-and-invites/probe_p045_regression.txt). 149 PASS, 0 FAIL (solo 13, e 8, b 15, a 33, d 65, c 15). The engine ERROR lines are the same deliberate ones as story 045's.
- `protocol_version` went from 1 to 2, because the list format changed and a new message was added. A copy of an older build is refused with "The host runs a different version of the game."

## Solo is unchanged

Run on the final code, headless at `--fixed-fps 60`:
- [headless_main_scene.log](story-046-steam-lobbies-and-invites/headless_main_scene.log): the menu opens with exit 0 and no errors.
- [headless_game_direct.log](story-046-steam-lobbies-and-invites/headless_game_direct.log): `game.tscn` loads the level as before, exit 0.

| Story | Result | Log |
|---|---|---|
| 037, slow-motion zones | 32 / 32 | [regression-037.txt](story-046-steam-lobbies-and-invites/regression-037.txt) |
| 039, props | 65 pass, 0 fail, 2 not run (the same 2 as before) | [regression-039.txt](story-046-steam-lobbies-and-invites/regression-039.txt) |
| 040, enemy doors | 24 / 24 | [regression-040.txt](story-046-steam-lobbies-and-invites/regression-040.txt) |
| 043, plaza floor | 68 / 68 | [regression-043.txt](story-046-steam-lobbies-and-invites/regression-043.txt) |

## Checks

- Parse check `ok` for every changed script ([parse.log](story-046-steam-lobbies-and-invites/parse.log)). `--import` exit 0 with no ERROR lines ([import.log](story-046-steam-lobbies-and-invites/import.log)).
- **Engine check** (godot-gdscript-specialist, report only): nothing BLOCKING. Every Steam call, signal argument list and enum value matches the official docs (`classes/main.md`, `classes/matchmaking.md`, `classes/friends.md`, `classes/apps.md`, `tutorials/avatars.md`, `tutorials/lobbies.md`). Fix round 1 fixed eight SHOULD FIX items and two things seen in screenshot 02:
  - late callbacks after Leave;
  - "already in use" no longer ends a live session;
  - Steam is attached once;
  - Steam names come from the connection;
  - type-checked list parsing;
  - repeated ready messages ignored;
  - avatar retry;
  - the transport resets to LAN;
  - the Ready toggle wording;
  - focus on a disabled button.
- **NOT SOURCEABLE**, listed in the reference doc:
  - the `lobby_joined` response for a lobby set not joinable (not used);
  - how fast `SteamMultiplayerPeer` notices a lost host;
  - how to kick a member from a Steam lobby;
  - whether `avatar_loaded` fires for an avatar already cached;
  - whether Steam answers lobby creates in the order they were asked (the code assumes it).

## The Windows check: for Abdul (two Steam accounts, two PCs)

**Before you start:**
- Both accounts need access to App ID 4948960 (the Developer Comp grant), and must be Steam friends.
- Start the game through Steam: an exported build, or a non-Steam-game shortcut to `Godot_v4.7.2-stable_win64_console.exe` with `--path "E:\GodotProject\sleeper-agent"`. The overlay may not hook a run started from the editor.
- Save every screenshot in `production/qa/evidence/story-046-steam-lobbies-and-invites/`, and each Output log next to it as `windows-*.txt`.

1. **Host (PC A):** the menu shows "Host on Steam (invite friends)" above the LAN block. Press it: "Creating a Steam lobby ...", then the lobby with your name, avatar and "Ready ✓". Check that the ✓ shows: the menu font has no ✓ and borrows it from the system font.
2. **Invite:** press "Invite friends". Steam's invite dialog opens over the game. **Screenshot: `04-windows-invite-dialog.png`.** Invite account B.
3. **Accept with the game closed (PC B):** accept the invite in Steam chat. Steam starts the game, and the log shows `SESSION launched to join Steam lobby <id>`, then "Joining the Steam lobby ...". B appears in slot 2, "not ready", with avatars on both screens.
4. **Ready:** B presses Ready, and A's Start turns on. B un-readies, and it turns off. **Screenshot: `05-windows-lobby-two-steam-members.png`** (both ready, avatars showing).
5. **"Join game":** B leaves. Then B right-clicks A in the friends list and picks "Join game", once with B's game running and once with it closed. If "Join game" never appears, Steam may need rich presence, which is not built: write that down.
6. **Start:** A presses Start, and both load the run.
7. **Failures.** Each should show a plain message and land on the menu, solo.
   - **Full:** set `max_players = 1` in `assets/data/net/session.tres` on A for this test only, host, and have B accept. Expect "That lobby is full."
   - **Gone:** A invites B, A leaves, then B accepts. Expect "That lobby no longer exists." **Screenshot: `06-windows-failure.png`.**
   - **Run already under way:** A hosts and starts alone, then B uses "Join game". Expect "The host has already started the run."
   - **Steam not running:** quit Steam on B and start the game. You see the "Steam is not running" line and the LAN block.
   - **Lost connection:** end A's game in Task Manager, once in the lobby and once in a run. B should read "The connection to the host was lost." and go back to the menu. Note the seconds.

## Known limits

- **A friend in the lobby holds a seat.** A friend who joins the Steam lobby but whose game never connects keeps a seat. Steam's docs name no way to remove a lobby member.
- **Names** are cleaned of control characters only.
- **An invite accepted during a run is ignored** (logged). Accept it again from the menu.
- **No rich presence**, so "Join game" in the friends list may need it (step 5 shows).
- **The lobby's fixed labels** (LOBBY, Start, Leave, Invite friends) live in `lobby_screen.tscn`, where Abdul can edit them. Changing texts live in `SessionData`.
- **The `.godot/global_script_class_cache.cfg` file** changed, because the import registered the new classes.

## Sign-off

UI story: no sign-off rows. It closes when the three Steam screenshots (steps 2, 4 and 7) and their logs are on disk.

**Stamp:** [stamp.txt](story-046-steam-lobbies-and-invites/stamp.txt).

**After story 047:** story 047 added `Session.is_leaving()` to `src/net/session.gd`, so the stamp shows that file as CHANGED. The probe was run again on that code: [probe_p046_after_story_047.txt](story-046-steam-lobbies-and-invites/probe_p046_after_story_047.txt), 112 PASS / 0 FAIL, no engine errors. The screenshots are not affected.
