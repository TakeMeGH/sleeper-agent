class_name KitSpawnPoint
extends Marker3D
## An enemy spawn point from the level kit (story 067: kit_spawn_point.tscn). It is a spawn marker in
## LevelArea.GROUP_SPAWN, so it joins the LevelArea it is placed under and spawns only once that area is open. Its +Z
## (the arrow) points into the level. For an enemy door (story 040), the artist adds the door model(s) as children and
## lists them in `doors`: at load the point builds its SpawnDoor, with the kit's Doorway at the threshold (the Doorway
## child, in front of the marker). With no doors (a window or a vent) the Doorway is removed and the point is a plain
## marker.

## The door models (children with door_opening / door_closing animations). Empty = no door.
@export var doors: Array[Node3D] = []
## Timing and doorway sizes of the door (assets/data/levels/spawn_door.tres).
@export var door_data: SpawnDoorData
## The doorway zone and player barrier at the door's threshold.
@export var doorway: SpawnDoorway


func _ready() -> void:
	if doors.is_empty():
		if doorway != null:
			# Out of the tree now, so its barrier is gone before the level's navigation bake and load check.
			remove_child(doorway)
			doorway.queue_free()
		return
	var door: SpawnDoor = SpawnDoor.new()
	door.name = "SpawnDoor"
	door.data = door_data
	door.spawn_point = self
	door.doors = doors
	door.doorway = doorway
	add_child(door)
