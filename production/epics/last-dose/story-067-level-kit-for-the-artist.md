# Story 067: A level kit for the artist

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 3 (one map, designed by the team's artist) and 30 (doors to new areas). Build order step 11: "the artist gets a level kit (drop-in doors, spawn markers and machine spots, with a short guide)".

**Why**: The carpark was built from a copy of the canteen, so its markers sit at the canteen's coordinates, and some spawn points have no floor (story 061). A kit lets the artist place the game's pieces themselves and see at once when one is wrong.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 3 and 30 and build step 11:*

- [ ] **Drop-in pieces.** Each is one scene the artist drags in:
  - an area (story 065);
  - a buyable gate that wraps their gate model (story 066);
  - a spawn point with its enemy door;
  - a firing spot;
  - machine spots for the power switch, heart machine, wall gun, Overdose station and slot machine (one or more spots), plus the ammo crate and vending machine.
- [ ] **Each piece shows in the editor** with a label and a colour by kind, so a map reads at a glance from above.
- [ ] **The level checks itself on load** and warns, naming the node, about:
  - a spawn point or firing spot with no floor under it, or off the navmesh;
  - a spawn point in no area;
  - an area with no spawn points;
  - a gate with no area;
  - a machine spot facing a drop or a wall.
- [ ] **Machine spots work before their machines exist.** A spot for a machine not built yet (power switch, heart machine, wall gun, Overdose station) is an empty marker that its later story fills, with no change to the map.
- [ ] **A one-page guide**, `docs/art/level-kit-guide.md`, says how to build a map with the kit and how to check it. It is linked from `docs/art/artist-commit-guide.md`.
- [ ] **A small test map built only from the kit**, `src/levels/kit_test.tscn`, plays: three areas, two gates, waves, and every station that exists.
- [ ] **The load check passes** on the test map, and finds story 061's known problems in the carpark (SpawnI, SpotA and SpotB).

---

## Implementation Notes

- Make the pieces `@tool` only where the editor needs to draw something. Keep the game logic in the runtime scripts.
- The load check is a helper that reports what it finds and never fixes anything.

---

## Out of Scope

- The power switch, heart machines, wall guns and Overdose station themselves (brief steps 12-14).
- Placing the carpark's pieces (story 068).

---

## Files

- New, in `src/levels/kit/`:
  - pieces: `kit_area.tscn`, `kit_gate.tscn`, `kit_spawn_point.tscn` (+ `kit_spawn_point.gd`), `kit_firing_spot.tscn`, `kit_machine_spot.tscn` (+ `machine_spot.gd`);
  - the editor look: `kit_look.gd` (the only `@tool` script);
  - the load check: `level_check.gd`, `level_check_data.gd`;
  - the machine map: `machine_kit_data.gd` (`@tool`).
- `src/levels/level_base.gd`: places the machines at their spots, runs the load check once the navigation answers, and on F6 plays an unlisted level as a one-level endless run.
- `src/levels/buy_gate.gd`: warns about a bad Open Animation and falls back to "simply goes"; caches the clip length.
- New data, in `assets/data/levels/`: `machine_kit.tres`, `level_check.tres`, `levels_kit_test.tres`.
- New test map `src/levels/kit_test.tscn`, with wrapper `src/run/game_kit_test.tscn` and captures `src/run/game_kit_top.tscn`, `src/run/game_kit_gate.tscn`.
- New `docs/art/level-kit-guide.md`; one link line in `docs/art/artist-commit-guide.md`.
- Probes: `.scratch/probes/p067.gd`, `p067_gate.gd`, `p067_restart.gd`. Scratch maps: `.scratch/kit_f6_scratch.tscn`, `.scratch/kit_check_cases.tscn`.
- Evidence: `production/qa/evidence/story-067-level-kit-for-the-artist/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required in `production/qa/evidence/story-067-level-kit-for-the-artist/`:
- a top-down editor screenshot of the test map;
- the load check's output on the test map and on the carpark;
- a run on the test map.

**Status**: [x] Probe logs, load-check logs and editor screenshots retained (tests waived at qa.level minimal)

---

## Dependencies

- Depends on: `story-065-areas-switch-on-spawn-points.md`, `story-066-buyable-gates.md` (same folder)
- Also touches: stories 029 (doors), 040 (enemy doors), 061 (carpark)

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 7/7 passing
**Deviations**: advisory:
- Labels touch where pieces sit close together: a gate's label runs into its area's, and the ammo crate's into the heart machine's (editor screenshots 03-05). They still read.
- The carpark check finds a new problem besides story 061's: a deck collider 0.6 m in front of the slot machine, probably a parapet. Story 068 turns the machine.
- The debug view (`kit_markers` metadata) is read on the game or capture scene root, not on a level's own root.
- Leak lines at exit ("6 ObjectDB instances leaked") are in every run, and were already in story 060 and 061 logs.

**Fix rounds**: 2.
1. F6 on a new map plays that map as a one-level endless run (it opened the canteen before); a gate with a bad Open Animation warns and falls back to "simply goes" instead of failing.
2. Found by opening the real editor: the machine spots drew nothing there (`MachineKitData` made `@tool`). From the engine check: the load check's wait no longer resumes on a freed level, it waits for this level's own region, and an unused enemy doorway leaves before the navigation bake.

**Test Evidence**: waived at qa.level minimal. Retained in `production/qa/evidence/story-067-level-kit-for-the-artist/`:
- `p067-probe.log` (16/16): waves only in open areas; a gate bought at 1000 opens its area; the ammo crate, vending machine and slot machine each work through the Interactor; the empty spots spawn nothing; the kit map's check prints 0 warnings.
- `carpark-check.log`: 8 warnings naming SpawnI, SpotA, SpotB and the slot machine. The check takes 2.4-2.9 ms and runs after the load.
- `check-cases.log`: a spawn point in no area, an area with no spawn points, a gate with no area.
- `f6-new-map.log`, `gate-bad-animation.log`, `restart-during-check.log`.
- Screenshots: `01-kit-map-top-down.png` (in-game debug view), `02-kit-map-in-game.png`, `03-editor-look.png`, `04-editor-top-down-west.png`, `05-editor-top-down-east.png` (the real editor).

**Reviewed by**: self, no independent review

## Calls beyond the design
- A machine spot places an existing machine at runtime through a kind-to-scene data map (`assets/data/levels/machine_kit.tres`). The slot machine goes on the first spot only (`max_per_level`) · kept 2026-12-15
- The editor look is drawn by the script as internal nodes, so nothing is saved into the artist's level. It is styled through KitLook's exports, not as selectable nodes (`src/levels/kit/kit_look.gd`) · kept 2026-12-15
- The debug view turns on with root metadata `kit_markers = true`, with no export or project setting (`kit_look.gd`) · kept 2026-12-15
- Machines are placed by `LevelBase` before the navigation bake, in tree order (`machine_spot.gd`, `level_base.gd`) · kept 2026-12-15
- The spawn point is the marker itself. It builds its enemy door from the models listed in Doors, or drops its doorway when none are listed. The doorway is 0.61 m in front, copied from the canteen (`kit_spawn_point.gd`) · kept 2026-12-15
- The check's distances: floor within 1.5 m below; navmesh within 1.0 m; floor 1.5 m in front of a machine; a wall ray 1.0 m long at 1.0 m height; wait at most 30 frames (`assets/data/levels/level_check.tres`) · kept 2026-12-15
- The check counts any machine-kit scene as a machine, placed directly or on a spot. A machine's front is its local -Z (`level_check.gd`) · kept 2026-12-15
- F6 on a level that no list names plays it as a one-level endless run with game.tscn's settings (`level_base.gd`) · kept 2026-12-15
- The kit map's layout and colours (`kit_test.tscn`, `machine_kit.tres`, `kit_*.tscn`) · kept 2026-12-15
