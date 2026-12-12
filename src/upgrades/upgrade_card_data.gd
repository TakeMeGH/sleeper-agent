class_name UpgradeCardData
extends Resource
## One upgrade card (story 038): identity, card text and the effects per level. Shared data, never
## mutated at run time; the level lives in RunUpgrades.

## Stable key, for example "slow_burn".
@export var id: StringName = &""
## Card title in upper case, for example "SLOW BURN".
@export var display_name: String = ""
## Group of the card: heart, substances, abilities, guns or points.
@export var category: StringName = &""
## Card icon (drawn in a later stage).
@export var icon: Texture2D
## Highest level the upgrade can reach; a card at its maximum leaves the draw.
@export var max_level: int = 3
## Draw weight; a card is drawn in proportion to it.
@export var weight: float = 1.0
## Stat changes applied per level.
@export var effects: Array[UpgradeEffect] = []
## One-line template for the card. Placeholders, in braces, filled by describe():
## {before} and {after} (effect 0): the value now and after the pick, absolute; only for an effect with a base_resource.
## {change} (effect 0): the change of this one pick, relative in percent for SCALE (0.2 per level gives 20),
## absolute for ADD (sign dropped, write "+" or "less" in the text).
## Effect n above 0 uses the same names with the suffix _n: {before_1}, {after_1}, {change_1}.
@export_multiline var description: String = ""


## Title with the level after the pick in Roman numerals, for example "SLOW BURN II".
func get_title(level_after_pick: int) -> String:
	return "%s %s" % [display_name, _to_roman(level_after_pick)]


## The card line with its placeholders filled, for a pick that takes the upgrade to level_after_pick.
## Absolute numbers (base_resource set) compare the value at level_after_pick - 1 with level_after_pick.
func describe(level_after_pick: int) -> String:
	var values: Dictionary = {}
	for i: int in effects.size():
		var effect: UpgradeEffect = effects[i]
		var suffix: String = "" if i == 0 else "_%d" % i
		if effect.base_resource != null:
			var base: float = float(effect.base_resource.get(effect.base_property))
			values["before" + suffix] = _format(effect.apply(base, level_after_pick - 1))
			values["after" + suffix] = _format(effect.apply(base, level_after_pick))
		var change: float = absf(effect.per_level)
		if effect.mode == UpgradeEffect.Mode.SCALE:
			change *= 100.0
		values["change" + suffix] = _format(change)
	return description.format(values)


func _format(value: float) -> String:
	return String.num(value, 2).trim_suffix(".0")


func _to_roman(level: int) -> String:
	const NUMERALS: PackedStringArray = ["", "I", "II", "III"]
	return NUMERALS[level] if level < NUMERALS.size() else str(level)
