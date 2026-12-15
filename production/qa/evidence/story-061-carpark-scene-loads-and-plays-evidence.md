# Story 061: Carpark: a scene that loads and plays — evidence

> **Story**: `production/epics/last-dose/story-061-carpark-scene-loads-and-plays.md`
> **Type**: Integration
> **Captured**: 2026-12-15 on Windows, Godot 4.7.2 (official), NVIDIA GeForce RTX 3050 Laptop GPU. Movie Maker at 1280x720, windowed. The default renderer is Forward+; the Compatibility shots add `--rendering-method gl_compatibility` (`.scratch/capture_gl.sh`).
> **Part A** (this build): solid ground, id, gates, enemy doors, stations, gate lights on desktop, test scene, placeholder list. **Part B** (the reach probe, criterion 4) and the web half of criterion 7 are not done here.

## What changed

- **`src/levels/carpark.tscn`**: one hand edit by script (`.scratch/edit061.py`). The backup is `.scratch/carpark.pre061.tscn`.
  - `carpark_main_a2`, `_b2` and `_c2` are now in group `generated_collision`, so LevelBase gives them trimesh colliders.
  - `level_id` changed from `&"canteen"` to `&"carpark"`.
  - `carpark_gate_c2` and `carpark_gate_d2` moved from `SpawnPoints` to `NavigationRegion3D/gates`. Their `unique_id`s and local transforms are unchanged. `SpawnPoints`, `NavigationRegion3D` and `gates` all have identity transforms, so the world transforms are unchanged too.
  - One new `ext_resource` (`spawn_doorway.tscn`, id `19_s061dw`, no uid). Each of the four `SpawnDoors` gets a `doorway` NodePath and a `Doorway` instance with no `unique_id`; Godot adds one on the next editor save. Each `Doorway` uses its door model's basis, with the origin moved 1.9 m along the model's +Z. That is the offset between the door model and the `Doorway` in the canteen (story 040), and the carpark uses the same door model. The sizes come from the shared `spawn_door.tres`, as in the canteen.
- **New `assets/data/levels/levels_carpark_test.tres`**: a LevelRotationData holding only `carpark`. Its waves and fades copy `levels.tres`.
- **New `src/run/game_carpark.tscn`**: instances `game.tscn` with `data` set to the resource above, `start_level_id = &"carpark"` and `tutorial_step = "none"`, like the other `game_*.tscn`.
- **New capture scenes** (they reuse the existing drivers, with the same data override):
  - `src/run/game_carpark_enemy_doors_come_out.tscn`
  - `game_carpark_station_vending.tscn`
  - `game_carpark_station_slot.tscn`
  - `game_carpark_station_door.tscn`
- **Not touched**: `levels.tres`, `game.tscn`, `canteen.tscn`, `plaza.tscn`, and all GDScript under `src/`. The scratch driver is `.scratch/s061.gd` (with `.scratch/s061.tscn`), and it is not game code.

## Load check

- `--headless --import`: exit 0, no errors.
- `game_carpark.tscn` loaded headless for 120 frames ([load-headless.txt](story-061-carpark-scene-loads-and-plays/load-headless.txt)): `LEVEL carpark nav polygons=582` and `LEVEL loaded carpark visit=0 first_wave=1`, with no SCRIPT ERROR.
- The only messages are at exit: "6 ObjectDB instances were leaked" and "3 resources still in use". I did not check whether the canteen prints the same.
- No `WAVE started` appeared within the 120 frames, so I did not see the waves start.

## Criteria

| # | Criterion | State | Why |
|---|---|---|---|
| 1 | Solid | **Partly** | See *Colliders*. All ground meshes, cars, trucks and gates get a static trimesh body, and the tables are pushable boxes. The player stands at the start and at every station, and a floor ray hits at every enemy-door threshold. Part B: no enemy fell anywhere but SpawnI (no floor under it; all 30 fell about 10 m and story 043's net put them back). The player was not walked over the ramps. |
| 2 | `level_id` is `carpark` | **Done** | No GDScript keys anything on `canteen` (grep: comments only). The buy door's run key is `carpark/door_a`, and the headless buy opened it. Note, from reading the code: opening `carpark.tscn` on its own sends `start_level_id = carpark` to `game.tscn`. `levels.tres` does not list the carpark, so LevelRotation falls back to index 0, the canteen. That was also the result when the id was `canteen`. Use `game_carpark.tscn`. |
| 3 | Clean structure | **Partly** | Gates C and D now sit with A and B under `gates` (check: 4 gates, each with a body). The two trucks nested in `carpark_static_truck9` are left as they are, waiting on the artist (see *Nested trucks*). |
| 4 | Reach from every spawn point | **Fails** | Part B (`probe.txt`, 146 / 230 pass). The navmesh is in three pieces: the west half of the upper deck (player start, SpawnD-F), the east half (SpawnA-C, cut off by solid ground-mesh geometry at x 1.7-4), and the lower deck (SpawnG-J, cut off where gate B's boom is lower than the 1.75 m agent height). Only D, E and F reach the player. SpotA and SpotB stand past the deck edge. See *Reach probe (part B)*. These are the artist's geometry and placements, left for him and Abdul. |
| 5 | Enemy doors work as on main | **Done** for the four `SpawnDoors` | Each has its `Doorway`, and each spawn point sits inside its door's zone. With the door open and forward held for 150 frames from 3 m, the barrier stopped the player 0.50 m from the threshold at all four doors. Shot 10 shows an enemy coming out of DoorNW. The held-open and closed-after timing is story 040's level-independent code, and it was not re-shot here. |
| 6 | Stations work | **Done, with two placement findings** | All four were targeted and bought through the real Interactor. The slot machine's front faces a drop, and the crate may be cut off on the navmesh. See *Stations*. |
| 7 | Gate lights work on web | **Partly**: desktop half | All four lights show red in both Forward+ and desktop Compatibility, with no warning in any log. The desktop frame times are below. **Web half not run:** the web build starts in the canteen and the carpark is not in the run until story 062, so a web measurement needs that decision (or a web build that starts in the carpark). |
| 8 | Playable without touching the run | **Done** | `game_carpark.tscn` loads the carpark at once. `levels.tres` is unchanged (canteen, plaza). I did not re-run the normal run. |
| 9 | Placeholders listed | **Done** | See *Placeholders for the artist*. |
| 10 | Evidence | **Done** | Screenshots below, `probe.txt` and `script_p061.gd.txt` in the folder. |

### Colliders

From [check-headless.txt](story-061-carpark-scene-loads-and-plays/check-headless.txt), which comes from `.scratch/s061.gd` in `check` mode, headless, at `--fixed-fps 60`.

- `carpark_main_a2`, `_b2` and `_c2`: one static trimesh body each. Before this story they had none.
- `Props`: 39 instances with bodies: 29 cars and 10 trucks. `carpark_static_truck9` has 3 bodies, one for itself and one for each nested truck. The 24 tables are PushableProps with box colliders, and none is left without a collider.
- `gates`: 4 of 4 with bodies (`gate_b2` 2, `gate_a_truck2` 1, `gate_c2` 2, `gate_d2` 2).
- Not in `generated_collision`, as in the canteen: `Decor` (the door models), `AmmoCrate`, `VendingMachine`, `WeaponBox` and `DoorAreaA`. The stations bring their own colliders.
- Player start: the player stood at (−0.04, 0.001, −8.19) after 30 frames, `on_floor true`.

### Stations

The player was placed in front of each station, then held interact through `Interactor.update()`, with points added and a non-pistol gun with empty spare ammo for the crate. These are teleports: walking there from the start was not tested.

| Station | Stood at | Result | Note |
|---|---|---|---|
| AmmoCrate (11.39, 0, 6.71) | (10.09, 0, 6.71), on floor | bought after 25 frames | **The nav path from the player start ends 7.21 m short of this spot.** The crate stands on the far side of gate A's truck (shot 02 looks from that side), so it may be cut off from the start. Part B's probe or a playtest should confirm. |
| VendingMachine (−7.5, 0, −3) | its front, on floor | bought (coffee) | None. |
| WeaponBox, the slot machine (−25.39, 0, 1.70) | (−24.09, 0.11, 1.70), **behind it** | bought | **Its front (local −Z, world −X) faces a drop.** 1.5 m in front there is no floor within 3 m, and a player standing there falls (shot 13). It can be used from behind (shot 15). It needs turning or moving: the artist's call. |
| BuyDoor `DoorAreaA/Gate` (0, 0, −17.35) | 2 m in front, on floor | bought (door opened) | Nav path end gap 1.69 m. The player stood and bought it there. |

### Nested trucks (waiting on the artist, not touched)

- `NavigationRegion3D/Props/carpark_static_truck9/carpark_static_truck9` (unique_id 200765955):
  - local (−1.877, 0, −4.757); world (0.198, 0.0, −15.077), yaw −78.9°;
  - stands on the upper deck (floor ray y 0.00);
  - nearest other truck is `carpark_static_truck7`, 4.32 m away.
- `NavigationRegion3D/Props/carpark_static_truck9/carpark_static_truck10` (unique_id 900818771):
  - local (8.371, 0, −19.260); world (−15.755, 0.0, −22.877), yaw −108.3°;
  - stands on the upper deck (floor ray y 0.00);
  - directly above the top-level `carpark_static_truck10` on the lower deck, at (−15.632, −6.818, −23.592), 6.86 m away.
- Both are solid and sit on a floor. The only problem is structure: moving `truck9` moves both of them.

## Gate lights (AreaLight3D)

- **What `docs/engine-reference/godot/` says:**
  - `current-best-practices.md` line 72 and `modules/rendering.md` line 8 say only "real-time rectangular area lights".
  - `VERSION.md` lists AreaLight3D in the 4.7 timeline row.
  - **Nothing in the reference says which renderers support it, Compatibility or web.**
- **What the scene holds** (from the runtime property dump in `check-headless.txt`): all four lights use the defaults, except colour (0.99, 0.14, 0) and placement:
  - `area_size` (1, 1), `area_range` 5, `area_attenuation` 1, `area_normalize_energy` true, `area_texture` none;
  - `light_energy` 1, no shadow, bake mode dynamic.
- **Lights to gates:**
  - `gatelight_a` → `gate_a_truck2`, 3.4 m;
  - `gatelight_b` → `gate_b2`, 2.9 m;
  - `gatelight_c` → `gate_c2`, 7.3 m. It shines at the wall beside the opening, not at the gate model's origin;
  - `gatelight_c2` → `gate_d2`, 3.2 m. Its name does not match its gate.
- **Desktop:**
  - Forward+ and desktop Compatibility (OpenGL) look alike: in every pair the red falls on the same surfaces with about the same strength.
  - No log mentions AreaLight, and there are no errors beyond the exit messages.
  - Caveat: I took no lights-off control shot, so the red is credited to the lights from where they are and how it looks.
  - Desktop Compatibility is not the browser's WebGL 2, so the web check is still open.

## Frame time (desktop)

Recorded in `frametime-*.txt`.

**Method:**
- `.scratch/s061.gd` in `frametime` mode, windowed at 1280x720, vsync off.
- Waves stopped, heart frozen, player still.
- 300 frames after a 120-frame warm-up. "Avg frame" is the mean `_process` delta. Render times come from `RenderingServer.viewport_get_measured_render_time_cpu` and `_gpu`.

| Renderer | Level | View | Avg frame | FPS | Max frame | Render CPU | Render GPU |
|---|---|---|---|---|---|---|---|
| Forward+ | carpark | player start | 1.88 ms | 531 | 3.44 ms | 0.18 ms | 0.10 ms |
| Forward+ | carpark | gate A lit (shot 02 view) | 2.10 ms | 477 | 2.78 ms | 0.18 ms | 0.30 ms |
| Forward+ | canteen | player start | 1.82 ms | 551 | 2.32 ms | 0.18 ms | 0.10 ms |
| Compatibility (desktop) | carpark | player start | 2.69 ms | 372 | 3.81 ms | 0.68 ms | 0.86 ms |
| Compatibility (desktop) | canteen | player start | 2.80 ms | 357 | 6.75 ms | 0.70 ms | 0.86 ms |

- The start views of the two levels are not the same shot.
- `Performance.TIME_PROCESS` read 13 to 23 "ms" a frame, which is more than the whole frame delta. I don't trust its unit here, so it is left out; the raw values are in the logs.
- The web build's numbers are still to measure.

## Screenshots

All are in `story-061-carpark-scene-loads-and-plays/`, and each has a `.log` beside it.

| Shot | What it shows | Scene |
|---|---|---|
| [01-overview.png](story-061-carpark-scene-loads-and-plays/01-overview.png) | The whole level from about 40 m up. The upper deck with its cars is on the right, the open lower area with the 24 canteen tables is on the left, and red gate light shows at the far end. | `.scratch/s061.tscn`, `S061_MODE=overview` |
| [02](story-061-carpark-scene-loads-and-plays/02-gate-a-forward.png) / [06](story-061-carpark-scene-loads-and-plays/06-gate-a-compat.png) | Gate A's truck lit red, Forward+ / Compatibility. The canteen door pair (a_5/b_6) is on the right. | `S061_MODE=gate S061_ARG=gatelight_a` |
| [03](story-061-carpark-scene-loads-and-plays/03-gate-b-forward.png) / [07](story-061-carpark-scene-loads-and-plays/07-gate-b-compat.png) | Gate B's block lit red, Forward+ / Compatibility | `gatelight_b` |
| [04](story-061-carpark-scene-loads-and-plays/04-gate-c-forward.png) / [08](story-061-carpark-scene-loads-and-plays/08-gate-c-compat.png) | Red pool on the wall beside the lower-deck opening near gate C, Forward+ / Compatibility | `gatelight_c` |
| [05](story-061-carpark-scene-loads-and-plays/05-gate-c2-forward.png) / [09](story-061-carpark-scene-loads-and-plays/09-gate-c2-compat.png) | Red pool on the far wall by gate D, Forward+ / Compatibility | `gatelight_c2` |
| [10-enemy-coming-out-of-door-nw.png](story-061-carpark-scene-loads-and-plays/10-enemy-coming-out-of-door-nw.png) | DoorNW open, with a melee enemy 0.64 m past the threshold between the two leaves and a second one behind it | `src/run/game_carpark_enemy_doors_come_out.tscn` |
| [11-station-ammo-crate.png](story-061-carpark-scene-loads-and-plays/11-station-ammo-crate.png) | The crate's prompt (500 PTS, refused because the pistol's ammo is endless). The headless check bought from it with a rifle. | `S061_MODE=crate` |
| [12-station-vending-machine.png](story-061-carpark-scene-loads-and-plays/12-station-vending-machine.png) | The vending machine's COFFEE 300 PTS prompt | `src/run/game_carpark_station_vending.tscn` |
| [13-station-slot-machine.png](story-061-carpark-scene-loads-and-plays/13-station-slot-machine.png) | **Finding:** stood 2.8 m in front of the slot machine (`slot_capture.gd`'s idle pose), the player has fallen below the deck and sees its underside | `src/run/game_carpark_station_slot.tscn` |
| [15-station-slot-machine-usable-side.png](story-061-carpark-scene-loads-and-plays/15-station-slot-machine-usable-side.png) | The slot machine targeted from behind (SLOT MACHINE 950 PTS, not enough points at 500) | `S061_MODE=station S061_ARG=WeaponBox` |
| [14-station-buy-door.png](story-061-carpark-scene-loads-and-plays/14-station-buy-door.png) | The barred buy door's prompt (750 PTS) | `src/run/game_carpark_station_door.tscn` |

## Placeholders for the artist

Each canteen asset still in the carpark, with its node paths and what it needs:

- **`assets/art/levels/canteen/canteen_dynamic_table.fbx` × 24**:
  - Nodes: `NavigationRegion3D/Props/Prop0` … `Prop23`, on the lower deck (y −6.75, x −37.4 to −66.2, z −11.8 to 0.7).
  - LevelBase wraps each in a pushable table (`table_push.tres`, because the path matches), so they are pushable, not static.
  - Needs: a carpark prop, or a decision with Abdul to keep them. A carpark prop that is meant to be static must not match a push token; a pushable one needs its own push data.
- **`canteen_door_enemy_a.fbx` × 10 and `canteen_door_enemy_b.fbx` × 10**, all under `NavigationRegion3D/Decor/`, as 10 a/b pairs:
  - Used by SpawnDoors:
    - `a_1`/`b_1` → DoorNW (SpawnE);
    - `a_8`/`b_8` → DoorNE (SpawnB);
    - `a_7`/`b_7` → DoorSE (SpawnA);
    - `a_2`/`b_2` → DoorSW (SpawnD).
  - Not used by any SpawnDoor:
    - `a_3`/`b_4` at (−1.65, −0.20, 1.80), which faces SpawnF;
    - `a_5`/`b_6` at (1.44, 0.02, 1.77), which faces SpawnC. F and C sit where a door spawn would be but have no SpawnDoor, so enemies appear there with no door opening;
    - `a_4`/`b_3`, `a_6`/`b_5`, `a_9`/`b_9` and `a_10`/`b_10`, on the lower deck at x −44 and −64. They are decoration only, with no spawn point near them.
  - Needs: a carpark enemy-door model with an AnimationPlayer that has `door_opening` and `door_closing` (`spawn_door.tres`).
    - If its threshold is not 1.9 m along +Z from the model's origin, the four `Doorway` transforms must move with it.
    - Whether F and C get doors, and whether the four lower-deck spawn points (J, H, G, I) get doors, is a design call.
- **Not placeholders**: the ammo crate, vending machine, slot machine and `DoorAreaA` are shared station scenes, and `envi.tres` is the shared level material.
- **Other placement notes for the artist:**
  - the slot machine faces a drop (see *Stations*);
  - the crate may be cut off behind gate A;
  - SpawnA sits at y 0.41, 0.3 m above the floor at 0.11;
  - `gatelight_c2` is named for C but lights gate D.

## Reach probe (part B)

**Verdict: criterion 4 fails.** The carpark's navmesh is in pieces. Only the three spawn points on the player's piece (D, E, F) reach the player. SpawnI has no floor, so every enemy spawned there falls. Two firing spots stand outside the level, and the other four can each be reached from only one half of the upper deck. These are level findings. Nothing in the level or the game was changed.

- **Probe**: `.scratch/probes/p061.gd`, copied to [script_p061.gd.txt](story-061-carpark-scene-loads-and-plays/script_p061.gd.txt). It is cut from story 043's p043 to this one level and keeps p043's real spawn path: open the doors, wait the open lead, call `WaveSpawner.spawn_enemy` on the jitter ring, then `close_when_clear`. It also keeps p043's fall test and fall-rescue count.
- **Log**: [probe.txt](story-061-carpark-scene-loads-and-plays/probe.txt). Its last line, `exit 1`, was added by the shell. The exit code is 1 because there are FAILs. The `ERROR: 7 resources still in use at exit` line comes at shutdown.
- **Command** (Windows, Godot 4.7.2 official, 2026-12-15):
  ```
  E:/GodotEngine/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe --headless --fixed-fps 60 --path . -s res://.scratch/probes/p061.gd
  ```
  Default mode `all`, 2 rounds, 10 s walk. Run time: 152.8 s of game time, 34 s real.
- **Totals: `PROBE TOTAL checks=230 pass=146 fail=84`.**
- **What the probe counts:**
  - **reached**: the enemy ended within 3 m of the player, or the nav path (`map_get_path`) from where it ended ends within 1 m of the player.
  - **stuck**: alive, moved less than 1 m over the last 4 s, more than 3 m from the player, and in a walking state (`chase`, `move_to_spot`, `orbit`, `idle`).
  - **fell**: as in p043. Below the lowest floor (navmesh min y −13.04) minus 1 m, a free fall over 1 m, or 1 m under the navmesh for 6 frames.
  - **Spawn rounds**: every type at all 10 spawn points, groups of 3, 2 rounds. That is 300 enemies. The player stood at the start, (−0.04, 0.00, −8.19), with the heart frozen.
  - The two rounds gave identical end positions, so the run is deterministic and round 2 repeats round 1.

### The navmesh is in pieces (the cause of most FAILs)

The probe split the baked navmesh (582 polygons) into pieces joined by shared edges. The map has 1 region and 1 link: the buy door's link, (0, 0, −18.35) → (0, 0, −15.65). The path checks below confirm the split.

| Piece | Polygons | Where | Holds |
|---|---|---|---|
| C1 | 102 | upper deck, west half (x −28.0 to 4.0, y 0.46) | **PlayerStart**, SpawnD, E, F, SpotB, SpotD, SpotE, vending machine, slot machine |
| C2 | 98 | upper deck, east half (x 1.7 to 28.0, y 0.46) | SpawnA, B, C, SpotA, SpotC, SpotF, **ammo crate** |
| C0 | 167 | lower deck (y −6.29 to 0.71) | SpawnG, H, I, J |
| C5 | 28 | the table area (x −73.5 to −28.8, y −6.29) | nothing |
| C3, C4 | 40, 36 | a lower level (y down to −13.04, z −41 to −24.5) | nothing |
| C45 | 2 | in front of the buy door (x −1.3 to 2.0, z −15.7 to −14.5) | the buy door's front spot |
| 46 more | 1 to 6 each | mostly tops of things at y 1.2 to 3.2 | nothing |

**Where the pieces nearly meet.** Each row gives the narrowest gap between two pieces and what a ray across it hits:

- **C1 and C2 (east and west of the upper deck)**: 1.80 m between (2.73, 0.46, 4.28) and (4.23, 0.46, 3.28).
  - Rays at 0.3 m and 1.0 m above the navmesh hit `carpark_main_a_col` at (3.52, 3.75).
  - Small pieces at y 2.46 to 2.71 line x 0.5 to 6 from z −23 to 15: the tops of something about 2 m tall.
  - So a line of solid ground-mesh geometry runs down the deck, around x 1.7 to 4, and the navmesh does not cross it anywhere.
  - Not tested: whether the player can walk across it.
- **C0 and C1 (lower deck and west upper deck)**: 1.60 m between (−10.52, 0.21, −24.47) and (−11.02, 0.46, −22.97).
  - A ray at 1.0 m hits `carpark_gate_b_boom_col` at (−10.74, 1.33, −23.79). The ray at 0.3 m hits nothing.
  - The navmesh's `agent_height` is 1.75. **Gate B's boom, at 1.33 m, is the only thing cutting the lower deck's ramp off from the upper deck.**
- **C0 and C5 (lower deck and the table area)**: 1.50 m at (−27.27, −6.29, −11.22) / (−28.77, −6.29, −11.22). Both rays hit `carpark_gate_c_right_col`, so gate C closes that way.
- **C0 and C2**: 6.75 m. Those are stacked floors with no ramp between them.
- **C1 and C6 (inside DoorAreaA)**: `DoorAreaA/Shell`. This is the buy door, joined by its link.

### Geometry

- **Hole polygons**: none. All 582 polygons have a collider within 0.75 m under their centre (`G.holes` PASS).

| Point | Floor under it | Nav gap | Result | Why |
|---|---|---|---|---|
| SpawnA (28.00, 0.41, −10.00) | `carpark_main_a_col` y 0.11 | 0.06 | **FAIL** | Jitter m2 (28.09, 0.41, −11.00): a 0.25 m sphere at 0.9 m overlaps `carpark_main_a_col` (a wall) |
| SpawnB | y 0.11 | 0.46 | PASS | |
| SpawnC (2.67, 0, 1.67) | y 0.00 | 0.46 | **FAIL** | Jitter m2 (2.76, 0, 0.67) overlaps `carpark_main_a_col`: the divider |
| SpawnD, SpawnE, SpawnF, SpawnJ | yes | 0.46 to 0.59 | PASS | |
| SpawnG (28.00, −6.46, −10.00) | `carpark_main_b_col` y −6.65 | 0.18 | **FAIL** | Jitter m2 (28.09, −6.46, −11.00) overlaps `carpark_main_b_col` (a wall) |
| SpawnH (27.56, −6.87, 5.75) | y −6.65 | 0.59 | **FAIL** | Jitter m2 (27.64, −6.87, 4.76) has no floor within 3 m. No enemy fell there in the rounds. |
| **SpawnI (−27.65, −6.87, 5.72)** | **none, not even 60 m down** | 2.45 (flat 2.38) | **FAIL** | No floor under it or under either jitter spot. The nearest navmesh point is (−25.27, −6.29, 5.78), **2.4 m east (+X)**. |
| **SpotA (5.97, 1, 22.26)** | **none, not even 60 m down** | 3.02 (flat 2.98) | **FAIL** | Outside the level. The navmesh edge is at z 19.28. |
| **SpotB (−5.66, 1, 22.26)** | **none** | 3.02 (flat 2.98) | **FAIL** | Outside the level, the same as SpotA |
| SpotC, SpotD (z −23), SpotE (−8, 0, 0), SpotF (8, 0, 0) | y 0.00 | 0.46 to 0.54 | PASS | |
| DoorAreaA/Spawn0 (0, 0, −19.60) | `DoorAreaA/Shell` y 0.02 | 0.46 | INFO only | Not spawned at: the buy door was not bought |

### Spawns: reached / stuck / fell per point × type (of 6 each)

| Point (piece) | melee | ranged_pistol | ranged_shotgun | ranged_smg | boss |
|---|---|---|---|---|---|
| SpawnA (C2) | 0 / **4** / 0 | 0 / **4** / 0 | 0 / 0 / 0 | 0 / **4** / 0 | 0 / 0 / 0 |
| SpawnB (C2) | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| SpawnC (C2) | 0 / **2** / 0 | 0 / **4** / 0 | 0 / **4** / 0 | 2 / 0 / 0 | 0 / **4** / 0 |
| SpawnD (C1) | 6 / 0 / 0 | 6 / **2** / 0 | 6 / 0 / 0 | 6 / **2** / 0 | 6 / 0 / 0 |
| SpawnE (C1) | 6 / 0 / 0 | 6 / 0 / 0 | 6 / 0 / 0 | 6 / 0 / 0 | 6 / 0 / 0 |
| SpawnF (C1) | 6 / **2** / 0 | 6 / **4** / 0 | 6 / **4** / 0 | 6 / **4** / 0 | 6 / **2** / 0 |
| SpawnG (C0) | 0 / 0 / 0 | 0 / **2** / 0 | 0 / 0 / 0 | 0 / **4** / 0 | 0 / 0 / 0 |
| SpawnH (C0) | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / **2** / 0 |
| SpawnI (no floor) | 0 / 0 / **6** | 0 / **4** / **6** | 0 / 0 / **6** | 0 / **4** / **6** | 0 / 0 / **6** |
| SpawnJ (C0) | 0 / 0 / 0 | 0 / **4** / 0 | 0 / **4** / 0 | 0 / **4** / 0 | 0 / 0 / 0 |

- **Reached**: only D, E and F, the spawn points on the player's piece. The 2 ranged_smg from SpawnC that count as reached ended within 3 m of the player.
- **East (A, B, C)**: the enemies bunch at the divider, 3.3 to 5.4 m east of the player, around x 3.3 to 5.4, z −7.5 to −9. Their nav path ends 3.56 m from the player.
- **Lower deck (G, H, J)**: the melee walk to the point right under the player, around (0, −6.77, −8). Their nav path ends 6.30 m from the player, directly below.
- **Fell**: all 30 SpawnI enemies, and no others. Each dropped about 10.2 to 10.4 m, to a lowest y of −17.06 to −17.26. Story 043's fall net put every one back on the lower deck: 30 rescues, all at SpawnI, and none ended outside the level.
  - `S.rescue.SpawnI` fails for that reason: the net worked, but there was a real fall.
  - Every other point: 0 rescues, and no enemy ended outside the level.
  - `R.jumps` PASS: 316 enemies, 30 jumps, all of them rescues.
- **Stuck**, by cause:
  - **Cut off by the split** (not reached):
    - A: melee, pistol and smg crowd at the divider, at (4.1 to 5.4, 0, −8.0 to −9.0).
    - C: melee, pistol and shotgun the same, at (3.3 to 4.1, 0, −7.5 to −8.7). C's boss is in `orbit` at (4.58 to 6.03, 0, 0.9 to 1.65), 10.9 m from the player.
    - G: pistol and smg stand at (3.44 to 4.18, −6.77, −8.3 to −8.5), under the player.
    - I (after the rescue): pistol and smg at (−13.3 to −14.7, −6.77, 0.4 to 1.4).
    - J: pistol, shotgun and smg at (−9.8 to −17.4, −6.77, −9.3 to −10.0).
    - H: the boss stays in `orbit` at (27.59, −6.75, 4.49), 31 m away, with its path ending 15.96 m from the player.
  - **Sent to an unreachable firing spot**:
    - F ranged_smg #1 and #4 hold SpotA and stand at (2.89, 0, 16.09), at C1's edge, 24.5 m from the player.
    - A ranged_smg #1 and #4 hold SpotE and stand at (1.65, 0, 1.02), at C2's edge.
  - **On the player's piece with a good nav path, but not moving** (cause not found by this probe):
    - D ranged_pistol #3/#6 at (−13.39, 0, −0.14), 15.6 m from the player; D ranged_smg #3/#6 at (−13.97, 0, 0.28), 16.3 m.
    - F pistol, shotgun and smg at (−3.0 to −4.2, 0, 0.6 to 1.4), 9.6 to 10.3 m. They are close to their spawn and have no firing spot (`move_to_spot` with no spot, the advance-on-player branch).
    - F boss #3/#6 in `orbit` at (−2.13, 0, 0.21), 8.65 m away. The boss's orbit may hold its position on purpose: I did not check the boss code, so this may be a false stuck.
    - F melee #3/#6 in `chase` at (−1.86, 0, −5.65), 3.12 m from the player: just outside the 3 m limit, so borderline.
    - These need an AI look on a level whose navmesh is whole. I did not change any AI code.

### Firing spots

A spot counts as reachable when the nav path from a spawn point to the spot's goal ends within 1 m of the spot flat and 1.5 m vertically. The goal is the spot's nearest navmesh point when that is within `spot_snap_max_distance` 2.0, otherwise the spot itself, as in `RangedEnemy._spot_goal`.

| Spot | Reached from | Short from (where the path ends) |
|---|---|---|
| SpotA (5.97, 1, 22.26) | **none** | A, B, C: (5.97, 0.46, 19.28), 2.98 m (the deck edge). D, E, F: (2.98, 0.46, 16.03), 6.91 m. G, H, J: (7.48, −6.29, 18.28). I: (7.23, −6.29, 15.53). |
| SpotB (−5.66, 1, 22.26) | **none** | D, E, F: (−5.66, 0.46, 19.28), 2.98 m. A, B, C: (6.48, 0.46, 14.03), 14.67 m. G to J: the lower deck, around (−11, −6.29, 15.5 to 18.3). |
| SpotC (5.97, 1, −23.00) | A, B, C | D, E, F: (1.23, 0.46, −23.00), 4.74 m. G, H: under it at y −6.29. I, J: (10.48, −6.29, −23.2 to −25.2). |
| SpotD (−5.66, 1, −23.00) | D, E, F | A, B, C: (4.73, 0.46, −23.22), 10.39 m. G, H: (−10.52, 0.21, −24.47), at gate B's boom, 5.08 m. I, J: under it at y −6.29. |
| SpotE (−8, 0, 0) | D, E, F | A, B: (3.23, 0.46, −1.47), 11.33 m. C: (1.73, 0.46, 1.03), 9.78 m. G, H: (−20.27, −6.29, 5.53). I, J: under it at y −6.29. |
| SpotF (8, 0, 0) | A, B, C | D, E, F: (−0.27, 0.46, −0.97), 8.33 m. G, H: under it at y −6.29. I, J: (16.48, −6.29, 0). |

All six `F.*` checks FAIL. No spawn point on the lower deck reaches any spot.

### Stations

Each row is the nav path from the player start, (0, 0, −8.16), snapped to (−0.32, 0.46, −8.40). The end gap is the distance from where the path ends to the target's nearest navmesh point, the same measure part A used.

| Station | Target | End gap | Result |
|---|---|---|---|
| AmmoCrate (11.39, 0, 6.71) | part A's spot (10.09, 0, 6.71) | **7.21 m**. The path stops at (3.98, 0.46, 10.53). | **FAIL**. Every side, at 1.3 and 2 m, is 6.6 to 10.2 m short. The crate is on C2, the east half. Part A's suspicion is confirmed. |
| VendingMachine (−7.5, 0, −3) | part A's spot (−6.20, 0, −3.22) | 0.00 m | PASS. All 8 side spots: 0.00. |
| WeaponBox, the slot machine (−25.39, 0, 1.70) | part A's spot behind it (−24.09, 0, 1.70) | 0.00 m | PASS. Behind and both sides: 0.00. |
| WeaponBox front, local −Z / world −X, 1.5 m out (−26.89, 0, 1.70) | | path end 1.95 m flat from it, at (−25.27, 0.46, 2.78) | **FAIL**. Floor at 0.5 m in front (y 0.11). None from 0.8 m out, and nothing below down to 60 m. From the front back to the start the path is fine once snapped (2.00 m). The front faces off the deck edge. |
| BuyDoor `DoorAreaA/Gate` (0, 0, −17.35) | part A's spot 2 m in front (0, 0, −15.35) | **1.69 m**. The path stops at (−1.27, 0.46, −16.47). | **FAIL**. The front spot is on C45, a 2-polygon island in front of the gate, cut off from C1. The left side at 2 m, (−2.00, 0, −17.35), is reachable: end gap 0.00, 0.52 m flat from it. The right side at 2 m is 4.24 m short. |

### Real waves

The carpark test scene's own waves: `game_carpark.tscn`, with nothing stopped. The probe killed each enemy at 9 s, as p043 part d did.

- **`W.cleared` PASS**: 2 waves cleared in 33.5 s of game time. 16 enemies were logged (wave 1: 6, wave 2: 10), and 1 upgrade card was picked.
- **All 16 came from SpawnA to SpawnF.** The first two waves never used G to J, so the real waves did not exercise the lower deck or SpawnI.
- **Fall, outside and rescue**: PASS at every point. No falls and 0 rescues.
- **Reach**: D, E and F PASS, 7 of 7. **A, B and C FAIL, 0 of 9.** Their melee stop 3.5 to 4.3 m east of the player, around (3.4 to 4.3, 0, −7.9 to −8.7), on the far side of the divider. Their path ends 3.56 m from the player.
- **Stuck**:
  - **C FAIL**: melee #7 and #8 at (4.24, 0, −8.69) and (3.42, 0, −8.21), crowded at the divider.
  - **F FAIL**: ranged_pistol #16 holds SpotF, which C1 cannot reach. It stands at (−0.22, 0, −0.96), C1's closest point, 7.23 m from the player.

### Every FAIL (84)

| Group | Count | Cause |
|---|---|---|
| `G.spawn.SpawnA`, `SpawnC`, `SpawnG` | 3 | One jitter spot overlaps a wall at 0.9 m (positions above). No enemy fell or popped as a result (`R.jumps` PASS). |
| `G.spawn.SpawnH` | 1 | Jitter m2 (27.64, −6.87, 4.76) has no floor. No fall happened. |
| `G.spawn.SpawnI` | 1 | No floor at all. It sits 2.4 m west of the deck edge. |
| `G.spot.SpotA`, `SpotB` | 2 | Outside the level, 3 m past the edge at z 19.28. |
| `F.SpotA` to `F.SpotF` | 6 | A and B are outside the level. C to F are each reachable from one half of the upper deck only, and from nowhere on the lower deck. |
| `T.AmmoCrate` | 1 | On the east half: 7.21 m short. |
| `T.BuyDoor` | 1 | Its front is a navmesh island: 1.69 m short. Its left side is reachable. |
| `T.WeaponBox.front` | 1 | No floor from 0.8 m in front. |
| `S.*.reach` | 35 | A, B, C: the east/west split. G, H, I, J: the lower deck is cut off by gate B's boom. |
| `S.*.stuck` | 22 | See *Stuck, by cause* above. |
| `S.SpawnI.*.fall` and `S.rescue.SpawnI` | 6 | All 30 SpawnI enemies fell about 10.3 m, and all were put back. |
| `W.SpawnA/B/C.reach` | 3 | The east/west split |
| `W.SpawnC.stuck`, `W.SpawnF.stuck` | 2 | Crowding at the divider. A ranged enemy holding SpotF, which it cannot reach. |

### What the level needs (for the artist and Abdul)

1. **Join the upper deck's two halves**, or confirm they are meant to be separate. The solid `carpark_main_a` geometry around x 1.7 to 4 runs from z −23 to 19. The narrowest point is near (3.5, 0, 3.75). The player start, D, E, F and three stations are on one side; A, B, C and the ammo crate are on the other.
2. **Join the lower deck to the upper deck.** Gate B's boom (`carpark_gate_b_boom`, at about (−10.74, 1.33, −23.79)) sits below the 1.75 m agent height and cuts the navmesh at the ramp top. If the boom is meant to stay closed, the lower deck needs another way up, or its four spawn points (G, H, I, J) should not be used.
3. **Move SpawnI** about 2.4 m east, onto the deck, near (−25.3, −6.87, 5.7). Check SpawnH's jitter ring too, because its south member has no floor.
4. **Move SpotA and SpotB** onto the deck, about 3 m south, to z ≤ 19.
5. **The ammo crate** (item 1) and **the slot machine facing the drop** (as in part A).
6. **The buy door's front** is a small navmesh island. It is only a problem for enemies; the player bought it there in part A.
7. **Optional**: SpawnA's, SpawnC's and SpawnG's jitter spots overlap walls.

### Not run or not checked

- **The player was never walked.** Reach here is the navmesh plus enemies walking, so I do not know whether the player can cross the divider or the boom.
- **Real waves**: only the first two were run, and they used SpawnA to SpawnF only.
- **The "on the player's piece but not moving" enemies** (D, F) were not explained. That needs a look at the AI or the props once the navmesh is whole.
- **Door barriers and buying**: not re-tested here. Part A covers them.
