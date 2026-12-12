class_name OverdoseFeel
extends Node
## The in-hand look of an Overdosed gun (story 032): a glow on the held gun's mesh (never the arms) that pulses once per
## heartbeat at the player's heart rate, a muzzle flash in the Overdose colour, a coloured tracer along every ray of a
## shot, and a second impact where a piercing ray leaves each enemy it passes through. Reads WeaponHolder signals and
## the Gun's grade only; the rules of piercing stay in Gun. Tuning: OverdoseFeelData (GunSlotsData.overdose_feel).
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
var _tracers: Array[MeshInstance3D] = []
var _tracer_left: PackedFloat32Array = PackedFloat32Array()
var _tracer_next: int = 0
## Hits of the shot being fired, in the order the gun reported them.
var _hits: Array[Dictionary] = []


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
	_build_tracers()
	holder.shot_hit.connect(_on_shot_hit)
	holder.shot_fired.connect(_on_shot_fired)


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
	for i: int in _tracers.size():
		if _tracer_left[i] > 0.0:
			_tracer_left[i] -= delta
			if _tracer_left[i] <= 0.0:
				_tracers[i].visible = false


## True while the glow is on the held gun's mesh.
func is_glowing() -> bool:
	return _glow_model != null


## The current glow strength (0 when off).
func get_glow_energy() -> float:
	return _glow_energy if _glow_model != null else 0.0


## Tracers shown right now.
func get_visible_tracer_count() -> int:
	var count: int = 0
	for tracer: MeshInstance3D in _tracers:
		if tracer.visible:
			count += 1
	return count


func _on_shot_hit(position: Vector3, normal: Vector3, collider: Object, damageable: bool, _killed: bool,
		direction: Vector3) -> void:
	# A grenade blast's hits are not rays: no tracer or far-side impact (story 035).
	if holder.is_relaying_blast():
		return
	_hits.append({&"position": position, &"normal": normal, &"collider": collider, &"damageable": damageable,
			&"direction": direction})


func _on_shot_fired(_gun_data: GunData) -> void:
	var hits: Array[Dictionary] = _hits.duplicate()
	_hits.clear()
	var gun: Gun = holder.get_current_gun()
	if gun == null or not gun.is_overdosed() or camera == null:
		return
	# A projectile gun's grenades show their own tinted trail instead of tracers (story 035).
	if gun.data.projectile != null:
		return
	# The hits of one ray share its direction; rays that hit nothing report nothing and go straight ahead.
	var rays: Array[Array] = []
	for hit: Dictionary in hits:
		var ray: Array = []
		if not rays.is_empty() and ((rays.back() as Array)[0] as Dictionary)[&"direction"].is_equal_approx(hit[&"direction"]):
			ray = rays.back()
		else:
			rays.append(ray)
		ray.append(hit)
	var origin: Vector3 = camera.global_transform * _data.tracer_origin
	var max_range: float = minf(gun.data.max_range, _data.tracer_max_length)
	for ray: Array in rays:
		var last: Dictionary = ray.back() as Dictionary
		_show_tracer(origin, last[&"position"])
		if _data.far_impact_enabled:
			for k: int in ray.size() - 1:
				_spawn_far_impact(ray[k] as Dictionary, ray[k + 1] as Dictionary)
	for i: int in maxi(gun.data.pellets - rays.size(), 0):
		var ahead: Vector3 = -camera.global_transform.basis.z
		_show_tracer(origin, camera.global_position + ahead * max_range)


## Puts a blood impact where the ray leaves the enemy it hit at `entry`, found with a ray cast back from past the enemy
## (not past the next hit); falls back to a point a little behind the entry when that finds nothing.
func _spawn_far_impact(entry: Dictionary, next: Dictionary) -> void:
	if not entry[&"damageable"] or gun_feel == null or gun_feel.get_impact_effects() == null:
		return
	var direction: Vector3 = (entry[&"direction"] as Vector3).normalized()
	var start: Vector3 = entry[&"position"] as Vector3
	var reach: float = minf(_data.exit_probe_length, start.distance_to(next[&"position"] as Vector3))
	var position: Vector3 = start + direction * _data.exit_fallback_depth
	var normal: Vector3 = direction
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(start + direction * reach, start + direction * 0.01)
	var collider: Object = entry[&"collider"]
	if collider is CollisionObject3D:
		query.collision_mask = (collider as CollisionObject3D).collision_layer
	var found: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not found.is_empty() and found["collider"] == collider:
		position = found["position"]
		normal = found["normal"]
	gun_feel.get_impact_effects().spawn_blood_hit(position, normal, direction, false)


func _show_tracer(from_position: Vector3, to_position: Vector3) -> void:
	var offset: Vector3 = to_position - from_position
	var length: float = minf(offset.length(), _data.tracer_max_length)
	if length < 0.05:
		return
	var dir: Vector3 = offset.normalized()
	var tracer: MeshInstance3D = _tracers[_tracer_next]
	_tracer_left[_tracer_next] = _data.tracer_seconds
	_tracer_next = (_tracer_next + 1) % _tracers.size()
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	tracer.global_transform = Transform3D(
			Basis.looking_at(dir, up) * Basis.from_scale(Vector3(_data.tracer_width, _data.tracer_width, length)),
			from_position + dir * length * 0.5)
	tracer.visible = true


func _build_tracers() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = _data.tracer_color
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE
	for i: int in maxi(_data.tracer_pool_size, 1):
		var tracer: MeshInstance3D = MeshInstance3D.new()
		tracer.name = "Tracer%d" % i
		tracer.mesh = box
		tracer.material_override = material
		tracer.top_level = true
		tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tracer.visible = false
		add_child(tracer)
		_tracers.append(tracer)
		_tracer_left.append(0.0)


## Sets the glow overlay on every mesh below the gun model (an imported scene or an override material alike).
func _set_overlay(node: Node, material: Material) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = material
	for child: Node in node.get_children():
		_set_overlay(child, material)
