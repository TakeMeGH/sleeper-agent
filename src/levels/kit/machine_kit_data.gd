@tool
class_name MachineKitData
extends Resource
## The level kit's machines (story 067): one row per MachineSpot.Kind, indexed by the kind's value. Each row is the
## machine's name and editor colour, the scene a spot of that kind puts in place when the level loads, and how many spots
## of that kind in one level get the machine. A machine not built yet has no scene: its spots stay empty markers, and its
## story fills the row here, with no change to any map. @tool so the editor-side KitLook can call get_scene.

## Name shown on a spot of each kind in the editor.
@export var labels: PackedStringArray = PackedStringArray()
## Editor colour of each kind.
@export var colors: PackedColorArray = PackedColorArray()
## Machine scene of each kind (empty = not built yet: the spot stays an empty marker).
@export var scenes: Array[PackedScene] = []
## Spots of each kind per level that get the machine, the first ones in scene-tree order (0 = every spot).
@export var max_per_level: PackedInt32Array = PackedInt32Array()


## The machine scene of a kind, or null when that machine is not built yet.
func get_scene(kind: int) -> PackedScene:
	return scenes[kind] if kind >= 0 and kind < scenes.size() else null
