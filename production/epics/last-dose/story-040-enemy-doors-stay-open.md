# Story 040: Enemy doors stay open until their enemies are out, and the player never goes through

> **Epic**: Last Dose
> **Status**: Ready
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: [set by /dev-story when implementation begins]

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 40 (added 2026-12-12)

**Why**: a bug Abdul found in play (2026-12-12): "enemy stay inside door and shooting from closed door". His rule: "the door stays open until all the enemies are out of it. Also make sure the player can't enter that door, even an open door."

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: MEDIUM
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). `SpawnDoor` (from the port, stories 001-023) is visual only: its leaves have no collider. It closes `close_delay` (1.5 s) after its group's last member spawns, whatever that enemy is doing.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Enemy doors…", added 2026-12-12) and Abdul's bug report (2026-12-12):*

**Rules**

- [ ] **A door stays open while any of its enemies is still in its doorway.**
  - Each enemy door has a doorway zone: the space from its spawn point behind the door to just past the door's threshold on the level side.
  - The door opens before a group, as today. Once the group's last member has spawned, it closes only after its doorway zone has held no living enemy for `close_delay` (data).
  - An enemy stepping back into the zone before the door closes keeps it open.
- [ ] **No enemy behind a closed door.** A closed door never has a living enemy in its doorway zone, so nothing moves or shoots from behind a closed door. A body left in the doorway does not hold the door open.
- [ ] **Enemies come out.** No enemy stands still in a doorway zone: each walks out into the level, even when a table or railing a blast moved (stories 036 and 039) lies in front of the door. It pushes the prop or finds another way (story 021). The cause of today's bug is found and named in the completion notes.
- [ ] **The player never goes through an enemy door**, open or closed. An invisible barrier at each doorway stops the player's walking, superspeed and dive.
  - It stops only the player. Enemies walk through it, and bullets and grenades pass it, so the player can still shoot an enemy standing in an open doorway.
  - It does not change the navigation mesh.
- [ ] **Both levels**: the canteen's four doors (NW, NE, SE, SW) and the plaza's four (upper and ground, west and north). The barred areas bought with points (story 029) are not enemy doors and are unchanged.
- [ ] **No stuck door.** A wave's end, the upgrade cards (story 038), a level change, death and restart leave no door stuck open or closed, and the next group's door opens as today. The door's timers pause with the game.
- [ ] Every value is in data: the zone's depth past the threshold, the time it must stay empty before the door closes, and the barrier's size.

**Feel**

- [ ] The door closes visibly after the last enemy has come out, never on an enemy, and enemies come out of an open door at their usual pace.

---

## Implementation Notes

- **Today**: `WaveSpawner` calls `SpawnDoor.open()` `burst_time` before a group's first spawn and `close_after_delay()` when its last member spawns. That waits `close_delay` (game time, `create_timer(x, false)`) and closes, unless a later `open()` bumps `_open_token`. Doors: `canteen.tscn` `SpawnDoors/DoorNW…DoorSW`, `plaza.tscn` `SpawnDoors/DoorUpperWest…DoorUpperNorth`. Values: `assets/data/levels/spawn_door.tres`.
- **Find the cause first.** A probe that plays several waves in both levels and logs every enemy inside a doorway zone when its door closes, and what it was doing then. Likely causes:
  - a table or railing pushed against the doorway (story 036), so the enemy cannot get out;
  - a ranged enemy with a clear line of fire from inside the doorway;
  - the navigation mesh inside the doorway.
- **The doorway zone:** an `Area3D` per door, placed in the level scene under each door (scene-first: its box editable in the editor; its depth past the threshold from data). Count living enemies inside (a death leaves the zone's count). `close_after_delay` becomes "close once empty for `close_delay`".
- **The barrier:** a `StaticBody3D` box in each doorway, on a physics layer that only the player's mask includes. Layers today: `EnemyBase.LAYER_WORLD` 1, `LAYER_ENEMY` 2, `BuyStation.LAYER_INTERACT` 16; check `project.godot`'s layer names and the masks of the player, enemies, the gun's ray query and `grenade.gd`. Navigation bakes must not see it. It must be tall enough to stop a dive's arc.
- **Capture:** `src/run/door_capture.gd` (story 029) is a pattern for standing the player at a door; a new capture driver can reuse it.

---

## Out of Scope

- Locking enemies inside until a wave starts, or enemies opening doors themselves.
- Bought doors to new areas (story 029).
- A door sound change, or a visible barrier.
- Enemies' firing spots, beyond what the bug's cause needs.

---

## Files

- `src/levels/spawn_door.gd`, `src/levels/spawn_door_data.gd`, `assets/data/levels/spawn_door.tres`
- `src/waves/wave_spawner.gd`
- `src/levels/canteen.tscn`, `src/levels/plaza.tscn` (doorway zones and barriers)
- New, if the zone and barrier become an item scene: `src/levels/spawn_doorway.tscn`
- `src/ai/enemy_base.gd` or `src/ai/ranged_enemy.gd`, if the bug's cause is there
- Capture: a new driver beside `src/run/door_capture.gd`, and `src/run/game_enemy_doors_*.tscn`
- `.scratch/probes/p040.gd` (probe, not game code)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The doors are player-observable, so retained screenshots are required in `production/qa/evidence/story-040-enemy-doors-stay-open/`:
- an enemy coming out of an open door;
- a door still open after its old close time, with an enemy still in its doorway;
- the same door closed once the last enemy is out;
- the player stopped at an open doorway, looking in.

Plus a probe (`probe.txt`) for the rules: over several waves in both levels, no closed door with a living enemy in its zone; the barrier stops the player's walk, superspeed and dive; an enemy, a shot and a grenade pass it; no stuck door after the cards, a level change and a restart.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-008-enemies-and-waves.md`, `story-022-level-art-canteen-and-plaza.md` (same folder)
- Also touches: stories 021 (enemies pushing props), 036 and 039 (props moved in front of a door), 038 (the pause)

## Calls beyond the design

All for Abdul's review.

- An enemy door stays open until every enemy is out of its doorway, and the player can never go through one · asked for by Abdul 2026-12-12
- The barrier stops only the player: enemies, bullets and grenades pass, so the player can shoot into an open doorway · chosen 2026-12-12 (story creation)
- A body in the doorway does not hold the door open · chosen 2026-12-12 (story creation)
- The door still waits `close_delay` (1.5 s) after its zone empties before it closes · chosen 2026-12-12 (story creation)
