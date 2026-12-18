class_name BalanceDebug
extends Node
## The Balance page of the debug panel (F1), for trying out how much players lean on the slot machine. Three knobs:
##
## 1. Loadout: Free slots and Pistol fixed set GunSlotsData.slot_count and pistol_fixed (set_loadout). Pistol + 1 free,
##    pistol + 2 free (the game as shipped), 2 free starting with the pistol, 1 free starting with the pistol. The
##    slots are built when a run starts, so a change applies from the next run: the Next run read-out says what it
##    will be, and Restart run starts one at once (solo only).
## 2. Enemy health x: WaveData.health_multiplier, a data entry in assets/data/debug/debug_panel.tres.
## 3. Max ammo %: GunSlotsData.max_spare_percent, a data entry there too; carried guns follow it at once.
##
## The heart's rows share the page (no Heart tab of their own): the Heart rate read-out (Cheats, CheatData.readout_page)
## and Fall per second and Drop per damage (data entries in debug_panel.tres).
##
## Nothing here exists unless the debug panel does (debug builds, and release builds while CheatData.enabled_in_release).
## Tuned values last until the game is closed (restart and main menu included): the resources are held here, as the
## panel holds the ones its data entries tune.

## Texts and ranges of the rows.
@export var data: BalanceDebugData
## The slots' data the player's WeaponHolder reads (assets/data/weapons/gun_slots.tres).
@export var slots_data: GunSlotsData
## Restart run calls its restart_run (the same fade and reload as the results' Restart button).
@export var run_end_screen: RunEndScreen
## The run: Restart run is greyed out once it has ended.
@export var run_state: RunState

## The resources tuned here, held for as long as the game runs (see DebugPanel._held_resources).
static var _held_resources: Array[Resource] = []

## The loadout this run was built with (slots_data as it was when the run started).
var _run_free_slots: int = 0
var _run_pistol_fixed: bool = true
var _restarting: bool = false


func _ready() -> void:
	if slots_data == null or data == null:
		return
	_run_free_slots = slots_data.get_free_slot_count()
	_run_pistol_fixed = slots_data.pistol_fixed
	var panel: DebugPanel = DebugPanel.find_for(self)
	if panel == null:
		return
	if not _held_resources.has(slots_data):
		_held_resources.append(slots_data)
	panel.add_number(data.page, data.free_slots_label, _get_free_slots, _set_free_slots,
			float(data.min_free_slots), float(data.max_free_slots), 1.0, self)
	panel.add_toggle(data.page, data.pistol_fixed_label, _is_pistol_fixed, _set_pistol_fixed, self)
	panel.add_readout(data.page, data.next_run_label, get_next_run_text, self)
	panel.add_button(data.page, data.restart_label, restart_run, self, get_restart_blocked_reason)


## The loadout the next run starts with, as the Next run read-out shows it.
func get_next_run_text() -> String:
	var text: String = _describe(slots_data.get_free_slot_count(), slots_data.pistol_fixed)
	if slots_data.get_free_slot_count() != _run_free_slots or slots_data.pistol_fixed != _run_pistol_fixed:
		text += data.restart_hint
	return text


## "" while Restart run may act; else why not (the panel greys the button out with this as the tooltip).
func get_restart_blocked_reason() -> String:
	if WorldTimeScale.is_online():
		return data.restart_online_reason
	if run_state != null and run_state.has_ended():
		return data.restart_ended_reason
	if _restarting:
		return data.restart_busy_reason
	return ""


## Starts a fresh run now, as the results' Restart does, so a loadout change applies. Ignored while blocked.
func restart_run() -> void:
	if run_end_screen == null or get_restart_blocked_reason() != "":
		return
	_restarting = true
	var panel: DebugPanel = DebugPanel.find_for(self)
	if panel != null:
		panel.close()
	run_end_screen.restart_run()


func _describe(free_slots: int, fixed: bool) -> String:
	return (data.fixed_format if fixed else data.loose_format) % free_slots


func _get_free_slots() -> float:
	return float(slots_data.get_free_slot_count())


func _set_free_slots(value: float) -> void:
	slots_data.set_loadout(clampi(roundi(value), data.min_free_slots, data.max_free_slots), slots_data.pistol_fixed)


func _is_pistol_fixed() -> bool:
	return slots_data.pistol_fixed


func _set_pistol_fixed(fixed: bool) -> void:
	slots_data.set_loadout(slots_data.get_free_slot_count(), fixed)
