# Story 061: Carpark: a scene that loads and plays

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Not in the brief yet: Abdul named it on 2026-12-15, when the art branch was merged. The brief's Out of scope still allows only the canteen and plaza, so this story makes the scene work without adding it to the run. Story 062 settles its place.

**Why**: The artist built `src/levels/carpark.tscn` on the `art` branch (merged 0b83a64), starting from a copy of the canteen. It loads, but it can't be played as it stands.

**What is known (from the merge check, 2026-12-15):**
- **No floor collision.** The three ground meshes (`carpark_main_a2`, `_b2`, `_c2`) are not in the `generated_collision` group, so `LevelBase` gives them no collider. Only `Props` and `gates` are in it.
- **Wrong id.** `level_id` is still `&"canteen"`.
- **Gates.** Gates C and D (`carpark_gate_c2`, `_d2`) sit under `SpawnPoints`, so they get no collider. One truck, `carpark_static_truck9`, has two more trucks nested inside it.
- **Placeholders.** The 24 props are the canteen's tables (`canteen_dynamic_table.fbx`), and the enemy doors are the canteen's door models.
- **Old spawn doors.** The four `SpawnDoors` predate story 040: no `doorway` barrier.
- **Size and lights.** About 105 × 62 m, 10 spawn points and 6 firing spots. Four `AreaLight3D` gate lights, new in Godot 4.7. `docs/engine-reference/godot/` does not say whether they work in the web build's renderer.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). `AreaLight3D` is post-cutoff: check it on the web export, not from memory.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the merge check and the brief's features 3, 4, 27, 30 and 40, as they apply to a level:*

- [ ] **The carpark is solid.** The player and enemies walk on its ground, ramps and floors, and can't pass through its walls, gates, cars or trucks.
- [ ] **It has its own id**: `level_id` is `carpark`.
- [ ] **Its structure is clean.** Gates C and D sit with A and B under `gates`. The two trucks nested in `carpark_static_truck9` are fixed, as the artist wants them: moved beside it, or removed. Nothing the artist placed moves otherwise.
- [ ] **Enemies can reach the player from every spawn point**, and every firing spot is reachable. A probe, as in story 043, spawns every enemy type at every spawn point and logs reach and lowest height: none falls, and none gets stuck.
- [ ] **Its enemy doors work as on main (story 040).** Each door has its doorway barrier, stays open until its enemies are out, and never lets the player through.
- [ ] **Its stations work.** The ammo crate, vending machine, slot machine and buy door (`DoorAreaA`) can be reached and bought from.
- [ ] **The gate lights work on the web build**, or fall back to a light the web build supports there. Frame time in the carpark is measured on desktop and on the web build and compared with the canteen.
- [ ] **It can be played without touching the run.** A test game scene loads the carpark straight away, like the existing `src/run/game_*.tscn` scenes. The normal run still goes canteen and plaza.
- [ ] **The placeholders are listed for the artist.** The completion notes name each canteen asset still in the carpark (tables, enemy doors) and what it needs, unless the artist has delivered carpark versions in the meantime.
- [ ] **Evidence.** Screenshots of an overview, the lit gates and an enemy coming out of a door, plus the probe log, in `production/qa/evidence/story-061-carpark-scene-loads-and-plays/`.

---

## Implementation Notes

- Scene-first (`.claude/rules/scene-files.md`): make the changes in `carpark.tscn` in the editor where possible. Then run `--headless --import` and load the scene once.
- Copy the `Doorway` setup from `src/levels/canteen.tscn`'s `SpawnDoors` (the `spawn_doorway.tscn` instance and the `doorway` path).
- The canteen tables under `Props` get a static trimesh collider unless they are pushable (`_is_under_pushable`). Decide with the artist whether they stay as props.
- Ask the artist before fixing the trucks or replacing placeholders: it's their level.

---

## Out of Scope

- Putting the carpark in the run (story 062).
- New carpark props or doors: those are the artist's to make.
- The zombies direction's systems (endless waves, wall guns, power switch).

---

## Files

- `src/levels/carpark.tscn`: `generated_collision` on `carpark_main_a2`, `_b2`, `_c2`; `level_id = &"carpark"`; `carpark_gate_c2` and `_d2` moved under `NavigationRegion3D/gates` (same ids, same world place); a `Doorway` (`spawn_doorway.tscn`, ext `19_s061dw`) and `doorway` path on each of the four `SpawnDoors`, 1.9 m along the door's +Z as in the canteen
- New: `assets/data/levels/levels_carpark_test.tres` (carpark only), `src/run/game_carpark.tscn` (loads it straight away)
- New capture scenes: `src/run/game_carpark_enemy_doors_come_out.tscn`, `game_carpark_station_{vending,slot,door}.tscn`
- Not changed: `levels.tres` (the run is still canteen then plaza), `canteen.tscn`, `plaza.tscn`, the nested trucks, the artist's spawn points, firing spots and stations
- Probe: `.scratch/probes/p061.gd` (copy `script_p061.gd.txt`); log `probe.txt`
- Evidence: `production/qa/evidence/story-061-carpark-scene-loads-and-plays/` (15 shots, frame times, probe), `production/qa/evidence/story-061-carpark-scene-loads-and-plays-evidence.md`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required: `probe.txt` (reach, height, door barriers and stations) and the retained screenshots above.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: none (the art branch is merged, 0b83a64)
- Unlocks: `story-062-carpark-place-in-the-run.md`
- Also touches: stories 009 (levels), 022 (level art), 026-029 (stations and doors), 040 (enemy doors), 043 (fall net)
