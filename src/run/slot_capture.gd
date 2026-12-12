class_name SlotCapture
extends Node
## Debug-only capture driver for story 030 (child of a capture scene that instances game.tscn): stands the player
## in front of the slot machine and shows one state of it. Forces a grade by searching seeds with a throwaway
## SlotPull, then seeds the box with it. Not used by the game.

var _frame: int = 0
var _game: LevelRotation
var _done: bool = false
var _interactor: Interactor
var _post: int = 0
var _hud: Hud
var _hud_gun: StringName = &""
## What to show: &"idle", &"spin", &"result" (a pull of want_grade), &"upgrade" (take prompt, gun carried) or &"hud".
## Story 031 cue modes (each stops the pull at an exact moment read from the cues' plan): &"cue_lever" (lever down
## before the buy), &"cue_spin" (bulbs chasing), &"cue_tease" (a pull whose last reel can still complete a line),
## &"cue_count" (count part-way), &"cue_line" (a line bar drawn), &"cue_grade" (the grade word popped), &"cue_t5"
## (a tier 5 landing; the tier row is forced in memory only) and &"hud_upgrade" (a carried gun upgraded, pips mid-fill).
@export var mode: StringName = &"idle"
## Grade the pull must have (Gun.Grade index) for result / upgrade / hud modes.
@export var want_grade: int = 0
## Smallest tier of the pulled gun the seed search accepts.
@export var min_tier: int = 0
## Gun the seed search must land (story 035 captures). Empty = any gun.
@export var want_gun: StringName = &""


func _ready() -> void:
	_game = get_parent() as LevelRotation


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if _done and _interactor != null:
		_interactor.update(0.0, false)
		return
	if _done:
		_post += 1
		if mode == &"hud_upgrade" and _post == 4 and _hud != null:
			_hud.holder.upgrade_gun(_hud_gun, Gun.Grade.LINE)
			_hud._tick_gun_effects(_hud.holder.slots_data.pip_step_seconds * 1.5)
			_hud.set_process(false)
		return
	if _done or not _game.is_level_ready() or _frame < 30:
		return
	_done = true
	var level: Node = _game.get_level()
	var box: WeaponBox = level.find_children("*", "WeaponBox", true, false)[0] as WeaponBox
	var player: PlayerController = _game.player as PlayerController
	var head: Node3D = player.get_node("Head")
	var take: bool = mode == &"upgrade"
	var from: Vector3 = box.to_global(Vector3(0.0, 0.0, -1.5 if take else -2.8))
	var target: Vector3 = box.global_position + Vector3(0.0, 0.9 if take else 1.5, 0.0)
	if mode == &"idle":
		target = box.global_position + Vector3(0.0, 1.1, 0.0)
	player.global_position = from
	var dir: Vector3 = target - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	head.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	if mode == &"idle":
		return
	var holder: WeaponHolder = player.weapon_holder
	if mode == &"cue_lever":
		box.get_cues().set_lever_target_for_test(0.9)
		return
	if mode == &"hud_upgrade":
		var carried: SlotResult = _find(box, 1, 1, &"")
		holder.give_gun(carried.entry.gun, false, Gun.Grade.PLAIN)
		_hud_gun = carried.entry.gun.gun_id
		_hud = _game.find_children("*", "Hud", true, false)[0] as Hud
		return
	if String(mode).begins_with("cue_"):
		_run_cue(box, holder)
		return
	if mode == &"hud":
		var pair: SlotResult = _find(box, 1, 1, &"")
		var line: SlotResult = _find(box, 2, 2, pair.entry.gun.gun_id)
		holder.give_gun(pair.entry.gun, false, Gun.Grade.PAIR)
		holder.give_gun(line.entry.gun, false, Gun.Grade.LINE)
		return
	var found: SlotResult = _find(box, want_grade, min_tier, &"")
	if mode == &"spin":
		found = _find(box, 1, min_tier, &"")
	if take:
		holder.give_gun(found.entry.gun, false, Gun.Grade.PLAIN)
		_interactor = _game.get_node("Player/Head/Camera3D/Interactor") as Interactor
		_interactor.set_physics_process(false)
		_interactor.set_process(false)
	var wallet: PointsWallet = _game.run_state.get_wallet()
	wallet.reset(2000)
	box.buy(BuyContext.new(wallet, holder, null))
	box.set_process(false)
	if mode == &"spin":
		box._process(2.4)
		return
	box._process(box.box_data.roll_seconds + 0.1)
	box._process(1.0)


## Seeds the box with the first seed whose pull has the grade, a tier of at least min_tier, is want_gun when set and is
## not skip_id; returns that pull.
func _find(box: WeaponBox, grade: int, tier_min: int, skip_id: StringName) -> SlotResult:
	for seed_try: int in range(1, 5000):
		var probe_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		probe_rng.seed = seed_try
		var r: SlotResult = SlotPull.new(box.box_data, probe_rng).pull()
		if r != null and int(r.grade) == grade and r.tier >= tier_min and r.entry.gun.gun_id != skip_id \
				and (want_gun == &"" or r.entry.gun.gun_id == want_gun):
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = seed_try
			box.set_rng(rng)
			return r
	return null


## Buys with a decided pull and plays the cues to the moment the mode asks for, by hand (the box does not process).
func _run_cue(box: WeaponBox, holder: WeaponHolder) -> void:
	var data: WeaponBoxData = box.box_data
	if mode == &"cue_t5":
		# Capture only, in memory: the level-0 tier row can never pull tier 5, so the row is made to.
		var row: SlotChanceRow = data.tier_chance_rows[0]
		var forced: PackedFloat32Array = PackedFloat32Array()
		forced.resize(row.chances.size())
		forced[forced.size() - 1] = 1.0
		row.chances = forced
	var found: SlotResult
	if mode == &"cue_tease":
		found = _find_tease(box)
	elif mode == &"cue_spin":
		found = _find(box, 1, min_tier, &"")
	else:
		found = _find(box, want_grade, min_tier, &"")
	var wallet: PointsWallet = _game.run_state.get_wallet()
	wallet.reset(2000)
	box.buy(BuyContext.new(wallet, holder, null))
	box.set_process(false)
	var cues: SlotCues = box.get_cues()
	var last: int = data.reel_count - 1
	var target: float = 0.0
	match mode:
		&"cue_spin":
			target = data.reel_stop_times[0] * 0.5
		&"cue_tease":
			# The last reel is the only one left and the tease is at full strength.
			target = data.reel_stop_times[last - 1] + data.cues.tease_fade_in_seconds + 0.35
		&"cue_count":
			target = cues._count_start + (data.reel_count * data.row_count) * 0.6 * cues._count_step
		&"cue_line":
			target = cues._item_start + cues._item_step * 0.8
		&"cue_grade":
			target = cues._grade_start + data.cues.grade_pop_seconds * 0.5
		&"cue_t5", &"cue_jackpot_burst":
			target = cues.get_end_time()
	_advance(box, target)
	if mode == &"cue_t5" or mode == &"cue_jackpot_burst":
		box._process(0.02)
		box._process(data.cues.burst_seconds * 0.4)


## Advances the box's world time to `age` seconds since the buy: one long step, then a few frame-sized ones so the
## delta-driven parts (the grade pop) are mid-motion.
func _advance(box: WeaponBox, age: float) -> void:
	var tail: float = 0.1
	box._process(maxf(age - tail, 0.0))
	for i: int in 6:
		box._process(tail / 6.0)


## Seeds the box with the first pull whose last reel can still complete a line (the first reels show the winner on a line).
func _find_tease(box: WeaponBox) -> SlotResult:
	var data: WeaponBoxData = box.box_data
	for seed_try: int in range(1, 5000):
		var probe_rng: RandomNumberGenerator = RandomNumberGenerator.new()
		probe_rng.seed = seed_try
		var r: SlotResult = SlotPull.new(data, probe_rng).pull()
		if r == null or r.grade != Gun.Grade.PLAIN and r.grade != Gun.Grade.PAIR:
			continue
		for line: PackedInt32Array in data.lines:
			var open: bool = true
			for cell: int in line:
				if cell % data.reel_count < data.reel_count - 1:
					open = open and r.grid[cell] == r.entry.gun.gun_id
			if open:
				var rng: RandomNumberGenerator = RandomNumberGenerator.new()
				rng.seed = seed_try
				box.set_rng(rng)
				return r
	return null
