class_name SpawnDoorData
extends Resource
## Timings and doorway sizes of an enemy spawn door: which clips of the door FBX to play, when in the opening clip the
## first enemy of a group comes through, how long the doorway must stay empty before the door closes (story 040), and
## the sizes of the doorway zone and the player-only barrier (SpawnDoorway). The values live in
## assets/data/levels/spawn_door.tres. Used by SpawnDoor, SpawnDoorway and WaveSpawner.

## Clip in each door FBX's AnimationPlayer that rattles the closed leaf, then bursts it open (1.5 s).
@export var open_animation: StringName = &"door_opening"
## Clip that swings the leaf back to the closed rest pose (1.0 s).
@export var close_animation: StringName = &"door_closing"
## Seconds into open_animation at which the group's first enemy spawns: the burst (the rattle ends at 1.04 s).
## The spawner starts the door this long before the group's first spawn.
@export var burst_time: float = 1.05
## Seconds (game time) the doorway zone must have held no living enemy, once the group's last member has spawned,
## before the door starts closing (story 040). An enemy stepping back in restarts the wait.
@export var close_delay: float = 1.5

@export_group("Doorway (story 040)")
## Metres the doorway zone reaches past the threshold (the closed leaves' plane) into the level. An enemy counts as out
## of the doorway once its body is wholly beyond this.
@export var zone_depth_past_threshold: float = 0.8
## Metres the doorway zone reaches back from the threshold, behind the door: past the spawn point to the wall behind it.
@export var zone_depth_behind_threshold: float = 3.5
## Width of the doorway zone across the door (metres).
@export var zone_width: float = 2.6
## Height of the doorway zone above the threshold's floor (metres).
@export var zone_height: float = 2.5
## Size of the invisible player-only barrier across the threshold: x = width across the door, y = height (tall enough
## to stop a dive's arc), z = thickness. Centred on the threshold, standing on its floor.
@export var barrier_size: Vector3 = Vector3(3.0, 4.0, 0.3)
## Tallest collision capsule an enemy keeps while it is in the doorway zone (metres). The door frames' lintel is
## 2.15 m above the floor (measured in both levels), lower than the boss's 2.34 m capsule, which wedged it in the
## doorway; a taller enemy's capsule is cut to this height until it is out (its model keeps its full height).
@export var enemy_clearance: float = 2.05
