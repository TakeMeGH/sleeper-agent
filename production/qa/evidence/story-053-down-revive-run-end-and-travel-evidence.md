# Story 053: Down, revive, spectate, run end and level travel — evidence

> **Story**: `production/epics/multiplayer/story-053-down-revive-run-end-and-travel.md`
> **Type**: Integration
> **Captured**: 2026-12-14 with Godot 4.7.2 (official Linux build).
> - Probes ran headless with real ENet on localhost, one Godot process per player (three for `spectate3`).
> - Screenshots: each machine saved its own root viewport at 1280x720 in its own xvfb window (Compatibility renderer, software GL), so the light is darker than the Forward+ look of a Windows build.
>
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A, the host's decisions and the wire (LifeSync, run end, restart, travel gate, GO): network-programmer.
> - Part B, the player side (down, stand-up, revive hold, spectate camera, body and tag): gameplay-programmer.
> - Part C, the screens (CoopOverlay, the shared results panel): ui-programmer.
> - Engine check: godot-gdscript-specialist, report only. Its fixes went to parts A and B.
> - Solo baseline, the probes `p053`, `p053_shot`, `p053_restart`, the old probes' exit steps and the screenshots: qa-tester.
>
> **Depends on**: stories 048 and 051 (both Complete).
> **Decisions**: D3 (the host leaving ends the run) and D4 (down, revive, bleed out), confirmed by Abdul on 2026-12-13 ("keep all").

## What a player sees

These are two machines in one online session. The numbers for each frame are in [screenshots.txt](story-053-down-revive-run-end-and-travel/screenshots.txt).

| Shot | What it shows |
|---|---|
| [teammate-down-revive-ring.png](story-053-down-revive-run-end-and-travel/teammate-down-revive-ring.png) | The reviver's view mid-hold. Player 2 lies on the floor where they fell, and the tag over them reads **Player 2 / DOWN 0:21**. The prompt **Hold F to revive Player 2** has its ring half full (progress 0.49). The bleed timer stays at 20.81 s while the hold lasts. |
| [own-view-down.png](story-053-down-revive-run-end-and-travel/own-view-down.png) | The downed player's own view, lying tilted on the floor at the end of the collapse. **DOWN** in red and **0:26** below it. The HUD shows 5 BPM PASS OUT. |
| [revived-message.png](story-053-down-revive-run-end-and-travel/revived-message.png) | Just after a revive: **Player 1 revived Player 2** at the top, and Player 2 standing up. |
| [spectating-teammate.png](story-053-down-revive-run-end-and-travel/spectating-teammate.png) | An OUT player's camera following Player 1 from behind, under the lines **OUT — watching Player 1 / Click: next player / Back at the next wave**. |
| [results-host.png](story-053-down-revive-run-end-and-travel/results-host.png) | The shared results on the host: **EVERYONE IS DOWN**, time survived 1:15, wave 1. One row per player with kills, points and how they went down (**Heart attack**, **Bled out**). The host's own row is highlighted. **RESTART** has focus, and **MENU** is beside it. |
| [results-client.png](story-053-down-revive-run-end-and-travel/results-client.png) | The same results on the client, with its own row highlighted, **Waiting for the host** and **LEAVE**. |
| [exit-count.png](story-053-down-revive-run-end-and-travel/exit-count.png) | The exit is open and Player 2 stands in the green light. **1/2 at the exit** shows at the top. The host stands 5 m away, so nobody travels yet. |

No text runs off the 1280x720 screen in any chosen frame, and no two texts overlap. The only overlap is the F key drawn inside the revive ring, which is intended. Pressing Enter on the host's results fired Restart, which has focus, and the new game was up 0.749 s later (engine check item 9).

## How it works

- **LifeSync** (`src/net/life_sync.gd`, magic 0x4C) is created by PlayerRoster after SlotSync, online only. The host decides each player's life: PLAYING, DOWN or OUT.
  - A heart failure (pass-out or heart attack) downs the player.
  - A revive hold is checked by the host on every tick: reach plus a 1.0 m tolerance, the target DOWN, and one hold per reviver.
  - The bleed timer runs out to OUT. An OUT player returns at the next wave start.
  - The run ends when every player is DOWN or OUT at the same time.
  - Every machine applies the host's LIFE packets.
- **Down.** DeathCollapse plays and rests, and DownState locks input, consuming and buying. The Interactor is suppressed, and enemies drop the player as a target. Teammates see the body (PlayerBody `set_down`) lying where it fell, and the name tag shows "DOWN m:ss".
- **Revive** (`src/player/revive.gd`). Hold F for 3 s within 2.0 m and a 90° cone, and the ring fills. Letting go cancels the hold, and the bleed timer pauses while it is held.
  - On success the player stands up over 1.0 s at 80 bpm. Guns, points and substances are kept.
  - Every screen shows "<A> revived <B>".
  - A refused hold (out of reach, or someone else already reviving) is answered to the reviver alone.
- **Out.** SpectateCamera (priority 61) follows a living teammate, and a click switches to the next one.
  - At the next wave start the player returns at a start point at 80 bpm, with their guns and points and the run's starting substances (`restore_start_counts`).
- **Run end.** `RunState.end_shared_run` puts up one results screen on every machine: the team panel `run_end_team_panel.tscn`, with one item scene per player.
  - The host chooses Restart, which calls `Session.restart_run`: everyone reloads and the all-loaded wait runs again. Or the host chooses Menu, which ends the session with the D3 message.
  - A client sees "Waiting for the host" and Leave.
- **Travel.** The online exit is gated: `LevelRotation.exit_gate` waits until every PLAYING player stands in the exit box (`LevelExit.contains_point`).
  - "n/N at the exit" shows meanwhile.
  - DOWN and OUT players come along and stand up at 80 on the new level. A PLAYING player's heart is not reset, as in solo.
  - Every fade-in waits for the host's GO for that visit, for at most 5 s.
- **Protocol.** `session.tres` `protocol_version` 2 → 3, so a 052 build and a 053 build refuse to join each other.
- **Solo.** None of this exists: no LifeSync, and `exit_gate` is empty, so the exit travels at once. The death flow is story 018's collapse, tip, results and restart.

## Two copies over ENet: the probe `p053`

Thresholds are written in the probe header before run 1. The probe and its drivers are kept here as `.txt` copies: [p053.gd.txt](story-053-down-revive-run-end-and-travel/p053.gd.txt), [p053_run.sh.txt](story-053-down-revive-run-end-and-travel/p053_run.sh.txt), [p053_shot.gd.txt](story-053-down-revive-run-end-and-travel/p053_shot.gd.txt), [p053_restart.gd.txt](story-053-down-revive-run-end-and-travel/p053_restart.gd.txt).

| Scenario | Runs 1 / 2 (before fixes 3-5) | Final suite, two passes (final code) | What it measured |
|---|---|---|---|
| down | 48/0/1 inc · 48/0/1 inc | 48/0/1 inc · 48/0/1 inc | The host sees DOWN 0.016 s after the failure. The enemy drops its target in 0.016 s. The body lies 0.000 m from where it fell. No move, consume or buy, and the timer shows on the screen and on the tag. "Cannot shoot" is INCONCLUSIVE headless, because the mouse is not captured and WeaponHolder only fires when it is. |
| revive | 34/0 · 33/1 (probe) · run 3 34/0 | 34/0 · 34/0 | Revives at 3.000-3.017 s at 80.0 bpm; stand-up and input back in 1.02 s. Letting go cancels. A hold from 6.00 m is refused 0.016 s after it starts. A second reviver is refused. The bleed timer stays at 25.817 s over 1.2 s while held. |
| bleed | 21/0 · 21/0 | 21/0 · 21/0 | OUT at 29.999 s, with the two machines within 0.003 s of each other. The camera follows a teammate at 2.26 m. Back 0.002 s after the wave starts, at the start point (0.000 m), at 80 bpm, kit kept. |
| spectate3 | 23/0 · 23/0 | 23/0 · 23/0 | Three processes: a click switches between the two living teammates in 0.033 s. |
| end | 35/0 · 34/1 (probe) · run 3 35/0 | 35/0 · 35/0 | One down and one up does not end the run. All down gives one results screen on both, with the same time and wave (21.786 s, wave 1 on both) and the same rows. Restart: all loaded 0.134 s after it, then wave 1 1.484 s later. Menu gives the D3 message. A client's Leave takes 0.06 s. |
| travel | 26/4 · 26/4 (game) · runs 4-5 30/0 | 30/0 · 30/0 | "1/2 at the exit" shows and holds. Travel starts 0.027-0.107 s after the last player is in. The fade-ins start together, 0.003-0.012 s apart. A downed client stands up at 80 on the new level. PLAYING hearts are not reset (128.95-136.6 bpm). A client 7 s late fades in 0.017-0.018 s after its own level_ready. |
| hostleave | 20/0 · 20/0 | 20/0 · 20/0 | The host leaves while a client is down, and once at the results: the client gets the D3 message. |
| solo | 7/0 · 7/0 | 7/0 · 7/0 | One process, no session: story 018's flow (collapse, hold, fade, tip, results at 7.98 s); no LifeSync. |
| restart repro (`p053_restart`) | 5 fps: failed 2/2 (game) | 5 fps PASS · 60 fps PASS | After a Restart, a slow client starts the new run PLAYING at 80 bpm. The host drops the stale failure (`failures_not_loaded` 1). |

Every role of every run reported 0 rejected, 0 failed reads and 0 hash mismatches on all 11 streams, and LifeSync's stale count was 0.

**The FAILs and whose fault they were.** The two travel FAILs in runs 0-2 were game bugs, fixed in part A's fix round 3 (see [engine-check.md](story-053-down-revive-run-end-and-travel/engine-check.md)). The restart repro's FAILs were a game bug, fixed in fix round 4. The single FAILs in revive and end in run 2 were the probe's own fault:
- revive: the host's REVIVED reached the client in the frame its ring would have filled;
- end: the probe read the all-loaded time too early.

Both were fixed with no threshold change and passed in run 3 and in the suite.

## The old probes' exit steps

Travel online now waits for every living player, so steps that put only the host in the exit had to change. Each change has a "Story 053: exit step" note in the probe's header, and no threshold changed.
- p048 `_hc_client` now also steps into the exit, so `_hc_host` still tests the walk-in.
- p048 `_travel_host` and `_late_host`, p050 `_props_host` and `_late_host`, p050_shot `_shot_host`, p051 `_late_host` and the late part of p052 `_door_host` call the travel directly.

After the travel fix, p048 hc scored 33/0, and every changed scenario passed in the suite.

The p051 `fail` scenario: see "Checks on the final code" below.

## Solo is unchanged

- **Story 018's probe `p018`** (15 modes of the solo death flow) was restored from story 018's evidence and driven by [p018_run.sh.txt](story-053-down-revive-run-end-and-travel/p018_run.sh.txt). It was run twice on a copy of the code before story 053 ([baseline/](story-053-down-revive-run-end-and-travel/baseline/)), giving 166/0 both times. On story 053's code it gave 166/0 with **0 normalised lines differing** from the baseline, both after the build and in the final suite.
- **p052r and p051r** (the solo stand-ins for stories 052 and 051): 61/0 and 69/0, with 0 lines differing from the 053 baseline.
- **p053 solo**: 7/0 in every run.

## Engine check

The engine check found no must-fix in two passes. Five risks and two style items were fixed, and three were left with reasons. The probes later found three game bugs, all fixed. The details are in [engine-check.md](story-053-down-revive-run-end-and-travel/engine-check.md), and the full text is in [engine-check-report.txt](story-053-down-revive-run-end-and-travel/engine-check-report.txt).

## Checks on the final code

[suite_summary_final.txt](story-053-down-revive-run-end-and-travel/suite_summary_final.txt), the outputs in [suite-final/](story-053-down-revive-run-end-and-travel/suite-final/) and the script [suite053.sh.txt](story-053-down-revive-run-end-and-travel/suite053.sh.txt). One run at a time, one ENet port.

- **Parse and import:** 42/42 scripts parse; import has 0 ERROR lines.
- **p053:** every scenario passes twice; see the table above. **p053_restart:** passes at 5 fps and at 60 fps.
- **p052:** points 29/0, buy 23/0, door 22/0, slot 31/0, cards 46/0 (2 INCONCLUSIVE, as in 052), solo 10/0.
- **p051:** state 28/0, hits 25/0, pickups 37/0, maxammo 20/0, upgrade 14/0, late 18/0, solo 7/0. fail scored 19/2 in the suite. Both FAILs were the probe's, not the game's:
  - "no run end here" was story 051's rule. Under 053 both players are down after the host's heart attack, so the shared run end is the design. The check now expects one RESULTS with reason team_down on both machines within the 0.5 s grace plus a 1.0 s margin. Measured: 0.504-0.509 s.
  - "the waves go on" counted only new spawns in a 10 s window. Wave 1 (9 enemies for 2 players) finished spawning 0.2-0.4 s before the window opened (on 052's code only 1 spawned inside it). A per-frame watch shows the spawner running on 600 of 600 frames while the client is DOWN, and nothing in src/ holds it for a downed player. The check now asks for the spawner running on every frame, plus a spawn in the window or wave 1's queue already empty with enemies alive.
  - No threshold changed; each change has a "Story 053:" note in the header ([p051.gd.txt](story-053-down-revive-run-end-and-travel/p051.gd.txt)).
  - Re-runs: 23/0 and 23/0 ([p051-fail-reruns/](story-053-down-revive-run-end-and-travel/p051-fail-reruns/)).
- **p050:** props 35/0, zones 42/0, time 32/0, late 17/0, solo 7/0 (0 lines differing from 052's final).
- **p049:** solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50. All pass.
- **p048:** solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24. All pass.
- **p047:** t 57/0, solo 21/0, r 88/0. In 052, r scored 86/2 on drop timing; it passed this time.
- **p045:** 149/0.
- **Solo regressions:**
  - p018 166/0 and p052r 61/0, with 0 lines differing.
  - p051r 69/0, 0 lines differing.
  - p038 84/0, with 2 NOTRUN as before. Its 4 differing lines are PASS lines that name random cards.
  - p038b 9/0.
  - p037 32/0. The difference is the frame number, 790 against 792.
  - p039 65/0, 0 lines differing.
  - p035r 84/0, 0 lines differing.
  - p042 45/0. The difference is the frame-time line: average 2.56 ms against 2.09 ms, against a budget of 16.7 ms.
  - p040 24/0, p043 68/0.
- **Headless:** the main scene, game.tscn and test_drops_canteen (4 placed) all give 0 script errors.
- **Stamp:** [stamp.txt](story-053-down-revive-run-end-and-travel/stamp.txt) hashes the story's source and data files at close.

## Notes and open items

- **Look calls for Abdul:**
  - the DOWN name tag is large and low-contrast (slot blue on a dark scene);
  - the spectator's HUD still shows their own 5 BPM PASS OUT;
  - the exit banner "EXIT OPEN: WALK INTO THE GREEN LIGHT" runs across a teammate standing in the exit.
- **The teammate panel's bleed timer** (criterion 1) is story 054's panel. In this story the timer shows on the downed player's screen and on the teammate's name tag. LifeSync exposes `get_bleed_left` for the panel. Logged.
- **Revive has no height or line-of-sight check.** A body on another floor within 2.0 m horizontally counts.
- **The results team panel does not grow** in windows taller than 16:9.
- **The client watchdog** (`unanswered_failure_seconds`, 2.0 s) has not been triggered by any probe, so its recovery path is untested. If the host downs a player more than 2 s after the watchdog stood them up, the player lies down with a beating heart.
- **Two engine-check items were left**, with reasons: the GO visit mask past 65535 visits, and stale LIFE ordering on one reliable channel.
- **Write-guard warnings.** Every builder reported the project's write-guard hook warning on its `src/` and `assets/` writes and on the new probe files, and asked that the changeset be put to Abdul. It is listed under "Waiting on you" in the run report.
- **Not committed.** This run has no `--commit`.

## Acceptance criteria

| Criterion | Evidence | Result |
|---|---|---|
| Down (D4): collapse and stay down; no move, shoot or consume; 30 s timer on the screen and the panel; the body seen with its name; enemies ignore it | p053 down 48/0 ×4 (shoot INCONCLUSIVE headless); own-view-down.png, teammate-down-revive-ring.png. The panel is story 054's; the timer shows on the name tag | Met (the panel part is with 054) |
| Revive: hold F 3 s with a ring; letting go cancels; up at 80 with guns, points and substances; a message names who | p053 revive 34/0 ×4; teammate-down-revive-ring.png, revived-message.png | Met |
| Bleed out and return: OUT, the camera follows a teammate, a click switches; back at the next wave at a start at 80 with guns, points and the start substances | p053 bleed 21/0 ×4, spectate3 23/0 ×4; spectating-teammate.png | Met |
| The run ends only when every player is down or out: one results screen (time, wave, per-player kills, points, how); the host chooses Restart or Menu; clients wait | p053 end 35/0 ×4, p053_restart PASS; results-host.png, results-client.png | Met |
| Level travel together: waits for every living player, "n/N at the exit"; down or out players come along at 80; fades together | p053 travel 30/0 ×4 on the final code; exit-count.png | Met |
| The host leaving (D3) ends the run for everyone with a message | p053 hostleave 20/0 ×4 | Met |
| Solo unchanged (story 018's probe passes) | p018 166/0 with 0 lines differing from the baseline; p053 solo 7/0; p052r and p051r identical | Met |

## After story 054 (2026-12-15)

- **The "revived" and "is down" lines** now show in the NetMessages stack, top-left, not in CoopOverlay. CoopOverlay's own message and `show_message` are gone. `%OwnState` (DOWN or OUT, the timer) sits above the bar. `p053.gd` reads the lines through `_msg_lines()`.
- **The travel hold check in `p053.gd`** now measures in engine time: the process deltas from the frame after `level_loaded` to the fade-in start must be at least 5.0 and at most 5.35 s. Before, it used wall time from `level_loaded`, and the 5 s timer's first tick also counts the load frame's time before `level_loaded`. That is mostly the plaza navmesh bake on the main thread, 76-126 ms on the test VM, which can take the wall time under 4.9 s.
  - A 9-run trace on the pre-054 and 054 builds found no 054 node in the travel window.
  - Story 054's suite: travel 30/0 twice, every other p053 scenario as at this story's close.
  - The new probe is copied at `story-054-coop-screens/p053.gd.txt`. This folder keeps the 053 copy.
- **The teammate panel** that criterion 1 points to is story 054's. See `story-054-coop-screens-evidence.md`.
