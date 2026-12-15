# Story 043: Bug: an enemy spawned at the plaza's north end can fall through the floor — evidence

> **Story**: `production/epics/last-dose/story-043-enemy-falls-through-plaza-floor.md`
> **Type**: Integration
> **Captured**: 2026-12-13, Godot 4.7.2 (official Linux build). Probes are headless at `--fixed-fps 60`. Shots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer, which is software GL in the cloud container, so the light is not the Forward+ look of a Windows build.
> **Built by**: dev-story, as Abdul asked on 2026-12-13 ("build the plaza floor bug story").
> **Status**: built and checked; waiting on `/story-done`.

## Does the fall still happen?

**No, not at any of today's spawn points.** It happens only at the old `Spawn1Front` spot, which is no longer a spawn point.

The probe (`p043.gd`, repro mode) spawned every enemy type at every spawn point of both levels through the real path:
- the point's `SpawnDoor.open()`;
- groups of 3 through `WaveSpawner.spawn_enemy`, 0.4 s apart, on the spawner's own 1 m spread;
- `close_when_clear()` after the group.

Each enemy walked for 8 s with the player at the level's start. The probe logged each one's lowest height and end position, then killed it. That is 3 rounds × 3 members = 9 spawns per point per type, for all 5 types. Then it played 3 real canteen waves and 3 real plaza waves.

| Where | Enemies | Fell | Ended outside | Lowest y |
|---|---|---|---|---|
| Canteen, 4 spawn points + the DoorAreaA marker | 225 | 0 | 0 | −0.158 |
| Plaza, 6 spawn points + the DoorAreaA marker | 315 | 0 | 0 | −0.112 (ground), 0.000 (upper) |
| Real waves: 3 canteen + 3 plaza | 88 | 0 | 0 | 0.000 |
| **Old Spawn1Front spot (−2.1, 0, −35.9)** | 45 | **15** | **15** | **−314.25** (still falling after 8 s) |

**Cause.** The old marker stood at the north edge of the ground floor's collider, 1.7 m from the navigation mesh. The probe measured that gap again at 1.69 m; story 022 measured 1.71. The spawner spreads a group on a 1 m ring around its marker (`WaveSpawner.jitter_offset`). The member it places north, at (−2.01, 0, −36.90), has no collider under it: a ray down 60 m hits nothing. That member fell in every group, for every type, and drifted to (−2.06, −34.2) as it fell. That matches story 009's "falls through the floor at (−2, −34)".

**Not the cause:** doors, doorway barriers and props. The old spot has no door, and the fall starts on the spawn frame.

**What fixed it: commit 34fab0d** (2026-12-04, plaza doors and door spawns). It replaced the plaza's spawn points. Every current marker, and every spot of its spread, has floor under it:
- snap gaps are 0.32 m on the ground floor and 0.42 m on the gallery;
- every navmesh polygon of both levels has a collider under its centre;
- there are no holes within 2 m of any point.

So `plaza.tscn` needed no change.

## The safety net

An enemy that falls more than `EnemyData.fall_rescue_depth` (4.0 m) below its level's lowest floor is handled as follows:
- **Living enemy:** put back at `NavigationServer3D.map_get_closest_point(map, its spawn position)`, with a `push_warning`.
- **Dead body:** removed.

**The lowest floor.** `LevelBase.get_lowest_floor_y()` gives the lowest vertex of the navigation mesh baked at load: canteen 0.267, plaza 0.322. The plaza's limit is therefore −3.678.

**What a rescue keeps.** The enemy keeps its health, armour, groups and place in the wave. It is the same node, and no signal fires. Its velocity, knockback, link, detour and stuck state are cleared, and it asks for a new path on its next step.

**Cost.** One float comparison per physics frame. The first frame records the spawn position and finds the level. In a scene with no `LevelBase` (test scenes), there is no limit.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| Plaza DoorGroundNorth, the door open: a group of 3 coming out, the first 2.5 m past the threshold and standing on the floor (movie frame 70) | [01-ground-north-enemies-out-on-floor.png](story-043-enemy-falls-through-plaza-floor/01-ground-north-enemies-out-on-floor.png) | `src/run/game_floor_north_ground.tscn` |
| Plaza DoorUpperNorth, on the gallery at y 8.4, at the old spot's x and z: the same group coming out onto the gallery floor (movie frame 70) | [02-upper-north-enemies-out-on-floor.png](story-043-enemy-falls-through-plaza-floor/02-upper-north-enemies-out-on-floor.png) | `src/run/game_floor_north_upper.tscn` |

Both scenes reuse story 040's capture driver (`enemy_doors_capture.gd`, `come_out` mode) with the plaza's north doors. The capture logs are `capture-ground-north.txt` and `capture-upper-north.txt`, with 0 SCRIPT ERROR in each.

The old spot has no floor to show; that is the bug.

## Probe and regressions

| Run | File | Result |
|---|---|---|
| p043 repro, before the net (last commit's code) | [probe.txt](story-043-enemy-falls-through-plaza-floor/probe.txt) §1 | 45 / 47. The 2 fails are the old spot (fell, outside). |
| p043 repro, with the net | probe.txt §2 | 68 / 68. The old spot's fallers are all put back, lowest y −3.751, none outside. There are 0 rescues anywhere else (no false rescue), and the 15 one-frame jumps are all rescues. |
| p043 net mode (`-- net`) | probe.txt §3 | 35 / 35, as follows. |
| Story 039, props (`p039.gd`) | [regression-039.txt](story-043-enemy-falls-through-plaza-floor/regression-039.txt) | 65 pass, 0 fail, 2 NOTRUN (the same 2 as before) |
| Story 040, doors (`p040.gd`, rules) | [regression-040.txt](story-043-enemy-falls-through-plaza-floor/regression-040.txt) | 24 / 24 |
| Story 021, enemies push tables (`p021s.gd` sweep) | [regression-021-push.txt](story-043-enemy-falls-through-plaza-floor/regression-021-push.txt) | Within the sweep's own run-to-run spread, as follows. |
| Story 021, frame time (`p021f.gd`) | [regression-021-frametime.txt](story-043-enemy-falls-through-plaza-floor/regression-021-frametime.txt) | Physics 8.9 / 11.6 ms on this code against 10.6 / 11.5 ms on the last commit, run alone and alternating. That is noise. |

**Net mode, in detail:**
- **Real falls:** all 5 types spawned on the no-floor spot fell and were put back within 52 frames, on the navmesh 0.000 m from the nearest point to their spawn. Health, armour, group and the wave's enemies-left count were unchanged.
- **Doorway rescues:** 6 rescues from inside a doorway (DoorGroundNorth × 5 types, DoorGroundEast × 1). Each enemy walked out of the zone 0.42–1.28 s later, and the door waiting on `close_when_clear` then closed with the enemy alive outside.
- **Dead bodies:** 5 bodies dropped below the limit were freed. The wave counted each death once.
- **Wave end:** killing the 16 living enemies ended the wave (`wave_cleared`).

**The sweep's spread.** The sweep is not deterministic even at a fixed fps. Two runs of the last commit differ from each other on 13 of 28 lines, and this code differs from the first on 13. The worst cases are the same in all three runs:
- pen_max 0.012;
- stuck_max 0.98;
- dy_max 0.000;
- 5 detoured trials;
- 0 SCRIPT ERROR.

**Engine check** (godot-gdscript-specialist, report only): nothing blocking.
- Its "should fix" points on the new path and on avoidance are already covered. `_end_detour` zeroes the repath timer, so the next AI step sets a new target, and enemies don't use navigation avoidance.
- `map_get_iteration_id`, `map_get_closest_point`, `NavigationMesh.get_vertices` and `is_finite` are NOT SOURCEABLE in `docs/engine-reference/godot/`, which says only "no navigation-specific changes in 4.7". They compile and run on 4.7.2, and the probe exercises every one.

**Stamp:** [stamp.txt](story-043-enemy-falls-through-plaza-floor/stamp.txt) (content hashes of the three changed scripts, the two capture scenes, the shots and the probe log).

## Review notes per criterion

1. **Reproduce first, on today's build.** Done, see "Does the fall still happen?". The fall reproduces at the old spot in 15 of 45 spawns and at no current point in 628. The cause is a group member spread onto a spot with no collider. 34fab0d's new spawn points fixed it.
2. **No enemy ends below the floor.** 0 of 628 enemies at the 12 points of both levels (4 + DoorAreaA in the canteen, 6 + DoorAreaA in the plaza), real waves included, fell below the floor they spawned on or ended outside the level. The upper spawns' enemies walked down the escalators: their lowest y is 0.000, the ground floor, not a fall.
3. **A safety net for any enemy that still falls.** Living enemies are put back nearest their spawn with a warning, keeping health, armour and wave membership (net mode A, B, C). Fallen dead bodies are removed (net mode D).
4. **A wave never waits on an enemy it cannot reach.** The enemies-left count is unchanged by every rescue, and the wave ended when all were killed (net mode E). Doors stop counting a rescued enemy once it walks out, and a pending close completes (net mode B, C).
5. **Nothing else changes.** Probes 039 (65 + 2 NOTRUN) and 040 (24/24) pass. Story 021's sweep and frame time match the last commit within their noise.

## Known limits

- **A rescue can land behind a closed door.** The rescued enemy goes back to the navmesh point nearest its spawn, which is inside its doorway. If that door has already closed, the enemy walks out through the leaves, which have no collider. Re-opening the door would need `spawn_door.gd`, which is outside this story. It can't happen at today's spawn points, which have no fall.
- **No net before the level exists.** An enemy added before its level's `_ready` (no game path does this) finds no level and gets no net. The net is also off after a level change frees the level the enemy started in.
- **A canteen spawn spot looks misplaced (outside this story).** The canteen's DoorAreaA marker sits at y 0, 0.7 m under a surface of the main collision mesh (top 0.707). One spot of its spread, (0.09, 0, −20.60), is inside a wall with no floor. No enemy fell there in 45 spawns: they were pushed out into the area. The safety net would catch one that did.
