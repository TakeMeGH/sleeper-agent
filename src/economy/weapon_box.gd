class_name WeaponBox
extends BuyStation
## The weapon box (story 027): pay, a roll cycles guns above the box, lands on a weighted pick and offers it.
## States: IDLE -> ROLLING -> OFFERING -> CLOSING -> IDLE. Hold interact again during the offer to take the gun.
## Runs on world time (_process delta is already scaled by Engine.time_scale; the box never writes it).

enum State { IDLE, ROLLING, OFFERING, CLOSING }

## Emitted when the roll lands on an entry.
signal landed(entry: WeaponBoxEntry)
## Emitted when the offered gun was taken.
signal gun_taken(entry: WeaponBoxEntry)
## Emitted when the offer ran out untaken.
signal offer_expired(entry: WeaponBoxEntry)

@export var box_data: WeaponBoxData
@export var lid: Node3D
@export var light: OmniLight3D
## Shows the cycling / landed gun name (placeholder; real models are a resume item).
@export var cycle_label: Label3D
@export var cycle_slot: Node3D
## Optional fixed seed; 0 seeds fresh.
@export var fixed_seed: int = 0

var _state: State = State.IDLE
var _pool: WeaponBoxPool
var _holder: WeaponHolder
var _age: float = 0.0
var _step_timer: float = 0.0
var _cycle_index: int = 0
var _landed: WeaponBoxEntry
var _rng: RandomNumberGenerator
var _idle_voice: AudioStreamPlayer3D
## gun_id -> pooled model instance under cycle_slot (one per pool gun, made once).
var _models: Dictionary = {}
var _fly_from: Vector3
var _fly_to: Vector3
var _flying: bool = false
var _slot_rest: Vector3
var _jingle_voice: AudioStreamPlayer3D


func _ready() -> void:
	collision_layer = LAYER_WORLD | LAYER_INTERACT
	if box_data != null:
		data = box_data
	_rng = RandomNumberGenerator.new()
	if fixed_seed != 0:
		_rng.seed = fixed_seed
	else:
		_rng.randomize()
	if box_data != null:
		_pool = WeaponBoxPool.new(box_data.pool, _rng)
	if cycle_slot != null:
		_slot_rest = cycle_slot.position
	_build_models()
	_build_jingle_voice()
	_apply_idle()
	_start_idle_loop()
	set_process(false)


## Swaps the random source (tests and probes).
func set_rng(rng: RandomNumberGenerator) -> void:
	_rng = rng
	_pool = WeaponBoxPool.new(box_data.pool, _rng)


## Current state.
func get_state() -> State:
	return _state


## The gun the roll landed on while offering, else null.
func get_landed() -> WeaponBoxEntry:
	return _landed


func get_prompt_text() -> String:
	if _state == State.OFFERING and _landed != null:
		return box_data.offer_prompt_format.replace("{gun}", _landed.gun.display_name.to_upper())
	return super.get_prompt_text()


func get_description() -> String:
	if _state == State.OFFERING:
		return box_data.offer_description
	return super.get_description()


## No price line while a gun is on offer: taking it is free.
func shows_price() -> bool:
	return _state != State.OFFERING


## The offered gun is free to take.
func get_price() -> int:
	if _state == State.OFFERING:
		return 0
	return super.get_price()


func get_refusal_text(reason: Refusal) -> String:
	if reason == Refusal.UNAVAILABLE and _state == State.IDLE and box_data != null:
		return box_data.refuse_empty_text
	return super.get_refusal_text(reason)


func can_buy(context: BuyContext) -> Refusal:
	if _state == State.OFFERING:
		return Refusal.NONE if context != null and context.holder != null else Refusal.UNAVAILABLE
	return super.can_buy(context)


func buy(context: BuyContext) -> bool:
	if _state != State.OFFERING:
		return super.buy(context)
	if context == null or context.holder == null:
		refuse(Refusal.UNAVAILABLE)
		return false
	var entry: WeaponBoxEntry = _landed
	var cam: Camera3D = get_viewport().get_camera_3d()
	_begin_closing()
	if cycle_slot != null and cam != null and box_data.fly_seconds > 0.0:
		_flying = true
		_fly_from = cycle_slot.global_position
		_fly_to = _fly_from.lerp(cam.global_position, box_data.fly_fraction)
		cycle_slot.visible = true
	context.holder.give_gun(entry.gun)
	gun_taken.emit(entry)
	bought.emit(self)
	return true


func _check_goods(context: BuyContext) -> Refusal:
	if _state != State.IDLE or _pool == null or context == null or context.holder == null:
		return Refusal.UNAVAILABLE
	if _pool.get_eligible(context.holder.get_carried_ids()).is_empty():
		return Refusal.UNAVAILABLE
	return Refusal.NONE


func _deliver(context: BuyContext) -> void:
	if _jingle_voice != null:
		_jingle_voice.pitch_scale = 1.0
		_jingle_voice.play()
	_holder = context.holder
	_state = State.ROLLING
	_age = 0.0
	_step_timer = 0.0
	_landed = null
	if lid != null:
		lid.rotation_degrees.x = box_data.lid_open_degrees
	if light != null:
		light.light_energy = box_data.flash_energy
	if cycle_slot != null:
		_reset_slot()
		cycle_slot.visible = true
		cycle_slot.position.y = box_data.sunk_height
	set_process(true)


func _process(delta: float) -> void:
	var d: WeaponBoxData = box_data
	_age += delta
	match _state:
		State.ROLLING:
			_process_roll(delta, d)
		State.OFFERING:
			_process_offer(d, delta)
		State.CLOSING:
			if _flying and cycle_slot != null:
				var ft: float = clampf(_age / maxf(d.fly_seconds, 0.001), 0.0, 1.0)
				cycle_slot.global_position = _fly_from.lerp(_fly_to, ft * ft)
				if ft >= 1.0:
					_flying = false
					cycle_slot.visible = false
			if lid != null:
				lid.rotation_degrees.x = d.lid_open_degrees * (1.0 - clampf(_age / maxf(d.close_seconds, 0.001), 0.0, 1.0))
			if _age >= maxf(d.close_seconds, d.fly_seconds):
				_apply_idle()
				set_process(false)


func _process_roll(delta: float, d: WeaponBoxData) -> void:
	if _age >= d.roll_seconds:
		_land(d)
		return
	if _jingle_voice != null:
		_jingle_voice.pitch_scale = clampf(Engine.time_scale, 0.1, 4.0)
	if cycle_slot != null:
		cycle_slot.position.y = lerpf(d.sunk_height, d.float_height, clampf(_age / maxf(d.rise_seconds, 0.001), 0.0, 1.0))
	if light != null and _age < d.flash_seconds:
		light.light_energy = lerpf(d.flash_energy, d.roll_light_energy, _age / maxf(d.flash_seconds, 0.001))
	elif light != null:
		light.light_energy = d.roll_light_energy
	var t: float = clampf(_age / maxf(d.roll_seconds, 0.001), 0.0, 1.0)
	var interval: float = lerpf(d.cycle_interval_start, d.cycle_interval_end, pow(t, d.cycle_ease_power))
	_step_timer += delta
	if _step_timer >= interval and not d.pool.is_empty():
		_step_timer = 0.0
		_cycle_index = (_cycle_index + 1) % d.pool.size()
		var e: WeaponBoxEntry = d.pool[_cycle_index]
		if cycle_label != null and e != null and e.gun != null:
			cycle_label.text = e.gun.display_name
			_show_model(e.gun.gun_id)
		if d.tick_clip != null:
			StationFx.play_sound(self, d.tick_clip, d.tick_volume, 0.0, 0.05, d)


func _land(d: WeaponBoxData) -> void:
	var carried: Array[StringName] = []
	if _holder != null:
		carried = _holder.get_carried_ids()
	_landed = _pool.draw(carried)
	if _landed == null:
		_begin_closing()
		return
	_state = State.OFFERING
	_age = 0.0
	_show_model(_landed.gun.gun_id)
	if cycle_label != null:
		cycle_label.text = _landed.gun.display_name
	var r: int = clampi(_landed.rarity, 0, maxi(d.rarity_glow_colors.size() - 1, 0))
	if light != null and not d.rarity_glow_colors.is_empty():
		light.light_color = d.rarity_glow_colors[r]
		light.light_energy = d.landed_light_energy
	if not d.rarity_sting_clips.is_empty():
		var vol: float = 1.0
		if not d.rarity_sting_volumes.is_empty():
			vol = d.rarity_sting_volumes[mini(r, d.rarity_sting_volumes.size() - 1)]
		StationFx.play_sound(self, d.rarity_sting_clips[mini(r, d.rarity_sting_clips.size() - 1)], vol, 0.0, 0.0, d)
	landed.emit(_landed)


func _process_offer(d: WeaponBoxData, delta: float) -> void:
	var remaining: float = d.offer_seconds - _age
	if cycle_slot != null:
		var sink: float = clampf(_age / maxf(d.offer_seconds, 0.001), 0.0, 1.0)
		cycle_slot.position.y = lerpf(d.float_height, d.sunk_height, sink)
		cycle_slot.rotation_degrees.y += d.turn_degrees_per_second * delta
		cycle_slot.visible = remaining > d.blink_seconds or int(_age * d.blink_hz * 2.0) % 2 == 0
	if remaining <= 0.0:
		var lost: WeaponBoxEntry = _landed
		_begin_closing()
		offer_expired.emit(lost)


func _begin_closing() -> void:
	var d: WeaponBoxData = box_data
	_state = State.CLOSING
	_age = 0.0
	_landed = null
	_flying = false
	if d.close_clip != null:
		StationFx.play_sound(self, d.close_clip, d.close_volume, 0.0, 0.03, d)
	if cycle_slot != null:
		cycle_slot.visible = false
	if cycle_label != null:
		cycle_label.text = ""
	set_process(true)


func _apply_idle() -> void:
	_state = State.IDLE
	_landed = null
	_flying = false
	if lid != null:
		lid.rotation_degrees.x = 0.0
	if cycle_slot != null:
		_reset_slot()
		cycle_slot.visible = false
	if cycle_label != null:
		cycle_label.text = ""
	if light != null and box_data != null:
		light.light_color = box_data.idle_light_color
		light.light_energy = box_data.idle_light_energy


## Quiet positional music-box loop so the box can be found by ear.
func _start_idle_loop() -> void:
	if box_data == null or box_data.idle_loop == null:
		return
	_idle_voice = AudioStreamPlayer3D.new()
	_idle_voice.stream = box_data.idle_loop
	_idle_voice.bus = box_data.sound_bus
	_idle_voice.unit_size = box_data.sound_unit_size
	_idle_voice.max_distance = box_data.sound_max_distance
	_idle_voice.volume_db = linear_to_db(maxf(box_data.idle_loop_volume, 0.0001))
	add_child(_idle_voice)
	_idle_voice.play()


## Instances each pool gun's world model once under cycle_slot, hidden: centred on its mesh bounds, longest
## side laid along X and scaled to the entry's world_length.
func _build_models() -> void:
	if box_data == null or cycle_slot == null:
		return
	for e: WeaponBoxEntry in box_data.pool:
		if e == null or e.gun == null or e.world_model == null:
			continue
		var m: Node3D = e.world_model.instantiate() as Node3D
		if e.world_material != null:
			_override_materials(m, e.world_material)
		var bounds: AABB = _mesh_bounds(m, Transform3D.IDENTITY)
		var pivot: Node3D = Node3D.new()
		var size: Vector3 = bounds.size
		var longest: float = maxf(size.x, maxf(size.y, size.z))
		var s: float = e.world_length / maxf(longest, 0.0001)
		m.scale = Vector3.ONE * s
		m.position = -(bounds.position + bounds.size * 0.5) * s
		var lay: Vector3 = Vector3.ZERO
		if size.y >= size.x and size.y >= size.z:
			lay = Vector3(0.0, 0.0, 90.0)
		elif size.z >= size.x and size.z >= size.y:
			lay = Vector3(0.0, 90.0, 0.0)
		pivot.rotation_degrees = lay + e.world_rotation_degrees
		pivot.visible = false
		pivot.add_child(m)
		cycle_slot.add_child(pivot)
		_models[e.gun.gun_id] = pivot


## Bounds of every mesh under node, in the space of the root (xf is the parent's transform to it).
func _mesh_bounds(node: Node3D, xf: Transform3D) -> AABB:
	var local: Transform3D = xf * node.transform
	var out: AABB = AABB()
	var has: bool = false
	if node is MeshInstance3D:
		out = local * (node as MeshInstance3D).get_aabb()
		has = true
	for child: Node in node.get_children():
		if child is Node3D:
			var sub: AABB = _mesh_bounds(child as Node3D, local)
			if sub.size != Vector3.ZERO:
				out = out.merge(sub) if has else sub
				has = true
	return out


## Puts the slot back at its rest place (the take fly moves it).
func _reset_slot() -> void:
	cycle_slot.position = _slot_rest
	cycle_slot.rotation = Vector3.ZERO


## One pooled positional voice for the roll jingle, slowed with the world while rolling.
func _build_jingle_voice() -> void:
	if box_data == null or box_data.jingle_clip == null:
		return
	_jingle_voice = AudioStreamPlayer3D.new()
	_jingle_voice.stream = box_data.jingle_clip
	_jingle_voice.bus = box_data.sound_bus
	_jingle_voice.unit_size = box_data.sound_unit_size
	_jingle_voice.max_distance = box_data.sound_max_distance
	_jingle_voice.volume_db = linear_to_db(maxf(box_data.jingle_volume, 0.0001))
	add_child(_jingle_voice)


## Shows only the model of gun_id (&"" hides all).
func _show_model(gun_id: StringName) -> void:
	for id: StringName in _models:
		(_models[id] as Node3D).visible = id == gun_id


func _override_materials(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child: Node in node.get_children():
		_override_materials(child, material)
