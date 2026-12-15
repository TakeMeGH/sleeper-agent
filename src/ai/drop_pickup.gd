class_name DropPickup
extends Node3D
## A floating pickup left by a dead enemy. Collected when the player comes within pickup_radius:
## ammo goes to WeaponHolder.add_general_ammo (a share of max spare to every carried non-pistol gun), coffee/cigarettes to SubstanceInventory.add_substance.
##
## Port of Unity AmmoDrops / DoseDrops: the pickup rests hover_height above the floor found by a ray under the
## drop position, bobs (sin(age * bob_speed) * bob_height), spins about the vertical axis, and blinks for its
## last blink_time seconds. Ammo is the drop_ammo model tinted per gun; coffee and cigarette are their own
## models with an additive glow quad facing the camera. Every look value comes from DropData.
## Node layout: DropPickup (resting point) > Visual (bob) > Spin (turn) > model; Visual > Glow.
## Story 037: inside a slow-motion zone its bob, spin, blink and lifetime run at the zone's time (TimeZones, asked once
## per physics frame); collecting it is never slowed (the player is).
## Story 051 (online, PickupSync): the host decides who takes it. A host pickup is net_decided (PickupSync tests every
## player and calls collect, or offers it to a teammate); a client's copy (spawn_copy) only shows. Solo is unchanged.

signal collected(kind: StringName)
## Emitted when a Max Ammo is collected: filled maps slot (int) to the rounds added there (int).
signal max_ammo_collected(filled: Dictionary)
## Emitted when a pickup lies out its lifetime and is about to be freed (not when collected or evicted).
signal expired(kind: StringName)

const GROUP_AMMO: StringName = &"drop_ammo"
const GROUP_DOSE: StringName = &"drop_dose"
## Story 034: group of Max Ammo power-ups on the ground.
const GROUP_MAX_AMMO: StringName = &"drop_max_ammo"

## Story 037: the zone authority (found by group).
var _time_zones: TimeZones
var kind: StringName = &"ammo"
var _data: DropData
var _age: float = 0.0
var _visual: Node3D
var _spin: Node3D
var _model: Node3D
var _glow: MeshInstance3D
var _player: Node3D
## Max Ammo extras: the light, the pillar (both blink with the case) and the vanishing puff's origin.
var _max_light: OmniLight3D
var _max_pillar: MeshInstance3D
## Story 051 (online): the stream id of this pickup (PickupSync; 0 in solo).
var net_id: int = 0
## Story 051 (online): PickupSync decides who takes this pickup; it never collects by itself. False in solo.
var net_decided: bool = false
## Story 051: a client's copy of a host pickup (spawn_copy). It goes on the host's REMOVE, or by itself net_expiry_grace
## seconds after its lifetime should that never come.
var net_copy: bool = false
## Story 051: seconds (the pickup's own time) a client's copy outlives its lifetime waiting for the host's REMOVE.
var net_expiry_grace: float = 0.0
## Story 051 (host): true while PickupSync has offered it to a teammate; it neither expires nor falls to the cap until
## the answer. False in solo.
var expiry_held: bool = false


## Creates a pickup of the given kind over world_position under parent: snapped to the floor below (or
## world_position itself when the probe finds none), raised by hover_height. Enforces the pickup cap.
static func spawn(parent: Node, pickup_kind: StringName, world_position: Vector3, drop_data: DropData) -> DropPickup:
	var pickup: DropPickup = DropPickup.new()
	pickup.kind = pickup_kind
	pickup._data = drop_data
	parent.add_child(pickup)
	pickup.global_position = pickup._snap_to_floor(world_position) + Vector3(0.0, drop_data.hover_height, 0.0)
	pickup._enforce_cap()
	return pickup


## Story 051 (a client, PickupSync): a copy of the host's pickup [param id] at the host's resting point (no floor probe:
## the host already snapped it; no cap: the host's REMOVE takes an evicted one), [param age] seconds old so its bob,
## spin and blink match the host's. It never collects (net_decided) and outlives its lifetime by [param expiry_grace]
## seconds waiting for the host's REMOVE.
static func spawn_copy(parent: Node, pickup_kind: StringName, rest_position: Vector3, drop_data: DropData, id: int,
		age: float, expiry_grace: float) -> DropPickup:
	var pickup: DropPickup = DropPickup.new()
	pickup.kind = pickup_kind
	pickup._data = drop_data
	pickup.net_id = id
	pickup.net_decided = true
	pickup.net_copy = true
	pickup.net_expiry_grace = maxf(expiry_grace, 0.0)
	pickup._age = maxf(age, 0.0)
	parent.add_child(pickup)
	pickup.global_position = rest_position
	return pickup


## True for an ammo kind (the general &"ammo", or the legacy smg/shotgun kinds).
static func kind_is_ammo(pickup_kind: StringName) -> bool:
	return pickup_kind == &"ammo" or pickup_kind == &"smg" or pickup_kind == &"shotgun"


## True for the Max Ammo power-up kind (story 034).
static func kind_is_max_ammo(pickup_kind: StringName) -> bool:
	return pickup_kind == &"max_ammo"


## True for ammo pickups (the general &"ammo", or the legacy smg/shotgun kinds).
func is_ammo() -> bool:
	return kind == &"ammo" or kind == &"smg" or kind == &"shotgun"


## True for the Max Ammo power-up (story 034).
func is_max_ammo() -> bool:
	return kind == &"max_ammo"


## Seconds left before the pickup vanishes.
func get_time_left() -> float:
	return maxf(_data.get_lifetime(kind) - _age, 0.0)


## Returns the age in seconds.
func get_age() -> float:
	return _age


## True while the pickup is in its blinking seconds (the last blink_time).
func is_blinking() -> bool:
	return _data.get_blink_time(kind) > 0.0 and get_time_left() <= _data.get_blink_time(kind)


## The resting point (hover_height above the floor), without the bob.
func get_rest_position() -> Vector3:
	return global_position


## The look and reach values this pickup uses.
func get_drop_data() -> DropData:
	return _data


func _ready() -> void:
	add_to_group(GROUP_MAX_AMMO if is_max_ammo() else (GROUP_AMMO if is_ammo() else GROUP_DOSE))
	_build_visual()
	_present()


func _physics_process(delta: float) -> void:
	if _time_zones == null or not is_instance_valid(_time_zones):
		_time_zones = TimeZones.find_for(self)
	_age += delta * (1.0 if _time_zones == null else _time_zones.time_scale_at(global_position))
	if _age >= _data.get_lifetime(kind) + (net_expiry_grace if net_copy else 0.0) and not expiry_held:
		set_physics_process(false)
		if is_max_ammo():
			_vanish_effects()
		expired.emit(kind)
		queue_free()
		return
	if net_decided:
		# Story 051: online, PickupSync decides who takes it (host) or this copy only shows (client).
		_present()
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
	# Unity: nothing is collected once the run has ended.
	var run_over: bool = _player != null and _player.get("heart_rate") != null \
			and (_player.get("heart_rate") as HeartRate).has_ended()
	if _player != null and not run_over:
		var offset: Vector3 = _player.global_position - global_position
		if Vector2(offset.x, offset.z).length() <= _data.pickup_radius \
				and absf(offset.y) <= _data.pickup_height_tolerance and collect(_player):
			return
	_present()


## Gives the pickup to the player. Returns false (pickup stays) when nothing could be added, for example full inventory.
func collect(player: Node) -> bool:
	var result: Dictionary = add_kind_to(player, kind, _data)
	var added: int = int(result["added"])
	var filled: Dictionary = result["filled"] as Dictionary
	if added <= 0:
		return false
	_play_pickup_sound()
	collected.emit(kind)
	if is_max_ammo():
		_show_max_ammo_banner()
		max_ammo_collected.emit(filled)
	set_physics_process(false)
	remove_from_group(GROUP_MAX_AMMO)
	remove_from_group(GROUP_AMMO)
	remove_from_group(GROUP_DOSE)
	queue_free()
	return true


## Adds one pickup of [param pickup_kind] to [param player]'s own kit, as collecting it does (story 051: also a client's
## own player, told by the host): Max Ammo fills every carried non-pistol gun, ammo adds the general share (or the
## legacy smg/shotgun rounds), a dose adds dose_amount within the inventory's limit. Returns {added: int (rounds or
## doses added; 0 = nothing fit), filled: Dictionary (Max Ammo: slot -> rounds added)}. No sound, no banner.
static func add_kind_to(player: Node, pickup_kind: StringName, drop_data: DropData) -> Dictionary:
	var added: int = 0
	var filled: Dictionary = {}
	if player == null or drop_data == null:
		return {"added": added, "filled": filled}
	if kind_is_max_ammo(pickup_kind):
		var max_holder: WeaponHolder = player.get("weapon_holder") as WeaponHolder
		if max_holder != null:
			filled = max_holder.fill_all_spare()
			for slot_amount: Variant in filled.values():
				added += slot_amount as int
	elif kind_is_ammo(pickup_kind):
		var holder: WeaponHolder = player.get("weapon_holder") as WeaponHolder
		if holder != null:
			if pickup_kind == &"ammo":
				added = holder.add_general_ammo()
			else:
				added = holder.add_spare_ammo(pickup_kind,
						drop_data.smg_rounds if pickup_kind == &"smg" else drop_data.shotgun_rounds)
	else:
		var inventory: SubstanceInventory = player.get_node_or_null("SubstanceInventory") as SubstanceInventory
		if inventory != null:
			added = inventory.add_substance(pickup_kind, drop_data.dose_amount)
	return {"added": added, "filled": filled}


## Story 051 (PickupSync): takes this pickup off the ground without collecting it: out of its groups, no more frames,
## freed. With [param vanish] a Max Ammo plays its expiry fizzle and puff where it was (the host's expiry, drawn here).
func remove_from_ground(vanish: bool) -> void:
	set_physics_process(false)
	if vanish and is_max_ammo() and _visual != null:
		_vanish_effects()
	remove_from_group(GROUP_MAX_AMMO)
	remove_from_group(GROUP_AMMO)
	remove_from_group(GROUP_DOSE)
	queue_free()


## Story 051: plays this pickup's pickup sound at its resting point in 3D (a teammate took it, so it is not this
## player's own sound); [param unit_size] and [param max_distance] as AudioStreamPlayer3D's.
func play_pickup_sound_at_rest(unit_size: float, max_distance: float) -> void:
	var stream: AudioStream = _data.get_pickup_sound(kind)
	var host: Node = get_parent()
	if stream == null or host == null:
		return
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.name = "PickupSound"
	voice.stream = stream
	voice.bus = _data.pickup_sound_bus
	voice.volume_db = linear_to_db(maxf(_data.get_pickup_volume(kind), 0.0001))
	voice.unit_size = unit_size
	voice.max_distance = max_distance
	host.add_child(voice)
	voice.global_position = global_position
	voice.finished.connect(voice.queue_free)
	voice.play()


# The per-frame look (Unity DoseDrops.Present / AmmoDrops.Present): bob, spin, blink.
func _present() -> void:
	var bob_speed: float = _data.max_ammo_bob_speed if is_max_ammo() else _data.bob_speed
	var bob_height: float = _data.max_ammo_bob_height if is_max_ammo() else _data.bob_height
	var spin_degrees: float = _data.max_ammo_spin_degrees if is_max_ammo() else _data.spin_speed_degrees
	_visual.position.y = sin(_age * bob_speed) * bob_height
	# Unity's positive Y turn is clockwise seen from above; Godot's positive rotation.y is counter-clockwise.
	_spin.rotation.y = -deg_to_rad(_age * spin_degrees)
	var visible_now: bool = true
	if is_blinking():
		var into_blink: float = _data.get_blink_time(kind) - get_time_left()
		visible_now = floori(_data.get_blink_cycles(kind, into_blink) * 2.0) % 2 == 0
	if is_ammo() or is_max_ammo() or _data.dose_blink_hides_model:
		_spin.visible = visible_now
	if _glow != null:
		_glow.visible = visible_now
	if _max_light != null:
		_max_light.visible = visible_now
	if _max_pillar != null:
		_max_pillar.visible = visible_now


func _snap_to_floor(position_over_floor: Vector3) -> Vector3:
	var world: World3D = get_world_3d()
	if world == null:
		return position_over_floor
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			position_over_floor + Vector3.UP * _data.floor_probe_up,
			position_over_floor + Vector3.DOWN * _data.floor_probe_down, _data.floor_collision_mask)
	query.collide_with_areas = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return position_over_floor
	return hit[&"position"] as Vector3


func _play_pickup_sound() -> void:
	play_pickup_sound_on(get_parent(), kind, _data)


## The flat (non-spatial) pickup sound of [param pickup_kind] under [param host], as collecting plays it (for Max Ammo
## the sting). Story 051: also the taker's machine, and every machine for a Max Ammo.
static func play_pickup_sound_on(host: Node, pickup_kind: StringName, drop_data: DropData) -> void:
	if host == null or drop_data == null:
		return
	var stream: AudioStream = drop_data.get_pickup_sound(pickup_kind)
	if stream == null:
		return
	var voice: AudioStreamPlayer = AudioStreamPlayer.new()
	voice.name = "PickupSound"
	voice.stream = stream
	voice.bus = drop_data.pickup_sound_bus
	voice.volume_db = linear_to_db(maxf(drop_data.get_pickup_volume(pickup_kind), 0.0001))
	host.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _enforce_cap() -> void:
	if is_max_ammo():
		return
	var group: StringName = GROUP_AMMO if is_ammo() else GROUP_DOSE
	var cap: int = _data.ammo_cap if is_ammo() else _data.dose_cap
	var members: Array[Node] = get_tree().get_nodes_in_group(group)
	while members.size() > cap:
		var oldest: DropPickup = null
		for m: Node in members:
			var p: DropPickup = m as DropPickup
			if p != null and not p.expiry_held and (oldest == null or p._age > oldest._age):
				oldest = p
		if oldest == null:
			break
		members.erase(oldest)
		oldest.remove_from_group(group)
		oldest.queue_free()


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_spin = Node3D.new()
	_spin.name = "Spin"
	_visual.add_child(_spin)
	if is_max_ammo() and _data.max_ammo_model == null:
		_build_max_ammo_case()
		return
	var scene: PackedScene = _data.get_model(kind)
	if scene != null:
		var model: Node = scene.instantiate()
		if model is Node3D:
			_model = model as Node3D
			_model.rotation_degrees = _data.fbx_rotation_degrees
			_model.scale = _data.max_ammo_model_scale if is_max_ammo() else (_data.ammo_model_scale if is_ammo() else _data.dose_model_scale)
		_spin.add_child(model)
		_apply_material(model, _material())
	if not is_ammo() and not is_max_ammo() and _data.glow_size > 0.0:
		_glow = MeshInstance3D.new()
		_glow.name = "Glow"
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2.ONE * _data.glow_size
		_glow.mesh = quad
		_glow.material_override = _glow_material()
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glow.position.y = _data.get_glow_height(kind)
		_visual.add_child(_glow)


# The model material: shared for the doses, a tinted copy per gun for ammo (Unity AmmoDrops _BaseColor tint).
func _material() -> Material:
	if _data.model_material == null:
		return null
	if not is_ammo() and not is_max_ammo():
		return _data.model_material
	var key: String = "tint:%s" % kind
	if not _data.runtime_materials.has(key):
		var tinted: Material = _data.model_material.duplicate()
		if tinted is BaseMaterial3D:
			(tinted as BaseMaterial3D).albedo_color = _data.get_color(kind)
		_data.runtime_materials[key] = tinted
	return _data.runtime_materials[key] as Material


# Additive, unlit, camera-facing, two-sided, no depth write (Unity Particles Unlit, Blend Additive, Cull Off).
func _glow_material() -> Material:
	var key: String = "glow:%s" % kind
	if not _data.runtime_materials.has(key):
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = _data.glow_texture
		m.albedo_color = _data.get_glow_color(kind)
		_data.runtime_materials[key] = m
	return _data.runtime_materials[key] as Material


func _apply_material(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if material != null:
			mesh_instance.material_override = material
		if not _data.cast_shadows:
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_apply_material(child, material)


# Story 034: the case from primitives (body, lid band, emissive stripe, MAX marks front and back), then the light,
# the pillar and the hum. Nothing like the dose drops: bigger, cyan, lit from inside, with a column of light.
func _build_max_ammo_case() -> void:
	var size: Vector3 = _data.max_ammo_case_size
	var body: MeshInstance3D = _box(size - Vector3(0.0, _data.max_ammo_lid_height, 0.0), _data.max_ammo_case_body_color, 0.0)
	body.position.y = -_data.max_ammo_lid_height * 0.5
	_spin.add_child(body)
	var lid: MeshInstance3D = _box(Vector3(size.x + _data.max_ammo_lid_overhang * 2.0, _data.max_ammo_lid_height,
			size.z + _data.max_ammo_lid_overhang * 2.0), _data.max_ammo_lid_color, 0.8)
	lid.position.y = size.y * 0.5 - _data.max_ammo_lid_height * 0.5
	_spin.add_child(lid)
	var stripe: MeshInstance3D = _box(Vector3(size.x + 0.01, _data.max_ammo_stripe_height, size.z + 0.01),
			_data.max_ammo_color, _data.max_ammo_stripe_energy)
	stripe.position.y = -_data.max_ammo_lid_height * 0.5 - size.y * 0.15
	_spin.add_child(stripe)
	for side: float in [1.0, -1.0]:
		var mark: Label3D = Label3D.new()
		mark.text = _data.max_ammo_mark_text
		mark.font_size = _data.max_ammo_mark_font_size
		mark.pixel_size = _data.max_ammo_mark_pixel_size
		mark.modulate = _data.max_ammo_color
		mark.shaded = false
		mark.no_depth_test = false
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.position = Vector3(0.0, -_data.max_ammo_lid_height * 0.5 + size.y * 0.1, side * (size.z * 0.5 + _data.max_ammo_mark_offset))
		mark.rotation.y = 0.0 if side > 0.0 else PI
		_spin.add_child(mark)
	_max_light = OmniLight3D.new()
	_max_light.name = "Light"
	_max_light.light_color = _data.max_ammo_light_color
	_max_light.light_energy = _data.max_ammo_light_energy
	_max_light.omni_range = _data.max_ammo_light_range
	_max_light.omni_attenuation = _data.max_ammo_light_attenuation
	_max_light.shadow_enabled = false
	_max_light.position.y = _data.max_ammo_light_height
	add_child(_max_light)
	_max_pillar = MeshInstance3D.new()
	_max_pillar.name = "Pillar"
	var column: CylinderMesh = CylinderMesh.new()
	column.top_radius = _data.max_ammo_pillar_radius
	column.bottom_radius = _data.max_ammo_pillar_radius
	column.height = _data.max_ammo_pillar_height
	column.radial_segments = _data.max_ammo_pillar_segments
	column.rings = 1
	_max_pillar.mesh = column
	var column_material: StandardMaterial3D = StandardMaterial3D.new()
	column_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	column_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	column_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	column_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	column_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	column_material.albedo_color = Color(_data.max_ammo_pillar_color, _data.max_ammo_pillar_alpha)
	_max_pillar.material_override = column_material
	_max_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_max_pillar.position.y = _data.max_ammo_pillar_height * 0.5
	add_child(_max_pillar)
	if _data.max_ammo_hum != null:
		var hum: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		hum.name = "Hum"
		hum.stream = _data.max_ammo_hum
		hum.bus = _data.pickup_sound_bus
		hum.volume_db = linear_to_db(maxf(_data.max_ammo_hum_volume, 0.0001))
		hum.unit_size = _data.max_ammo_hum_unit_size
		hum.max_distance = _data.max_ammo_hum_max_distance
		add_child(hum)
		hum.play()


func _box(size: Vector3, color: Color, emission_energy: float) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	if emission_energy > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission_energy
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


# The big centred "MAX AMMO" banner: its own CanvasLayer under the pickup's parent, punching in then fading out.
func _show_max_ammo_banner() -> void:
	show_max_ammo_banner_on(get_parent(), _data)


## The big centred "MAX AMMO" banner as its own CanvasLayer under [param host], punching in then fading out. Story 051
## (D5): every machine shows it when anyone takes a Max Ammo.
static func show_max_ammo_banner_on(host: Node, drop_data: DropData) -> void:
	if host == null or drop_data == null or not host.is_inside_tree():
		return
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "MaxAmmoBanner"
	layer.layer = drop_data.max_ammo_banner_layer
	var label: Label = Label.new()
	label.text = drop_data.max_ammo_banner_text
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport_size: Vector2 = host.get_viewport().get_visible_rect().size
	label.add_theme_font_size_override(&"font_size", roundi(viewport_size.y * drop_data.max_ammo_banner_size_ratio))
	label.add_theme_color_override(&"font_color", drop_data.max_ammo_banner_color)
	label.add_theme_color_override(&"font_outline_color", drop_data.max_ammo_banner_outline_color)
	label.add_theme_constant_override(&"outline_size", drop_data.max_ammo_banner_outline)
	label.pivot_offset = viewport_size * 0.5
	label.scale = Vector2.ONE * drop_data.max_ammo_banner_punch_scale
	layer.add_child(label)
	host.add_child(layer)
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, drop_data.max_ammo_banner_punch_seconds)
	tween.tween_interval(maxf(drop_data.max_ammo_banner_seconds - drop_data.max_ammo_banner_punch_seconds, 0.0))
	tween.tween_property(label, "modulate:a", 0.0, drop_data.max_ammo_banner_fade_seconds)
	tween.tween_callback(layer.queue_free)


# Expiry: a fizzle sound and a puff of sparks where the case was (both outlive the pickup, which frees itself).
func _vanish_effects() -> void:
	var host: Node = get_parent()
	if host == null:
		return
	if _data.max_ammo_fizzle != null:
		var fizzle: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		fizzle.stream = _data.max_ammo_fizzle
		fizzle.bus = _data.pickup_sound_bus
		fizzle.volume_db = linear_to_db(maxf(_data.max_ammo_fizzle_volume, 0.0001))
		fizzle.unit_size = _data.max_ammo_hum_unit_size
		fizzle.max_distance = _data.max_ammo_hum_max_distance
		host.add_child(fizzle)
		fizzle.global_position = _visual.global_position
		fizzle.finished.connect(fizzle.queue_free)
		fizzle.play()
	var puff: CPUParticles3D = CPUParticles3D.new()
	puff.name = "MaxAmmoPuff"
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.amount = _data.max_ammo_puff_count
	puff.lifetime = _data.max_ammo_puff_seconds
	puff.direction = Vector3.UP
	puff.spread = _data.max_ammo_puff_spread
	puff.initial_velocity_min = _data.max_ammo_puff_speed * 0.4
	puff.initial_velocity_max = _data.max_ammo_puff_speed
	puff.gravity = Vector3.ZERO
	puff.damping_min = _data.max_ammo_puff_damping_min
	puff.damping_max = _data.max_ammo_puff_damping_max
	puff.scale_amount_min = _data.max_ammo_puff_scale_min
	puff.scale_amount_max = _data.max_ammo_puff_scale_max
	var grow: Curve = Curve.new()
	grow.add_point(Vector2(0.0, _data.max_ammo_puff_start_scale))
	grow.add_point(Vector2(_data.max_ammo_puff_grow_fraction, 1.0))
	grow.add_point(Vector2(1.0, _data.max_ammo_puff_end_scale))
	puff.scale_amount_curve = grow
	puff.color = _data.max_ammo_puff_color
	var spark: SphereMesh = SphereMesh.new()
	spark.radius = _data.max_ammo_puff_size
	spark.height = _data.max_ammo_puff_size * 2.0
	spark.radial_segments = 8
	spark.rings = 4
	var spark_material: StandardMaterial3D = StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_material.vertex_color_use_as_albedo = true
	spark.material = spark_material
	puff.mesh = spark
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	puff.color_ramp = fade
	puff.emitting = true
	host.add_child(puff)
	puff.global_position = _visual.global_position
	puff.finished.connect(puff.queue_free)
