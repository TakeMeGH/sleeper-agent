class_name BuyDoor
extends BuyStation
## A door the player buys to open a new area (story 029; story 066 split its look from its logic). This class is the buy
## and the opening: closed, a collider of gate_size blocks the player, enemies and shots and the door shows its price;
## bought, it opens over open_seconds with dust and debris, a heavy positional sound, a camera shake for a player nearby
## and a sting, and the collider goes at data.passable_after. The state lives in the run (RunState, keyed by level id +
## door id), so the door stays open when its level comes back and closes again on a restart.
## The look is a set of hooks (_build_look, _show_closed, _show_unlocked, _show_opening, _show_open). Their bodies here
## are story 029's look: a barred gate with a pulsing marker lamp that rises out of the opening, built by its DoorArea
## (which sets gate_size and door_data before adding it). BuyGate (story 066) overrides them to drive an artist's model.
## Local origin: bottom centre of the opening; the buyer stands on local +Z.
## Story 052 (D5): online a door is shared. One player pays (the host checks the buy); the host opens it on every machine
## (show_teammate_buy: animated, the same sound, marked in that machine's RunState) and refuses a second buy while it is
## not closed (check_shared). A machine that loads the level late restores it with no feel (restore_from_host).

## Emitted when the door opens (animated = false when restored from the run). Listeners rebake the navigation
## and add the area's spawn points.
signal opened(door: BuyDoor, animated: bool)
## Emitted once the gate collider is gone after a buy (player, enemies and shots pass). Listeners rebake the
## navigation and add the area's spawn points now, because the bake reads the colliders.
signal passable(door: BuyDoor)

enum State { CLOSED, OPENING, OPEN }

@export var door_data: BuyDoorData
## Id inside its level (the key in RunState is level id + door id).
@export var door_id: StringName = &"door_a"
## Width, height and thickness of the gate opening in metres.
@export var gate_size: Vector3 = Vector3(2.0, 2.4, 0.2)

var _state: State = State.CLOSED
var _run_state: RunState
var _level_id: StringName = &""
var _shape: CollisionShape3D
var _gate: Node3D
var _lamp: OmniLight3D
var _lamp_mesh: MeshInstance3D
var _lamp_material: StandardMaterial3D
var _age: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	collision_layer = LAYER_WORLD | LAYER_INTERACT
	data = door_data
	var box: BoxShape3D = BoxShape3D.new()
	box.size = gate_size
	_shape = CollisionShape3D.new()
	_shape.shape = box
	_shape.position = Vector3(0.0, gate_size.y * 0.5, 0.0)
	add_child(_shape)
	_build_look()


func _process(delta: float) -> void:
	if door_data == null:
		return
	if _state == State.CLOSED:
		_show_closed(delta)
	elif _state == State.OPENING:
		_age += delta
		var t: float = clampf(_age / maxf(door_data.open_seconds, 0.01), 0.0, 1.0)
		var rattle: float = sin(_age * door_data.rattle_frequency * TAU) * door_data.rattle_amplitude * (1.0 - t)
		_show_opening(t * t * (3.0 - 2.0 * t), rattle)
		if _shape != null and t >= door_data.passable_after:
			_make_passable(true)
			passable.emit(self)
		if t >= 1.0:
			_state = State.OPEN
			_show_open()
			set_process(false)


## Ties the door to the run so its state is kept and restored. Call before the first buy.
func bind_run(run_state: RunState, level_id: StringName) -> void:
	_run_state = run_state
	_level_id = level_id


## Key of this door in the run: "<level id>/<door id>".
func get_key() -> String:
	return "%s/%s" % [_level_id, door_id]


## True while closed.
func is_closed() -> bool:
	return _state == State.CLOSED


## True once bought (the gate may still be rising).
func is_open() -> bool:
	return _state != State.CLOSED


func get_state() -> State:
	return _state


## Opens the door at once with no feel (a level coming back with the door already bought) and emits opened.
func restore_open() -> void:
	if _state != State.CLOSED:
		return
	_state = State.OPEN
	_show_open()
	_make_passable(false)
	_show_unlocked()
	set_process(false)
	opened.emit(self, false)


func _check_goods(_context: BuyContext) -> Refusal:
	return Refusal.NONE if _state == State.CLOSED else Refusal.UNAVAILABLE


func _deliver(_context: BuyContext) -> void:
	_state = State.OPENING
	_age = 0.0
	_show_unlocked()
	if _run_state != null:
		_run_state.mark_door_open(_level_id, door_id)
	_emit_debris()
	opened.emit(self, true)


func _on_bought(context: BuyContext) -> void:
	super._on_bought(context)
	_shake_player()


## Story 052: online, the host checks every door buy.
func is_host_checked() -> bool:
	return true


## Story 052: one door for every player.
func is_shared() -> bool:
	return true


## Story 052, host: a door that is no longer closed cannot be bought again (the second of two buyers at once).
func check_shared(_peer_id: int) -> Refusal:
	return _check_goods(null)


## Story 052: a teammate bought the door: it opens here as for the buyer (rising, debris, sound, shake, RunState).
func _on_teammate_bought(_peer_id: int) -> void:
	if _state != State.CLOSED:
		return
	_deliver(null)
	_on_bought(null)


## Story 052, host: a late machine must open this door.
func needs_catch_up() -> bool:
	return is_open()


## Story 052, client: the door was bought before this machine loaded the level: open at once, kept in the run.
func restore_from_host() -> void:
	if _run_state != null:
		_run_state.mark_door_open(_level_id, door_id)
	restore_open()


## The door stops blocking: its collider goes (animated = false when restored from the run). BuyGate adds to it.
func _make_passable(_animated: bool) -> void:
	if _shape != null:
		remove_child(_shape)
		_shape.queue_free()
		_shape = null
	collision_layer = 0


## Look hook, once in _ready: builds the look (here the bars and the marker lamp).
func _build_look() -> void:
	_build_gate()
	_build_lamp()


## Look hook, every frame while closed (here the marker lamp pulses).
func _show_closed(delta: float) -> void:
	_pulse += delta * door_data.marker_pulse_hz * TAU
	var k: float = lerpf(door_data.marker_pulse_min, 1.0, 0.5 + 0.5 * sin(_pulse))
	_lamp.light_energy = door_data.marker_energy * k
	_lamp_material.emission_energy_multiplier = 2.0 * k


## Look hook, at the buy and on a restore: the closed marker changes (here the marker lamp goes off).
func _show_unlocked() -> void:
	_lamp.visible = false
	_lamp_mesh.visible = false


## Look hook, every frame of the opening: eased is 0..1 (smoothstep of the opening's time), rattle the sideways
## shake in metres (it dies out as the opening ends). Here the bars rise by their height.
func _show_opening(eased: float, rattle: float) -> void:
	_gate.position = Vector3(rattle, gate_size.y * eased, 0.0)


## Look hook, once the opening ends or on a restore (here the risen bars are hidden).
func _show_open() -> void:
	_gate.visible = false


func _shake_player() -> void:
	if door_data == null or door_data.shake == null:
		return
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var distance: float = player.global_position.distance_to(global_position)
	var span: float = maxf(door_data.shake_max_distance - door_data.shake_full_distance, 0.01)
	var strength: float = clampf(1.0 - (distance - door_data.shake_full_distance) / span, 0.0, 1.0)
	var feel: GunFeel = player.find_child("GunFeel", true, false) as GunFeel
	if feel != null:
		feel.add_external_shake(door_data.shake, strength)


func _make_material(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = metal
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return material


func _add_box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = center
	parent.add_child(instance)
	return instance


func _build_gate() -> void:
	_gate = Node3D.new()
	_gate.name = "Gate"
	add_child(_gate)
	if door_data == null:
		return
	var metal: StandardMaterial3D = _make_material(door_data.bar_color, 0.55, 0.6)
	var width: float = gate_size.x
	var height: float = gate_size.y
	for i: int in door_data.bar_count:
		var x: float = lerpf(-width * 0.5 + door_data.bar_thickness, width * 0.5 - door_data.bar_thickness,
				float(i) / maxf(float(door_data.bar_count - 1), 1.0))
		_add_box(_gate, Vector3(x, height * 0.5, 0.0), Vector3(door_data.bar_thickness, height, door_data.bar_thickness), metal)
	for i: int in door_data.rail_count:
		var y: float = lerpf(door_data.rail_thickness, height - door_data.rail_thickness,
				float(i) / maxf(float(door_data.rail_count - 1), 1.0))
		_add_box(_gate, Vector3(0.0, y, 0.0), Vector3(width, door_data.rail_thickness, door_data.rail_thickness * 1.3), metal)
	_add_box(_gate, Vector3(0.0, height * 0.5, door_data.rail_thickness), door_data.lock_size,
			_make_material(door_data.lock_color, 0.4, 0.8))


func _build_lamp() -> void:
	if door_data == null:
		return
	_lamp_material = _make_material(door_data.marker_color, 0.5, 0.0)
	_lamp_material.emission_enabled = true
	_lamp_material.emission = door_data.marker_color
	var lamp_position: Vector3 = Vector3(0.0, gate_size.y + door_data.marker_size.y * 2.0,
			door_data.marker_size.z * 0.5 + gate_size.z * 0.5)
	_lamp_mesh = _add_box(self, lamp_position, door_data.marker_size, _lamp_material)
	_lamp_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp = OmniLight3D.new()
	_lamp.light_color = door_data.marker_color
	_lamp.light_energy = door_data.marker_energy
	_lamp.omni_range = door_data.marker_range
	_lamp.shadow_enabled = false
	_lamp.position = lamp_position + Vector3(0.0, -0.1, 0.3)
	add_child(_lamp)


func _emit_debris() -> void:
	if door_data == null:
		return
	for dust: bool in [false, true]:
		var particles: CPUParticles3D = CPUParticles3D.new()
		particles.position = Vector3(0.0, gate_size.y * 0.9, 0.0)
		particles.one_shot = true
		particles.explosiveness = 0.9
		particles.emitting = false
		var material: StandardMaterial3D = StandardMaterial3D.new()
		var mesh: Mesh
		if dust:
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = door_data.dust_size * 0.5
			sphere.height = door_data.dust_size
			sphere.radial_segments = 8
			sphere.rings = 4
			mesh = sphere
			particles.amount = door_data.dust_count
			particles.lifetime = door_data.dust_seconds
			particles.initial_velocity_min = 0.2
			particles.initial_velocity_max = 0.8
			particles.gravity = Vector3(0.0, 0.15, 0.0)
			particles.scale_amount_min = 0.7
			particles.scale_amount_max = 1.6
			material.albedo_color = door_data.dust_color
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.vertex_color_use_as_albedo = true
			var fade: Gradient = Gradient.new()
			fade.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
			fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
			particles.color_ramp = fade
		else:
			var chunk: BoxMesh = BoxMesh.new()
			chunk.size = Vector3.ONE * door_data.debris_size
			mesh = chunk
			particles.amount = door_data.debris_count
			particles.lifetime = door_data.debris_seconds
			particles.initial_velocity_min = door_data.debris_speed * 0.4
			particles.initial_velocity_max = door_data.debris_speed
			particles.gravity = Vector3(0.0, -9.8, 0.0)
			particles.scale_amount_min = 0.5
			particles.scale_amount_max = 1.3
			material.albedo_color = door_data.debris_color
		mesh.material = material
		particles.mesh = mesh
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = Vector3(gate_size.x * 0.4, 0.1, 0.1)
		particles.direction = Vector3(0.0, 0.4, 1.0)
		particles.spread = 70.0
		add_child(particles)
		particles.restart()
		particles.finished.connect(particles.queue_free)
