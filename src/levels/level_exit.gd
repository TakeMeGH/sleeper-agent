class_name LevelExit
extends Area3D
## Level exit trigger. Hidden and not triggerable until open() is called; open it shows a green
## light and walking in asks the game to travel to the next level.
## Story 053: the walk-in asks LevelRotation.travel_from_exit, which online travels only when every living player is
## inside (the host counts them with contains_point). Solo travels at once, as before.

signal opened
signal player_entered

## Trigger box size (Unity: 3 x 3 x 3, centred 1.5 m up).
@export var trigger_size: Vector3 = Vector3(3.0, 3.0, 3.0)
@export var open_color: Color = Color(0.15, 1.0, 0.3, 1.0)
@export var open_energy: float = 2.5
## Alpha of the glowing box once open.
@export var open_alpha: float = 0.22
@export var light_range: float = 8.0
## Story 053 (online exit count): metres below the box's bottom at which a player's feet still count as inside
## (contains_point). The box's origin sits a few centimetres above the floor (canteen: 0.069 m), so a standing
## player's feet are just under it, where solo's Area3D overlap still counts their 1.8 m capsule. 0.5 m covers that
## and a step, and stays far below the box's 3 m height.
@export var feet_below_meters: float = 0.5

var _open: bool = false
var _material: StandardMaterial3D
var _light: OmniLight3D
var _mesh: MeshInstance3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = false
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = trigger_size
	shape.shape = box
	shape.position = Vector3(0.0, trigger_size.y * 0.5, 0.0)
	add_child(shape)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.emission_enabled = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh = MeshInstance3D.new()
	var mesh: MeshInstance3D = _mesh
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = trigger_size
	mesh.mesh = box_mesh
	mesh.material_override = _material
	mesh.position = shape.position
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	_light = OmniLight3D.new()
	_light.omni_range = light_range
	_light.position = Vector3(0.0, trigger_size.y * 0.6, 0.0)
	add_child(_light)
	body_entered.connect(_on_body_entered)
	_apply_look()


## Opens the exit: shows the green light; walking in now triggers travel.
func open() -> void:
	if _open:
		return
	_open = true
	set_deferred(&"monitoring", true)
	_apply_look()
	opened.emit()


## Closes and hides the exit again (used when a level loads).
func close() -> void:
	_open = false
	set_deferred(&"monitoring", false)
	_apply_look()


## True once the exit is open and triggerable.
func is_exit_open() -> bool:
	return _open


## Story 053: true when the world point [param p] (a player's feet) is inside the trigger box, open or not. Feet up
## to feet_below_meters under the box's bottom count, as a standing player's capsule overlaps the box there.
func contains_point(p: Vector3) -> bool:
	var local: Vector3 = global_transform.affine_inverse() * p
	var half: Vector3 = trigger_size * 0.5
	return absf(local.x) <= half.x and absf(local.z) <= half.z and local.y >= -feet_below_meters \
			and local.y <= trigger_size.y


func _apply_look() -> void:
	if _material == null:
		return
	# Closed: nothing is shown. Open: green glowing box and light.
	_mesh.visible = _open
	_light.visible = _open
	_material.albedo_color = Color(open_color, open_alpha)
	_material.emission = open_color
	_material.emission_energy_multiplier = open_energy
	_light.light_color = open_color
	_light.light_energy = open_energy


func _on_body_entered(body: Node3D) -> void:
	if not _open or not body.is_in_group(&"player"):
		return
	player_entered.emit()
	var game: Node = get_tree().get_first_node_in_group(&"game")
	if game == null:
		return
	if game.has_method(&"travel_from_exit"):
		game.call_deferred(&"travel_from_exit")
	elif game.has_method(&"travel_to_next_level"):
		game.call_deferred(&"travel_to_next_level")
