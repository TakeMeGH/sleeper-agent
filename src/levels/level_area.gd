class_name LevelArea
extends Node3D
## One area of a level (story 065, brief feature 30 "doors to new areas"): an id, its enemy spawn points and its
## firing spots. Only open areas spawn enemies, and ranged enemies take only firing spots outside closed areas. The
## start area (starts_open) is open from the start; any other area opens when its gate (story 066) calls open().
## The run keeps the open areas (RunState, keyed by level id + area id): LevelRotation adds an open area's spawn points
## to the WaveSpawner and, when the level comes back, re-opens the areas the run opened without animation.
## Spawn points: Marker3D descendants in GROUP_SPAWN (never in the spawner's `spawn_point` group, so a closed area's
## points are never used). Firing spots: descendants in RangedEnemy.GROUP_SPOT (`firing_spot`).

## Emitted once when the area opens (animated = false when the run restores it on a level's return).
signal opened(area: LevelArea, animated: bool)

## Group of an area's spawn markers. The spawner takes them only once their area is open.
const GROUP_SPAWN: StringName = &"level_area_spawn_point"

## Id inside its level (the run keeps open areas by level id + area id).
@export var area_id: StringName = &""
## The start area: open from the start, on every visit and after a restart.
@export var starts_open: bool = false

var _open: bool = false


func _ready() -> void:
	_open = starts_open


## True once the area is open (the start area always).
func is_open() -> bool:
	return _open


## Opens the area and emits opened. animated = false restores an area the run opened on an earlier visit. An area
## already open changes nothing.
func open(animated: bool = true) -> void:
	if _open:
		return
	_open = true
	opened.emit(self, animated)


## The area's enemy spawn markers (Marker3D descendants in GROUP_SPAWN), in tree order.
func get_spawn_points() -> Array[Node3D]:
	var points: Array[Node3D] = []
	for node: Node in find_children("*", "Marker3D", true, false):
		if node.is_in_group(GROUP_SPAWN):
			points.append(node as Node3D)
	return points


## The area's firing spots (descendants in RangedEnemy.GROUP_SPOT), in tree order.
func get_firing_spots() -> Array[Marker3D]:
	var spots: Array[Marker3D] = []
	for node: Node in find_children("*", "Marker3D", true, false):
		if node.is_in_group(RangedEnemy.GROUP_SPOT):
			spots.append(node as Marker3D)
	return spots


## True unless node lies inside a LevelArea that is closed: the nearest LevelArea ancestor decides, and a node outside
## every area counts as open.
static func is_open_at(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent != null:
		if parent is LevelArea:
			return (parent as LevelArea).is_open()
		parent = parent.get_parent()
	return true
