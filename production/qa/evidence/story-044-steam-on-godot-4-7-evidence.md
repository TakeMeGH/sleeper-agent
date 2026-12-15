# Story 044: Steam on Godot 4.7: GodotSteam checked, installed and starting — evidence

> **Story**: `production/epics/multiplayer/story-044-steam-on-godot-4-7.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (the official Linux build). Probes ran headless. The shot is Movie Maker 1280x720 at 30 fps under xvfb, with the Compatibility renderer. In the cloud that is software GL, so the light is not the Forward+ look of a Windows build.
> **Built by**: dev-story, as Abdul asked on 2026-12-13 ("build the steam story also i want to test it use my own steam page (this ise the steamapp id 4948960)").
> **Status**: built and checked in the cloud. **The Windows check waits on Abdul's PC** (below).

## Which build, and does it load

**GodotSteam GDExtension 4.24** (tag `v4.24-gde`, 2026-11-07): MIT licence, Steamworks SDK 1.65, "Works on any Godot version 4.4 and up". Sources, the licence, the multiplayer peer and every call name are in `docs/engine-reference/godot/plugins/godotsteam.md`.

| Check | Result | Log |
|---|---|---|
| Loads in Godot 4.7.2, Linux x86_64, headless | `Steam` singleton present, `SteamMultiplayerPeer` class present, version "4.24" | [load.txt](story-044-steam-on-godot-4-7/load.txt) |
| What Steam answers with no client | `isSteamRunning()` false. `steamInitEx(4948960)` gives status 1, "Failed to load module '/root/.steam/sdk64/steamclient.so'", after the SDK's own `[S_API]` lines. `SteamAppId` is set to 4948960 | the same |
| Loads on Windows x86_64 | **not checkable in the cloud**: Abdul's PC | — |

## Installed

- `addons/godotsteam/`: the zip's Windows x86_64 and Linux x86_64 libraries, `license.md`, `readme.md`, and `godotsteam.gdextension` trimmed to those two platforms.
- Left out: 32-bit, ARM64, Android, macOS, and the optional updater editor plugin.
- `.gitignore` ignored every `*.dll` and `*.so`. Two new lines keep this addon's libraries in git.
- `--import`: exit 0, no new errors. Parse check of `src/net/steam_data.gd` and `src/net/steam_service.gd`: exit 0, both `ok`.

## Steam starts: the `SteamService` autoload

- `src/net/steam_service.gd`, registered as the autoload `SteamService`;
- `src/net/steam_data.gd` with `assets/data/net/steam.tres`: `app_id = 4948960`, Abdul's own App ID, as they asked;
- it reaches GodotSteam only through `Engine.get_singleton("Steam")`, so it parses and runs where the extension is missing.

| Case | What happens |
|---|---|
| Steam running, init OK | Logs `Steam available: user "<name>", Steam ID <id>, App ID <id>, subscribed to this App ID: <true/false>`. Calls `run_callbacks()` every frame, also while paused. Calls `steamShutdown()` once at exit |
| No GodotSteam, no data, App ID 0, Steam not running, or init failed | Logs exactly one line, `Steam not available: <reason>`. Processing goes off, and Steam is never called again |

**Probe** ([probe.txt](story-044-steam-on-godot-4-7/probe.txt), script [script_p044.gd.txt](story-044-steam-on-godot-4-7/script_p044.gd.txt)): 34 PASS, 0 FAIL, 0 SCRIPT ERROR. It drives fresh copies of the service with a fake Steam object:
- **init OK:**
  - the name, ID and App ID are cached;
  - init runs once, and a second start never touches Steam;
  - `run_callbacks` runs every frame, and 10 times in 10 frames while paused;
  - `steamShutdown` runs once when the node is freed.
- **init fails with status 2:**
  - one line, with the status and Steam's reason;
  - no further calls, not even on a second start or when freed.
- **App ID 0, Steam not running, no singleton, no data:** each fails before init, and the fake is never called.
- **the real autoload:** present, unavailable, not processing.

**Exit order** ([exit.txt](story-044-steam-on-godot-4-7/exit.txt)): a root child freed at `quit()` can still call the GodotSteam singleton, which still answered "4.24". Autoloads are root children, so the `steamShutdown()` at `NOTIFICATION_PREDELETE` runs while GodotSteam is loaded. The engine check had asked this; it is measured on Linux only.

## No Steam, still a game

| Check | Result | Log |
|---|---|---|
| The game run headless, 600 frames, no Steam client | One line, `Steam not available: Steam is not running`, and no `[S_API]` lines. Then `LEVEL loaded canteen visit=0 first_wave=1`; exit 0 | [headless-no-steam.txt](story-044-steam-on-godot-4-7/headless-no-steam.txt) |
| The game in a window under xvfb, frame 98 | A normal solo start: the canteen, wave 1 with 8 enemies left, the tutorial's first hint, the HUD at 70 BPM and 500 points | [01-cloud-solo-start-no-steam.png](story-044-steam-on-godot-4-7/01-cloud-solo-start-no-steam.png), log [capture-solo-start.txt](story-044-steam-on-godot-4-7/capture-solo-start.txt) |

## Solo is unchanged: regressions

All run on this story's code with the autoload loaded, headless at `--fixed-fps 60`:

| Story | Result | Log |
|---|---|---|
| 037, slow-motion zones | 32 / 32 | [regression-037.txt](story-044-steam-on-godot-4-7/regression-037.txt) |
| 039, props | 65 pass, 0 fail, 2 not run (frame time needs a window: the same 2 as before) | [regression-039.txt](story-044-steam-on-godot-4-7/regression-039.txt) |
| 040, enemy doors | 24 / 24. Its restart reloads the scene, and Steam logged once only | [regression-040.txt](story-044-steam-on-godot-4-7/regression-040.txt) |

## Engine check

godot-gdscript-specialist, report only: no finding breaks a criterion.
- **Exit shutdown:** whether GodotSteam is still alive when the autoload is freed at exit was NOT SOURCEABLE. It is now measured (exit order above).
- **NOT SOURCEABLE, but they run:** the engine reference does not cover `Engine.get_singleton` with `call()` on a GDExtension singleton, setting `process_mode` in `_ready`, or the `.tres` header. All three run in the probes on 4.7.2.
- **The trimmed `.gdextension`:** its `[dependencies]` keys (`linux.x86_64`, `windows.x86_64`) are the upstream file's own keys. On a platform it does not list (macOS, ARM), the load behaviour is NOT SOURCEABLE. The service would then find no singleton and log "GodotSteam is not loaded". No such platform is in scope.

## The Windows check: for Abdul

The cloud has no Steam client, so these two criteria are checked on your PC. GodotSteam's own docs say the overlay "just does not work or will flicker when running the project from the Godot 4.x editor" for many people. It "should work fine" when Steam starts the game, "also … when the game is run as a non-Steam game" (`plugins/godotsteam.md`, "The Steam overlay"). So the overlay test starts the game through Steam.

**Before you start:**
1. Pull `claude/hopeful-hawking-3jxvp3`.
2. Open the project in the Godot 4.7.2 editor once, so it imports the new addon. If Godot asks to restart the editor for the extension, restart it.
3. Check that the Steam account you are logged in with owns app 4948960. In Steamworks, go to **Users & Permissions**, then **Overview**: the `Developer Comp` package should be listed. If it isn't, GodotSteam's docs say to add it with **Add/Manage Groups**.

**A. The Steam name in the log (from the editor):**
1. With Steam running, press F5 in the editor.
2. The Output panel should show one line:
   `Steam available: user "<your Steam name>", Steam ID <number>, App ID 4948960, subscribed to this App ID: true`
3. If it says `Steam not available: …`, send me that line. It carries Steam's own reason.

**B. The overlay (started by Steam):**
1. In Steam, choose **Games**, then **Add a Non-Steam Game to My Library…**, then **Browse**, and pick `Godot_v4.7.2-stable_win64_console.exe`. The console build opens a window that shows the log.
2. Right-click it in the library, choose **Properties**, and set **Launch Options** to `--path "E:\GodotProject\sleeper-agent"`.
3. Press **Play** in Steam. The game starts, not the editor, and the console shows the `Steam available` line.
4. Press **Shift+Tab** in the game. The Steam overlay should open over the game.
5. Take a screenshot with the overlay open.
6. Save it as `production/qa/evidence/story-044-steam-on-godot-4-7/02-windows-overlay.png`, and the console's Steam line as `windows-log.txt` in the same folder. Or send both in chat.

**C. No Steam:** close Steam fully, then press F5. The Output panel should show `Steam not available: Steam is not running`, and the game plays as before.

## Known limits

- **One SDK message.** When Steam *is* running but init fails (for example, the account doesn't own the app), the Steam SDK may print its own lines before `SteamService`'s one line. With Steam closed, `SteamService` never calls init, so there is only the one line.
- **No auto-init.** GodotSteam's "initialize on startup" setting is left off, because `SteamService` owns the start. If the overlay never appears even when Steam starts the game, that setting is the next thing to try. GodotSteam's docs say it "is not guaranteed to work". Turning it on needs a small change, so `SteamService` does not init a second time.
- **The `.godot/global_script_class_cache.cfg` file** changed, because the import registered `SteamData`. The repo tracks it.

## Sign-off

The story is Integration: no feel sign-off. It closes once A, B and C are seen on Windows, with the screenshot and the log line from step B.

**Stamp:** [stamp.txt](story-044-steam-on-godot-4-7/stamp.txt).
