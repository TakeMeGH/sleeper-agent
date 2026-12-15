class_name BuyGate
extends BuyDoor
## An artist's gate model as a buyable area door (story 066, brief feature 30). The buy, the price, the hold-F, the run
## state and the opening with weight (dust, debris, heavy sound, shake, sting) are BuyDoor's; this class is the look and
## the area. The model is a child of this node (any gate scene). moving_part names the node in it that moves, and how:
## over the data's open_seconds it moves by open_offset and turns by open_rotation_degrees (a boom lifts by turning, a
## shutter rolls up and a leaf slides by an offset), with BuyDoor's rattle, or it simply goes at the passable point
## (vanish_when_passable; for a model with no separate moving part, point moving_part at the whole model). Or, for parts
## only the artist's animation can move (two leaves sliding apart), open_animation names the open animation in the
## model's AnimationPlayer: the opening seeks it in step with the data's timing instead. When that AnimationPlayer or clip
## is missing, the gate warns (naming itself and the missing piece) and simply goes at the passable point: the moving part
## vanishes, or with none set the whole model (its scene-instance children), so it still blocks, buys and opens.
## Closed, a box collider of gate_size (local origin at the bottom centre of the opening, the buyer on local +Z) blocks
## the player, enemies and shots, and the level's navigation bake reads it, so the area behind is cut off. At the
## passable point the collider goes, the level rebakes its navigation in the background, and once that bake is in,
## `area` opens (story 065: its spawn points switch on). The optional light keeps its own colour (red) while closed and
## takes the data's open_light_color at the buy. Place it under the level's NavigationRegion3D.

## The node in the model that moves (null = nothing moves; only the collider goes).
@export var moving_part: Node3D
## Metres the moving part has moved once open, in its parent's space (a lift or roll-up: up; a slide: sideways).
@export var open_offset: Vector3 = Vector3.ZERO
## Degrees added to the moving part's rotation once open (a boom lifts by turning).
@export var open_rotation_degrees: Vector3 = Vector3.ZERO
## The moving part disappears at the passable point (a model with no separate moving part simply goes, in its dust).
@export var vanish_when_passable: bool = false
## Name of the open animation in the model's AnimationPlayer (empty = none). When set, the opening seeks it to the
## eased opening time × its length (in step with the passable point and the sounds; no rattle), and moving_part,
## open_offset and open_rotation_degrees are not used.
@export var open_animation: StringName = &""
## The area this gate opens (story 065).
@export var area: LevelArea
## Optional light: its own colour while closed, the data's open_light_color from the buy on.
@export var light: Light3D

var _closed_position: Vector3
var _closed_rotation: Vector3
var _animation: AnimationPlayer
## Length in seconds of the open clip (read once).
var _animation_length: float = 0.0
## The part moved by open_offset / open_rotation_degrees (null in the animation mode and its fallback).
var _mover: Node3D
## What disappears at the passable point (vanish_when_passable, or the fallback of a missing open animation).
var _vanish_parts: Array[Node3D] = []


func _build_look() -> void:
	if open_animation == &"":
		_mover = moving_part
		if _mover != null:
			_closed_position = _mover.position
			_closed_rotation = _mover.rotation
			if vanish_when_passable:
				_vanish_parts.append(_mover)
		return
	var players: Array[Node] = find_children("*", "AnimationPlayer", true, false)
	var player: AnimationPlayer = players[0] as AnimationPlayer if not players.is_empty() else null
	if player != null and player.has_animation(open_animation):
		_animation = player
		_animation_length = player.get_animation(open_animation).length
		_animation.assigned_animation = open_animation
		_animation.seek(0.0, true)
		return
	var missing: String = "its model has no AnimationPlayer" if player == null \
			else "%s has no clip of that name" % get_path_to(player)
	push_warning("BuyGate %s: Open Animation '%s' is set but %s; the gate simply goes at the passable point" % [
			get_path(), open_animation, missing])
	if moving_part != null:
		_vanish_parts.append(moving_part)
		return
	for child: Node in get_children():
		if child is Node3D and child.scene_file_path != "":
			_vanish_parts.append(child as Node3D)


func _show_closed(_delta: float) -> void:
	pass


func _show_unlocked() -> void:
	if light != null:
		light.light_color = door_data.open_light_color


func _show_opening(eased: float, rattle: float) -> void:
	if _animation != null:
		_animation.seek(eased * _animation_length, true)
		return
	if _mover == null:
		return
	_mover.position = _closed_position + open_offset * eased + Vector3(rattle, 0.0, 0.0)
	_mover.rotation = _closed_rotation + open_rotation_degrees * (deg_to_rad(1.0) * eased)


func _show_open() -> void:
	_show_opening(1.0, 0.0)
	# Story 068: the passable point comes before the opening ends, so that bake read the model's moving parts (they carry
	# colliders) mid-way. Once they rest in the open pose, rebake again. On a restore the collider is still there (the
	# rebake follows in _make_passable).
	if _shape == null:
		var level: LevelBase = _find_level()
		if level != null:
			level.request_navigation_rebake()


func _make_passable(animated: bool) -> void:
	super(animated)
	for part: Node3D in _vanish_parts:
		part.visible = false
	_open_area(animated)


## Rebakes the level's navigation in the background now that the collider is gone, then opens the area, so its spawn
## points join the spawner once enemies can path out of it.
func _open_area(animated: bool) -> void:
	var level: LevelBase = _find_level()
	if level != null:
		level.request_navigation_rebake()
		while level.is_nav_rebaking():
			await level.nav_region.bake_finished
	if area != null:
		area.open(animated)


## The LevelBase this gate is in, or null.
func _find_level() -> LevelBase:
	var node: Node = get_parent()
	while node != null and not (node is LevelBase):
		node = node.get_parent()
	return node as LevelBase
