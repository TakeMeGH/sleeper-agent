# Story 040: Enemy doors stay open until their enemies are out, and the player never goes through

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-12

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

- [x] **A door stays open while any of its enemies is still in its doorway.**
  - Each enemy door has a doorway zone: the space from its spawn point behind the door to just past the door's threshold on the level side.
  - The door opens before a group, as today. Once the group's last member has spawned, it closes only after its doorway zone has held no living enemy for `close_delay` (data).
  - An enemy stepping back into the zone before the door closes keeps it open.
- [x] **No enemy behind a closed door.** A closed door never has a living enemy in its doorway zone, so nothing moves or shoots from behind a closed door. A body left in the doorway does not hold the door open.
- [x] **Enemies come out.** No enemy stands still in a doorway zone: each walks out into the level, even when a table or railing a blast moved (stories 036 and 039) lies in front of the door. It pushes the prop or finds another way (story 021). The cause of today's bug is found and named in the completion notes.
- [x] **The player never goes through an enemy door**, open or closed. An invisible barrier at each doorway stops the player's walking, superspeed and dive.
  - It stops only the player. Enemies walk through it, and bullets and grenades pass it, so the player can still shoot an enemy standing in an open doorway.
  - It does not change the navigation mesh.
- [x] **Both levels**: the canteen's four doors (NW, NE, SE, SW) and the plaza's four (upper and ground, west and north). The barred areas bought with points (story 029) are not enemy doors and are unchanged.
- [x] **No stuck door.** A wave's end, the upgrade cards (story 038), a level change, death and restart leave no door stuck open or closed, and the next group's door opens as today. The door's timers pause with the game.
- [x] Every value is in data: the zone's depth past the threshold, the time it must stay empty before the door closes, and the barrier's size.

**Feel**

- [x] The door closes visibly after the last enemy has come out, never on an enemy, and enemies come out of an open door at their usual pace.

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

- `src/levels/spawn_door.gd` (`close_after_delay` replaced by `close_when_clear`: closes once the doorway has held no living enemy for `close_delay`, at least two physics ticks; counted on the physics process, so it pauses with the game)
- `src/levels/spawn_door_data.gd`, `assets/data/levels/spawn_door.tres` (zone depth behind and past the threshold, zone width and height, barrier size, enemy clearance)
- New: `src/levels/spawn_doorway.tscn`, `src/levels/spawn_doorway.gd` (+ `.uid`): the doorway item, instanced as `Doorway` under every enemy door (an `Area3D` zone counting living enemies; a `StaticBody3D` barrier on layer 10, player only). `spawn_doorway.gd` is not in the planned list.
- `src/waves/wave_spawner.gd` (calls `close_when_clear`; `stop()` closes each door once its doorway is clear instead of at once)
- `src/levels/canteen.tscn` (4 doorways; nav bake mask leaves layer 10 out), `src/levels/plaza.tscn` (6 doorways, not 4: GroundEast and UpperEast are enemy doors too; nav bake mask leaves layers 9 and 10 out)
- `src/ai/enemy_base.gd` (`is_in_doorway()`; a body taller than the doorway's clearance uses a shorter capsule while in a doorway; the corpse gets its full height back)
- `src/ai/ranged_enemy.gd` (the cause: never starts shooting from a doorway, and walks out if knocked back into one)
- `src/ai/boss_enemy.gd` (never aims or fires from a doorway) — not in the planned list
- `src/levels/level_base.gd` (`LAYER_PLAYER_BARRIER = 512`), `project.godot` (layer 10 named `player_barrier`), `src/player/player.tscn` (mask 257 → 769) — not in the planned list
- `src/weapons/gun.gd`, `src/weapons/grenade.gd`, `src/weapons/blast.gd` (their queries leave layer 10 out) — not in the planned list
- `.godot/global_script_class_cache.cfg` (tracked; Godot's import adds `SpawnDoorway`)
- Capture: `src/run/enemy_doors_capture.gd` and `src/run/game_enemy_doors_come_out.tscn`, `game_enemy_doors_held_open.tscn`, `game_enemy_doors_closed_after.tscn`, `game_enemy_doors_player_stopped.tscn`
- `.scratch/probes/p040.gd` (probe, not game code, gitignored)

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

**Status**: [x] Created: `production/qa/evidence/story-040-enemy-doors-stay-open/` (5 screenshots, 4 capture logs, `probe.txt`: cause reproduced 4/55 before and 0/56 after, rules 24/24, `stamp.txt`) and `production/qa/evidence/story-040-enemy-doors-stay-open-evidence.md` (feel signed off by Abdul 2026-12-13)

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
- All six plaza enemy doors get a doorway (the story named four; GroundEast and UpperEast are live spawn doors too) · chosen 2026-12-12 (build)
- A boss taller than a doorway's clearance uses a 2.05 m capsule while in the doorway, so it can walk out under the 2.15 m lintel; the top 0.29 m of its head cannot be hit there · chosen 2026-12-12 (build), for Abdul's decision
- On death or run end, an open door closes once its doorway is clear instead of at once · chosen 2026-12-12 (build)
- A closing door does not reopen for an enemy that passes in front of it (enemies opening doors is out of scope) · kept 2026-12-12 (build)

## Completion Notes
**Completed**: 2026-12-12 (dev-story then story-done, one story at a time as Abdul chose on 2026-12-12)
**Criteria**: 8/8 passing (the Feel criteria signed off by Abdul on 2026-12-13 after playing; they were deferred at close)
**The bug's cause**: a ranged enemy with no free firing spot (all 6 canteen spots taken) fell back to "advance until in band with a clear line". Its spawn marker behind the door was already in band, and the door leaves have no collider, so it started shooting from the marker on its first frame and never left the shoot state. Before the fix, 4 of 55 closes had one behind the door: 114 shots, 51 hits. After: 0 of 56. Fix: ranged enemies and the boss never shoot or aim from a doorway, and one knocked back into it walks out.
**Deviations** (advisory):
- Files outside the planned list: `src/levels/spawn_doorway.gd`, `src/ai/boss_enemy.gd`, `src/levels/level_base.gd`, `project.godot`, `src/player/player.tscn`, `src/weapons/gun.gd`, `grenade.gd`, `blast.gd`, `.godot/global_script_class_cache.cfg`.
- The plaza has six enemy doors, not four; all six follow the rule.
- The boss's capsule is 2.05 m while it stands in a doorway (the door frames are 2.15 m; the boss is 2.34 m), so a head shot there can miss.
- A closing door can swing over an enemy walking past its front strip (seen only with a table across a door, 23 frames, never in natural waves).
- On death, an open door with enemies in its doorway stays open until they are out; before, every door shut at once.
- The probe's waves run with the heart frozen and enemies killed 9 s after spawning; superspeed and the dive were probed at canteen DoorNW only.
**Test Evidence**: Integration, tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-040-enemy-doors-stay-open/`:
- 5 screenshots and 4 capture logs;
- `probe.txt`: the cause reproduced before the fix (4 of 55) and gone after (0 of 56), and the rules, 24 of 24, 0 fail;
- `stamp.txt`.

The feel sign-off in `production/qa/evidence/story-040-enemy-doors-stay-open-evidence.md` was given by Abdul on 2026-12-13.
**Reviewed by**: self, no independent review (solo mode); engine check by godot-specialist, no wrong or deprecated API, its three risks fixed
**Sign-off**: Abdul played the round on Windows on 2026-12-13 and approved the feel ("it looks good"); kept as built: the boss's shorter hitbox in a doorway.
