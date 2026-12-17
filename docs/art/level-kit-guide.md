# Level kit: building a map with the game's pieces

One page. The pieces are in `src/levels/kit/`. Drag one from the FileSystem dock into your level, move it, and set one or two things in the Inspector. `src/levels/kit_test.tscn` is a small map built only from the kit. Open it to see every piece in use.

## The pieces

| Piece | Scene | Where it goes | What to set |
|---|---|---|---|
| **Area** | `kit_area.tscn` | Anywhere, at the top of the level. Put it in the middle of the part of the map it stands for | **Area Id**: a short unique name (`room_a`). Tick **Starts Open** on the start area only |
| **Gate** | `kit_gate.tscn` | Under `NavigationRegion3D`, on the floor in the middle of the opening. The arrow points to the side the player buys from | Add your gate model as its child. **Door Id**: unique in the level. **Area**: the area it opens. **Gate Size**: width, height and depth of the opening (the orange box). How it opens: **Moving Part** (the part that moves) with **Open Offset** or **Open Rotation Degrees**, or **Open Animation** (the name of the open clip in your model) |
| **Spawn point** | `kit_spawn_point.tscn` | Under its area. The arrow points into the level | With a door: add your door model(s) as children of the spawn point and list them in **Doors**. Each door model needs `door_opening` and `door_closing` clips. The kit's doorway (the invisible wall that keeps the player out) is 0.6 m in front of the marker. Line your door's threshold up with it. With no door (a window or a vent), leave **Doors** empty |
| **Firing spot** | `kit_firing_spot.tscn` | On the floor, under its area, where a ranged enemy should stand to shoot: behind cover, with a view of the open floor | Nothing |
| **Machine spot** | `kit_machine_spot.tscn` | Under `NavigationRegion3D`, on the floor. The arrow points to where the player stands to use it | **Kind**: power switch, heart machine, wall gun, Overdose station, slot machine, ammo crate or vending machine |

**Machines that exist** (slot machine, ammo crate, vending machine) appear on their spot when the game runs. The other machines are not built yet. Their spots stay empty markers, and they fill in later with no change to your map. You can place several slot machine spots. For now the machine goes on the first one only.

Kit pieces may sit under any node, including a node in the `generated_collision` group: their coloured boxes and arrows never get a collider (story 068).

## How areas, gates and spawn points fit together

The start area is open from the start. Every other area opens when the player buys the gate that names it. Only open areas send enemies: a spawn point works once its area is open. So each spawn point sits under an area, each area has at least one spawn point, and each gate names the area behind it. A closed gate also blocks the enemies' walkable floor (the navmesh), so the area behind it is cut off until it opens.

## Colour key

Each piece shows a coloured box and a label in the editor. It is hidden in the game.

| Colour | Piece |
|---|---|
| White | Area (the label says `(start)` on the start area) |
| Orange | Gate (the box is the opening's size) |
| Red | Spawn point |
| Light blue | Firing spot |
| Magenta | Slot machine |
| Olive green | Ammo crate |
| Blue | Vending machine |
| Yellow | Power switch |
| Pink | Heart machine |
| Purple | Wall gun |
| Mint green | Overdose station |

A machine label that says **(not built yet)** marks an empty spot.

## Check your level

The level checks itself each time it loads. Run the game (F5), or open your level and press F6. Then read the yellow warnings in the **Output** panel (also under **Debugger > Errors**). Each warning starts with `LEVEL CHECK` and names the node. It warns about:

- a spawn point or firing spot with no floor under it, or too far from the walkable floor;
- a spawn point that is not under an area, or an area with no spawn points;
- a gate with no Area, or an Open Animation that its model does not have;
- a machine facing a drop or a wall.

The check only reports. It changes nothing. A clean level ends with `LEVEL CHECK <level>: 0 warnings`. F6 plays the map itself: a new map that is not in the game yet runs on its own, with endless waves.

## The carpark

The carpark still has open questions about its areas, gates, spawn points and machines. See `docs/art/carpark-placement.md`. Its check today names the problems found in story 061: SpawnI has no floor, the firing spots SpotA and SpotB are past the deck edge, and the slot machine faces a drop.
