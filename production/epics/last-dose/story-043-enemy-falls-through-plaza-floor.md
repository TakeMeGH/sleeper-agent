# Story 043: Bug: an enemy spawned at the plaza's north end can fall through the floor

> **Epic**: Last Dose
> **Status**: Ready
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

- [ ] **Reproduce first, on today's build.** A probe spawns each enemy type (melee, the three ranged guns, the boss) at every spawn point of both levels. It spawns many times at each, through the real wave spawner and enemy doors, and logs every enemy's lowest height and where it ended up. It also runs the old `Spawn1Front` spot, (-2.1, 0.0, -35.9).
  - The completion notes say whether the fall still happens and, if it does, its cause. Likely causes:
    - a spawn point with no floor or navigation mesh under it;
    - a gap or a missing collider in the floor mesh;
    - an enemy pushed off by a door, a doorway barrier (story 040) or a prop (story 039).
  - If it no longer happens, the notes name what fixed it (likely 34fab0d's new spawn points), with the probe as proof.
- [ ] **No enemy ends below the floor.** In the probe, every enemy spawned at every spawn point of both levels stands on the floor and walks into the level: none falls below the floor it spawned on, and none ends outside the level.
- [ ] **A safety net for any enemy that still falls.** An enemy that drops more than a set distance (data) below the lowest floor of its level is put back on the navigation mesh, at the reachable point nearest its spawn. A warning is logged.
  - It keeps its health, armour and wave membership.
  - A dead body that falls is removed instead.
- [ ] **A wave never waits on an enemy it cannot reach.** The wave's enemy count and its end (story 008) stay correct when an enemy is put back. The enemy doors (story 040) count it as out of their doorway.
- [ ] **Nothing else changes.** The probes of stories 021 (enemies and tables), 039 (props) and 040 (doors) still pass.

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

- `src/ai/enemy_base.gd`, `src/ai/enemy_data.gd` (or `src/levels/level_base.gd`): the safety net and its limit
- `src/levels/plaza.tscn`: only if the cause is in the level
- Probe: `.scratch/probes/p043.gd` (gitignored); its log is kept as `production/qa/evidence/story-043-enemy-falls-through-plaza-floor/probe.txt`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required:
- `probe.txt`: every spawn point of both levels, every enemy type, the lowest height and the end position of each spawn, before and after any fix;
- a retained screenshot in `production/qa/evidence/story-043-enemy-falls-through-plaza-floor/` of an enemy at the plaza's north spawns standing on the floor after it has come out (the old spot's floor, if the cause was there).

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-008-enemies-and-waves.md`, `story-022-level-art-canteen-and-plaza.md` (same folder)
- Also touches: stories 009 (levels), 021 (enemies and props), 039 (props), 040 (enemy doors)

## Calls beyond the design

For Abdul's review.

- A fallen enemy is put back on the navigation mesh near its spawn, keeping its health; a fallen body is removed · chosen 2026-12-13 (story creation)
