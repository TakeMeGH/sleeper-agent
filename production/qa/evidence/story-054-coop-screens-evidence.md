# Story 054: Co-op screens (teammate panel, Esc menu online, tutorial off, messages) — evidence

> **Story**: `production/epics/multiplayer/story-054-coop-screens.md`
> **Type**: UI (with an Integration probe)
> **Captured**: 2026-12-14/15 with Godot 4.7.2 (official Linux build).
> - Probes ran with real ENet on localhost, one Godot process per player (four for `panel`).
> - The Esc and solo checks ran in xvfb, so the mouse mode is real. The others ran headless.
> - Screenshots: each machine saved its own root viewport at 1280x720 in its own xvfb window (Compatibility renderer, software GL), so the light is darker than the Forward+ look of a Windows build.
>
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part 1, the teammate panel in the status bar and the bar's online height: ui-programmer.
> - Part 2, the message stack (NetMessages), LifeSync's down and revived lines, the lobby joins and leaves, CoopOverlay without its old message: ui-programmer.
> - Part 3, the Esc menu online (CoopMenu): ui-programmer.
> - Part 4, the player's input hold for the menu, the tutorial off online, the name tag font: gameplay-programmer.
> - Engine check: godot-gdscript-specialist, report only.
> - Solo HUD baseline (taken on a copy of the code before 054), the probe `p054`, the screenshots and the re-runs of the older probes: qa-tester.
>
> **Depends on**: stories 051 and 053 (both Complete).
> **Decisions**: D11 (the tutorial is off online), confirmed by Abdul on 2026-12-13 ("keep all"). Calls made during the run are listed under "Calls beyond the design" in the story's Completion Notes.

## What a player sees

These shots come from online sessions of 2 to 4 players. The numbers for each frame are in [screenshots.txt](story-054-coop-screens/screenshots.txt).

| Shot | What it shows |
|---|---|
| [teammate-panel-3.png](story-054-coop-screens/teammate-panel-3.png) | The host with three teammates. A row above the HUD boxes holds one item per teammate, each in its slot colour: **Player 2 ♥ 195 BPM** (red, pulsing: danger), **Player 3 DOWN 0:19** and **Player 4 OUT until next wave**. The 3D view and the six HUD boxes are not covered. |
| [esc-menu-online.png](story-054-coop-screens/esc-menu-online.png) | A client with Esc pressed: **MENU**, "The game keeps running.", "You cannot rejoin this run.", **Resume** (focused) and **Leave run**. The game time keeps counting, nothing pauses, the mouse is free and the player's own input is held. |
| [message-stack.png](story-054-coop-screens/message-stack.png) | Three messages stacked top-left in their kind's colour: **Player 2 is down** (red), **Player 1 revived Player 3** (green), **Player 4 left** (grey). They are far from the crosshair. Each holds for 2.5 s and then fades over 0.5 s, in real time. |
| [lobby-joined.png](story-054-coop-screens/lobby-joined.png) | The host's lobby: **Player 2 joined**, **Player 3 joined**, **Player 4 joined** at the top left. The lines end at x 304, 16 px clear of the lobby panel. |
| [name-tag-font.png](story-054-coop-screens/name-tag-font.png) | The "Player 2" name tag over a teammate, in the HUD font and the same slot blue as the panel row. |
| [solo-hud.png](story-054-coop-screens/solo-hud.png) | Solo: the HUD of story 005's calm scene. It is byte-identical to the shot taken before 054, with no teammate row and no messages. |

"Connection to the host lost" is not a stack line. The session ends and the game returns to the menu in the same frame, so the menu's own message shows it (decision C, `session.tres` `text_connection_lost`).

## How it works

- **The teammate panel** (`src/ui/hud/teammate_panel.tscn`, one `teammate_item.tscn` per teammate) is a row inside the HUD's bar, above the six boxes.
  - Online, the bar is 0.26 of the screen height instead of 0.20, so the row fits without shrinking the boxes. The 3D view is 43.2 px shorter at 720p (decision D).
  - The panel reads the per-player state that story 051 sends (PlayerStateSync) and LifeSync's DOWN/OUT. It never asks the network itself.
  - The colours, the zone colours and the texts are in `assets/data/ui/teammate_panel.tres`.
- **The Esc menu** (`src/ui/coop_menu/coop_menu.tscn`, layer 26) opens over a running game online.
  - It holds the player's own input through `PlayerController.set_menu_hold`. Look, move, dive, interact, revive and the weapon holder all read `is_input_blocked()`.
  - It never pauses and never changes the time scale.
  - It closes itself on a card round, a run end or a session end. Leave run calls `Session.leave()`.
  - In solo the old Esc behaviour is unchanged: the mouse is freed.
- **Messages** (`src/ui/messages/net_messages.tscn`, layer 9) are a stack of at most 4 lines, top-left.
  - LifeSync posts "is down" and "revived". The main menu's own instance posts "joined" and "left" from Session.
  - Each line holds and fades in real time.
  - `line_width` is 440 px in a run and 288 px in the main menu, where the lobby panel starts at x 320. A long name ends in an ellipsis.
- **The tutorial** (`src/tutorial/tutorial_host.gd`) does not begin online (D11). Solo starts it exactly as before.
- **Name tags** (story 047) take their font from `hud_theme.tres` through `player_body.tres` `name_theme`, and their colour from the player's slot, which is the panel's colour.

## Two to four copies over ENet: the probe `p054`

`.scratch/probes/p054.gd` with `p054_run.sh <scenario> <run>` (copies: [p054.gd.txt](story-054-coop-screens/p054.gd.txt), [p054_run.sh.txt](story-054-coop-screens/p054_run.sh.txt)). Each scenario was run at least twice.

| Scenario | What it checks | Runs |
|---|---|---|
| `panel` (4 processes) | Every observer shows one item per teammate with name, colour and rate. The rate is coloured by zone and pulses in danger. A teammate's row shows DOWN with the bleed-out count, then OUT, then their rate again on return. A leaver's row goes. A long name is cut with an ellipsis. The items fit in 3 x 412 px and cover neither the 3D view nor the boxes | 100/0 in runs 1, 2 and 3 |
| `esc` (2 xvfb) | The menu opens and closes with Esc. While it is open, input is held (W moves 0 m), the mouse is visible, nothing pauses and the host's run time goes on. It closes on a card round. Engine-check risks 1, 2, 5 and 7 are covered (below) | 75/0 in runs 3 and 4 (runs 1-2: see below) |
| `messages` (3 processes) | The joined and left lines in the lobby, the down and revived lines in a run, the stacking, the 4-line cap, the hold and fade times, no line over the crosshair or the banners in any frame, and the lobby lines clear of the panel | 52/0 in runs 3 and 4 |
| `tutorial` | Off for the host and the client online; on in solo | 18/0 in runs 1, 2 and 3 |
| `tag` | Name tags use the panel's font and colour | 12/0 in runs 1, 2 and 3 |
| `solo` (xvfb) | No co-op node exists in solo, and Esc frees the mouse as before | 7/0 in runs 1, 2 and 3 |

The suite then ran every scenario twice more on the final code, and all of them passed (see "Checks on the final code").

Every SCRIPT ERROR count is 0. Every stream counter for stale, rejected, unknown or unanswered messages reads 0. The only error lines are ALSA's `ERR_CANT_OPEN` (xvfb has no audio device).

**Probe-only changes during the runs** (the header of each probe records the change and the reason):
- `panel-0`, `messages-0` and `esc-0` were shake-out runs with probe faults only:
  - headless canvas size;
  - names read after a leave;
  - lobby lines counted with in-run lines;
  - a probe lambda whose capture was freed.
- The esc host-time check compared run time with wall time. The host ran at 7.6 fps under two xvfb windows, and the engine drops the time of frames longer than 8 physics steps. So runs 1 and 2 failed it (13.41 s in 13.93 s of wall time) while `paused` stayed false and time scale stayed 1. The check now compares against the engine's own physics ticks/60 ±0.25 s, watches pause and time scale in every frame, and keeps the wall time as INFO. Runs 3 and 4 pass. In run 4 the old measure would still have failed (−0.274 s).
- `p053.gd` reads the revived line from NetMessages now (engine-check risk 8).
- `p053.gd`'s travel check measured the 5 s fade-in hold in wall time. See "Story 053's travel check" below.

## The solo HUD is unchanged

Criterion 6 compares against the solo HUD as it was just before 054. The original screenshots of stories 005 and 024 had already drifted from the game before this story started (story 005: 560,097 of 921,600 px differ). Later stories added a POINTS box and slot cells, and changed the lighting. [baseline/README.txt](story-054-coop-screens/baseline/README.txt) describes that drift, frame by frame.

- **Baseline:** `.scratch/probes/p054_solo.gd` on a copy of the code before 054, run twice, run 1 identical to run 2. Shots: story 005's calm scene at 1280x720, 1920x1080 and 1280x1024, story 024's HUD-balance scene, and the real solo start.
- **After 054** ([solo-after/](story-054-coop-screens/solo-after/), [diff](story-054-coop-screens/solo-after/diff-vs-baseline-run1.txt)):
  - all four PNGs are byte-identical to the baseline;
  - the rect logs differ only by the planned changes:
    - a new `Rows` box with the old `Boxes` rect;
    - a hidden `TeamPanel`;
    - `get_bar_height_ratio()` = 0.20;
    - the `Boxes` row is 1261.0 px wide instead of 1261.334 (VBox rounding), and every box rect is unchanged.
  - The tutorial, Esc and W values are unchanged.

## Story 053's travel check

Story 053's probe checks that with a client loading 7 s late, the host's fade-in starts at the 5 s limit. It measured the hold in wall time from `level_loaded`. On this build it came out at 4.89 s, under its 4.9 s bound, in 4 of 6 runs. The pre-054 copy did not do this in 12 runs.

A trace of the load frame on both builds (9 traced runs) found the cause:
- None of 054's nodes or scripts enters the tree anywhere in the travel window. All 847 nodes in the load frame come from the plaza level.
- The hold timer is created inside `level_loaded`. Its first tick counts the load frame's time before `level_loaded`: mostly the plaza navmesh bake on the main thread plus collision registration, 76-126 ms on this VM.
- In the one slow run caught, every kind of work in that frame ran about 1.45x slower.
- A fresh import of the 054 code produced a short hold in 1 of 7 runs, against 0 of 7 for the pre-054 copy. That is no code effect.

The check now measures the hold in engine time: the process deltas from the frame after `level_loaded` to the fade-in, ≥ 5.0 and ≤ 5.35 s. The wall time and the timer credit are kept as INFO. Runs s054g and s054h both measured 5.0165 s (298 frames) and passed 30/0. The new probe is [p053.gd.txt](story-054-coop-screens/p053.gd.txt). Story 053's evidence keeps its own copy.

## Engine check

The engine check found no must-fix. Its findings, and what the probe showed for each, are in [engine-check.md](story-054-coop-screens/engine-check.md). The full report is [engine-check-report.txt](story-054-coop-screens/engine-check-report.txt).

## Checks on the final code

The suite is [suite054.sh.txt](story-054-coop-screens/suite054.sh.txt). It ran once on the final code, on 2026-12-14T07:00Z (UTC), one step at a time, with one ENet port. The summary is [suite_summary_f054.txt](story-054-coop-screens/suite_summary_f054.txt) and the outputs are in [suite-f054/](story-054-coop-screens/suite-f054/). **Everything passes.**

| Step | Result |
|---|---|
| Parse (60 scripts: every 054 file, the five bar-ratio readers, the 053 files, the probes) | 60/60 ok |
| Import | exit 0, 0 ERROR lines |
| p054, two passes | panel 100/0, esc 75/0, messages 52/0, tutorial 18/0, tag 12/0, solo 7/0, in both passes |
| Solo HUD against the pre-054 baseline | All four PNGs (005 calm at 1280x720, 1920x1080 and 1280x1024; 024 HUD balance): 0 pixels differ. Rect logs, by key: 11 lines in each of the five, all the planned ones (Rows, the hidden TeamPanel and Items, the ratio line, the Boxes rounding, COOP count 1) |
| p053, two passes | down 48/0 (1 INCONCLUSIVE: the headless shot, as at 053's close), revive 34/0, bleed 21/0, spectate3 23/0, end 35/0, travel 30/0, hostleave 20/0, solo 7/0, in both passes |
| p053_restart | client at 5 fps and at 60 fps: both exit 0, 0 PROBE FAIL lines |
| p052 | points 29, buy 23, door 22, slot 31, cards 46 (2 INCONCLUSIVE, the headless shots, as before), solo 10; 0 FAIL |
| p051 | state 28, hits 25, fail 23, pickups 37, maxammo 20, upgrade 14, late 18, solo 7; 0 FAIL |
| p050 | props 35, zones 42, time 32, late 17, solo 7; 0 FAIL |
| p049 | solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50; 0 FAIL |
| p048 | solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24; 0 FAIL |
| p047 | t 57, solo 21, r 88; 0 FAIL |
| p045 | 149/0 |
| p018 (death flow, solo) | 166/0. Against 053's final run, 2 normalised lines differ: the same "level clear" line sits one line later |
| p052r, p051r (solo economy, solo heart and kit) | 61/0 and 69/0, 0 lines differing from 053's final run |
| p038 (cards) | 84/0, 2 NOTRUN (mouse restore headless, as before). 6 lines differ from 053's final run: the random card names |
| p038b | 9/0 |
| p037 (slow-motion zone) | 32/0. 2 lines differ: the physics frame the sound played on (801, against 790) |
| p039 (props) | 65/0, 2 NOTRUN as before, 0 lines differing |
| p050 solo against 053's final run | 0 lines differing |
| p035r | 84/0, 0 lines differing |
| p042 (bullets) | 45/0. 2 lines differ: the frame time (average 2.33 ms against 2.56 ms; worst 5.8 ms) |
| p040, p043 | 24/0, 68/0 |
| Headless runs | main scene, `game.tscn` and `test_drops_canteen.tscn` (4 placed): exit 0, 0 script errors |

The "3 resources still in use at exit" line in the headless `game.tscn` log is the same as in 053's final suite.

## Notes and open items

- **The 3D view is 43.2 px shorter online** at 720p, so the teammate row fits above the boxes (decision D). Solo is unchanged. This is a look call for Abdul.
- **Opening Esc cancels a revive hold**, including a full hold waiting for the host. This was the builder's choice: Esc is a deliberate act.
- **The host's mouse after the cards**: engine-check risk 1 could not be reproduced. The host's mouse is captured after the cards close. Recorded in case it shows on a real machine.
- **A returning teammate's row** shows their rate from before the down ("5 BPM", pulsing) for 2 frames until a fresh sample arrives. Left as is: it is too short to see.
- **Two name tags overlap** when bodies stand in a line, e.g. at the spawn. This predates 054, which changed only the tags' font and colour.
- **The plaza navmesh is baked on the main thread** at every load (55-90 ms here). It happens under the travel fade, so it cannot be seen. It predates 054 and is a performance note for the level owner.
- **Steam names**: the panel cuts a long name with an ellipsis (narrow 24-character names fit). The lobby lines are now cut at 288 px.

## Acceptance criteria

| # | Criterion | Evidence | Met |
|---|---|---|---|
| 1 | A teammate panel in the status bar's style shows each teammate's name and colour, rate coloured by zone with a danger pulse, DOWN with the bleed-out time, or OUT. It fits 3 teammates without covering the 3D view or the boxes. Its layout is a `.tscn` with an item scene per teammate | teammate-panel-3.png; p054 panel 100/0 in 5 runs; `teammate_panel.tscn` + `teammate_item.tscn` | Yes |
| 2 | Esc online opens a small menu (Resume, Leave run) over a running game. The player's input stops and nothing pauses. Solo Esc is unchanged | esc-menu-online.png; p054 esc 75/0 in 4 runs; p054 solo 7/0 in 5 runs | Yes |
| 3 | The tutorial is off online (D11). Solo keeps it | p054 tutorial 18/0 in 5 runs | Yes |
| 4 | Short messages for joined/left, is down/revived, and connection lost. They stack, fade and never cover the crosshair | message-stack.png, lobby-joined.png; p054 messages 52/0 in 4 runs; connection lost through the menu message (decision C) | Yes |
| 5 | Teammates' name tags use the panel's font and colours | name-tag-font.png; p054 tag 12/0 in 5 runs | Yes |
| 6 | Solo shows none of this, and the HUD screenshots of stories 005 and 024 still match | solo-hud.png; solo-after/ and the suite's solo-hud/ both byte-identical to the pre-054 baseline; the 005/024 drift predates 054 (baseline/README.txt) | Yes |
