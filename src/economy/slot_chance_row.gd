class_name SlotChanceRow
extends Resource
## One row of chances of the slot machine (story 030): the chance of each tier, or of each grade, at one upgrade
## level. WeaponBoxData holds these as rows by level; a row must add up to 1 (100 %).

## Allowed distance of the row's sum from 1 before it is reported.
const SUM_TOLERANCE: float = 0.001

## Chance of each entry as a fraction (0.55 = 55 %), in tier order or in grade order.
@export var chances: PackedFloat32Array = PackedFloat32Array()

var _checked: bool = false


## The chances of the row. The first call reports (push_warning) a row that does not sum to 1.
func get_chances() -> PackedFloat32Array:
	if not _checked:
		_checked = true
		var sum: float = 0.0
		for c: float in chances:
			sum += c
		if absf(sum - 1.0) > SUM_TOLERANCE:
			push_warning("SlotChanceRow: chances add up to %.4f, not 1 (%s)" % [sum, str(chances)])
	return chances
