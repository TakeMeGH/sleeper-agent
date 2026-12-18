class_name WeaponBoxData
extends BuyStationData
## The weapon box, now the slot machine (stories 027 and 030): price (inherited), the pool with weights and tiers,
## the tier list, the grid and its lines, the tier and grade chances by level, the icon counts of each grade, the
## roll and offer times, and the look of the roll. Every value of the machine lives here.

## Fewest eligible guns a jackpot grid can be built with (the winner plus two other guns).
const POOL_MIN_GUNS: int = 3

@export_group("Pool")
@export var pool: Array[WeaponBoxEntry] = []
## The gun tiers in order (index 0 = T1 Common): name, colour and landing sting of each. The tier of a gun is
## WeaponBoxEntry.tier. The HUD reads a carried gun's tier colour from this same resource through get_tier_of.
@export var tiers: Array[GunTier] = []

@export_group("Grid")
## Reels (columns) and rows of the grid. A cell index is row * reel_count + reel.
@export var reel_count: int = 3
@export var row_count: int = 3
## The lines that count, each a list of cell indices in order along the line (neighbours on the line are
## neighbours in the list): the 3 rows and the 2 diagonals. Columns are not lines.
@export var lines: Array[PackedInt32Array] = [
	PackedInt32Array([0, 1, 2]), PackedInt32Array([3, 4, 5]), PackedInt32Array([6, 7, 8]),
	PackedInt32Array([0, 4, 8]), PackedInt32Array([2, 4, 6]),
]
## The jackpot grid shapes (story 032): each is a list of indices into `lines` that are all full of the winner.
## Two rows, a row and a diagonal, both diagonals (an X), all nine (every line).
@export var jackpot_shapes: Array[PackedInt32Array] = [
	PackedInt32Array([0, 1]), PackedInt32Array([0, 2]), PackedInt32Array([1, 2]),
	PackedInt32Array([0, 3]), PackedInt32Array([0, 4]), PackedInt32Array([1, 3]),
	PackedInt32Array([1, 4]), PackedInt32Array([2, 3]), PackedInt32Array([2, 4]),
	PackedInt32Array([3, 4]),
	PackedInt32Array([0, 1, 2, 3, 4]),
]
## Weight of each jackpot shape, same order. Each of the four kinds (two rows, row + diagonal, X, all nine) totals 12.
@export var jackpot_shape_weights: PackedFloat32Array = PackedFloat32Array([4, 4, 4, 2, 2, 2, 2, 2, 2, 12, 12])
## Fewest full lines of the winner that make a jackpot.
@export var jackpot_min_lines: int = 2
## Fewest icons of the winner a grid of each grade shows (index = Gun.Grade: plain, pair, line, jackpot).
@export var grade_min_icons: PackedInt32Array = PackedInt32Array([3, 3, 3, 5])
## Weight of showing min, min + 1, min + 2 ... icons of the winner, per grade (same order as grade_min_icons).
@export var grade_icon_weights: Array[PackedFloat32Array] = [
	PackedFloat32Array([6.0, 3.0, 1.0]), PackedFloat32Array([5.0, 3.0, 2.0]),
	PackedFloat32Array([5.0, 3.0, 2.0]), PackedFloat32Array([6.0, 3.0, 1.0]),
]
## Tries of the random grid builders before the fixed build takes over (so a pull can never loop forever).
@export var max_grid_attempts: int = 200

@export_group("Odds")
## Tier chances by the run's tier-luck level: row 0 is level 0. A level above the last row uses the last row.
## Each row holds one chance per tier and adds up to 1; a tier at 0 never lands.
@export var tier_chance_rows: Array[SlotChanceRow] = []
## Grade chances by the run's line-luck level (plain, pair, line, jackpot), same row rules.
@export var grade_chance_rows: Array[SlotChanceRow] = []

## The two luck upgrades sold on the cabinet (story 033): the levels they reach select the rows above.
@export var tier_upgrade: SlotUpgradeData
@export var line_upgrade: SlotUpgradeData

@export_group("Timing")
## Seconds the models cycle (world time).
@export var roll_seconds: float = 4.0
## Seconds the landed gun can be taken (world time).
@export var offer_seconds: float = 8.0
## Seconds the lid takes to shut after an untaken offer or a take.
@export var close_seconds: float = 0.4
## Seconds the gun shows blinking at the end of the offer.
@export var blink_seconds: float = 2.0
@export var blink_hz: float = 6.0

@export_group("Reels")
## Seconds (from the start of the roll) at which reel 0, 1, 2 stop on the grid, left to right. Keep each below roll_seconds.
@export var reel_stop_times: PackedFloat32Array = PackedFloat32Array([2.0, 2.9, 3.7])
## Seconds a spinning cell shows one icon before it shows the next (the spin speed).
@export var reel_swap_interval: float = 0.07
## Centre of the 3 x 3 window in the box's local space (on the front, -Z, face; the glass of the window).
@export var reel_window_center: Vector3 = Vector3(0.0, 1.05, -0.352)
## Degrees the window leans back at its top (0 = a vertical window). The reels and the bulb ring lie in that plane
## (story 071: the artist's cabinet has a window that leans back about 7.4 degrees).
@export_range(0.0, 45.0, 0.1) var reel_window_lean_degrees: float = 0.0
## Size of one cell (m) and the gap between cells (m).
@export var reel_cell_size: Vector2 = Vector2(0.29, 0.24)
@export var reel_cell_gap: Vector2 = Vector2(0.015, 0.015)
## Width of the icon as a share of the cell width; the icon's height follows the icon texture's aspect.
@export_range(0.1, 1.0, 0.01) var reel_icon_width_share: float = 0.92
## Depth offsets (m, toward the viewer = -Z) of the backing plate and the icon from the window centre.
@export var reel_plate_depth: float = 0.004
@export var reel_icon_depth: float = 0.008
## Size in px of each rendered gun icon, the orthographic camera height (m) that frames the model, and the flat colour.
@export var icon_texture_size: Vector2i = Vector2i(256, 128)
@export var icon_ortho_height: float = 0.4
@export var icon_color: Color = Color(0.95, 0.95, 0.98, 1.0)
## Brightness of an icon while idle, spinning, and when the reels stopped on a winner or a loser.
@export_range(0.0, 1.0, 0.01) var icon_idle_brightness: float = 0.7
@export_range(0.0, 1.0, 0.01) var icon_spin_brightness: float = 0.85
@export_range(0.0, 1.0, 0.01) var icon_win_brightness: float = 1.0
@export_range(0.0, 1.0, 0.01) var icon_lose_brightness: float = 0.25
## Opacity of the tier-coloured backing plate: idle / spinning, a winner cell, a loser cell.
@export_range(0.0, 1.0, 0.01) var plate_alpha: float = 0.22
@export_range(0.0, 1.0, 0.01) var plate_win_alpha: float = 0.7
@export_range(0.0, 1.0, 0.01) var plate_lose_alpha: float = 0.08

@export_group("Feel")
## The feel layer's data (story 031): lever, spin, tease, count, pattern, bulbs, sounds. Null = no cue layer.
@export var cues: SlotCuesData

@export_group("Landed gun")
## Heights (box-local m) of the won gun above the cabinet (the slot_main model's dome tops out at 2.25; keep about half
## a metre over it) and sunk inside the cabinet.
@export var float_height: float = 2.4
@export var sunk_height: float = 1.2
@export var turn_degrees_per_second: float = 60.0
## Seconds the model takes to rise from the box to float_height as the lid opens.
@export var rise_seconds: float = 0.6
## Seconds the taken gun flies toward the player (fraction of the way set by fly_fraction).
@export var fly_seconds: float = 0.25
@export_range(0.0, 1.0, 0.05) var fly_fraction: float = 0.8

@export_group("Light")
@export var idle_light_color: Color = Color(1.0, 0.85, 0.5)
@export var idle_light_energy: float = 0.8
@export var roll_light_energy: float = 3.0
@export var landed_light_energy: float = 4.0
## Opacity of the light column while idle and while a gun is on offer (its colour is the idle or the tier colour).
@export_range(0.0, 1.0, 0.01) var column_alpha: float = 0.12
## Opacity of the tier-colour tint laid over the risen gun model.
@export_range(0.0, 1.0, 0.01) var gun_tint_alpha: float = 0.3
## Burst of light as the lid flips open on a buy: peak energy, fading to roll_light_energy over flash_seconds.
@export var flash_energy: float = 12.0
@export var flash_seconds: float = 0.35

@export_group("Box sounds")
@export var idle_loop: AudioStream
@export var idle_loop_volume: float = 0.2
@export var tick_clip: AudioStream
@export var tick_volume: float = 0.5
## Roll jingle, played once when the roll starts.
@export var jingle_clip: AudioStream
@export var jingle_volume: float = 0.5
@export var close_clip: AudioStream
@export var close_volume: float = 0.9

@export_group("Prompt")
## Refusal wording when no gun can land (the busy wording is refuse_unavailable_text). Unreachable while the
## pool has a gun, since carried guns can win too.
@export var refuse_empty_text: String = "NOTHING LEFT TO ROLL"
## Prompt name line during the offer of a gun the player does not carry; {gun} is the landed gun. No price is shown then.
@export var offer_prompt_format: String = "TAKE {gun}"
## Same, when the offered gun is carried at that moment (taking it refills and may upgrade it).
@export var upgrade_prompt_format: String = "UPGRADE {gun}"
## Same, when the offered gun is carried and the pull is a jackpot (taking it Overdoses it where it is).
@export var overdose_prompt_format: String = "OVERDOSE {gun}"
## Name of an Overdosed gun ({gun} is the gun's name): the offer label, the take prompt of a new gun, the banner, the HUD.
@export var overdosed_name_format: String = "OVERDOSED {gun}"
@export var offer_description: String = "Hold to take the gun"
## Same, when the offered gun is carried (taking it refills and may upgrade it).
@export var upgrade_description: String = "Hold to upgrade your gun"

@export_group("Offer label")
## The label over the risen gun: {tier} is the tier's name and {gun} the gun's name, both upper case.
@export var offer_label_format: String = "{tier} {gun}"
## Added to the label for a grade at or above offer_label_min_grade; {label} is the text above, {grade} the grade name.
@export var offer_label_grade_format: String = "{label} · {grade}"
## Player-facing grade names (index = Gun.Grade: plain, pair, line, jackpot).
@export var grade_names: PackedStringArray = PackedStringArray(["PLAIN", "PAIR", "LINE", "JACKPOT"])
## Lowest Gun.Grade index that shows its name on the label (1 = pair).
@export var offer_label_min_grade: int = 1


var _reported: bool = false


## Problems with the machine's data (empty when valid): chance rows of the wrong length or sum, shape weights that
## do not match the shapes, a pool too small for every grid, and the upgrades' own values.
func get_problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for i: int in tier_chance_rows.size():
		_check_row(out, "tier row %d" % i, tier_chance_rows[i], tiers.size())
	for i: int in grade_chance_rows.size():
		_check_row(out, "grade row %d" % i, grade_chance_rows[i], Gun.Grade.size())
	if jackpot_shape_weights.size() != jackpot_shapes.size():
		out.append("jackpot_shape_weights has %d entries, jackpot_shapes has %d" % [jackpot_shape_weights.size(), jackpot_shapes.size()])
	var eligible: int = WeaponBoxPool.new(pool).get_eligible().size()
	if eligible < POOL_MIN_GUNS:
		out.append("the pool has %d eligible guns, a jackpot grid needs at least %d" % [eligible, POOL_MIN_GUNS])
	for upgrade: SlotUpgradeData in [tier_upgrade, line_upgrade]:
		if upgrade == null:
			out.append("a luck upgrade is not set")
			continue
		out.append_array(upgrade.get_problems())
		var rows: int = tier_chance_rows.size() if upgrade.table == SlotUpgradeData.Table.TIER else grade_chance_rows.size()
		if rows != upgrade.max_level + 1:
			out.append("%s: max_level %d needs %d chance rows, there are %d" % [upgrade.upgrade_id, upgrade.max_level, upgrade.max_level + 1, rows])
	return out


## Reports get_problems once per load with push_warning (never crashes).
func report_problems() -> void:
	if _reported:
		return
	_reported = true
	for problem: String in get_problems():
		push_warning("WeaponBoxData: %s" % problem)


func _check_row(out: PackedStringArray, label: String, row: SlotChanceRow, expected: int) -> void:
	if row == null:
		out.append("%s is missing" % label)
		return
	if row.chances.size() != expected:
		out.append("%s has %d chances, needs %d" % [label, row.chances.size(), expected])
	var sum: float = 0.0
	for c: float in row.chances:
		sum += c
	if absf(sum - 1.0) > SlotChanceRow.SUM_TOLERANCE:
		out.append("%s adds up to %.4f, not 1" % [label, sum])


## Tier chances for a tier-luck level (a level above the last row uses the last row; empty when there are no rows).
func get_tier_chances(level: int) -> PackedFloat32Array:
	if tier_chance_rows.is_empty():
		return PackedFloat32Array()
	return tier_chance_rows[clampi(level, 0, tier_chance_rows.size() - 1)].get_chances()


## Grade chances for a line-luck level (a level above the last row uses the last row; empty when there are no rows).
func get_grade_chances(level: int) -> PackedFloat32Array:
	if grade_chance_rows.is_empty():
		return PackedFloat32Array()
	return grade_chance_rows[clampi(level, 0, grade_chance_rows.size() - 1)].get_chances()


## The tier at an index (clamped to the list), or null when there are no tiers.
func get_tier(index: int) -> GunTier:
	if tiers.is_empty():
		return null
	return tiers[clampi(index, 0, tiers.size() - 1)]


## Tier of a gun by its id, or -1 when the gun is not in the pool (the pistol). The HUD uses this with get_tier.
func get_tier_of(gun_id: StringName) -> int:
	for e: WeaponBoxEntry in pool:
		if e != null and e.gun != null and e.gun.gun_id == gun_id:
			return e.tier
	return -1


## The name of an Overdosed gun from the gun's (upper case) name.
func get_overdosed_name(gun_name: String) -> String:
	return overdosed_name_format.replace("{gun}", gun_name)


## The text of the offer label for a landed pull: "{tier} {gun}" plus the grade for a pair or better.
func get_offer_label(result: SlotResult) -> String:
	var tier: GunTier = get_tier(result.tier)
	var gun_name: String = result.entry.gun.display_name.to_upper()
	if result.grade == Gun.Grade.JACKPOT:
		gun_name = get_overdosed_name(gun_name)
	var text: String = offer_label_format.replace("{tier}", tier.display_name.to_upper() if tier != null else "") 			.replace("{gun}", gun_name).strip_edges()
	if result.grade != Gun.Grade.JACKPOT and int(result.grade) >= offer_label_min_grade and int(result.grade) < grade_names.size():
		text = offer_label_grade_format.replace("{label}", text).replace("{grade}", grade_names[result.grade])
	return text
