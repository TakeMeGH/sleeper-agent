# Story 040: Enemy doors stay open until their enemies are out, and the player never goes through — evidence

> **Story**: `production/epics/last-dose/story-040-enemy-doors-stay-open.md`
> **Type**: Integration
> **Captured**: 2026-12-12, Godot 4.7.2 (official Linux build), Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer. This is software GL in the cloud container, so the light is not the Forward+ look of a Windows build. The scenes are canteen DoorNW and plaza DoorGroundNorth.
> **Built by**: dev-story then story-done, one story at a time as Abdul chose on 2026-12-12.
> **Status**: signed off by Abdul on 2026-12-13, after playing the round on Windows ("it looks good"); kept as built: the boss's shorter hitbox in a doorway.

## The bug's cause

**Ranged enemies with no free firing spot opened fire from their spawn point, behind the door, and never left.**

- The canteen has 6 firing spots. When every spot is taken, `RangedEnemy` falls back to "advance on the player until in band with a clear line".
- Its spawn marker is already in band, and the door leaves have no collider, so its line-of-fire rays (layer 1) go straight through a closed door.
- So it started shooting on its first frame at the marker. It only leaves the shoot state on losing line of fire or going out of range, and neither happens through a door with no collider.

| Probe (`probe.txt`) | Door closes | With a living enemy behind | Enemy-seconds in a closing or closed doorway | Shots from there (hits) |
|---|---|---|---|---|
| Before the fix: 3 canteen + 3 plaza + 3 canteen waves | 55 | 4 (canteen waves 7 and 9, DoorNW and DoorSE) | 51.8 | 114 (51) |
| After the fix: same waves | 56 | 0 | 0.0 | 0 (0) |

- **Who was stuck:** all 6 were ranged (shotgun, SMG, pistol), standing still in the shoot state with line of fire, no firing spot and a reachable nav path. Each was 0.14 to 1.29 m behind the threshold; the closed leaves sit at 1.77 to 1.98 m.
- **What was not involved:** melee enemies, tables and the nav mesh.
- **The fix:**
  - a ranged enemy never starts shooting from a doorway;
  - one that gets knocked back into a doorway picks a new spot and walks out;
  - the boss never aims or fires from a doorway.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| Canteen DoorNW, open: the first enemy of a group coming out, 0.64 m past the threshold (frame 56) | [01-enemy-coming-out-of-open-door.png](story-040-enemy-doors-stay-open/01-enemy-coming-out-of-open-door.png) | `src/run/game_enemy_doors_come_out.tscn` |
| Same door 3.5 s after its group spawned, still open, with an enemy standing 0.3 m inside the threshold. The old rule closed it at 1.5 s (frame 150) | [02-door-held-open-enemy-in-doorway.png](story-040-enemy-doors-stay-open/02-door-held-open-enemy-in-doorway.png) | `src/run/game_enemy_doors_held_open.tscn` |
| Same door closed once that enemy walked out. The enemy stands 2.2 m outside, by the vending machine (frame 249) | [03-door-closed-after-enemy-out.png](story-040-enemy-doors-stay-open/03-door-closed-after-enemy-out.png) | `src/run/game_enemy_doors_closed_after.tscn` |
| Plaza DoorGroundNorth, open: the player walking in, forward held, 3 m out (frame 54) | [04-player-walking-at-open-plaza-door.png](story-040-enemy-doors-stay-open/04-player-walking-at-open-plaza-door.png) | `src/run/game_enemy_doors_player_stopped.tscn` |
| Same walk 2 s later: the player is held by the barrier 0.5 m from the threshold, forward still held. The camera alone turned 50° to show the open leaf beside the player; the corridor straight ahead is unlit (frame 118) | [05-player-stopped-at-barrier-beside-leaf.png](story-040-enemy-doors-stay-open/05-player-stopped-at-barrier-beside-leaf.png) | same scene |

**Capture logs:** `capture-<scene>.txt` in the same folder. They hold the door state, the close pending flag, the empty time, the living enemies in the zone, the player's depth, and every enemy's depth and state, every 6 physics frames.

**Probe:** [probe.txt](story-040-enemy-doors-stay-open/probe.txt) (`.scratch/probes/p040.gd`, `--fixed-fps 60`).
- The cause before the fix: 4 of 55 closes had an enemy behind the door, so the bug reproduces.
- The cause after: 0 of 56.
- The rules: 24 of 24 pass.
- 0 SCRIPT ERROR.

**Stamp:** [stamp.txt](story-040-enemy-doors-stay-open/stamp.txt).

## How it was built

- **The doorway.** `src/levels/spawn_doorway.tscn` is instanced as `Doorway` under every enemy door. It is editable in the editor; its sizes come from `spawn_door.tres` at `_ready`. It holds two things:
  - **the zone**: an `Area3D` on mask 2, counting living enemies only, since a corpse is on layer 3;
  - **the barrier**: a `StaticBody3D` on the new layer 10, `player_barrier`. Only the player's mask has it (257 → 769).
- **Closing.** `SpawnDoor.close_when_clear()` replaces `close_after_delay()`. The door closes once its zone has held no living enemy for `close_delay` (1.5 s), and never in less than two physics ticks. The wait is counted on the physics process, so it pauses with the game.
- **Stopping a run.** `WaveSpawner.stop()` (death, run end) now closes each door once its doorway is clear, instead of closing it at once.
- **Six plaza doors, not four.** The plaza has six enemy doors: GroundEast and UpperEast are live spawn points too, not only the four the story names. All six have a doorway.
- **The boss.** At 2.34 m (1.8 × 1.3) the boss is taller than every door frame's lintel (2.15 m), so it was wedged in the doorway. Inside a doorway zone it now uses a 2.05 m capsule (`enemy_clearance`, data), and its full height comes back once it is out. Its model is not scaled.

## Review notes per criterion

This is the build's own review, from the stills, the capture logs and the probe.

1. **A door stays open while any of its enemies is still in its doorway** (probe 2, 4, 15; shot 02).
   - A door with an enemy in its zone was still open 3.0 s after its last member, against an old close time of 1.5 s.
   - An enemy that stepped back in after 0.75 s of empty doorway kept it open; it closed 1.55 s after the enemy stepped out.
   - Over 32 natural closes, each door closed `close_delay` after its zone last held an enemy, within 0.07 s. The longest hold past the old close time was 1.13 s.
   - Shot 02 is the door open at 3.5 s with an enemy in the doorway.
2. **No enemy behind a closed door** (probe 1, 3, 18; cause after the fix).
   - 0 of 32 closes, and 0 of 56 in the long run, had a living enemy in the zone.
   - A body left in the doorway did not hold it: the door started closing 1.52 s after the kill.
   - With a death mid-wave and 2 enemies held in DoorSE's doorway, the door stayed open while they were there and closed after they died.
3. **Enemies come out** (probe 6, 16, 20; shots 01 and 03).
   - The longest stay in any doorway over the waves was 1.23 s (a boss).
   - A table put 1.3 m in front of DoorNW, with all firing spots taken: every enemy was out within 0.37 to 0.70 s of its spawn. They went around the table rather than pushing it.
   - A boss walks out of canteen DoorNW and plaza GroundEast in about 1.5 s. Its capsule changes height exactly twice, shrinking in and growing back out, with no flicker.
   - The cause is named above.
4. **The player never goes through** (probe 7 to 12; shots 04 and 05).
   - The barrier stopped the player 0.50 m from the threshold:
     - walking, at canteen DoorNW and plaza GroundNorth and UpperWest;
     - in superspeed (×1.8);
     - in a dive from 2.2 m.
   - With the barrier switched off, the same moves got 1.4 to 2.1 m inside (the controls).
   - An enemy walked through it. A real pistol shot through it hit an enemy standing 1 m inside the doorway (50 → 25 health). A real grenade thrown at it burst 1.1 m inside.
   - **Navigation is unchanged:** 220 and 565 nav polygons with and without the barriers, and identical paths out of every doorway.
5. **Both levels** (probe 1, 7, 13, 14).
   - Canteen: NW, NE, SE, SW.
   - Plaza: the four named, plus GroundEast and UpperEast.
   - The barred areas bought with points (story 029) are not `SpawnDoor`s and were not touched.
6. **No stuck door** (probe 5, 14, 17, 18, 19).
   - After 5 wave ends and 6 card picks, every door was closed with nothing pending.
   - The door wait froze for 180 paused frames during a real upgrade offer, then ran on: it closed 3.217 s later against 3.200 expected.
   - After the level change from canteen to plaza, every plaza door was closed.
   - After a restart, every door started closed, and the first group's door opened and closed as before.
7. **Data.** `SpawnDoorData` and `spawn_door.tres` hold the zone (0.8 m past the threshold, 3.5 m behind it, 2.6 m wide, 2.5 m tall), the barrier (3 × 4 × 0.3 m), the boss clearance (2.05 m), and `close_delay` (1.5 s, unchanged). The only constant left in code is `MIN_EMPTY_TICKS = 2`, a timing guard rather than a gameplay value.
8. **Feel.** That the door closes visibly after the last enemy and enemies come out at their usual pace is **motion**, not checked by the build. Shots 01 → 02 → 03 show the sequence frozen.

## Open

- **The boss's hitbox in a doorway.** While the boss stands in a doorway, its collision capsule is 2.05 m instead of 2.34 m, so a shot at the top 0.29 m of its head misses there. It is the full height everywhere else. Yours to judge: the alternative is a taller door frame in the art.
- **A closing door can swing over an enemy passing in front of it.** In the table case, a melee enemy going around the table walked back into the 0.8 m strip of the zone in front of the threshold just as the door began to close. It was there for 23 frames, 0.8 to 1.1 m out. No enemy was ever behind the threshold of a closing door, and the six natural waves showed this 0 times.
  - Options: a shallower front strip, or a door that reopens when an enemy steps in. The story lists enemies opening doors as out of scope.
- **The plaza has six enemy doors**, not the four the story names. All six follow the new rule.
- **What a death does is new.** On death, an open door with enemies in its doorway now stays open until they are out. Before, every door slammed shut at once.
- **Coverage gaps:**
  - The probe's waves run with the heart frozen and each enemy killed 9 s after it spawns, so fewer enemies are alive at once than in real play.
  - Superspeed and the dive were tested at canteen DoorNW only.
- **Capture placement.** The first canteen captures were blocked by the fixed bench's model, which is 4.2 m tall but collides only at the seat. The camera was moved to 3.5 m out on the other side. The plaza shot's camera alone turns 50° at the stop (`stopped_turn_degrees`, driver only), because the corridor straight ahead is unlit.
- **Files outside the story's list:**
  - `src/levels/spawn_doorway.gd`;
  - `src/ai/boss_enemy.gd`;
  - `src/levels/level_base.gd`;
  - `project.godot`;
  - `src/player/player.tscn`;
  - `src/weapons/gun.gd`, `grenade.gd` and `blast.gd`;
  - `.godot/global_script_class_cache.cfg`.
- **Engine check** (godot-specialist): no wrong, deprecated or changed API.
  - Three risks were fixed: a door could close on an enemy spawned in the same frame as `stop()`; a boss knocked into a doorway kept firing; the capsule might flicker, which was probed and does not.
  - Three style points were fixed: the corpse capsule's height, a per-frame group lookup for ordinary enemies, and the doorway scene's data fallback.
  - Not sourceable from `docs/engine-reference/godot/`, but the probe confirms each:
    - when `Area3D` overlaps update;
    - that Jolt reports a `CharacterBody3D` to an `Area3D`;
    - that a shape resize does not re-fire overlaps.

## Sign-off

- [x] Approved: an enemy door closes visibly after the last enemy has come out, never on an enemy, by eye in play
- [x] Approved: enemies come out of an open door at their usual pace (no one waits inside, no one shoots from a doorway)
- [x] Approved: the invisible barrier at an open enemy door feels fair (you can shoot in, you cannot walk, dash or dive in)
- [x] Decided: the boss's shorter hitbox while it stands in a doorway is acceptable

**Approved by**: Abdul **Date**: 2026-12-13
