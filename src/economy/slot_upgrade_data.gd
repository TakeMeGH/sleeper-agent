class_name SlotUpgradeData
extends BuyStationData
## One luck upgrade of the slot machine (story 033): Tier Luck or Line Luck. Names the upgrade, its colour, the
## price of each level, the highest level, which chance table it moves (tiers or grades) and which chance its
## prompt shows. The inherited item_name is the upgrade's name on the prompt. Every value lives in data.

## Which of the machine's chance tables the upgrade selects a row of.
enum Table { TIER, GRADE }

@export_group("Upgrade")
## Id the run keeps the level under (RunState.get_slot_upgrade_level).
@export var upgrade_id: StringName = &"tier_luck"
## The colour of the button and of everything the feel layer shows for this upgrade.
@export var color: Color = Color(1.0, 0.8, 0.2, 1.0)
## Price of reaching level 1, 2, ... (one entry per level).
@export var prices: PackedInt32Array = PackedInt32Array()
## Highest level; prices needs this many entries and the chance table this many rows after the first.
@export var max_level: int = 0
@export var table: Table = Table.TIER

@export_group("Prompt")
## Roman numeral of level 1, 2, ... (the level being bought is shown).
@export var numerals: PackedStringArray = PackedStringArray(["I", "II", "III", "IV"])
## First prompt line: {name} is item_name, {level} the numeral of the level being bought.
@export var name_format: String = "{name} {level}"
## Name of the chance the prompt shows ("Legendary", "Line") and its index in the table's row (tier or grade index).
@export var change_label: String = "Legendary"
@export var change_index: int = 4
## Second prompt line: {label}, {from} and {to} (whole percent).
@export var change_format: String = "{label} {from} % → {to} %"
## Refusal and prompt line of a maxed upgrade.
@export var maxed_text: String = "MAXED"

@export_group("Pips")
## One pip per level sits above the button. Size and spacing of a pip (m), and the row's centre (button-local; +Z is
## toward the cabinet, so a small positive z sits just proud of the front face).
@export var pip_size: Vector3 = Vector3(0.055, 0.04, 0.02)
@export var pip_spacing: float = 0.065
@export var pip_offset: Vector3 = Vector3(0.0, 0.115, 0.02)
## Emission energy of a lit pip, and of a dim one with its albedo scale (a share of the colour).
@export var pip_lit_energy: float = 3.0
@export var pip_dim_energy: float = 0.25
@export var pip_dim_albedo_scale: float = 0.2
## The new pip pops: starts this many times its size and settles in pip_pop_seconds, its emission starting at
## pip_pop_energy and falling to pip_lit_energy.
@export var pip_pop_scale: float = 2.2
@export var pip_pop_seconds: float = 0.35
@export var pip_pop_energy: float = 9.0

@export_group("Button flash")
## A buy lights the button: its emission starts at this energy and falls to its resting energy over the seconds.
@export var button_flash_energy: float = 6.0
@export var button_flash_seconds: float = 0.7


## Price of the next level when the upgrade stands at level (0 when maxed).
func get_price_at(level: int) -> int:
	if level < 0 or level >= max_level or level >= prices.size():
		return 0
	return prices[level]


## Numeral of a level (1-based), or its number when the list is too short.
func get_numeral(level: int) -> String:
	return numerals[level - 1] if level >= 1 and level <= numerals.size() else str(level)


## Problems with the values (empty when valid).
func get_problems() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if max_level < 1:
		out.append("%s: max_level must be at least 1" % upgrade_id)
	if prices.size() != max_level:
		out.append("%s: prices has %d entries, max_level is %d" % [upgrade_id, prices.size(), max_level])
	return out
