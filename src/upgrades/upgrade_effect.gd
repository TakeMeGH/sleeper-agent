class_name UpgradeEffect
extends Resource
## One stat change of an upgrade card (story 038). Pure data plus the level math; it never writes to
## any resource. RunUpgrades.modify applies it where a system reads the stat.

## How an effect combines with the base value.
enum Mode {
	## base + per_level * level
	ADD,
	## base * (1.0 + per_level * level)
	SCALE,
}

## Stat key the owning system asks RunUpgrades for, for example "heart.drop_per_second".
@export var stat: StringName = &""
## ADD or SCALE.
@export var mode: Mode = Mode.ADD
## Added (ADD) or fractional change (SCALE, 0.1 = +10 %) per level; negative lowers the value.
@export var per_level: float = 0.0
@export_group("Card text only")
## Shared resource whose value this effect changes, read-only, so the card can show absolute numbers.
## Leave null when the card should show the relative change (per-gun values, exports on a node, arrays).
@export var base_resource: Resource
## Property of base_resource this effect changes. Must be a single number.
@export var base_property: StringName = &""


## base with this effect applied at level (level 0 returns base unchanged).
func apply(base: float, level: int) -> float:
	if mode == Mode.ADD:
		return base + per_level * level
	return base * (1.0 + per_level * level)
