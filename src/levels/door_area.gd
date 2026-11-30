class_name DoorArea
extends Node3D
## A closed area of a level behind one buyable door (story 029): a small walled room with a floor and a roof, built
## from boxes (with colliders) when the level loads, a BuyDoor gate in its front face (local +Z), two dark lights
## that flicker on when the door opens, a few crates, and enemy spawn markers that join the spawner only once the
## door is open. Place it under the level's NavigationRegion3D so the walls and the gate are in the navigation bake.
## The roof is added to the level root instead, so the bake does not see it (no walkable island on top).
## Opening needs no rebake: a NavigationLink3D across the gate joins the room's navigation island to the level's.
## Local origin: centre of the room on the floor.

## Group of this area's spawn markers while the area is closed (they join `spawn_point` through the spawner).
const GROUP_AREA_SPAWN: StringName = &"area_spawn_point"

@export var door_data: BuyDoorData
## Id of the door inside its level (the run keeps open doors by level id + door id).
@export var door_id: StringName = &"door_a"
@export_group("Room")
## Outer width (local X) and depth (local Z) in metres.
@export var size: Vector2 = Vector2(4.0, 3.5)
@export var height: float = 3.2
@export var wall_thickness: float = 0.2
@export var gate_width: float = 2.0
@export var gate_height: float = 2.4
## Height of the floor slab top above the level floor (keeps it from z-fighting with it).
@export var floor_lift: float = 0.02
@export_group("Look")
## The level's own atlas material (story 022); copies are cropped to the rects below by the box UVs.
@export var level_material: StandardMaterial3D
## Atlas rects (0..1 UV): plaster wall, grey plaster roof, floor tiles, crate wood.
@export var wall_rect: Rect2 = Rect2(0.0, 0.0, 0.25, 0.25)
@export var roof_rect: Rect2 = Rect2(0.25, 0.0, 0.25, 0.25)
@export var floor_rect: Rect2 = Rect2(0.5, 0.0, 0.25, 0.25)
@export var crate_rect: Rect2 = Rect2(0.5, 0.4, 0.2, 0.1)
@export_group("Inside")
## Local positions of enemy spawn markers (on the floor).
@export var spawn_offsets: Array[Vector3] = [Vector3(0.0, 0.0, -0.6)]
@export var light_offsets: Array[Vector3] = [Vector3(-0.9, 2.5, -0.6), Vector3(0.9, 2.5, 0.2)]
## Local centres of the crates (their y is half their height); they have colliders.
@export var crate_offsets: Array[Vector3] = [Vector3(-1.3, 0.3, -1.1), Vector3(1.3, 0.25, -1.2)]
## Metres inside and outside the gate where the navigation link meets the room and the level.
@export var link_inside: float = 1.1
@export var link_outside: float = 1.6

var _gate: BuyDoor
var _link: NavigationLink3D
var _spawn_points: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _flicker_age: float = -1.0


func _ready() -> void:
	_build_shell()
	_build_inside()
	_gate = BuyDoor.new()
	_gate.name = "Gate"
	_gate.door_data = door_data
	_gate.door_id = door_id
	_gate.gate_size = Vector3(gate_width, gate_height, wall_thickness)
	_gate.position = Vector3(0.0, 0.0, size.y * 0.5 - wall_thickness * 0.5)
	add_child(_gate)
	_gate.opened.connect(_on_gate_opened)
	_gate.passable.connect(_on_gate_passable)
	_link = NavigationLink3D.new()
	_link.name = "GateLink"
	_link.bidirectional = true
	_link.enabled = false
	_link.start_position = Vector3(0.0, 0.0, size.y * 0.5 - link_inside)
	_link.end_position = Vector3(0.0, 0.0, size.y * 0.5 + link_outside)
	add_child(_link)
	set_process(false)


func _process(delta: float) -> void:
	_flicker_age += delta
	var settled: bool = _flicker_age >= door_data.flicker_seconds
	var step: int = int(_flicker_age * door_data.flicker_steps_per_second)
	for i: int in _lights.size():
		var lit: bool = settled or fposmod(sin(float(step) * 12.9898 + float(i) * 78.233) * 43758.5453, 1.0) < door_data.flicker_on_chance
		_lights[i].light_energy = door_data.area_light_energy if lit else 0.0
	if settled:
		set_process(false)


## The door gate of this area.
func get_gate() -> BuyDoor:
	return _gate


## The area's enemy spawn markers (not in the spawn group until the spawner adds them).
func get_spawn_points() -> Array[Node3D]:
	return _spawn_points


## True while the area's lights are on (or flickering on).
func is_lit() -> bool:
	return not _lights.is_empty() and _lights[0].visible


## True once the navigation link across the gate is on.
func is_link_enabled() -> bool:
	return _link != null and _link.enabled


func _on_gate_opened(_door: BuyDoor, animated: bool) -> void:
	for light: OmniLight3D in _lights:
		light.visible = true
		light.light_energy = door_data.area_light_energy
	if animated and door_data.flicker_seconds > 0.0:
		_flicker_age = 0.0
		set_process(true)
	else:
		_link.enabled = true


func _on_gate_passable(_door: BuyDoor) -> void:
	_link.enabled = true


func _make_material(rect: Rect2) -> StandardMaterial3D:
	var material: StandardMaterial3D
	if level_material != null:
		material = level_material.duplicate() as StandardMaterial3D
	else:
		material = StandardMaterial3D.new()
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_scale = Vector3(rect.size.x, rect.size.y, 1.0)
	material.uv1_offset = Vector3(rect.position.x, rect.position.y, 0.0)
	return material


func _box_mesh(parent: Node3D, center: Vector3, box_size: Vector3, material: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	parent.add_child(instance)


func _box(body: StaticBody3D, center: Vector3, box_size: Vector3, material: Material) -> void:
	_box_mesh(body, center, box_size, material)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	body.add_child(collider)


func _build_shell() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Shell"
	body.collision_layer = BuyStation.LAYER_WORLD
	add_child(body)
	var walls: StandardMaterial3D = _make_material(wall_rect)
	var t: float = wall_thickness
	var w: float = size.x
	var d: float = size.y
	_box(body, Vector3(-(w - t) * 0.5, height * 0.5, 0.0), Vector3(t, height, d), walls)
	_box(body, Vector3((w - t) * 0.5, height * 0.5, 0.0), Vector3(t, height, d), walls)
	_box(body, Vector3(0.0, height * 0.5, -(d - t) * 0.5), Vector3(w - 2.0 * t, height, t), walls)
	var side: float = (w - gate_width) * 0.5 - t
	var side_x: float = gate_width * 0.5 + side * 0.5
	var front_z: float = (d - t) * 0.5
	_box(body, Vector3(-side_x, height * 0.5, front_z), Vector3(side, height, t), walls)
	_box(body, Vector3(side_x, height * 0.5, front_z), Vector3(side, height, t), walls)
	_box(body, Vector3(0.0, (gate_height + height) * 0.5, front_z), Vector3(gate_width, height - gate_height, t), walls)
	var slab: float = 0.1
	_box(body, Vector3(0.0, floor_lift - slab * 0.5, 0.0), Vector3(w - 2.0 * t, slab, d - 2.0 * t), _make_material(floor_rect))
	var crate_material: StandardMaterial3D = _make_material(crate_rect)
	for center: Vector3 in crate_offsets:
		_box(body, center, Vector3(0.8, center.y * 2.0, 0.8), crate_material)
	var roof: StaticBody3D = StaticBody3D.new()
	roof.name = "%s_Roof" % name
	roof.collision_layer = BuyStation.LAYER_WORLD
	_box(roof, Vector3.ZERO, Vector3(w, t, d), _make_material(roof_rect))
	_attach_roof.call_deferred(roof)


## Adds the roof under the level root (outside the NavigationRegion3D) at this area's place.
func _attach_roof(roof: StaticBody3D) -> void:
	if not is_inside_tree():
		roof.free()
		return
	var host: Node = self
	while host.get_parent() != null and not (host is LevelBase):
		host = host.get_parent()
	host.add_child(roof)
	roof.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, height + wall_thickness * 0.5, 0.0))
	tree_exiting.connect(roof.queue_free)


func _build_inside() -> void:
	for i: int in spawn_offsets.size():
		var marker: Marker3D = Marker3D.new()
		marker.name = "Spawn%d" % i
		marker.position = spawn_offsets[i]
		marker.add_to_group(GROUP_AREA_SPAWN)
		add_child(marker)
		_spawn_points.append(marker)
	if door_data == null:
		return
	for i: int in light_offsets.size():
		var light: OmniLight3D = OmniLight3D.new()
		light.name = "AreaLight%d" % i
		light.position = light_offsets[i]
		light.light_color = door_data.area_light_color
		light.light_energy = 0.0
		light.omni_range = door_data.area_light_range
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_lights.append(light)
