class_name DebugPanelData
extends Resource
## Story 070: tuning for the debug panel (DebugPanel): the order of its pages, the numbers it tunes with no code, how
## often it re-reads what it shows, and the inputs it holds while open.

## Tab order, left to right. A page not in this list goes after these, in the order it first got a row.
@export var page_order: Array[StringName] = [&"Cheats", &"Heart"]
## Numbers tuned straight on a resource: one entry is one slider row (see DebugValueEntry).
@export var entries: Array[DebugValueEntry] = []
## Real seconds between two reads of every row on the shown page while the panel is open (the toggles follow keys,
## the read-outs stay live).
@export var poll_seconds: float = 0.1
## Actions other systems read straight from Input (Shift, the two consume holds, fire), released when the panel opens
## and on each of their presses while it is open, as the online Esc menu does (CoopMenuData.blocked_actions).
@export var blocked_actions: Array[StringName] = [&"shift_ability", &"dose_cigarette", &"dose_coffee", &"fire"]
