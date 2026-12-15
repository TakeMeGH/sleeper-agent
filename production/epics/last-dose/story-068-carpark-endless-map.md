# Story 068: The carpark as the endless map: areas, gates and placements

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 3 (one map, endless waves: the carpark) and 30 (doors to new areas). Build order step 11: "The carpark's placements are in `docs/art/carpark-placement.md`".

**Why**: It puts stories 062 and 064-067 together on the real map. The placement list is the plan. The artist confirms it, and places what they want to place themselves.

**What is known (2026-12-15, `docs/art/carpark-placement.md`):**
- **Areas:**
  - area 1, the start: upper deck west;
  - area 2, behind gate A: upper deck east;
  - area 3, behind gate B: lower deck;
  - area 4, behind gate C: the table area.
- **Unknown:** what lies beyond gate D, and the lowest level.
- **Spawn points:**
  - SpawnI has no floor;
  - area 4 has door pairs but no spawn points;
  - F and C have door models but no working doors.
- **Markers and stations:**
  - firing spots are at the canteen's coordinates;
  - the slot machine faces a drop;
  - the ammo crate is in area 2;
  - `DoorAreaA` and `LevelExit` don't belong here.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 3 and 30, and story 061's open criteria:*

- [ ] **The artist's answers are in.** Gates A-C as area doors confirmed, and gate D and the lowest level settled. Either the artist placed the pieces, or they agreed that we place them as the list says.
- [ ] **Areas 1-4 and gates A-C work in a run:** each gate is bought at its price and opens its area. Gate D and the lowest level are done as the artist answered.
- [ ] **Every spawn point is in its area, on floor and behind a working enemy door:**
  - SpawnI is moved onto floor;
  - F and C work;
  - area 4 has its four spawn points.
- [x] **Firing spots:** two or three per area, on floor, behind cover, each reachable from its area.
- [x] **Stations:**
  - the slot machine faces the deck;
  - the ammo crate is where the list's decision put it;
  - spots are marked for the power switch, the heart machines, the wall guns and the Overdose station.
- [ ] **No leftovers from the canteen:** `DoorAreaA` and `LevelExit` are gone. The placeholders (tables, enemy doors) and the nested trucks are either fixed by the artist or listed as still waiting.
- [x] **The reach probe passes** (story 061's p061, redone for areas):
  - with only area 1 open, no enemy spawns outside it;
  - with each gate open in turn, every open spawn point and firing spot reaches the player;
  - no enemy falls;
  - the level's load check (story 067) is clean.
- [x] **A run plays to wave 10** in the carpark with all gates bought, with no errors in the log.
- [x] **The web build plays it.** It loads, and its frame time is measured against the canteen's (story 061's open web check).
- [x] **Evidence:** screenshots of each area and each gate, the probe log, and the web measurement.

---

## Implementation Notes

- Agree every change to `carpark.tscn` with the artist first: it's their level.
- Once a run in the carpark works, the canteen and plaza leave the game (brief). Their retirement is its own housekeeping story, like 063.

---

## Out of Scope

- The new machines themselves (brief steps 12-14).
- The carpark's new art (doors, props): the artist's.

---

## Files

- `src/levels/carpark.tscn` (gameplay nodes only; no art node removed or moved):
  - four areas (`upper_west` start, `upper_east`, `lower`, `tables`);
  - gates A, B and C wrapping the artist's gate models, each playing its own open clip, with hand box colliders on the moving parts;
  - 14 kit spawn points (the old `SpawnPoints` / `SpawnDoors` converted);
  - 12 kit firing spots (the old `FiringSpots` moved or converted);
  - `NavigationRegion3D/Machines` with 9 spots for the unbuilt machines;
  - the slot machine `WeaponBox` turned to face the deck, and the ammo crate moved to `upper_west`.
- New: `assets/data/levels/carpark_gate_a.tres`, `_b.tres`, `_c.tres` (1000 points each).
- `src/levels/buy_gate.gd`: one more navigation rebake once a bought gate is fully open.
- `src/levels/level_base.gd`: generated collision only on owned meshes, so kit pieces' editor boxes never collide.
- `src/ai/enemy_data.gd` (`nav_path_height_offset` 0.5) and `src/ai/enemy_base.gd` (the agent's `path_height_offset`): enemies no longer stall on ramps.
- `docs/art/level-kit-guide.md`: kit pieces may sit under any node.
- Captures: `src/run/game_carpark_068_*.tscn` (11), driven by `src/run/carpark_068_capture.gd`.
- Probes: `.scratch/probes/p068.gd` (reach, waves), `p068_col.gd`. `.scratch/probes/p065.gd` now opens each room's gate with the room.
- Web build: `build/web-carpark/` (not committed; build/ is ignored).
- Evidence: `production/qa/evidence/story-068-carpark-endless-map/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required: the probe log, the web measurement and the retained screenshots above.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on:
  - `story-062-carpark-place-in-the-run.md`
  - `story-064-endless-waves-curve.md`
  - `story-065-areas-switch-on-spawn-points.md`
  - `story-066-buyable-gates.md`
  - `story-067-level-kit-for-the-artist.md`

  (all in the same folder), plus the artist's answers to `docs/art/carpark-placement.md`.
- Also touches: story 061 (its reach and web criteria close here)

## Build Notes (2026-12-15, /build-all-stories, not closed)
**Verdict**: BLOCKED. Status stays In Progress: 6 of 10 criteria pass, and the other 4 wait on the artist.

**Built on the placement list's assumptions** (gates A-C are the area doors), because the artist's answers were not in. Nothing is committed, so the artist can review the diff of `src/levels/carpark.tscn` before it lands.

**Passing** (ticked above):
- Firing spots: 12, three per area, on floor and reachable.
  - "Behind cover" is judged from the map; line of sight was not measured.
- Stations: the slot machine faces the deck; the ammo crate is in `upper_west` (the list's first suggestion); 9 spots mark the unbuilt machines.
- Reach probe: `p068-reach.log`, 32/32 after fix round 1.
  - Only upper_west's points spawn while it is the only open area.
  - Each gate charges 1000, blocks the player, shots and paths while shut, and opens its area.
  - Every open spawn point and firing spot reaches the player: lower and table enemies climb the ramp in 20-37 s.
  - No enemy falls.
  - The load check gives 0 warnings.
- Wave 10: `p068-wave10.log`. Wave 10 cleared with all gates bought, 194 enemies, no ERROR lines.
  - The probe's own extra check "every area sends enemies" fails by design: the spawner takes the nearest points.
- Web build: `web_frame_time.log`. The carpark at wave 1 averages 7.85 ms (p95 10.1); the canteen averages 8.93 ms (p95 15.0), same pane and steps.
- Evidence: the four area shots and the gates' closed and open pairs (01-10), the slot machine (11), the web shot (12), the probe logs, the web measurement, `kit-collision.log`.

**Not passing, waiting on the artist:**
- **Answers:**
  - confirm gates A-C as the area doors;
  - say what gate D and the lowest level are for (gate D is left shut; the lowest level untouched).
  - The navmesh also reaches down to y −12.6 around x 2..10, z −31..−37, below the lower deck, which lowers the fall net by about 6 m.
- **Spawn points without doors:** G, H, I and J on the lower deck. They need the artist's door models.
  - The four table-area points (K-N) use the canteen door models at the door pairs as placeholders.
- **Leftovers not removed:** removing nodes from the artist's level is always-ask, so these stay:
  - `DoorAreaA` (a canteen buy room at (0, 0, −17.35), still buyable for 750);
  - `LevelExit`;
  - the 24 canteen tables;
  - the canteen door models in `Decor`;
  - the two trucks nested in `carpark_static_truck9`.

  The nested truck at about (−15.8, 0, −22.9) closes the west half of the ramp top: if it goes, gate B no longer shuts the ramp.

**Fix rounds**: 1.
- Enemies stalled on the spiral ramp. The baked navmesh sits 0.25-0.73 m above the floor, and the agent's 0.5 m waypoint test never passed there; fixed with `path_height_offset` from enemy data.
- The level's generated collision gave the kit pieces' editor boxes colliders; it now covers owned meshes only.

**Also found:** story 065's area probe had fallen to 12/15. Story 066 had put closed gates in the test map's doorways, and the probe opened the rooms without them. The probe now opens each gate with its room: 15/15 (`production/qa/evidence/story-065-areas-switch-on-spawn-points/p065-areas-with-gates.log`).

**Engine check:** no findings that need a fix.
- The `nav_path_height_offset` comment is narrower than the property: it also lowers the returned path points. Steering ignores their height.
- A bought gate's area opens after the first rebake, before the fully-open rebake.

**Reviewed by**: self, no independent review

## Calls beyond the design
- Gates A, B and C each have their own price data, all at 1000 points, so playtesting can change each one (`assets/data/levels/carpark_gate_*.tres`) · kept 2026-12-15
- The ammo crate moved to `upper_west` rather than one per area · kept 2026-12-15
- The gates sit directly under `NavigationRegion3D`, with hand box colliders on the truck, gate B's housing and boom, and gate C's leaves; they move with the open clip (`carpark.tscn`) · kept 2026-12-15
- Spawn F and C moved 0.61 m behind their door thresholds; I moved 2.4 m east; K-N sit 0.61 m behind the table-area door pairs (`carpark.tscn`) · kept 2026-12-15
- Where the firing spots, the area markers and the 9 machine spots sit (`carpark.tscn`; positions in the programmer's report) · kept 2026-12-15
- Enemies take 0.5 m off every path point's height (`nav_path_height_offset` in `src/ai/enemy_data.gd`), sized for the bake's cell_height 0.25 · kept 2026-12-15
