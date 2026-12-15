class_name WeaponBox
extends BuyStation
## The weapon box, the slot machine (stories 027 and 030): pay, the pull is decided at once (SlotPull: tier, gun,
## grade and a grid that shows them), the reels spin and stop on the grid, the decided gun rises above the cabinet
## in its tier colour with a label and is offered.
## States: IDLE -> ROLLING -> OFFERING -> CLOSING -> IDLE. Hold interact again during the offer to take the gun.
## Runs on world time (_process delta is already scaled by Engine.time_scale; the box never writes it). Story 037: that
## scale is now only the kill hitstop; slow-motion zones do not slow the box (normal time, like every buy station).

enum State { IDLE, ROLLING, OFFERING, CLOSING }

## Emitted when the roll lands on an entry (get_result has the whole pull).
signal landed(entry: WeaponBoxEntry)
## Emitted when the offered gun was taken.
signal gun_taken(entry: WeaponBoxEntry)
## Emitted when the offer ran out untaken.
signal offer_expired(entry: WeaponBoxEntry)
## Emitted at landing, after landed, when the landed gun is one the player carries (taking it upgrades it): the HUD
## reads this for the pip-fill variant. grade is the pulled grade.
signal upgrade_offered(entry: WeaponBoxEntry, grade: Gun.Grade)

@export var box_data: WeaponBoxData
@export var light: OmniLight3D
## The three reels on the cabinet front.
@export var reels: SlotReels
## The glowing light column (its material is copied per machine so the tier colour stays on this one).
@export var column: MeshInstance3D
## The marquee text (the machine's name, from data).
@export var marquee_label: Label3D
## The won gun's label ("{tier} {gun} . {grade}"), a child of cycle_slot.
@export var cycle_label: Label3D
## Holds the pooled world models of the pool guns; rises from the cabinet top at landing.
@export var cycle_slot: Node3D
## The two luck buttons on the cabinet front (story 033). Their upgrades come from the box data.
@export var tier_button: SlotUpgradeButton
@export var line_button: SlotUpgradeButton
## Optional fixed seed; 0 seeds fresh.
@export var fixed_seed: int = 0

var _state: State = State.IDLE
var _pull: SlotPull
var _run_state: RunState
var _holder: WeaponHolder
var _age: float = 0.0
var _landed: WeaponBoxEntry
var _result: SlotResult
var _rng: RandomNumberGenerator
var _idle_voice: AudioStreamPlayer3D
## gun_id -> pooled model instance under cycle_slot (one per pool gun, made once).
var _models: Dictionary[StringName, Node3D] = {}
## The feel layer (story 031); null when the data has no cues.
var _cues: SlotCues
var _fly_from: Vector3
var _fly_to: Vector3
var _flying: bool = false
var _slot_rest: Vector3
var _jingle_voice: AudioStreamPlayer3D
var _column_mat: StandardMaterial3D
var _tint_mat: StandardMaterial3D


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
		_pull = SlotPull.new(box_data, _rng)
	if cycle_slot != null:
		_slot_rest = cycle_slot.position
	if box_data != null:
		box_data.report_problems()
		if tier_button != null:
			tier_button.setup(box_data.tier_upgrade, box_data)
		if line_button != null:
			line_button.setup(box_data.line_upgrade, box_data)
	_build_tint()
	_build_models()
	_build_column()
	if marquee_label != null and box_data != null:
		marquee_label.text = box_data.item_name
	if reels != null and box_data != null:
		reels.setup(box_data, self)
		if box_data.cues == null:
			reels.reel_stopped.connect(_on_reel_stopped)
	_build_jingle_voice()
	_apply_idle()
	_start_idle_loop()
	if reels != null and box_data != null and box_data.cues != null:
		_cues = SlotCues.new()
		add_child(_cues)
		_cues.setup(self, box_data, reels, light, _idle_voice)
	set_process(false)


## Binds the run whose upgrade levels each pull reads (the level rotation calls this when the level loads); the
## machine and its buttons store no level themselves.
func bind_run(run_state: RunState) -> void:
	if _run_state != null and _run_state.slot_upgrade_raised.is_connected(_on_slot_upgrade_raised):
		_run_state.slot_upgrade_raised.disconnect(_on_slot_upgrade_raised)
	_run_state = run_state
	if _run_state != null:
		_run_state.slot_upgrade_raised.connect(_on_slot_upgrade_raised)
	if tier_button != null:
		tier_button.bind_run(run_state)
	if line_button != null:
		line_button.bind_run(run_state)
	if _cues != null:
		_cues.set_marquee_level(_total_upgrade_levels())


## A luck upgrade was bought: the cue layer's chime, text and bulb flash, and the marquee's next step. The buttons
## draw their own pips and flash.
func _on_slot_upgrade_raised(upgrade_id: StringName, level: int) -> void:
	if _cues == null:
		return
	for button: SlotUpgradeButton in [tier_button, line_button]:
		if button != null and button.get_upgrade() != null and button.get_upgrade().upgrade_id == upgrade_id:
			_cues.on_upgrade(button.get_upgrade(), level)
	_cues.set_marquee_level(_total_upgrade_levels())
	set_process(true)


## Levels bought across both upgrades.
func _total_upgrade_levels() -> int:
	var total: int = 0
	if tier_button != null:
		total += tier_button.get_level()
	if line_button != null:
		total += line_button.get_level()
	return total


## Swaps the random source (tests and probes).
func set_rng(rng: RandomNumberGenerator) -> void:
	_rng = rng
	_pull = SlotPull.new(box_data, _rng)


## Current state.
func get_state() -> State:
	return _state


## The gun the roll landed on while offering, else null.
func get_landed() -> WeaponBoxEntry:
	return _landed


## The feel layer (null without cue data): part B reads its tease strength and signals.
func get_cues() -> SlotCues:
	return _cues


## Seconds after the buy at which the offer starts: the cues' end (spin, stops, tease, count, pattern), or
## roll_seconds without cues.
func get_roll_end() -> float:
	if _cues != null and _result != null:
		return _cues.get_end_time()
	return box_data.roll_seconds


## True while a gun is on offer and the player carries it (taking it upgrades).
func is_landed_upgrade() -> bool:
	return _state == State.OFFERING and _landed != null and _holder != null and _holder.carries(_landed.gun.gun_id)


## The pull of the current buy (tier, gun, grade, grid, counted lines and pairs): decided at the buy, readable
## through the roll, the offer and the closing (so a take or an expiry can read it), null while idle.
func get_result() -> SlotResult:
	return _result


func get_prompt_text() -> String:
	if _state == State.OFFERING and _landed != null:
		var format: String = box_data.offer_prompt_format
		var gun_name: String = _landed.gun.display_name.to_upper()
		var jackpot: bool = _result != null and _result.grade == Gun.Grade.JACKPOT
		if _holder != null and _holder.carries(_landed.gun.gun_id):
			format = box_data.overdose_prompt_format if jackpot else box_data.upgrade_prompt_format
		elif jackpot:
			gun_name = box_data.get_overdosed_name(gun_name)
		return format.replace("{gun}", gun_name)
	return super.get_prompt_text()


func get_description() -> String:
	if _state == State.OFFERING:
		if _holder != null and _landed != null and _holder.carries(_landed.gun.gun_id):
			return box_data.upgrade_description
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
	var grade: Gun.Grade = _result.grade
	var cam: Camera3D = get_viewport().get_camera_3d()
	_begin_closing()
	if cycle_slot != null and cam != null and box_data.fly_seconds > 0.0:
		_flying = true
		_fly_from = cycle_slot.global_position
		_fly_to = _fly_from.lerp(cam.global_position, box_data.fly_fraction)
		cycle_slot.visible = true
	if context.holder.carries(entry.gun.gun_id):
		context.holder.upgrade_gun(entry.gun.gun_id, grade)
	else:
		context.holder.give_gun(entry.gun, true, grade)
	gun_taken.emit(entry)
	bought.emit(self)
	return true


func _check_goods(context: BuyContext) -> Refusal:
	if _state != State.IDLE or _pull == null or context == null or context.holder == null:
		return Refusal.UNAVAILABLE
	# Carried guns can win too, so this only refuses a pool with no gun at all.
	if not _pull.can_pull():
		return Refusal.UNAVAILABLE
	return Refusal.NONE


func _deliver(context: BuyContext) -> void:
	_holder = context.holder
	_result = _pull.pull(_run_level(box_data.tier_upgrade), _run_level(box_data.line_upgrade))
	if _result == null:
		# Nothing could be drawn: the box closes, no refund (as before; unreachable with a valid pool).
		_begin_closing()
		return
	if _jingle_voice != null and _cues == null:
		_jingle_voice.pitch_scale = 1.0
		_jingle_voice.play()
	_state = State.ROLLING
	_age = 0.0
	_landed = null
	if light != null:
		light.light_energy = box_data.flash_energy
	if cycle_slot != null:
		_reset_slot()
		cycle_slot.visible = false
		cycle_slot.position.y = box_data.sunk_height
	_show_model(&"")
	if cycle_label != null:
		cycle_label.text = ""
	if _cues != null:
		_cues.begin(_result)
	elif reels != null:
		reels.start(_result.grid, _result.entry.gun.gun_id)
	set_process(true)


## The run's level of an upgrade, read now (0 without a run or an upgrade).
func _run_level(upgrade: SlotUpgradeData) -> int:
	if _run_state == null or upgrade == null:
		return 0
	return _run_state.get_slot_upgrade_level(upgrade.upgrade_id)


func _process(delta: float) -> void:
	var d: WeaponBoxData = box_data
	_age += delta
	match _state:
		State.ROLLING:
			_process_roll(delta, d)
		State.OFFERING:
			_process_offer(d, delta)
			if _cues != null:
				_cues.update_offer(delta)
		State.IDLE:
			if _cues != null:
				_cues.update_idle(delta)
				if not _cues.wants_process():
					set_process(false)
		State.CLOSING:
			if _flying and cycle_slot != null:
				var ft: float = clampf(_age / maxf(d.fly_seconds, 0.001), 0.0, 1.0)
				cycle_slot.global_position = _fly_from.lerp(_fly_to, ft * ft)
				if ft >= 1.0:
					_flying = false
					cycle_slot.visible = false
			if _cues != null:
				_cues.update_offer(delta)
			if _age >= maxf(d.close_seconds, d.fly_seconds):
				_apply_idle()
				set_process(_cues != null and _cues.wants_process())


func _process_roll(delta: float, d: WeaponBoxData) -> void:
	if _cues != null:
		# Flush the cues up to now (a long frame still plays every step), then land when they are over.
		_cues.update(minf(_age, _cues.get_end_time()), delta)
		if _age >= _cues.get_end_time():
			_land(d)
			return
	elif _age >= d.roll_seconds:
		_land(d)
		return
	if _jingle_voice != null:
		_jingle_voice.pitch_scale = clampf(Engine.time_scale, 0.1, 4.0)
	if light != null and _age < d.flash_seconds:
		light.light_energy = lerpf(d.flash_energy, d.roll_light_energy, _age / maxf(d.flash_seconds, 0.001))
	elif light != null:
		light.light_energy = d.roll_light_energy
	if reels != null and _cues == null:
		reels.update(_age)


## A reel stopped: the tick sound (only without the cue layer, which plays its own).
func _on_reel_stopped(_reel: int) -> void:
	var d: WeaponBoxData = box_data
	if d.tick_clip != null:
		StationFx.play_sound(self, d.tick_clip, d.tick_volume, 0.0, 0.05, d)


func _land(d: WeaponBoxData) -> void:
	_landed = _result.entry
	_state = State.OFFERING
	_age = 0.0
	if reels != null:
		if _cues != null:
			_cues.on_landed(_result)
		else:
			reels.update(d.roll_seconds)
			reels.finish()
	_show_model(_landed.gun.gun_id)
	if cycle_label != null:
		cycle_label.text = d.get_offer_label(_result)
	if cycle_slot != null:
		cycle_slot.visible = true
		cycle_slot.position.y = d.sunk_height
	var tier: GunTier = d.get_tier(_result.tier)
	if tier != null:
		if cycle_label != null:
			cycle_label.modulate = tier.color
		_tint(tier.color, d)
		_set_column_color(tier.color)
		if light != null:
			light.light_color = tier.color
			light.light_energy = d.landed_light_energy
		if tier.sting_clip != null and _cues == null:
			StationFx.play_sound(self, tier.sting_clip, tier.sting_volume, 0.0, 0.0, d)
	landed.emit(_landed)
	if is_landed_upgrade():
		upgrade_offered.emit(_landed, _result.grade)


func _process_offer(d: WeaponBoxData, delta: float) -> void:
	var remaining: float = d.offer_seconds - _age
	if cycle_slot != null:
		if _age < d.rise_seconds:
			cycle_slot.position.y = lerpf(d.sunk_height, d.float_height, clampf(_age / maxf(d.rise_seconds, 0.001), 0.0, 1.0))
		else:
			var sink: float = clampf((_age - d.rise_seconds) / maxf(d.offer_seconds - d.rise_seconds, 0.001), 0.0, 1.0)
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
		if _cues != null:
			_cues.play_clip(d.close_clip, d.close_volume, 1.0)
		else:
			StationFx.play_sound(self, d.close_clip, d.close_volume, 0.0, 0.03, d)
	if cycle_slot != null:
		cycle_slot.visible = false
	if cycle_label != null:
		cycle_label.text = ""
	set_process(true)


func _apply_idle() -> void:
	_state = State.IDLE
	_landed = null
	_result = null
	_flying = false
	if reels != null:
		reels.show_idle()
	if _cues != null:
		_cues.reset()
	if cycle_slot != null:
		_reset_slot()
		cycle_slot.visible = false
	if cycle_label != null:
		cycle_label.text = ""
	if light != null and box_data != null:
		light.light_color = box_data.idle_light_color
		light.light_energy = box_data.idle_light_energy
	_set_column_color(box_data.idle_light_color if box_data != null else Color.WHITE)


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
		var pivot: Node3D = build_model_pivot(e)
		pivot.visible = false
		if _tint_mat != null:
			_overlay(pivot, _tint_mat)
		cycle_slot.add_child(pivot)
		_models[e.gun.gun_id] = pivot


## A new pivot holding the entry's world model: centred on its mesh bounds, longest side laid along X, scaled to the
## entry's world_length, turned by the entry's rotation. The caller owns it (the reels render it once for the icon).
func build_model_pivot(e: WeaponBoxEntry) -> Node3D:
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
	pivot.add_child(m)
	return pivot


## One tint material shared by every pooled model (set to the tier colour at landing).
func _build_tint() -> void:
	_tint_mat = StandardMaterial3D.new()
	_tint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)


func _tint(color: Color, d: WeaponBoxData) -> void:
	if _tint_mat != null:
		_tint_mat.albedo_color = Color(color.r, color.g, color.b, d.gun_tint_alpha)


func _overlay(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = material
	for child: Node in node.get_children():
		_overlay(child, material)


## Copies the column's material so the tier colour stays on this machine.
func _build_column() -> void:
	if column == null:
		return
	var source: StandardMaterial3D = column.get_surface_override_material(0) as StandardMaterial3D
	if source == null:
		push_warning("WeaponBox: the column has no material to copy")
		return
	_column_mat = source.duplicate() as StandardMaterial3D
	column.set_surface_override_material(0, _column_mat)


func _set_column_color(color: Color) -> void:
	if _column_mat != null and box_data != null:
		_column_mat.albedo_color = Color(color.r, color.g, color.b, box_data.column_alpha)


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
