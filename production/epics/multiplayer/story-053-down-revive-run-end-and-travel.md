# Story 053: Down, revive, spectate, run end and level travel

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 10. In solo the run ends when the heart passes out or gives out (the brief's fail state). In co-op one player's failure must not end everyone's run.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none beyond `docs/engine-reference/godot/modules/networking.md`.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [x] **Down** (D4). A player whose heart passes out or gives out goes down.
  - Their own view plays the death collapse (story 018) and stays on the floor.
  - They cannot move, shoot or consume.
  - A bleed-out timer (data, 30 s) shows on their screen and on the teammate panel.
    *(The teammate panel is story 054's. In this story the timer shows on the downed player's screen and on the teammate's name tag, and LifeSync exposes `get_bleed_left` for the panel.)*
  - Teammates see the body lying where it fell, with its name. Enemies ignore it.
- [x] **Revive.** A teammate holds F beside a downed player for 3 s (data), with a progress ring. Letting go cancels it.
  - The revived player gets up at 80 bpm with their guns, points and substances.
  - A message names who revived whom.
- [x] **Bleed out and return.** When the timer runs out, the player is out. Their camera follows a living teammate, and a click switches to the next one.
  - When the next wave starts, they return at a start point at 80 bpm, with their guns and points and the run's starting substances.
- [x] **The run ends when every player is down or out at the same time.**
  - Everyone sees one results screen: time survived, the wave reached, and each player's kills, points and how they went down.
  - The host chooses Restart (everyone restarts) or Menu. Clients see "waiting for the host".
- [x] **Level travel together.** When the exit opens, travel starts once every living player stands at it, and the screen shows how many are there ("2/3 at the exit").
  - Down or out players come along, and start the next level up, at 80 bpm.
  - Every screen fades together.
- [x] **The host leaving** (D3) ends the run for everyone with a message, as story 045 does.
- [x] **Solo is unchanged:** collapse, tip, results and restart as today (story 018's probe passes).

---

## Implementation Notes

- `death_collapse.gd` is the down animation, and it must be able to stand back up. Today it only ends in the tip and the results.
- `run_state` grows a per-player state (playing, down, out) and a shared end.

---

## Out of Scope

- Self-revive items, or revive upgrades on the cards.
- Spectating enemies or a free camera.

---

## Files

New:
- `src/net/life_sync.gd`, `life_sync_data.gd`, `revive_data.gd`; `assets/data/net/life_sync.tres`, `revive.tres`
- `src/player/down_state.gd`, `revive.gd`, `spectate_camera.gd`, `spectate_camera_data.gd`; `assets/data/player/spectate_camera.tres`
- `src/ui/coop/coop_overlay.tscn`, `coop_overlay.gd`, `coop_overlay_data.gd`, `revive_ring.gd`; `assets/data/ui/coop_overlay.tres`
- `src/ui/run_end/run_end_team_panel.tscn/.gd`, `run_end_player_row.tscn/.gd`
- `.uid` files for each new script

Changed:
- `src/run/run_state.gd` (per-player life, shared end), `player_roster.gd` (LifeSync online), `level_rotation.gd` (exit gate, fade-in hold and GO), `run_flow.gd`, `death_flow_data.gd`
- `src/levels/level_exit.gd` (`contains_point`, `feet_below_meters`)
- `src/net/session.gd` (`restart_run`), `card_sync.gd` (input while down or standing up), `player_state_sync.gd` (a client's failure counts only once it has loaded)
- `src/player/death_collapse.gd` (stand back up), `remote_player.gd`, `player_body.gd`, `player_body_data.gd`, `player_name_tag.gd`, `interactor.gd`, `player_controller.gd`
- `src/heart/heart_rate.gd` (`revive`), `src/dosing/substance_inventory.gd` (`restore_start_counts`), `src/audio/heart_rate_audio.gd`
- `src/ui/run_end/run_end_screen.gd`, `run_end_screen.tscn`, `run_end_data.gd`
- `assets/data/net/session.tres` (protocol 3), `player_body.tres`, `assets/data/ui/run_end.tres`

Probes (`.scratch/`, gitignored; copies in the evidence folder): `p053.gd`, `p053_run.sh`, `p053_shot.gd/.sh`, `p053_restart.gd/.sh`, `p018_run.sh` (with `p018.gd` restored); the exit steps in `p048`, `p050`, `p050_shot`, `p051`, `p052`; the fail scenario in `p051`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-053-down-revive-run-end-and-travel/`:
- retained screenshots: a downed teammate with the timer and the revive ring; a spectator view; the shared results screen; the exit counter;
- a probe log over ENet:
  - down, revive, bleed out, return at the next wave;
  - the run ending only when all are down;
  - travel waiting for every living player;
- the solo regression probes.

**Status**: [x] Created: `production/qa/evidence/story-053-down-revive-run-end-and-travel-evidence.md`, with screenshots and probe logs in `production/qa/evidence/story-053-down-revive-run-end-and-travel/`

---

## Dependencies

- Levels (story 062): clients must now load the carpark as the single endless map (`assets/data/levels/levels.tres`, `endless`), not the canteen and plaza; there is no exit and no travel.
- Depends on: `story-051-own-heart-kit-and-pickups.md`, `story-048-enemies-and-waves-on-the-host.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D3 (the host leaving), D4 (down, revive, bleed out)

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 7/7 passing (criterion 1's "on the teammate panel" is story 054's panel. The timer shows on the downed player's screen and on the teammate's name tag here.)
**Deviations**: none against the criteria. Advisory:
- **Game bugs the probes found, all fixed in this story:**
  - walking into the canteen exit never travelled online (feet 0.068 m below the box);
  - a client loading more than 5 s late got no GO and stayed black about 5 s;
  - after a Restart, a slow client started the new run DOWN (a stale failure from the old scene).
- **The client watchdog** (`unanswered_failure_seconds`, 2.0 s) has not been triggered by any probe, so its recovery path is untested.
- **Revive has no height or line-of-sight check.** A body on another floor within 2.0 m counts.
- **The results team panel does not grow** in windows taller than 16:9.
- **Still open from story 052:** a failed host is still waited on at the cards (up to the round timer). CardSync drops failed clients only.
- **Probe changes for the new rules:**
  - the exit steps in p048, p050, p050_shot, p051 and p052, because travel now waits for every living player;
  - p051 `fail` now expects the shared run end once both players are down, and a sounder "waves still run" check.

  No threshold changed.
- **Look calls for Abdul:**
  - the DOWN name tag is large and low-contrast;
  - the spectator's HUD shows their own 5 BPM PASS OUT;
  - the exit banner crosses a teammate standing in the exit.
- **Protocol version 3:** a 052 build and a 053 build refuse each other.

**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED. Files:
- `production/qa/evidence/story-053-down-revive-run-end-and-travel/`: 7 screenshots from two machines, the p053 ENet probe (8 scenarios, runs 0-5 and two final passes), the p053_restart repro, the p018 solo baseline and the final suite, the p051 fail re-runs and the engine check;
- `production/qa/evidence/story-053-down-revive-run-end-and-travel-evidence.md`.

**Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). The engine check (godot-gdscript-specialist, two passes) found no must-fix. Its five risks and two style items were fixed and three left with reasons.

## Calls beyond the design
Made during `/build-all-stories 44-55` and kept ("Keep it"); each is in `production/session-logs/decision-log.md`.
1. The bleed-out timer pauses while a revive is held (data flag).
2. A return raises substances to their starting counts and never lowers them.
3. At a travel, DOWN and OUT players stand up at 80 bpm. PLAYING players keep their heart rate, as in solo.
4. Revive wins over buying near a downed teammate.
5. **Revive reach** is horizontal within 2.0 m, with a flat 90° cone; the nearest body wins. The host allows a 1.0 m tolerance and re-checks every tick. A refused hold is answered to the reviver alone.
6. **The down pose:** the body lies on its back (-88°), falls in 0.6 s and rises in 0.8 s. The player's own stand-up takes 1.0 s, eased. The name tag shows the state as a second line.
7. **The results screen:**
   - The solo results stay built in code; the online team panel and its rows are new scenes.
   - Online hides the solo-only lines (reason, kills, points, best, PLAY AGAIN).
   - The columns are PLAYER / KILLS / POINTS / WENT DOWN, with the local row highlighted.
   - An online run never sets the session best.
8. **LIFE** carries both the reviver of record and the current holder. "{reviver} revived {target}" uses display names. Kills come from shot_hit, once per enemy.
9. **Travel:**
   - The exit count shows "0/N" from when the exit opens.
   - Feet count down to 0.5 m below the exit box (`LevelExit.feet_below_meters`, an export like the node's other settings).
   - The fade-in waits for the host's GO for at most 5 s of real time, and GO is still sent after the host's own hold times out.
10. **Restart** reloads with no fade; the results sit above the fade layer.
11. **A client's heart failure:**
    - It counts on the host only once that client has loaded the host's current level.
    - A failure inside this machine's travel window is not a down; the heart restarts when the level is ready.
    - A client failure the host does not answer within 2.0 s recovers locally (watchdog).
12. A card round that opens or closes during the stand-up keeps the input with whoever holds it (`DownState.set_input_gate`).
13. The session protocol version goes from 2 to 3.
14. The spectate camera uses process priority 61 and switches on "fire"; it sits 2.2 m back at a 1.6 m pivot.
