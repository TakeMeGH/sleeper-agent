class_name Hud
extends Node
## Old-school status bar along the bottom of the screen, laid out as Unity's StatusBar prefab
## (Assets/_Game/Prefabs/UI/StatusBar.prefab): substances, heart rate, face, enemies/wave/time, weapon and ammo,
## points. The layout lives in hud.tscn (edit it in the editor); this script only fills in values. Substance rows,
## gun slots and the "+N" ammo pops are spawned from their own scenes, because their count comes from game data.
## The 3D world is re-rendered by a mirror camera into a rect ABOVE the bar, so it is never behind it. The HUD only
## reads state through signals and getters and changes no game state.

@export var data: HudData
## The player's main camera; the HUD mirrors it into the world view above the bar.
@export var camera: Camera3D
@export var heart: HeartRate
@export var substances: SubstanceInventory
@export var holder: WeaponHolder
@export var run_state: RunState
## Full-screen container of the viewmodel overlay; shrunk to the same rect as the world view.
@export var viewmodel_container: Control
## Optional crosshair; re-centred on the world view above the bar.
@export var crosshair: Control
## Optional Shift ability; shown as a small line in the heart box when HudData.show_shift_text is on.
@export var shift_ability: ShiftAbility

@export_group("Spawned scenes")
## One per SubstanceInventory.KINDS, into the substance box.
@export var substance_row_scene: PackedScene
## One per weapon slot, into the gun box.
@export var gun_slot_scene: PackedScene
## The "+N" that rises from a slot an ammo pickup filled.
@export var ammo_pop_scene: PackedScene

var _face_textures: Array[Texture2D] = []
var _face_level: int = 0
var _pulse_phase: float = 0.0
var _gun_id: StringName = &""
var _gun_data: GunData
var _held_kind: StringName = &""
var _countdown_seconds: int = -1
var _rate: float = 0.0
var _zone_color: Color = Color.WHITE

var _name_labels: Dictionary = {}
var _count_rows: Dictionary = {}
## Per substance: the count row's cell count as authored in substance_row.tscn, the narrowest it ever gets.
var _count_min_cells: Dictionary[StringName, int] = {}
var _held_icon_kind: StringName = &""
## Gun slot row (story 025): one frame and label per slot, flash time left per slot, and the live "+N" pops.
var _slot_cells: Array[GunSlot] = []
var _slot_labels: Array[Label] = []
var _slot_flash: Array[float] = []
## Per slot: the flash's full length and colour (a new gun and an upgrade differ), the gun id and grade last drawn,
## and the pip fill of an upgrade (age < 0 = not filling; from / to / last shown pip counts).
var _slot_flash_total: Array[float] = []
var _slot_flash_color: Array[Color] = []
var _shown_gun: Array[StringName] = []
var _shown_grade: Array[int] = []
var _pip_age: Array[float] = []
var _pip_from: Array[int] = []
var _pip_to: Array[int] = []
var _pip_last: Array[int] = []
var _pops: Array[Dictionary] = []
## Time left of the big gun-name banner.
var _banner_left: float = 0.0
## Beats of the heart since the HUD started: the Overdose slot glow pulses on them (story 032).
var _od_beats: float = 0.0
## Ammo of the gun in hand as last reported, and the roll-up of its spare after an ammo pickup.
var _ammo_mag: int = 0
var _ammo_spare: int = 0
var _roll_from: int = 0
var _roll_left: float = 0.0
## Punch time left per substance count row, and the count last shown (a rise punches).
var _count_punch: Dictionary[StringName, float] = {}
var _last_count: Dictionary[StringName, int] = {}
## Real-time source for the gun effects (hitstop and slow motion must not stall or stretch them).
var _gun_clock: RealClock = RealClock.new()
## Boxable parts for the tutorial (story 023): id -> Control.
var _target_controls: Dictionary = {}
## Animates the points balance in the points box (story 024); null when HudData has no points feel.
var _points_counter: PointsCounter

@onready var _world_container: SubViewportContainer = %WorldContainer
@onready var _world_camera: Camera3D = %WorldCamera
@onready var _bar: HudFrame = %Bar
@onready var _banner: Label = %Banner
@onready var _substance_rows: Container = %SubstanceRows
@onready var _held_icon: TextureRect = %HeldIcon
@onready var _held_fill: ColorRect = %HeldFill
@onready var _held_percent: Label = %HeldPercent
@onready var _rate_row: GlyphRow = %RateRow
@onready var _heart_icon: TextureRect = %HeartIcon
@onready var _heart_unit: Label = %HeartUnit
@onready var _pulse: HudPulse = %Pulse
@onready var _zone_label: Label = %ZoneLabel
@onready var _shift_label: Label = %ShiftLabel
@onready var _face: TextureRect = %Face
@onready var _enemies_row: GlyphRow = %EnemiesRow
@onready var _wave_label: Label = %WaveLabel
@onready var _time_label: Label = %TimeLabel
@onready var _slot_row: Container = %SlotRow
@onready var _ammo_row: GlyphRow = %AmmoRow
@onready var _points_panel: Control = %PointsPanel
@onready var _points_number: GlyphRow = %PointsNumber
@onready var _points_delta: Label = %PointsDelta
@onready var _points_multiplier: Label = %PointsMultiplier
## The teammate row above the boxes (story 054): shown and set up online only.
@onready var _team_panel: TeammatePanel = %TeamPanel


func _ready() -> void:
	add_to_group(HeartRateScreen.CAMERA_MIRROR_GROUP)
	if data == null or camera == null or heart == null or substances == null or holder == null or run_state == null \
			or substance_row_scene == null or gun_slot_scene == null:
		push_error("Hud needs data, camera, heart, substances, holder, run_state, substance_row_scene and gun_slot_scene assigned.")
		set_process(false)
		return
	# Run after the player camera has moved so the mirror camera never lags.
	process_priority = 100
	# The window no longer draws 3D itself; the world view renders it above the bar.
	get_tree().root.disable_3d = true
	_apply_bar_height()
	_setup_team_panel()
	_held_kind = SubstanceInventory.KINDS[0]
	for level: int in data.face_from_bpm.size() + 1:
		_face_textures.append(load(data.face_path_format % level) as Texture2D)
	_target_controls = {
		&"status_bar": _bar,
		&"substance_panel": %SubstancePanel,
		&"heart_panel": %HeartPanel,
		&"run_panel": %RunPanel,
		&"gun_panel": %GunPanel,
		&"ammo_row": _ammo_row,
	}
	_spawn_substance_rows()
	_spawn_gun_slots()
	_setup_points()
	_shift_label.visible = data.show_shift_text
	_connect_signals()
	_refresh_all()


func _exit_tree() -> void:
	if is_inside_tree():
		get_tree().root.disable_3d = false


func _process(delta: float) -> void:
	if not (is_instance_valid(camera) and is_instance_valid(heart) and is_instance_valid(run_state)):
		set_process(false)
		return
	sync_camera()
	if not heart.has_ended():
		_pulse_phase = fposmod(_pulse_phase + maxf(0.0, _rate) / 60.0 * delta, 1.0)
	_pulse.set_phase(_pulse_phase)
	_refresh_run_state()
	_refresh_held()
	_refresh_shift()
	_refresh_points()
	_tick_gun_effects(_gun_clock.step(delta))


## Copies the player camera (transform, fov, near, far, cull mask) to the world camera. Called every frame
## and once by HeartRateScreen on run end (this node is pausable, so the last fov would otherwise stay).
func sync_camera() -> void:
	if _world_camera == null or not is_instance_valid(camera):
		return
	_world_camera.global_transform = camera.global_transform
	_world_camera.fov = camera.fov
	_world_camera.near = camera.near
	_world_camera.far = camera.far
	_world_camera.cull_mask = camera.cull_mask


## Global canvas rect of a HUD part the tutorial can box: heart_panel, coffee_row, cigarette_row,
## substance_panel, gun_panel, ammo_row, run_panel, points_panel, status_bar. Empty Rect2 for an unknown id or a
## hidden part.
func get_tutorial_target_rect(id: StringName) -> Rect2:
	var entry: Variant = _target_controls.get(id)
	if entry == null or not is_instance_valid(entry):
		return Rect2()
	var control: Control = entry as Control
	if control == null or not control.is_inside_tree():
		return Rect2()
	return control.get_global_rect()


## Share of the screen height the bar takes: HudData.team_bar_height_ratio online (the teammate row sits above the
## boxes, story 054), else HudData.bar_height_ratio. Reads the Session at call time, so a caller may ask before or after
## this node's _ready. The 3D view, the viewmodel, the crosshair and the overlays that stop above the bar (points pops,
## blood, vignettes) all use it. 0.0 when no HudData is assigned. The shared hud.tres is never changed.
func get_bar_height_ratio() -> float:
	if data == null:
		return 0.0
	return data.team_bar_height_ratio if _is_online() else data.bar_height_ratio


## Whole seconds as mm:ss (each part at least two digits), the time-survived readout.
static func format_time(seconds: float) -> String:
	var whole: int = maxi(0, int(seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]


# --- Setup ---------------------------------------------------------------------------------------

## The bar's height is get_bar_height_ratio(), shared with the 3D view, the viewmodel, the crosshair and the
## screen overlays (they read the same value), so it is applied here rather than set in the scene.
func _apply_bar_height() -> void:
	var view_bottom: float = 1.0 - get_bar_height_ratio()
	_world_container.anchor_bottom = view_bottom
	_world_container.offset_bottom = 0.0
	_bar.anchor_top = view_bottom
	_bar.offset_top = 0.0
	if viewmodel_container != null:
		viewmodel_container.anchor_bottom = view_bottom
		viewmodel_container.offset_bottom = 0.0
	if crosshair != null:
		crosshair.anchor_top = view_bottom * 0.5
		crosshair.anchor_bottom = view_bottom * 0.5


## Online only (story 054): shows the teammate row above the boxes and starts it. Solo leaves it hidden and idle.
func _setup_team_panel() -> void:
	if _team_panel == null or not _is_online():
		return
	_team_panel.visible = true
	_team_panel.setup(data, run_state)


## True while a session is online. The Session is reached as /root/Session through the main loop (not its autoload
## name: probes run with -s, where autoload names do not compile), so this works before this node enters the tree.
static func _is_online() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var session: SessionService = tree.root.get_node_or_null(^"Session") as SessionService
	return session != null and session.is_online()


## Removes a container's editor placeholders before the real items are spawned into it.
static func _clear_placeholders(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


## Box 0: one row per substance (name left, "count/max" right), from substance_row_scene.
func _spawn_substance_rows() -> void:
	_clear_placeholders(_substance_rows)
	for kind: StringName in SubstanceInventory.KINDS:
		var row: SubstanceRow = substance_row_scene.instantiate() as SubstanceRow
		row.name = String(kind).capitalize().replace(" ", "")
		_substance_rows.add_child(row)
		var substance: SubstanceData = substances.get_substance_data(kind)
		row.display_name = substance.display_name if substance != null else String(kind).capitalize()
		_name_labels[kind] = row.name_label
		_count_rows[kind] = row.count_row
		_count_min_cells[kind] = row.count_row.get_cell_count()
		_target_controls[StringName(String(kind) + "_row")] = row


## Box 4 (story 025): one cell per gun slot (active highlighted, empty ones a dimmed dash), from gun_slot_scene.
func _spawn_gun_slots() -> void:
	_clear_placeholders(_slot_row)
	var slots: GunSlotsData = _slots_data()
	for i: int in maxi(1, holder.get_slot_count()):
		var cell: GunSlot = gun_slot_scene.instantiate() as GunSlot
		cell.name = "Slot%d" % (i + 1)
		_slot_row.add_child(cell)
		_slot_cells.append(cell)
		_slot_labels.append(cell.label)
		# A cell gets its width after the row sorts its cells, later than the row's own resized signal; refit the
		# name then, or a long name ("2 MARKSMAN") keeps the full font size and overflows its cell.
		cell.resized.connect(_fit_slot_label.bind(cell.label, slots))
		_slot_flash.append(0.0)
		_slot_flash_total.append(slots.slot_flash_seconds)
		_slot_flash_color.append(slots.slot_flash_color)
		_shown_gun.append(&"")
		_shown_grade.append(0)
		_pip_age.append(-1.0)
		_pip_from.append(0)
		_pip_to.append(0)
		_pip_last.append(0)
	# The slots have no width until laid out; refit the names then.
	_slot_row.resized.connect(_refresh_slots)


## Box 5 (story 024): PointsCounter animates the balance, the "-N" of a spend and the heart bonus multiplier.
## Hidden when HudData has no points feel.
func _setup_points() -> void:
	var feel: PointsFeelData = data.points_feel
	if feel == null:
		_points_panel.visible = false
		return
	_target_controls[&"points_panel"] = _points_panel
	_points_delta.add_theme_color_override(&"font_color", feel.delta_color)
	_points_counter = %PointsCounter as PointsCounter
	_points_counter.setup(feel, _points_number, _points_delta, _points_multiplier)
	var wallet: PointsWallet = run_state.get_wallet()
	if wallet != null:
		_points_counter.bind(wallet)
	else:
		_points_counter.set_balance(0)


func _slots_data() -> GunSlotsData:
	return holder.slots_data if holder.slots_data != null else GunSlotsData.new()


func _icon(icon_name: String) -> Texture2D:
	var path: String = data.icon_path_format % icon_name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


# --- Update --------------------------------------------------------------------------------------

func _connect_signals() -> void:
	substances.count_changed.connect(_on_count_changed)
	substances.consume_started.connect(_on_consume_started)
	heart.heart_rate_changed.connect(_on_heart_rate_changed)
	heart.zone_changed.connect(_on_zone_changed)
	heart.danger_countdown_changed.connect(_on_countdown_changed)
	holder.gun_switched.connect(_on_gun_switched)
	holder.ammo_changed.connect(_on_ammo_changed)
	holder.slots_changed.connect(_refresh_slots)
	holder.grade_changed.connect(_on_grade_changed)
	holder.gun_acquired.connect(_on_gun_acquired)
	holder.ammo_gained.connect(_on_ammo_gained)


## The inventory and holder send no initial signal, so read everything once through getters.
func _refresh_all() -> void:
	for kind: StringName in SubstanceInventory.KINDS:
		_on_count_changed(kind, substances.get_count(kind))
	_on_zone_changed(heart.get_zone(), heart.get_zone())
	var reason: StringName = &""
	match heart.get_zone():
		HeartRate.Zone.LOW:
			reason = HeartRate.REASON_PASSED_OUT
		HeartRate.Zone.HIGH:
			reason = HeartRate.REASON_HEART_ATTACK
	_on_countdown_changed(heart.get_countdown_left(), reason)
	_on_heart_rate_changed(heart.get_rate())
	var gun: Gun = holder.get_current_gun()
	if gun != null:
		_on_gun_switched(gun.data)
		_on_ammo_changed(gun.data.gun_id, gun.magazine, gun.get_spare_display())
	elif _gun_data != null:
		_on_gun_switched(_gun_data)
	_refresh_slots()
	_refresh_run_state()
	_refresh_held()
	_refresh_shift()


func _refresh_run_state() -> void:
	_enemies_row.set_text(str(clampi(run_state.enemies_left, 0, 999)))
	_wave_label.text = data.wave_format.replace("{wave}", str(run_state.wave))
	_time_label.text = data.time_format.replace("{time}", format_time(run_state.time_survived))


## The heart bonus multiplier the heart rate pays now, and the heartbeat phase it pulses with.
func _refresh_points() -> void:
	if _points_counter == null or run_state.points_data == null:
		return
	var band: PointsData.Band = run_state.points_data.band_for(heart.get_rate())
	_points_counter.set_bonus(band, run_state.points_data.multiplier_for_band(band))
	_points_counter.set_beat_phase(_pulse_phase)


func _refresh_shift() -> void:
	if not _shift_label.visible or shift_ability == null or not is_instance_valid(shift_ability):
		return
	if shift_ability.is_active():
		var format: String = data.shift_active_formats.get(shift_ability.get_active_kind(), "")
		_shift_label.text = format % shift_ability.get_effect_left()
		_shift_label.add_theme_color_override(&"font_color", data.highlight_color)
	elif shift_ability.get_cooldown_left() > 0.0:
		_shift_label.text = data.shift_cooldown_format % shift_ability.get_cooldown_left()
		_shift_label.add_theme_color_override(&"font_color", data.dim_color)
	else:
		_shift_label.text = data.shift_ready_text
		_shift_label.add_theme_color_override(&"font_color", data.label_color)


## Held item row: its icon, the share of the current item left as a bar and a percent ("EMPTY" at 0 items).
func _refresh_held() -> void:
	var count: int = substances.get_count(_held_kind)
	var empty: bool = count <= 0
	var percent: int = 0
	if not empty:
		var left: float = 1.0 - clampf(substances.get_hold_progress(_held_kind), 0.0, 1.0)
		percent = 100 if left >= 1.0 else clampi(ceili(left * 100.0), 1, 100)
	if _held_icon_kind != _held_kind:
		_held_icon_kind = _held_kind
		_held_icon.texture = _icon(String(_held_kind))
	_held_icon.modulate = data.dim_color if empty else data.number_color
	_held_fill.anchor_right = percent / 100.0
	_held_fill.offset_right = 0.0
	_held_percent.text = data.item_empty_text if empty else data.item_left_format.replace("{percent}", str(percent))
	_held_percent.add_theme_color_override(&"font_color", data.dim_color if empty else data.label_color)


## A substance row: "count/max", dimmed when empty; the held substance's name highlighted. The row is as wide as
## "max/max" (never narrower than authored), so when Deep Pockets takes the max to two digits it widens once and the
## name gives way, rather than the numbers being cut to one digit; it never changes width with the count itself.
func _refresh_slot(kind: StringName) -> void:
	var count_row: GlyphRow = _count_rows.get(kind) as GlyphRow
	var name_label: Label = _name_labels.get(kind) as Label
	if count_row == null or name_label == null:
		return
	var count: int = maxi(substances.get_count(kind), 0)
	var substance: SubstanceData = substances.get_substance_data(kind)
	var max_count: int = maxi(substances.get_max_count(kind) if substance != null else count, 0)
	var cells: int = maxi(int(_count_min_cells.get(kind, 1)), 2 * str(maxi(max_count, count)).length() + 1)
	if count_row.get_cell_count() != cells:
		count_row.cell_count = cells
	count_row.set_text("%d/%d" % [count, max_count])
	var empty: bool = count <= 0
	count_row.set_tint(data.dim_color if empty else data.number_color)
	var color: Color = data.dim_color if empty else (data.highlight_color if kind == _held_kind else data.label_color)
	name_label.add_theme_color_override(&"font_color", color)


func _on_count_changed(kind: StringName, count: int) -> void:
	if count > int(_last_count.get(kind, count)):
		_count_punch[kind] = data.count_punch_seconds
	_last_count[kind] = count
	_refresh_slot(kind)
	if kind == _held_kind:
		_refresh_held()


## The substance being consumed becomes the held one (Godot has no item selection; Unity's held slot).
func _on_consume_started(kind: StringName) -> void:
	if kind == _held_kind:
		return
	_held_kind = kind
	for k: StringName in SubstanceInventory.KINDS:
		_refresh_slot(k)
	_refresh_held()


func _on_heart_rate_changed(rate: float) -> void:
	_rate = rate
	_show_heart_number()
	_update_face(rate)


func _show_heart_number() -> void:
	if _countdown_seconds >= 0:
		_rate_row.set_text(str(mini(_countdown_seconds, 999)))
		_heart_unit.text = data.countdown_unit
	else:
		_rate_row.set_text(str(clampi(roundi(_rate), 0, 999)))
		_heart_unit.text = data.bpm_unit


func _on_zone_changed(zone: HeartRate.Zone, _previous: HeartRate.Zone) -> void:
	_zone_color = data.zone_colors[zone]
	_zone_label.text = data.zone_names[zone]
	_zone_label.add_theme_color_override(&"font_color", _zone_color)
	_rate_row.set_tint(_zone_color)
	# The white heart takes the number's colour (story 072).
	_heart_icon.self_modulate = _zone_color
	_pulse.tint = _zone_color


## While a danger countdown runs, its whole seconds (rounded up) replace the bpm and the unit reads SEC.
func _on_countdown_changed(seconds_left: float, reason: StringName) -> void:
	var active: bool = reason != &"" and seconds_left > 0.0
	_countdown_seconds = ceili(seconds_left) if active else -1
	_show_heart_number()


func _on_gun_switched(gun_data: GunData) -> void:
	_gun_data = gun_data
	_gun_id = gun_data.gun_id
	_roll_left = 0.0
	_refresh_slots()


func _on_ammo_changed(gun_id: StringName, magazine: int, spare: int) -> void:
	if gun_id != _gun_id:
		return
	_ammo_mag = magazine
	_ammo_spare = spare
	_render_ammo(spare)


func _render_ammo(spare_shown: int) -> void:
	var digits: int = maxi(1, (_ammo_row.get_cell_count() - 1) / 2)
	var cap: int = int(pow(10.0, digits)) - 1
	_ammo_row.set_text("%d/%s" % [clampi(_ammo_mag, 0, cap), "∞" if _ammo_spare < 0 else str(clampi(spare_shown, 0, cap))])


## Redraws the slot row: the active slot highlighted, filled slots with number and short name, empty ones dimmed
## with a dash.
func _refresh_slots() -> void:
	var slots: GunSlotsData = _slots_data()
	for i: int in _slot_labels.size():
		var gun: GunData = holder.get_slot_data(i)
		var active: bool = holder.current_index == i
		var text: String = slots.empty_slot_text
		if gun != null:
			text = gun.short_name if gun.short_name != "" else gun.display_name.to_upper()
			if holder.get_slot_grade(i) == Gun.Grade.JACKPOT and slots.overdose_slot_mark != "":
				text += " " + slots.overdose_slot_mark
		var pips: String = slots.get_pips_text(_pips_shown(i, slots)) if gun != null else ""
		_slot_labels[i].text = "%d %s%s" % [i + 1, text, " " + pips if pips != "" else ""]
		_fit_slot_label(_slot_labels[i], slots)
		var color: Color = data.dim_color
		if gun != null:
			color = data.highlight_color if active else data.label_color
			var tier_color: Color = slots.get_tier_color(gun.gun_id)
			if tier_color.a > 0.0:
				color = tier_color if active else tier_color * Color(slots.slot_inactive_tier_scale, slots.slot_inactive_tier_scale, slots.slot_inactive_tier_scale, 1.0)
		var overdose: OverdoseFeelData = slots.overdose_feel
		var overdosed: bool = gun != null and overdose != null and holder.get_slot_grade(i) == Gun.Grade.JACKPOT
		if overdosed:
			color = overdose.hud_label_color
		_slot_labels[i].add_theme_color_override(&"font_color", color)
		_slot_cells[i].fill_color = overdose.hud_fill_color if overdosed else (slots.slot_active_fill if active else slots.slot_idle_fill)
		_shown_gun[i] = gun.gun_id if gun != null else &""
		_shown_grade[i] = int(holder.get_slot_grade(i)) if gun != null else 0


## Pips of slot i to draw: the full grade, or the count the upgrade fill has reached.
func _pips_shown(i: int, slots: GunSlotsData) -> int:
	if _pip_age[i] >= 0.0:
		return _pip_last[i]
	return slots.get_pip_count(int(holder.get_slot_grade(i)))


## A slot's grade changed. A carried gun whose grade rose (the slot machine's upgrade) flashes its slot and fills its
## pips one by one; a new gun's grade (the slot was just redrawn with it) only redraws.
func _on_grade_changed(slot: int, grade: Gun.Grade) -> void:
	var slots: GunSlotsData = _slots_data()
	var gun: GunData = holder.get_slot_data(slot) if slot >= 0 and slot < _shown_gun.size() else null
	if gun != null and _shown_gun[slot] == gun.gun_id and int(grade) > _shown_grade[slot]:
		_slot_flash[slot] = slots.upgrade_flash_seconds
		_slot_flash_total[slot] = slots.upgrade_flash_seconds
		_slot_flash_color[slot] = slots.upgrade_flash_color
		var from: int = slots.get_pip_count(_shown_grade[slot])
		var to: int = slots.get_pip_count(int(grade))
		if to > from:
			_pip_age[slot] = 0.0
			_pip_from[slot] = from
			_pip_to[slot] = to
			_pip_last[slot] = from
		if grade == Gun.Grade.JACKPOT:
			# A carried gun Overdosed where it is gets no acquire banner: show its new name now.
			_show_banner(slots.get_gun_name(gun, grade), slots, _banner_color_for(grade, slots))
	_refresh_slots()


## Shrinks a slot label from its theme font size down to slots.slot_font_min_size until its text fits the slot.
## The width is the room the cell gives the label (its anchors and offsets), not label.size: a Label grows to its
## text's width, so its own size never shows the overflow.
func _fit_slot_label(label: Label, slots: GunSlotsData) -> void:
	label.remove_theme_font_size_override(&"font_size")
	var size_px: int = label.get_theme_font_size(&"font_size")
	var min_px: int = maxi(1, roundi(slots.slot_font_min_size))
	var font: Font = label.get_theme_font(&"font")
	var cell: Control = label.get_parent() as Control
	var width: float = label.size.x
	if cell != null:
		width = cell.size.x * (label.anchor_right - label.anchor_left) + label.offset_right - label.offset_left
	if width > 1.0 and font != null:
		while size_px > min_px and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			size_px -= 1
	label.add_theme_font_size_override(&"font_size", size_px)


## A gun was given: its slot flashes and its name shows big for a moment.
func _on_gun_acquired(gun_data: GunData, slot: int) -> void:
	var slots: GunSlotsData = _slots_data()
	if slot >= 0 and slot < _slot_flash.size():
		_slot_flash[slot] = slots.slot_flash_seconds
		_slot_flash_total[slot] = slots.slot_flash_seconds
		_slot_flash_color[slot] = slots.slot_flash_color
	var grade: Gun.Grade = holder.get_slot_grade(slot)
	_show_banner(slots.get_gun_name(gun_data, grade), slots, _banner_color_for(grade, slots))


## Banner colour of a gun with this grade: the Overdose colour for an Overdosed gun, else none (the usual colour).
func _banner_color_for(grade: Gun.Grade, slots: GunSlotsData) -> Color:
	if grade == Gun.Grade.JACKPOT and slots.overdose_feel != null:
		return slots.overdose_feel.banner_color
	return Color(0.0, 0.0, 0.0, 0.0)


## Tints the cell of an Overdosed gun with the Overdose colour, pulsing with the heart rate; any other cell is plain.
## Only called while the slot's upgrade flash is over, so the flash plays first and the glow takes over after it.
func _apply_overdose_glow(slot: int, slots: GunSlotsData) -> void:
	var overdose: OverdoseFeelData = slots.overdose_feel
	var overdosed: bool = overdose != null and holder.get_slot_data(slot) != null \
			and holder.get_slot_grade(slot) == Gun.Grade.JACKPOT
	if not overdosed:
		if _slot_cells[slot].modulate != Color.WHITE:
			_slot_cells[slot].modulate = Color.WHITE
		return
	var intensity: float = lerpf(overdose.hud_glow_min_intensity, 1.0, overdose.get_pulse(_od_beats))
	_slot_cells[slot].modulate = Color.WHITE.lerp(overdose.hud_glow_color * overdose.hud_glow_gain, intensity)


## Shows the big gun-name banner with this text.
func _show_banner(text: String, slots: GunSlotsData, color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	_banner.text = text
	_banner.add_theme_color_override(&"font_color", color if color.a > 0.0 else slots.banner_color)
	_banner.visible = true
	_banner.modulate = Color.WHITE
	_banner_left = slots.banner_seconds + slots.banner_fade_seconds


## An ammo pickup filled a slot: a "+N" rises from it, and the spare of the gun in hand rolls up.
func _on_ammo_gained(gun_id: StringName, slot: int, amount: int) -> void:
	var slots: GunSlotsData = _slots_data()
	if slot >= 0 and slot < _slot_cells.size() and ammo_pop_scene != null:
		var pop: Label = ammo_pop_scene.instantiate() as Label
		pop.text = "+%d" % amount
		_slot_cells[slot].add_child(pop)
		_pops.append({&"label": pop, &"age": 0.0})
	if gun_id == _gun_id:
		_roll_from = _ammo_spare - amount
		_roll_left = slots.ammo_roll_seconds
		_render_ammo(_roll_from)


## Per-frame slot flash, "+N" rise, name banner fade and spare roll-up (real time, so hitstop does not stall them).
func _tick_gun_effects(delta: float) -> void:
	for kind: StringName in _count_punch.keys():
		var row: Control = _count_rows.get(kind) as Control
		var left: float = maxf(0.0, _count_punch[kind] - delta)
		_count_punch[kind] = left
		if row != null:
			row.pivot_offset = row.size * 0.5
			var u: float = left / maxf(data.count_punch_seconds, 0.001)
			row.scale = Vector2.ONE * lerpf(1.0, data.count_punch_scale, u)
	var slots: GunSlotsData = _slots_data()
	if slots.overdose_feel != null and heart != null:
		_od_beats += delta * slots.overdose_feel.beats_per_second(heart.get_rate())
	for i: int in _slot_flash.size():
		if _slot_flash[i] <= 0.0:
			_apply_overdose_glow(i, slots)
		if _slot_flash[i] > 0.0:
			_slot_flash[i] = maxf(0.0, _slot_flash[i] - delta)
			var t: float = _slot_flash[i] / maxf(_slot_flash_total[i], 0.001)
			var flash: Color = Color.WHITE.lerp(_slot_flash_color[i] * 2.2, t)
			_slot_cells[i].modulate = flash
		if _pip_age[i] >= 0.0:
			_pip_age[i] += delta
			var shown: int = mini(_pip_from[i] + int(_pip_age[i] / maxf(slots.pip_step_seconds, 0.001)), _pip_to[i])
			if shown != _pip_last[i]:
				_pip_last[i] = shown
				if shown >= _pip_to[i]:
					_pip_age[i] = -1.0
				_refresh_slots()
	for k: int in range(_pops.size() - 1, -1, -1):
		var pop: Dictionary = _pops[k]
		var label: Label = pop[&"label"] as Label
		var age: float = (pop[&"age"] as float) + delta
		pop[&"age"] = age
		if not is_instance_valid(label) or age >= slots.pop_seconds:
			if is_instance_valid(label):
				label.queue_free()
			_pops.remove_at(k)
			continue
		var t: float = age / slots.pop_seconds
		var cell: Control = label.get_parent() as Control
		var lift: float = (cell.size.y * 0.9 if cell != null else 0.0) + slots.pop_rise * t
		label.offset_top = -lift
		label.offset_bottom = -lift
		label.modulate.a = 1.0 - smoothstep(0.5, 1.0, t)
	if _banner_left > 0.0:
		_banner_left = maxf(0.0, _banner_left - delta)
		if _banner_left <= slots.banner_fade_seconds:
			_banner.modulate.a = _banner_left / maxf(slots.banner_fade_seconds, 0.001)
		if _banner_left <= 0.0:
			_banner.visible = false
	if _roll_left > 0.0:
		_roll_left = maxf(0.0, _roll_left - delta)
		var u: float = 1.0 - _roll_left / maxf(slots.ammo_roll_seconds, 0.001)
		_render_ammo(roundi(lerpf(float(_roll_from), float(_ammo_spare), smoothstep(0.0, 1.0, u))))


## Face level 0 (sleepy) to face_from_bpm.size() (panicked) by heart-rate band (story 072). A rising rate changes the
## face at the band's bound; a falling one only face_hysteresis_bpm below it.
func _update_face(rate: float) -> void:
	var rising: int = _face_level_for(rate)
	var falling: int = _face_level_for(rate + data.face_hysteresis_bpm)
	if rising > _face_level:
		_face_level = rising
	elif falling < _face_level:
		_face_level = falling
	_face.texture = _face_textures[_face_level]


## How many of the face_from_bpm bounds [param rate] has reached.
func _face_level_for(rate: float) -> int:
	var level: int = 0
	for from_bpm: float in data.face_from_bpm:
		if rate >= from_bpm:
			level += 1
	return level
