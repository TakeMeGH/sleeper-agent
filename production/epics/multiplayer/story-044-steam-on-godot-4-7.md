# Story 044: Steam on Godot 4.7: GodotSteam checked, installed and starting

> **Epic**: Multiplayer
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op" (added 2026-12-13); multiplayer epic item 1.

**Why**: Abdul chose desktop through Steam (2026-12-13). Every Steam story needs a Steam binding that works in Godot 4.7.2, and the project's engine reference does not cover one.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: **NOT SOURCEABLE**: GodotSteam (or any Steam binding) is not covered by `docs/engine-reference/godot/`.
- A web search on 2026-12-13 found GodotSteam GDExtension builds listed for Godot 4.1 and 4.2, and a separate "Steam Multiplayer Peer" extension whose maintainer paused it. It found no build confirmed for 4.7.
- Nothing about its API may be assumed from memory: this story finds it out and writes it down.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Which build works is found and written down.** `docs/engine-reference/godot/plugins/godotsteam.md` (new) records, each with its source URL and the date checked:
  - the GodotSteam release that loads in Godot 4.7.2 on Windows x86_64, and on Linux x86_64 for the cloud's headless checks;
  - its licence, and the Steamworks SDK version it carries;
  - whether it has a multiplayer peer for Godot's high-level API, with that peer's class and method names as the release documents them;
  - the calls this epic needs: init, the run-callbacks call, the user's name and ID, the overlay, lobbies and invites.
- [ ] **If no published build loads in 4.7.2**, the document says so plainly. The completion notes name the ways forward for Abdul to choose (build GodotSteam from source for 4.7, or another binding), and story 046 stays blocked. Story 044 is then not Complete: its verdict names what could not be checked.
- [ ] **Installed:** the chosen build sits in `addons/godotsteam/`, with only the Windows and Linux libraries. The project opens and the parse check passes with no new errors.
- [ ] **Steam starts:** one `SteamService` node (an autoload) starts Steam with the development App ID, runs Steam's callbacks every frame, and offers the player's Steam name and ID.
  - On Abdul's Windows PC with Steam running, the game logs the Steam name, and the Steam overlay opens over the game.
  - The App ID is in data, never typed into a script. Valve's test App ID is used until Abdul has one for Last Dose.
- [ ] **No Steam, still a game.** With Steam closed, not installed, or in the headless cloud, the game starts, logs one line ("Steam not available: <reason>"), and solo plays exactly as today. Nothing calls Steam after a failed start.
- [ ] **Solo is unchanged.** The latest regression probes (stories 037, 039 and 040) still pass.

---

## Implementation Notes

- Read the GodotSteam release notes and documentation for the chosen version, and nothing from memory. Record every API name used in later stories in the new reference document.
- `SteamService` must not be required: every caller asks `SteamService.is_available()` first.
- The cloud session cannot run the Steam client. The Windows check runs on Abdul's PC, and Abdul sends the screenshot and the log line.

---

## Out of Scope

- Lobbies, invites and networking over Steam (story 046).
- Achievements, stats, cloud saves and the store page.
- Abdul's own App ID (Steamworks account, outside the code).

---

## Files

- New: `addons/godotsteam/` (GodotSteam GDExtension 4.24: `godotsteam.gdextension` trimmed to Windows and Linux x86_64, `win64/`, `linux64/`, `license.md`, `readme.md`)
- New: `src/net/steam_service.gd` (+ `.uid`), registered as the autoload `SteamService` in `project.godot`
- New: `src/net/steam_data.gd` (+ `.uid`) and `assets/data/net/steam.tres` (App ID 4948960)
- New: `docs/engine-reference/godot/plugins/godotsteam.md`
- Changed: `project.godot` (the autoload line), `.gitignore` (keeps the addon's `.dll` and `.so`), `.godot/global_script_class_cache.cfg` (the import registered `SteamData`)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required:
- the headless log from the cloud (the Steam-not-available line, and a solo run starting);
- a retained screenshot from Abdul's PC of the game with the Steam overlay open, plus the log line with the Steam name;
- all in `production/qa/evidence/story-044-steam-on-godot-4-7/`.

**Status**: [~] Partly created: the cloud half is in `production/qa/evidence/story-044-steam-on-godot-4-7/`:
- `load.txt` (GodotSteam 4.24 loads in 4.7.2 on Linux);
- `headless-no-steam.txt` (the one line, then the canteen loads);
- `01-cloud-solo-start-no-steam.png`;
- `probe.txt` (34/34) and `exit.txt`;
- regression probes 037, 039 and 040, and `stamp.txt`.

The doc is `production/qa/evidence/story-044-steam-on-godot-4-7-evidence.md`. **Waiting on Abdul's PC:** the overlay screenshot `02-windows-overlay.png` and `windows-log.txt` with the Steam name (steps A-C in the evidence doc).

---

## Dependencies

- Depends on: nothing in this epic.
- Blocks: story 046, and 055's Steam build.

## Decisions this story needs

None of D1-D13. It uses Valve's test App ID until Abdul has an App ID for Last Dose.

## Calls beyond the design

For Abdul's review.

- Abdul's own App ID, 4948960, is used from the start instead of Valve's test App ID (`assets/data/net/steam.tres`) · chosen by Abdul 2026-12-13
- **GodotSteam GDExtension 4.24** (Steamworks SDK 1.65), the newest release, and not a pre-compiled GodotSteam editor. The project keeps the official Godot 4.7.2 editor · chosen 2026-12-13 (build)
- Only the Windows and Linux x86_64 libraries are installed; the 32-bit, ARM64, Android and macOS ones are left out · chosen 2026-12-13 (build)
- GodotSteam's optional updater editor plugin is left out. It is not needed for Steam, and when enabled it calls the Asset Library on each editor start · chosen 2026-12-13 (build)
- The addon's libraries are committed. `.gitignore` gets two lines that exempt `addons/godotsteam/` from its `*.dll` and `*.so` rules (about 18 MB) · chosen 2026-12-13 (build)
- GodotSteam's own project settings (auto-init, embedded callbacks, App ID) stay off. `SteamService` starts Steam itself and runs the callbacks in `_process`, also while paused · chosen 2026-12-13 (build)
- `SteamService` asks `isSteamRunning()` before `steamInitEx`, so with Steam closed the SDK prints nothing and the game logs exactly one line · chosen 2026-12-13 (build)
- **Log wording** (`steam_service.gd`):
  - on success, `Steam available: user "<name>", Steam ID <id>, App ID <id>, subscribed to this App ID: <true|false>`;
  - on failure, `Steam not available: <reason>`, where the reason is one of "GodotSteam is not loaded", a missing or wrong data file, "no App ID set…", "Steam is not running", or "steamInitEx failed with status N: <Steam's text>".

  Both use `print`, not warnings · chosen 2026-12-13 (build)
- A start happens once. A failed start is never retried in the same session, and a scene reload or restart does not start Steam again · chosen 2026-12-13 (build)
- The name, Steam ID and App ID are read once at start and cached. The App ID offered is the one Steam reports (`getAppID`) · chosen 2026-12-13 (build)
- `steamShutdown()` runs at `NOTIFICATION_PREDELETE`, which also covers quitting from code. A probe showed GodotSteam is still loaded then · chosen 2026-12-13 (build)
- `SteamData.app_id` defaults to 0 in the script, which means "not set": Steam is never called · chosen 2026-12-13 (build)
- The overlay check on Windows is run with the game started by Steam (a non-Steam-game shortcut to the console Godot with `--path`), following GodotSteam's own docs. The editor's play button is not used for it · chosen 2026-12-13 (build)
