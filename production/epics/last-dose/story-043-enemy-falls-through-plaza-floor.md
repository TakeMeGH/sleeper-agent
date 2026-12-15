# Story 043: Bug: an enemy spawned at the plaza's north end can fall through the floor

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: S
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 3 and 4 (the levels and the enemy waves); a bug, not a new feature.

**Why**: Story 022's evidence (2026-11-26) logged this as a known gap, and story 009's probe showed the same fall: "In the plaza, a melee that spawns at Spawn1Front can fall through the floor at (-2, -34)." Abdul chose to log it as a bug story when closing story 022 (2026-12-13).

**What is known:**
- `Spawn1Front` was a ground-floor spawn point at (-2.1, 0.0, -35.9). Probes 009 and 022 found it 1.71 m from the navigation mesh (`snap_gap`), where every other spawn point was 0.32 m away.
- Commit 34fab0d (2026-12-04, "plaza doors and door spawns") replaced the plaza's spawn points. `SpawnUpperNorth` now stands at (-2.05, 8.4, -35.94), the same x and z on the upper floor, and `SpawnGroundNorth` at (1.95, 0.0, -35.54).
- Nobody has checked whether the fall still happens on today's build.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Physics is Jolt. Story 039 already puts fallen props back (`table.gd`: `PushablePropData.rider_fall_limit`), and nothing does the same for enemies.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From story 022's known gap and story 009's probe:*

- [x] **Reproduce first, on today's build.** A probe spawns each enemy type (melee, the three ranged guns, the boss) at every spawn point of both levels. It spawns many times at each, through the real wave spawner and enemy doors, and logs every enemy's lowest height and where it ended up. It also runs the old `Spawn1Front` spot, (-2.1, 0.0, -35.9).
  - The completion notes say whether the fall still happens and, if it does, its cause. Likely causes:
    - a spawn point with no floor or navigation mesh under it;
    - a gap or a missing collider in the floor mesh;
    - an enemy pushed off by a door, a doorway barrier (story 040) or a prop (story 039).
  - If it no longer happens, the notes name what fixed it (likely 34fab0d's new spawn points), with the probe as proof.
- [x] **No enemy ends below the floor.** In the probe, every enemy spawned at every spawn point of both levels stands on the floor and walks into the level: none falls below the floor it spawned on, and none ends outside the level.
- [x] **A safety net for any enemy that still falls.** An enemy that drops more than a set distance (data) below the lowest floor of its level is put back on the navigation mesh, at the reachable point nearest its spawn. A warning is logged.
  - It keeps its health, armour and wave membership.
  - A dead body that falls is removed instead.
- [x] **A wave never waits on an enemy it cannot reach.** The wave's enemy count and its end (story 008) stay correct when an enemy is put back. The enemy doors (story 040) count it as out of their doorway.
- [x] **Nothing else changes.** The probes of stories 021 (enemies and tables), 039 (props) and 040 (doors) still pass.

---

## Implementation Notes

- **Start from the old probes:** `production/qa/evidence/story-022-level-art/probe.txt` and `production/qa/evidence/story-009-levels-and-rotation/probe.txt` have the `PROBE reach spawn …` lines. A new probe in `.scratch/probes/` can reuse their reach check and add the fall log.
- **The safety net** belongs on `EnemyBase` (a check in `_physics_process`), with the limit in `EnemyData` or the level (`LevelBase`). `NavigationServer3D.map_get_closest_point` finds the point to put the enemy back.
- **If the cause is the level:** fix it in `plaza.tscn` (scene-first: a collider or a spawn point moved in the scene). Never hide it in code.

---

## Out of Scope

- New spawn points or changes to the wave mix.
- Props falling (story 039 already puts them back).

---

## Files

- `src/ai/enemy_base.gd`: the fall net (`_check_fall`, `rescue_from_fall`, spawn position, getters)
- `src/ai/enemy_data.gd`: `fall_rescue_depth` (4.0 m, default in the script, so no `.tres` changed)
- `src/levels/level_base.gd`: the level joins the group `level`; `get_lowest_floor_y()` (from the navigation mesh baked at load) and `find_current()`
- `src/levels/plaza.tscn`: not changed; the fall is not in today's level (commit 34fab0d's spawn points fixed it)
- New capture scenes: `src/run/game_floor_north_ground.tscn`, `src/run/game_floor_north_upper.tscn` (story 040's `enemy_doors_capture.gd`, plaza north doors)
- Probe: `.scratch/probes/p043.gd` (gitignored; copy kept as `script_p043.gd.txt`); its log is `production/qa/evidence/story-043-enemy-falls-through-plaza-floor/probe.txt`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required:
- `probe.txt`: every spawn point of both levels, every enemy type, the lowest height and the end position of each spawn, before and after any fix;
- a retained screenshot in `production/qa/evidence/story-043-enemy-falls-through-plaza-floor/` of an enemy at the plaza's north spawns standing on the floor after it has come out (the old spot's floor, if the cause was there).

**Status**: [x] Created: `production/qa/evidence/story-043-enemy-falls-through-plaza-floor/` (screenshots 01-02 of the plaza north doors, 2 capture logs, `probe.txt`: repro before the net 45/47 with the 2 fails at the old spot, repro with the net 68/68, net mode 35/35; regression probes 021, 039, 040; `stamp.txt`) and `production/qa/evidence/story-043-enemy-falls-through-plaza-floor-evidence.md`

---

## Dependencies

- Depends on: `story-008-enemies-and-waves.md`, `story-022-level-art-canteen-and-plaza.md` (same folder)
- Also touches: stories 009 (levels), 021 (enemies and props), 039 (props), 040 (enemy doors)

## Calls beyond the design

Kept as built: Abdul closed the story on 2026-12-13 ("okey mark these as done") with this list in the story; they were not asked one by one.

- A fallen enemy is put back on the navigation mesh near its spawn, keeping its health; a fallen body is removed · chosen 2026-12-13 (story creation)
- The fall no longer happens: only the old Spawn1Front spot drops an enemy (the group member spread north of it, onto a spot with no collider); commit 34fab0d's new spawn points fixed it, so `plaza.tscn` is unchanged · found 2026-12-13 (build)
- The lowest floor is the lowest vertex of the navigation mesh baked when the level loads (`LevelBase.get_lowest_floor_y()`: canteen 0.267, plaza 0.322), not a value set per level; re-bakes after props move do not change it · chosen 2026-12-13 (build)
- `fall_rescue_depth` is 4.0 m below that floor, on `EnemyData` with the default in the script; a fall reaches it about 0.9 s in · chosen 2026-12-13 (build)
- A put-back enemy stands still at the navmesh point nearest its spawn, with its velocity, knockback, link, detour and stuck state cleared and a new path asked for; no signal fires · chosen 2026-12-13 (build)
- A rescue can land behind a closed door, inside its doorway; the enemy walks out through the leaves (no collider). Re-opening the door would need `spawn_door.gd`; left as a known limit, since today's spawn points have no fall · chosen 2026-12-13 (build)
- An enemy that has no level (a test scene, or added before its level's `_ready`) has no net · chosen 2026-12-13 (build)
- The canteen's DoorAreaA spawn marker sits 0.7 m under a surface of the collision mesh, and one spot of its spread is inside a wall with no floor; no enemy fell there, and it is outside this story, so it is noted, not changed · found 2026-12-13 (build)

## Completion Notes
**Completed**: 2026-12-13 (closed on Abdul's "okey mark these as done")
**Criteria**: 5/5 passing
**Does the fall still happen?** Only at the old `Spawn1Front` spot, (-2.1, 0, -35.9). There, 15 of 45 spawns dropped an enemy: the group member spread north of it, to (-2.01, 0, -36.90), where there is no collider. At today's 12 spawn points of both levels, real waves included, 0 of 628 enemies fell. Commit 34fab0d's new spawn points fixed it, so `plaza.tscn` is unchanged.
**The safety net**: an enemy more than 4 m below its level's lowest floor is put back at the navigation-mesh point nearest its spawn, with a warning. It keeps its health, armour and wave membership. A fallen body is removed. Net mode 35/35; the old spot with the net 68/68, with no false rescue.
**Deviations**: None. The known limits are in the evidence doc and in the calls above.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-043-enemy-falls-through-plaza-floor/`:
- screenshots 01-02 of enemies standing outside the plaza's two north doors, and 2 capture logs;
- `probe.txt`: the repro before the net, the repro with the net, and net mode;
- regression probes 021 (sweep and frame time, within their noise), 039 (65 pass, 2 not run) and 040 (24/24), and `stamp.txt`, unchanged at close.
**Reviewed by**: self, no independent review (solo mode); engine check by godot-gdscript-specialist, nothing blocking. Four navigation calls are NOT SOURCEABLE in `docs/engine-reference/godot/`; they compile and the probe runs every one on 4.7.2.
**Sign-off**: none needed (Integration). Closed on Abdul's "okey mark these as done", 2026-12-13.
