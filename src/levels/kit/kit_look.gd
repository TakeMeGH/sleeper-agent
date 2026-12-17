@tool
class_name KitLook
extends Node3D
## The editor look of a level-kit piece (story 067): a see-through coloured box, an optional arrow and a label that
## always faces the camera, so a map reads at a glance from above. It draws and nothing else: the piece's game logic
## lives in the piece's own (runtime) script. The look is a child of the piece and reads the piece's properties, so
## the label follows what the artist sets (an area's id, a gate's id and size, a machine spot's kind). Its meshes are
## internal nodes with no owner, so nothing it draws is saved into the level.
## In the game it is hidden, except in the debug view: a scene whose root has the metadata META_DEBUG_VIEW = true
## (for example a capture scene) shows every marker.

## Root metadata that turns the debug view on (markers shown in the game).
const META_DEBUG_VIEW: StringName = &"kit_markers"

## First word of the label (unused when `machines` is set).
@export var title: String = ""
## Property of the piece shown after the title (empty = none), e.g. area_id or door_id.
@export var detail_property: StringName = &""
## Bool property of the piece that adds flag_text to the label when true (empty = none), e.g. starts_open.
@export var flag_property: StringName = &""
@export var flag_text: String = ""
## Colour of the box, the arrow and the label (unused when `machines` is set).
@export var color: Color = Color.WHITE
## Box size in metres; it sits on the piece's origin (the floor).
@export var box_size: Vector3 = Vector3(0.6, 0.05, 0.6)
## Vector3 property of the piece used as the box size instead (empty = box_size), e.g. a gate's gate_size.
@export var size_property: StringName = &""
## Direction the arrow points, in the piece's space (ZERO = no arrow).
@export var arrow: Vector3 = Vector3.ZERO
## Height of the label above the piece's origin, and its size (metres per font pixel).
@export var label_height: float = 1.6
@export var label_pixel_size: float = 0.02
## For a machine spot: name and colour come from this kit data by the piece's `kind`.
@export var machines: MachineKitData

var _shown: String = ""
var _material: StandardMaterial3D
var _box: MeshInstance3D
var _arrow: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box = MeshInstance3D.new()
	_box.mesh = BoxMesh.new()
	_arrow = MeshInstance3D.new()
	_arrow.mesh = BoxMesh.new()
	for mesh: MeshInstance3D in [_box, _arrow]:
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh, false, Node.INTERNAL_MODE_FRONT)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 32
	_label.outline_size = 10
	_label.outline_modulate = Color.BLACK
	add_child(_label, false, Node.INTERNAL_MODE_FRONT)
	_refresh()
	if Engine.is_editor_hint():
		return
	set_process(false)
	var scene: Node = get_tree().current_scene
	visible = scene != null and bool(scene.get_meta(META_DEBUG_VIEW, false))


## Editor only: redraws when the piece's label, size or colour changed.
func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	var piece: Node = get_parent()
	if piece == null:
		return
	var text: String = title
	var tint: Color = color
	if machines != null:
		var kind: int = int(piece.get(&"kind"))
		text = machines.labels[kind] if kind < machines.labels.size() else "?"
		tint = machines.colors[kind] if kind < machines.colors.size() else color
		if machines.get_scene(kind) == null:
			text += "\n(not built yet)"
	if detail_property != &"":
		text += " " + str(piece.get(detail_property))
	if flag_property != &"" and bool(piece.get(flag_property)):
		text += " " + flag_text
	var size: Vector3 = box_size
	if size_property != &"" and piece.get(size_property) is Vector3:
		size = piece.get(size_property)
	var signature: String = "%s|%s|%s" % [text, size, tint]
	if signature == _shown:
		return
	_shown = signature
	_material.albedo_color = Color(tint, 0.45)
	(_box.mesh as BoxMesh).size = size
	_box.position = Vector3(0.0, size.y * 0.5, 0.0)
	_arrow.visible = arrow != Vector3.ZERO
	if _arrow.visible:
		var length: float = maxf(size.x, size.z)
		(_arrow.mesh as BoxMesh).size = Vector3(length * 0.2, size.y + 0.04, length)
		_arrow.transform = Transform3D(Basis.looking_at(arrow), arrow.normalized() * length * 0.75 + Vector3(0.0, size.y * 0.5, 0.0))
	_label.text = text
	_label.modulate = tint.lightened(0.35)
	_label.pixel_size = label_pixel_size
	_label.position = Vector3(0.0, label_height, 0.0)
