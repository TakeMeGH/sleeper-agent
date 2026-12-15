# Carpark: what goes where (the single endless map)

From a read of `src/levels/carpark.tscn` and story 061's reach probe, 2026-12-15. The brief now makes the carpark the game's one map: endless waves, areas opened by buying gates (`design/game-brief.md`). Nothing in the scene was moved for this list. Positions are world metres (x, y, z).

**Please confirm first:** that the four gates are meant to be the doors between areas. Everything below assumes they are.

## Areas and gates

The navmesh (where enemies can walk) splits exactly at the gates. Each gate's body and red light already make it a locked door. The buy logic is still to be built (brief build step 11): buying a gate opens it, lets enemies through, and switches on that area's spawn points.

| Area | Where | Opened by |
|---|---|---|
| 1 (start) | Upper deck, west half: x −28 to 4, y 0.5 | — |
| 2 | Upper deck, east half: x 1.7 to 28, y 0.5 | **Gate A**, the truck gate on the divider (3.8, 0, 6.5) |
| 3 | Lower deck: y −6.3, x −27 to 28, with the ramp | **Gate B**, top of the ramp (−9.4, 0, −22.6) |
| 4 | Table area: x −73.5 to −29, y −6.3 | **Gate C** (−28, −6.8, −5.9) |
| ? | Beyond gate D (−74.3, −6.7, −5.9), and a lowest level south of the lower deck (x −17 to 17, y −13, z −41 to −24.5), which nothing reaches | Please say what these are for |

**For each gate:**
- **Closed:** it must block. Gate B's boom sits at 1.33 m, which already blocks enemies: they need 1.75 m of headroom.
- **Open:** the opened gate has to leave a gap at least 1.75 m high and about 1 m wide. Today the divider between areas 1 and 2 is solid everywhere except at gate A.

## Spawn points

There are 10 now (`SpawnPoints`). In the endless map, each belongs to one area and switches on when that area opens. Each needs an enemy entry: a door (`SpawnDoors`), or a window or vent if you prefer.

| Area | Spawn points | Needs |
|---|---|---|
| 1 | D (−27.7, 0, 10.1), E (−26.8, 0, −9.8), F (−2.2, 0, 1.4) | **F:** your door models stand at (−1.7, −0.2, 1.8), but there is no working door yet |
| 2 | A (28.0, 0.4, −10.0), B (27.6, 0, 10.1), C (2.7, 0, 1.7) | **C:** door models stand at (1.4, 0, 1.8), but there is no working door yet |
| 3 | G (28.0, −6.5, −10.0), H (27.6, −6.9, 5.8), I (−27.7, −6.9, 5.7), J (−26.8, −6.9, −9.8) | **Entries:** none of the four has a door. **I:** no floor under it; move it about 2.4 m east. **H:** the south side of its 1 m spread ring has no floor. These four copy area 1 and 2 positions one level down, so check that they fit your lower deck |
| 4 | none | **Spawn points:** four, at your four door pairs (−44, −6.8, −18.1), (−64.1, −6.8, −18.1), (−64.1, −6.8, 6.2) and (−44, −6.8, 6.2) |

Today's enemy doors are the canteen's door models (`Decor/canteen_door_enemy_*`). A carpark door needs `door_opening` and `door_closing` animations. If its threshold is not 1.9 m in front of its origin, tell us, and we move its doorway to match.

## Machines

| Machine | Now | Suggested |
|---|---|---|
| Slot machine | Area 1 (−25.4, 0, 1.7), facing a drop: it can only be used from behind | Turn it to face the deck. If it moves (not decided yet), give it one spot per area |
| Vending machine | Area 1 (−7.5, 0, −3.0) | Fine as it is |
| Ammo crate | Area 2 (11.4, 0, 6.7), so it can't be used until gate A is bought | Move it to area 1, or have one per area |
| Power switch | — | One, far in: area 4, or beyond gate D |
| Heart machines | — | About four, one per area. They need power |
| Wall guns | — | A few spread over the areas, on walls the player passes |
| Overdose station | — | One, deep in the map: area 4 or beyond. It needs power |

The last four are new machines, built in brief steps 12 to 14. Spots marked now, with an empty `Marker3D` named for the machine, are enough to start.

## To remove or redo

- **The buy room `DoorAreaA`** at (0, 0, −19): the canteen's generated buy room. The gates replace it.
- **`LevelExit`** at (0, 0, 7.5): the endless map has no exit.
- **The six firing spots** (`FiringSpots`), where ranged enemies stand to shoot. They are the canteen's coordinates. A (6, 1, 22.3) and B (−5.7, 1, 22.3) sit 3 m past the deck edge, and the other four each serve one half of the upper deck only. Place two or three per area, behind cover, with a view of the open floor.
- **The 24 canteen tables** in area 4 (`Props/Prop0` to `Prop23`): placeholders.
- **The two trucks nested in `carpark_static_truck9`:** move them out beside it, or remove them.
