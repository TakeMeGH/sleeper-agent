# Story 045: Main menu and the network session (solo, host and join over ENet) — evidence

> **Story**: `production/epics/multiplayer/story-045-menu-and-network-session.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build). Probes ran headless with real ENet on localhost, one Godot process per player. The shots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer. In the cloud that is software GL, so the light differs from the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> **Depends on**: nothing in the epic. Story 044 (Steam) is still open; this story uses ENet only, and a player gets their Steam name only when Steam is running.

## What a player sees

| Shot | What it shows |
|---|---|
| [01-main-menu.png](story-045-menu-and-network-session/01-main-menu.png) | The main scene: LAST DOSE, Solo (focused), Host a game, the address (127.0.0.1) and port (24565), Join, Quit. |
| [02-host-lobby-with-second-player.png](story-045-menu-and-network-session/02-host-lobby-with-second-player.png) | The host's lobby with a second copy joined: Player 1 orange "host, you", Player 2 blue, slots 3 and 4 dimmed "waiting for a player", the hint with the port, Start (host only) and Leave. |
| [03-host-waiting-for-loading-player.png](story-045-menu-and-network-session/03-host-waiting-for-loading-player.png) | The host after Start: "WAITING FOR PLAYERS", Player 1 "ready", Player 2 "loading". The host's log has no "WAVE started": wave 1 is held until Player 2 has loaded. |

Logs: [capture_menu.log](story-045-menu-and-network-session/capture_menu.log), [capture_lobby.log](story-045-menu-and-network-session/capture_lobby.log) with [its second player](story-045-menu-and-network-session/capture_lobby_background_client.log), [capture_waiting.log](story-045-menu-and-network-session/capture_waiting.log) with [its loading player](story-045-menu-and-network-session/capture_waiting_stub_client.log). That player is a probe that joins and never finishes loading, so the panel can be seen.

## Two copies over ENet: the probe

**[probe.txt](story-045-menu-and-network-session/probe.txt): 298 PASS, 0 FAIL over 2 rounds of every scenario.**
- Script: [script_p045.gd.txt](story-045-menu-and-network-session/script_p045.gd.txt).
- Drivers: [script_p045_run.sh.txt](story-045-menu-and-network-session/script_p045_run.sh.txt) and [script_p045_all.sh.txt](story-045-menu-and-network-session/script_p045_all.sh.txt).
- Each player is a separate headless Godot running the real `Session` autoload.

| Scenario | Per round | What it covers |
|---|---|---|
| solo | 13 / 13 | `is_authority()` is true, no network peer is made, the tutorial is still on and releases wave 1 |
| e (failures) | 8 / 8 | A join nobody answers ends after the 8 s connect timeout with "Could not connect to the host." and leaves the player solo. Hosting on a taken port fails with a reason. An unusable address is refused. |
| b (lobby) | 15 / 15 | Join, both lists agree, the client leaves (the host drops to 1), rejoins and gets slot 2 back. The host leaves and the client reads "The host left the game." |
| a (loading) | 33 / 33 | The host starts the run and the client loads slowly. Wave 1 is held while it shows "loading" on both sides and released only after it reports. The client then leaves mid-run and the run goes on. |
| d (four players) | 65 / 65 | A 5th player is refused ("The game is full (4 players).") and a join after Start is refused ("The host has already started the run."). A client leaves mid-run (4 → 3, the run goes on). When the host leaves, everyone reads "The host left the game.", is solo again and is back in the menu. |
| c (crashes) | 15 / 15 | A client process is killed (SIGKILL) and the host drops it after 2.5 / 3.5 s. Then the host is killed and the last client reads "The connection to the host was lost." after 3.2 / 2.8 s and is back in the menu. The probe sets a 2.0 s drop timeout and allows up to 6 s; the ENet default is 5 s or more. |

The engine ERROR lines in the probe are caused on purpose: a taken port, an unresolvable address, a dead server. One "Unable to send packet on channel 0" appears now and then at the host when several clients leave at once; every check still passes. [probe-before-driver-fix.txt](story-045-menu-and-network-session/probe-before-driver-fix.txt) is the first run. Its 21 FAIL lines all come from a driver bug: it killed the `timeout` wrapper instead of Godot, so the "killed" copies lived on and held the port. It is kept to show what was fixed.

## Solo is unchanged

- **Headless main scene**, 120 frames: [headless_main_scene.log](story-045-menu-and-network-session/headless_main_scene.log). Exit 0. One "Steam not available" line, no errors.
- **`game.tscn` run directly**, 600 frames, as every capture scene does: [headless_game_direct.log](story-045-menu-and-network-session/headless_game_direct.log). Exit 0. `LEVEL loaded canteen visit=0 first_wave=1`, the same as story 044's run. Wave 1 then waits for the tutorial's opening, which needs player input. The exit-time "resources still in use" line also appears in earlier stories' logs.
- **Regressions**, all on the final code, headless at `--fixed-fps 60`:

| Story | Result | Log |
|---|---|---|
| 037, slow-motion zones | 32 / 32 | [regression-037.txt](story-045-menu-and-network-session/regression-037.txt) |
| 039, props | 65 pass, 0 fail, 2 not run (frame time needs a window; the same 2 as before) | [regression-039.txt](story-045-menu-and-network-session/regression-039.txt) |
| 040, enemy doors | 24 / 24 | [regression-040.txt](story-045-menu-and-network-session/regression-040.txt) |
| 043, plaza floor | 68 / 68 | [regression-043.txt](story-045-menu-and-network-session/regression-043.txt) |
| 023, tutorial | The opening matches the saved run: the hints, their order, the release and wave 1. Then the probe stalls at "shoot". It kills wave 1's enemies itself, and since story 038 a cleared wave opens the upgrade cards, which pause the game ("WAVE cleared 1", then "OFFER open cards=…"). That is probe drift from story 038, not a story 045 change. | [regression-023-tutorial.txt](story-045-menu-and-network-session/regression-023-tutorial.txt) |

**The tutorial and the new main scene.** `TutorialHost` turned the tutorial on only when the running scene was the project's main scene. That is now the menu, so `level_rotation.gd` sets the flag TutorialHost already reads on the solo game scene. Online the tutorial stays off (D11). The solo run above and the 023 opening show it still works.

## Checks

- Parse check, exit 0 for all 9 scripts: [parse_check.txt](story-045-menu-and-network-session/parse_check.txt).
- `--import`: exit 0, no ERROR lines: [import.log](story-045-menu-and-network-session/import.log).
- **Engine check** (godot-gdscript-specialist, report only): nothing BLOCKING. Two SHOULD FIX items were fixed and retested (fix round 1):
  - The session now ends deferred when it ends from inside a network callback (refused, host left, connection lost or failed). Swapping the connection mid-dispatch is not covered by the engine reference.
  - A missing `Session` counts as solo in `level_rotation.gd`.
- **Kept, with reasons** (decision log):
  - Names are only stripped of control characters. Steam names arrive in story 046.
  - Texts are plain data, not `tr()`, like the rest of the game's UI.
  - `protocol_version` must be raised whenever a network message changes; its doc comment says so.
- **NOT SOURCEABLE, but measured:** `ENetPacketPeer.set_timeout`, `OfflineMultiplayerPeer`, `disconnect_peer` and `change_scene_to_file` from an RPC are not covered by `docs/engine-reference/godot/modules/networking.md`. Scenarios c, b and d exercise each one on 4.7.2.

## Known limits

- **No loading timeout.** A player who stays connected but whose game never reports "loaded" holds wave 1 for everyone. A dropped connection frees it. Dropping a slow player after a time would be a new rule, so it is left for Abdul to decide.
- **Quit versus closing the window while hosting.** Closing the window tells the others "The host left the game." Quitting through `get_tree().quit()` gives them "The connection to the host was lost." Both send them back to the menu.
- **Not seen yet:** a client's own lobby screen, gamepad navigation of the menu, and two copies on Abdul's Windows PC. The story's "on Abdul's PC" line is for every later story's testing; this story's evidence is the cloud run.
- **Stray file:** `story-045-menu-and-network-session/probe.txt.done` is a 9-byte marker the probe driver left. It is not evidence. Deleting files is always-ask, so it is left for Abdul.

## Sign-off

The story is Integration, so it needs no feel sign-off. It closes on the evidence above.

**Stamp:** [stamp.txt](story-045-menu-and-network-session/stamp.txt).

## After story 049

**What changed.** Story 049 found that ENet's throttle on unreliable packets was dropping a quarter of the enemy stream on localhost. When the round trip rose by a few milliseconds, ENet read it as congestion and lowered the throttle to 2/32 for 11 s. The fix changed three files this stamp covers, so the stamp shows them CHANGED:
- `src/net/session_transport.gd`: `configure_remote_peer` now also calls `ENetPacketPeer.throttle_configure(...)`.
- `src/net/session_data.gd` and `assets/data/net/session.tres`: the three numbers. The throttle interval is 5000 ms and its rise 2 (ENet's defaults). Its fall is 0, so ENet never drops one of our unreliable packets on purpose.

**After the fix.** This story's probe gives 149 / 0, and story 048's `hc` passed 5 of 5 with 99.94% or more of the records arriving. The record is in `story-049-shooting-online-evidence.md` and its `enet-throttle/` folder.

**Still open: drop detection takes 5-10 s, not 5 s.**
- **Why.** ENet checks the 5 s drop timeout only when a resend is due, and the gaps between resends double. So a crashed player is noticed anywhere from 5 to 10 s later, depending on the round trip.
- **Measured.** Story 049 measured 7.45-8.9 s on 049's code; story 047 measured 5.6-7.3 s.
- **The fix.** A drop timer of the game's own in `Session` would give a firm 5 s. That changes this story's design, so it is listed for Abdul.

## After story 050

Story 050 changed one line of `session.gd`: `return_to_menu` sets the time scale through WorldTimeScale, which online refuses anything but 1.0 (D7). This story's session probe on that code: 149 / 0 ([production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt](../../../production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt)).

## After story 051

Story 051 did not touch the Session or the transport. Two more streams now ride on SceneMultiplayer's raw packets: PlayerStateSync (magic 0x48) and PickupSync (magic 0x55). This story's session probe on story 051's code: 149 / 0 ([story-051-own-heart-kit-and-pickups/suite_summary_final.txt](story-051-own-heart-kit-and-pickups/suite_summary_final.txt)).

## After story 052

Story 052 (the economy online: EconomySync 0x42, CardSync 0x43, SlotSync 0x4D) ran this story's probe again on its final code, on 2026-12-14 (suite: `story-052-economy-online/suite_summary_final.txt`):
- p045: 149/0.
See [story 052's evidence](story-052-economy-online-evidence.md).

## After story 053 (2026-12-15)

Story 053 raises `session.tres` `protocol_version` from 2 to 3, so a build from before 053 and one from after refuse each other. It also adds `Session.restart_run()`: the host's Restart reloads everyone, and the all-loaded wait runs again. See [story-053-down-revive-run-end-and-travel-evidence.md](story-053-down-revive-run-end-and-travel-evidence.md).
