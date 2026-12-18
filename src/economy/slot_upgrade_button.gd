class_name SlotUpgradeButton
extends BuyStation
## One luck button on the slot machine cabinet (story 033): a hold-interact buy station like the vending
## machine's buttons. Its level lives in the run (RunState), not here. Buying it raises the level; the machine
## reads the levels at its next pull, so a buy during a spin never changes the pull in progress.
## Story 052 part B, online (D10; solo is unchanged): the level is the machine's, for every player. A buy is asked of the
## host (EconomySync); the host raises its RunState at the decision and SlotSync sends the new level to every machine.
## The buyer's machine takes only the points. A maxed level is refused on the host, and the price the buyer saw must be
## the host's, so two buys of the same level at once pay once.

var _upgrade: SlotUpgradeData
var _box_data: WeaponBoxData
var _run_state: RunState
var _pips: Array[MeshInstance3D] = []
var _pip_mats: Array[StandardMaterial3D] = []
var _shown_level: int = 0
var _button_mat: StandardMaterial3D
var _rest_energy: float = 1.0
## True when the artist's button material is unlit: the flash then brightens its colour, as emission does not draw.
var _flash_by_albedo: bool = false
var _rest_albedo: Color = Color.WHITE
var _flash_energy: float = 0.0
var _flash_t: float = -1.0
var _pop_index: int = -1
var _pop_t: float = -1.0


func _ready() -> void:
	collision_layer = LAYER_INTERACT
	collision_mask = 0
	set_process(false)


## Gives the button its upgrade and the machine's data (the chance tables its prompt reads). The machine calls this.
func setup(upgrade: SlotUpgradeData, box_data: WeaponBoxData) -> void:
	_upgrade = upgrade
	_box_data = box_data
	data = upgrade
	_build_button_material()
	_build_pips()
	_show_level(0, false)


## Binds the run that keeps the level (null = level 0 and nothing can be bought).
func bind_run(run_state: RunState) -> void:
	if _run_state != null and _run_state.slot_upgrade_raised.is_connected(_on_slot_upgrade_raised):
		_run_state.slot_upgrade_raised.disconnect(_on_slot_upgrade_raised)
	_run_state = run_state
	if _run_state != null:
		_run_state.slot_upgrade_raised.connect(_on_slot_upgrade_raised)
	_show_level(get_level(), false)


## The upgrade's data, or null.
func get_upgrade() -> SlotUpgradeData:
	return _upgrade


## Current level of this upgrade in the run.
func get_level() -> int:
	if _upgrade == null or _run_state == null:
		return 0
	return _run_state.get_slot_upgrade_level(_upgrade.upgrade_id)


## True at the highest level.
func is_maxed() -> bool:
	return _upgrade != null and get_level() >= _upgrade.max_level


func get_prompt_text() -> String:
	if _upgrade == null:
		return ""
	if is_maxed():
		return _upgrade.item_name
	return _upgrade.name_format.replace("{name}", _upgrade.item_name).replace("{level}", _upgrade.get_numeral(get_level() + 1))


func get_description() -> String:
	if _upgrade == null:
		return ""
	if is_maxed():
		return _upgrade.maxed_text
	var level: int = get_level()
	return _upgrade.change_format.replace("{label}", _upgrade.change_label) \
		.replace("{from}", str(_percent_at(level))).replace("{to}", str(_percent_at(level + 1)))


func shows_price() -> bool:
	return not is_maxed()


func get_price() -> int:
	return _upgrade.get_price_at(get_level()) if _upgrade != null else 0


func get_refusal_text(reason: Refusal) -> String:
	if reason == Refusal.UNAVAILABLE and is_maxed():
		return _upgrade.maxed_text
	return super.get_refusal_text(reason)


func _check_goods(_context: BuyContext) -> Refusal:
	if _upgrade == null or _run_state == null or is_maxed():
		return Refusal.UNAVAILABLE
	return Refusal.NONE


func _deliver(_context: BuyContext) -> void:
	_run_state.raise_slot_upgrade(_upgrade.upgrade_id, _upgrade.max_level)


## The shown chance (whole percent) at an upgrade level.
func _percent_at(level: int) -> int:
	if _box_data == null:
		return 0
	var row: PackedFloat32Array = _box_data.get_tier_chances(level) if _upgrade.table == SlotUpgradeData.Table.TIER else _box_data.get_grade_chances(level)
	if _upgrade.change_index < 0 or _upgrade.change_index >= row.size():
		return 0
	return roundi(row[_upgrade.change_index] * 100.0)


## Per frame while the button's flash or the new pip's pop runs (world time, so slow motion slows it).
func _process(delta: float) -> void:
	if _flash_t >= 0.0 and _button_mat != null:
		_flash_t += delta
		var u: float = clampf(_flash_t / maxf(_upgrade.button_flash_seconds, 0.001), 0.0, 1.0)
		_set_flash_energy(lerpf(_upgrade.button_flash_energy, _rest_energy, u))
		if u >= 1.0:
			_flash_t = -1.0
	if _pop_t >= 0.0:
		_pop_t += delta
		var p: float = clampf(_pop_t / maxf(_upgrade.pip_pop_seconds, 0.001), 0.0, 1.0)
		var eased: float = 1.0 - (1.0 - p) * (1.0 - p)
		_pips[_pop_index].scale = Vector3.ONE * lerpf(_upgrade.pip_pop_scale, 1.0, eased)
		_pip_mats[_pop_index].emission_energy_multiplier = lerpf(_upgrade.pip_pop_energy, _upgrade.pip_lit_energy, eased)
		if p >= 1.0:
			_pop_t = -1.0
			_pop_index = -1
	if _flash_t < 0.0 and _pop_t < 0.0:
		set_process(false)


func _on_slot_upgrade_raised(upgrade_id: StringName, level: int) -> void:
	if _upgrade != null and upgrade_id == _upgrade.upgrade_id:
		_show_level(level, true)


## Lights one pip per level (the rest dim). With animate, a level gained pops its pip and flashes the button.
func _show_level(level: int, animate: bool) -> void:
	if _upgrade == null:
		return
	for i: int in _pips.size():
		var lit: bool = i < level
		var mat: StandardMaterial3D = _pip_mats[i]
		mat.albedo_color = _upgrade.color if lit else _upgrade.color * _upgrade.pip_dim_albedo_scale
		mat.emission_energy_multiplier = _upgrade.pip_lit_energy if lit else _upgrade.pip_dim_energy
		_pips[i].scale = Vector3.ONE
	_pop_index = -1
	_pop_t = -1.0
	if animate and level > _shown_level and level <= _pips.size():
		_pop_index = level - 1
		_pop_t = 0.0
		_flash_t = 0.0 if _button_mat != null else -1.0
		_pips[_pop_index].scale = Vector3.ONE * _upgrade.pip_pop_scale
		_pip_mats[_pop_index].emission_energy_multiplier = _upgrade.pip_pop_energy
		if _button_mat != null:
			_set_flash_energy(_upgrade.button_flash_energy)
		set_process(true)
	_shown_level = level


## Copies the button's material so the flash stays on this machine. The button is a model instance (story 071: the
## artist's slot_button_*.glb): its mesh sits somewhere under this node and carries its own textured material, with no
## emission. A lit copy turns emission on with the texture as the emission colour, at 0 energy at rest; an unlit copy
## (the artist's economy_unlit) draws no emission, so its flash scales the colour instead. Either way the flash
## brightens the artist's own colours instead of painting a flat one over them.
func _build_button_material() -> void:
	var mesh: MeshInstance3D = _find_button_mesh(self)
	if mesh == null or mesh.mesh == null:
		return
	var source: StandardMaterial3D = mesh.get_surface_override_material(0) as StandardMaterial3D
	if source == null:
		source = mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if source == null:
		return
	_button_mat = source.duplicate() as StandardMaterial3D
	_flash_by_albedo = _button_mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	_rest_albedo = _button_mat.albedo_color
	if _flash_by_albedo:
		_rest_energy = 0.0
	elif not _button_mat.emission_enabled:
		_button_mat.emission_enabled = true
		_button_mat.emission = Color.WHITE
		_button_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_button_mat.emission_texture = _button_mat.albedo_texture
		_button_mat.emission_energy_multiplier = 0.0
	mesh.set_surface_override_material(0, _button_mat)
	if not _flash_by_albedo:
		_rest_energy = _button_mat.emission_energy_multiplier
	_flash_energy = _rest_energy


## Sets the button's glow: for a lit material its emission energy, for an unlit one its colour times (1 + energy), so
## the same data value adds that many times the texture's own colour either way.
func _set_flash_energy(energy: float) -> void:
	_flash_energy = energy
	if _flash_by_albedo:
		var k: float = 1.0 + energy
		_button_mat.albedo_color = Color(_rest_albedo.r * k, _rest_albedo.g * k, _rest_albedo.b * k, _rest_albedo.a)
	else:
		_button_mat.emission_energy_multiplier = energy


## The button's current glow, in the data's flash-energy units (0 at rest; probes and captures).
func get_flash_energy() -> float:
	return _flash_energy


## The first mesh under `node` (depth first) that is not one of this button's pips.
func _find_button_mesh(node: Node) -> MeshInstance3D:
	for child: Node in node.get_children():
		if child is MeshInstance3D and not _pips.has(child):
			return child as MeshInstance3D
		var found: MeshInstance3D = _find_button_mesh(child)
		if found != null:
			return found
	return null


## One pip per level in a row above the button, built once; the viewer's left (+X on the front face) is level 1.
func _build_pips() -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = _upgrade.pip_size
	for i: int in _upgrade.max_level:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = _upgrade.color
		var pip: MeshInstance3D = MeshInstance3D.new()
		pip.mesh = mesh
		pip.material_override = mat
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pip.position = _upgrade.pip_offset + Vector3((float(_upgrade.max_level - 1) * 0.5 - float(i)) * _upgrade.pip_spacing, 0.0, 0.0)
		add_child(pip)
		_pips.append(pip)
		_pip_mats.append(mat)


# ---- story 052 part B: online ---------------------------------------------------------------------------------------

## Online, a luck buy is asked of the host (EconomySync).
func is_host_checked() -> bool:
	return SlotSync.find(self) != null


## Online, a grant is final: the host has raised the level for everyone.
func is_shared() -> bool:
	return SlotSync.find(self) != null


## Online, host: a maxed level (or a button with no run) cannot be bought.
func check_shared(_peer_id: int) -> Refusal:
	if SlotSync.find(self) == null:
		return Refusal.NONE
	return _check_goods(null)


## Online, this machine's player's grant: the host checks, takes the points and raises the level as in solo; a client
## takes the points only and plays the buy feel (the level comes with SlotSync's LEVEL). Solo: as BuyStation.
func apply_grant(context: BuyContext, price: int) -> bool:
	var sync: SlotSync = SlotSync.find(self)
	if sync == null or sync.is_host_side():
		return super.apply_grant(context, price)
	if context == null or context.wallet == null or not context.wallet.try_spend(price):
		refuse(Refusal.CANNOT_AFFORD)
		return false
	_on_bought(context)
	bought.emit(self)
	return true


## Online, a teammate's luck buy: the buy sounds here; the host also raises the level now (SlotSync sends it on).
func _on_teammate_bought(_peer_id: int) -> void:
	var sync: SlotSync = SlotSync.find(self)
	if sync != null and sync.is_host_side() and _check_goods(null) == Refusal.NONE:
		_deliver(null)
	_on_bought(null)
