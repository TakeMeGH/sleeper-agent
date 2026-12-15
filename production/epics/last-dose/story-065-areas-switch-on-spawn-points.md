# Story 065: Areas: spawn points and firing spots switch on with their area

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 30 (doors to new areas: "Enemies spawn only in opened areas, nearest to the player first").

**Why**: The carpark's reach probe (story 061) found its spawn points in three cut-off parts of the map. On the endless map that split is the design: each part is an area, and its spawn points belong to it. What's missing is the link between an area and its points.

**What is known (2026-12-15):**
- Story 029 already gates spawn points: a `DoorArea` room's markers join the spawner once its `BuyDoor` opens (`WaveSpawner.add_spawn_points`).
- The spawner uses points in a fixed rotation (`point = groups mod count`, story 019). It does not choose by distance to the player.
- Ranged enemies take any `firing_spot` in the level, including ones they cannot reach.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's feature 30:*

- [ ] **A level is made of areas.** An area node holds an id, its spawn points and its firing spots, and is opened by a gate (story 066). The start area is open from the start.
- [ ] **Only open areas spawn.** No enemy ever spawns at a point in a closed area. Opening an area adds its points to the running wave, which re-plans its remaining groups.
- [ ] **Nearest to the player first.** Each group picks the open spawn point nearest the player by walking distance (navigation path). Points closer than a minimum distance, which is data, are skipped so enemies don't appear beside the player. Ties break the same way every time.
- [ ] **Ranged enemies use only open firing spots** that they can reach.
- [ ] **Areas stay open for the run.** The run keeps the open areas, and a restart closes all but the start area.
- [ ] **Enemy doors still work** at area spawn points (story 040).
- [ ] **Old levels keep working:** a level with no area nodes behaves as today, so the canteen, plaza and story 029's rooms are unchanged.
- [ ] **A probe proves it** on a test map with three areas:
  - with one area open, no spawn outside it;
  - after each opening, the nearest open point is used;
  - every spawned enemy reaches the player;
  - restart closes all but the start area.

---

## Implementation Notes

- Build on `add_spawn_points` and story 029's run-state keys rather than adding a second mechanism.
- Choosing by distance replaces story 019's fixed rotation only where areas exist.
- Co-op (multiplayer epic) isn't built yet. Keep the area state in one place the host could own later.

---

## Out of Scope

- The gate itself and its look (story 066).
- The carpark's own areas (story 068).

---

## Files

- `src/levels/level_area.gd` (new, `LevelArea`) and its `.uid`
- `src/waves/wave_spawner.gd`: on area levels each group takes its point when it starts (nearest by walking distance, turns through the nearest few); levels without areas keep the fixed rotation
- `src/waves/wave_data.gd`, `assets/data/waves/default_waves.tres`: `spawn_min_distance`, `spawn_nearest_count`, `spawn_reach_tolerance`
- `src/run/run_state.gd`: open areas for the run
- `src/run/level_rotation.gd`: areas wired next to the doors
- `src/levels/level_base.gd`: `get_areas()`
- `src/ai/ranged_enemy.gd`, `src/ai/enemy_data.gd`: firing spots only in open areas and reachable (`spot_reach_tolerance`)
- `src/levels/test_areas.tscn`, `src/run/game_test_areas.tscn`, `assets/data/levels/levels_test_areas.tres` (new): the three-room test map
- Probe: `.scratch/probes/p065.gd`, `.scratch/capture_065.tscn`
- Evidence: `production/qa/evidence/story-065-areas-switch-on-spawn-points/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required: the probe log in `production/qa/evidence/story-065-areas-switch-on-spawn-points/`.

**Status**: [x] Probe log and screenshot retained (tests waived at qa.level minimal)

---

## Dependencies

- Depends on: `story-062-carpark-place-in-the-run.md` (same folder)
- Also touches: stories 019 (spawn order), 029 (doors to new areas), 040 (enemy doors)

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 8/8 passing
**Deviations**: advisory:
- On an area level a group's point is chosen when the group starts, so an enemy door opens then and its members come about 1 s later (the door's lead) than on the canteen.
- The cost of the path searches (one per open point at each group start, one per candidate firing spot) was not measured. The carpark check is story 068's.
- The test map's closed rooms are walkable until story 066's gates block them.
- Engine-check guards for a missing player, level or game data were not added: the game always has them.
- The area wiring sits in `level_rotation.gd`, which the story's file list did not name.

**Test Evidence**: waived at qa.level minimal. Retained in `production/qa/evidence/story-065-areas-switch-on-spawn-points/`:
- `p065-probe.log`, after fix round 1: areas 15/15, farthest 2/2, canteen 3/3;
- `01-test-map-top-down.png`.

**Fix rounds**: 1. From the engine check:
- a point with no path no longer counts as far enough away;
- a ranged enemy with no spot retries every 0.4 s, not every frame.

**Reviewed by**: self, no independent review

## Calls beyond the design
- Groups take turns through the 3 nearest open points, skipping any nearer than 8 m by walking distance. If every point is that close, the farthest reachable one is used. (`spawn_nearest_count = 3`, `spawn_min_distance = 8.0`, `spawn_reach_tolerance = 0.5` in `assets/data/waves/default_waves.tres`) · kept 2026-12-15
- Each wave's first group starts again at the nearest point (`src/waves/wave_spawner.gd`) · kept 2026-12-15
- Points with no path rank last and are used only when no point has a path (`src/waves/wave_spawner.gd`) · kept 2026-12-15
- A firing spot counts as reachable when the path ends within 0.5 m of it. After a failed pick, a ranged enemy waits 0.4 s before trying again. (`spot_reach_tolerance`, `spot_retry_seconds` in `src/ai/enemy_data.gd`) · kept 2026-12-15
- Spawn markers outside every area stay in use, counted as open (`src/waves/wave_spawner.gd`) · kept 2026-12-15
- `LevelArea.open(animated)` and its `opened` signal carry an animated flag for story 066's gate (`src/levels/level_area.gd`) · kept 2026-12-15
