class_name SlotResult
extends RefCounted
## The whole outcome of one slot machine pull (story 030), decided before the reels spin: the gun that wins, its
## tier and grade, and the grid built to show exactly that. Made by SlotPull.pull; read-only for everyone else.

## The winning gun's entry (its GunData is entry.gun).
var entry: WeaponBoxEntry
## Tier drawn (0-based; equals entry.tier).
var tier: int = 0
## Grade drawn. The grid evaluates to exactly this grade.
var grade: Gun.Grade = Gun.Grade.PLAIN
## The gun ids on the 9 cells, row-major: cell index = row * reel_count + reel.
var grid: Array[StringName] = []
## Icons of the winner in the grid (strictly more than any other gun's).
var winner_count: int = 0
## The grid read back: counted lines (evaluation.full_lines), pairs (evaluation.pairs) and cells (evaluation.cells).
var evaluation: SlotEvaluation
