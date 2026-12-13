class_name OverdoseFeel
extends Node
## The in-hand look of an Overdosed gun (story 032): a glow on the held gun's mesh (never the arms) that pulses once per
## heartbeat at the player's heart rate, a muzzle flash in the Overdose colour, and a second impact where a piercing
## bullet leaves each enemy it passes through. Story 042: the tracers are gone; an Overdosed gun's bullets carry the
## Overdose colour as their streak (Gun reads OverdoseFeelData.color at the pull). Reads WeaponHolder signals and the
## Gun's grade only; the rules of piercing stay in Bullets. Tuning: OverdoseFeelData (GunSlotsData.overdose_feel).
## The heavy shot layer and the banner sting are played by SfxPlayer, the slot glow by the Hud.

@export var holder: WeaponHolder
@export var viewmodel: Viewmodel
@export var gun_feel: GunFeel
@export var camera: Camera3D
## Heart rate source, the same one the screen effects read (get_rate).
@export var heart: HeartRate

var _data: OverdoseFeelData
var _glow_material: ShaderMaterial
var _glow_model: Node3D
var _beats: float = 0.0
var _glow_energy: float = 0.0


func _ready() -> void:
	if holder == null or holder.slots_data == null or holder.slots_data.overdose_feel == null:
		set_process(false)
		return
	_data = holder.slots_data.overdose_feel
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = load("res://src/weapons/overdose_glow.gdshader") as Shader
	_glow_material.set_shader_parameter(&"glow_color", _data.color)
	_glow_material.set_shader_parameter(&"fill_share", _data.glow_fill_share)
	_glow_material.set_shader_parameter(&"rim_power", _data.glow_rim_power)
	_glow_material.set_shader_parameter(&"rim_strength", _data.glow_rim_strength)
	holder.shot_hit.connect(_on_shot_hit)


func _process(delta: float) -> void:
	var bpm: float = heart.get_rate() if heart != null else _data.fallback_bpm
	_beats += delta * _data.beats_per_second(bpm)
	var gun: Gun = holder.get_current_gun()
	var overdosed: bool = gun != null and gun.is_overdosed()
	var model: Node3D = viewmodel.get_active_gun_model() if viewmodel != null and overdosed else null
	if model != _glow_model:
		_set_overlay(_glow_model, null)
		_glow_model = model
		_set_overlay(_glow_model, _glow_material)
	if _glow_model != null:
		_glow_energy = _data.get_glow_energy(_beats)
		_glow_material.set_shader_parameter(&"energy", _glow_energy)
	if gun_feel != null:
		gun_feel.flash_tint = _data.muzzle_flash_color if overdosed else Color(0.0, 0.0, 0.0, 0.0)


## True while the glow is on the held gun's mesh.
func is_glowing() -> bool:
	return _glow_model != null


## The current glow strength (0 when off).
func get_glow_energy() -> float:
	return _glow_energy if _glow_model != null else 0.0


func _on_shot_hit(position: Vector3, _normal: Vector3, collider: Object, _damageable: bool, _killed: bool,
		direction: Vector3) -> void:
	# Only an Overdosed bullet going on through an enemy leaves a far-side impact (a blast's hits never do, story 035).
	if not _data.far_impact_enabled or not holder.is_hit_overdose_pierce():
		return
	_spawn_far_impact(position, collider, direction)


## Puts a blood impact where the bullet leaves the enemy it entered at `entry`, found with a ray cast back from
## exit_probe_length past the entry; falls back to a point exit_fallback_depth behind the entry when that finds nothing.
func _spawn_far_impact(entry: Vector3, collider: Object, direction: Vector3) -> void:
	if gun_feel == null or gun_feel.get_impact_effects() == null or camera == null:
		return
	var dir: Vector3 = direction.normalized()
	var position: Vector3 = entry + dir * _data.exit_fallback_depth
	var normal: Vector3 = dir
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(entry + dir * _data.exit_probe_length,
			entry + dir * 0.01)
	if collider is CollisionObject3D:
		query.collision_mask = (collider as CollisionObject3D).collision_layer
	var found: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not found.is_empty() and found["collider"] == collider:
		position = found["position"]
		normal = found["normal"]
	gun_feel.get_impact_effects().spawn_blood_hit(position, normal, dir, false)


## Sets the glow overlay on every mesh below the gun model (an imported scene or an override material alike).
func _set_overlay(node: Node, material: Material) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = material
	for child: Node in node.get_children():
		_set_overlay(child, material)
