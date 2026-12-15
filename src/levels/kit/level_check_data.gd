class_name LevelCheckData
extends Resource
## Distances and tolerances of the level's load check (story 067, LevelCheck). Metres unless noted.

## A floor ray starts this far above the point it checks (a marker sitting a little into the floor still finds it).
@export var floor_probe_up: float = 1.0
## A spawn point, a firing spot or the ground in front of a machine needs a floor within this far below it.
@export var floor_max_drop: float = 1.5
## A spawn point or firing spot is off the navmesh when the nearest walkable point is further than this.
@export var nav_tolerance: float = 1.0
## Where in front of a machine the player stands to use it: a floor must be under this point.
@export var machine_floor_ahead: float = 1.5
## A wall (any level collider other than the machine) within this far in front of a machine's middle blocks it.
@export var machine_wall_ahead: float = 1.0
## Height above the floor of the wall ray in front of a machine.
@export var machine_wall_height: float = 1.0
## Physics frames the check waits at most for the navigation map to hold the load bake (it runs as soon as it does).
@export var nav_wait_frames: int = 30
## The machine kit: a node instanced from one of its scenes is a machine (checked like a machine spot).
@export var machines: MachineKitData
