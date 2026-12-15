class_name MachineSpot
extends Marker3D
## A place for one machine in a level (story 067, the artist's level kit: kit_machine_spot.tscn). The artist drops it
## in, moves it, turns its front (local -Z, the blue arrow's opposite, as on every station) toward where the player
## stands, and picks its kind. When the level loads, LevelBase calls fill_all: a spot whose machine exists gets that
## machine (its kit's scene for the kind) as a child; a spot whose machine is not built yet stays an empty marker until
## that machine's story adds its scene to the kit data. Place spots under the level's NavigationRegion3D, so the
## navigation bake goes around the machine.

## The machines a spot can hold, in the kit data's row order.
enum Kind { POWER_SWITCH, HEART_MACHINE, WALL_GUN, OVERDOSE_STATION, SLOT_MACHINE, AMMO_CRATE, VENDING_MACHINE }

## Which machine goes here.
@export var kind: Kind = Kind.SLOT_MACHINE
## Kind -> machine scene, name and colour (assets/data/levels/machine_kit.tres).
@export var kit: MachineKitData

var _machine: Node3D


## The machine fill_all put here, or null (not built yet, or another spot of its kind got it).
func get_machine() -> Node3D:
	return _machine


## Puts a machine on every spot under root whose kind has a scene, in scene-tree order, up to the kind's max_per_level
## spots (the rest stay empty). Call once, before the level's navigation bake.
static func fill_all(root: Node) -> void:
	var filled: Dictionary = {}
	for node: Node in root.find_children("*", "MachineSpot", true, false):
		var spot: MachineSpot = node as MachineSpot
		if spot.kit == null:
			continue
		var scene: PackedScene = spot.kit.get_scene(spot.kind)
		var count: int = filled.get(spot.kind, 0)
		var limit: int = spot.kit.max_per_level[spot.kind] if spot.kind < spot.kit.max_per_level.size() else 0
		if scene == null or (limit > 0 and count >= limit):
			continue
		spot._machine = scene.instantiate() as Node3D
		spot.add_child(spot._machine)
		filled[spot.kind] = count + 1
