class_name BalanceDebugData
extends Resource
## Texts and ranges of the Balance page of the debug panel (BalanceDebug): the loadout rows, the read-out of the
## loadout the next run starts with, and the Restart run button. The page's two number rows, Enemy health x and Max
## ammo %, are data entries in assets/data/debug/debug_panel.tres.

## Page (tab) of the debug panel the rows go on.
@export var page: StringName = &"Balance"

@export_group("Loadout")
@export var free_slots_label: String = "Free slots"
## Fewest and most free gun slots the Free slots row allows (the pistol's own slot not counted).
@export_range(1, 8) var min_free_slots: int = 1
@export_range(1, 8) var max_free_slots: int = 2
@export var pistol_fixed_label: String = "Pistol fixed"
@export var next_run_label: String = "Next run"
## Read-out of a loadout with the pistol fixed; one %d for the free slots.
@export var fixed_format: String = "pistol + %d free"
## Read-out of a loadout with the pistol loose; one %d for the free slots.
@export var loose_format: String = "%d free, starts with pistol"
## Added after the read-out while the next run's loadout differs from this run's.
@export var restart_hint: String = "  (restart to apply)"

@export_group("Restart")
@export var restart_label: String = "Restart run"
## Tooltips of the greyed-out Restart run button: online, after the run ended (the results have their own restart),
## while a restart is under way.
@export var restart_online_reason: String = "Restart is solo only."
@export var restart_ended_reason: String = "The run has ended."
@export var restart_busy_reason: String = "A restart is under way."
