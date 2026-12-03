class_name SlotEvaluation
extends RefCounted
## What a grid shows for one winning gun (story 030): the best grade and which cells and lines count.
## Made by SlotPull.evaluate; read-only for everyone else. Only the winner's icons count.

## Best grade the grid shows for the winner: plain (no pair), pair, line (one full line), jackpot (two or more).
var grade: Gun.Grade = Gun.Grade.PLAIN
## Icons of the winner in the whole grid.
var winner_count: int = 0
## Indices (into WeaponBoxData.lines) of the lines made only of the winner.
var full_lines: Array[int] = []
## Every pair: two winner icons side by side on a line, as the two cell indices in line order. The two neighbours
## inside a full line are pairs too.
var pairs: Array[Vector2i] = []
## The winner cells that count: every cell of a full line or of a pair, ascending, each once.
var cells: Array[int] = []
