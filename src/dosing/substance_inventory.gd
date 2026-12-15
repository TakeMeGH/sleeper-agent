class_name SubstanceInventory
extends Node
## Holds the player's coffee and cigarette counts and applies their heart-rate ramp while the
## matching input is held. Polls input (never consumes events), so firing and moving are unaffected.

const KIND_COFFEE: StringName = &"coffee"
const KIND_CIGARETTE: StringName = &"cigarette"
const KINDS: Array[StringName] = [KIND_COFFEE, KIND_CIGARETTE]
## Upgrade stat keys are the substance kind plus one of these suffixes (e.g. coffee.max_count).
const STAT_RAMP_SUFFIX: String = ".ramp_bpm_per_second"
const STAT_MAX_COUNT_SUFFIX: String = ".max_count"
## Card id whose pick grants one unit of every kind (story 038).
const CARD_DEEP_POCKETS: StringName = &"deep_pockets"

## Emitted when a count changes (use, add, cap).
signal count_changed(kind: StringName, count: int)
## Emitted when the player starts consuming a kind (button down with count > 0).
signal consume_started(kind: StringName)
## Emitted when consuming stops (released, ran out, or run ended).
signal consume_ended(kind: StringName)

## Heart rate that receives the ramp (injected in the scene, no singleton).
@export var heart_rate: HeartRate
## One SubstanceData per kind.
@export var substances: Array[SubstanceData] = []

var _data: Dictionary[StringName, SubstanceData] = {}
var _counts: Dictionary[StringName, int] = {}
var _progress: Dictionary[StringName, float] = {}
var _active: StringName = &""
var _held_time: float = 0.0
var _player_time: PlayerTime


func _ready() -> void:
	for s: SubstanceData in substances:
		_data[s.kind] = s
		_counts[s.kind] = s.start_count
		_progress[s.kind] = 0.0
	var run_upgrades: RunUpgrades = RunUpgrades.find_for(self)
	if run_upgrades != null:
		run_upgrades.upgrade_picked.connect(_on_upgrade_picked)


func _physics_process(delta: float) -> void:
	# Consuming runs on player time: progress, held ramp time and the bpm it adds (story 016).
	if _player_time == null:
		_player_time = PlayerTime.find_for(self)
	if _player_time != null:
		delta = _player_time.scale_delta(delta)
	tick(delta, _is_held(KIND_COFFEE), _is_held(KIND_CIGARETTE))


## Advances one step with explicit held states (callable from tests/probes).
## Rules: while a kind is consumed the other is ignored until release (first pressed wins; coffee
## wins a same-frame tie). The ramp keeps growing across units while held and resets on release.
## Hold progress toward the next unit is kept on release. Nothing happens once the run has ended.
func tick(delta: float, coffee_held: bool, cigarette_held: bool) -> void:
	if heart_rate != null and heart_rate.has_ended():
		_stop()
		return
	var held: Dictionary[StringName, bool] = {KIND_COFFEE: coffee_held, KIND_CIGARETTE: cigarette_held}
	if _active != &"" and not held[_active]:
		_stop()
	if _active == &"":
		for kind: StringName in KINDS:
			if held[kind] and get_count(kind) > 0:
				_start(kind)
				break
	if _active == &"":
		return
	var d: SubstanceData = _data[_active]
	if heart_rate != null:
		var ramp_key: StringName = StringName(String(_active) + STAT_RAMP_SUFFIX)
		var rate: float = RunUpgrades.apply_to(self, ramp_key, d.bpm_per_second(_held_time))
		heart_rate.change_rate(rate * delta)
	_held_time += delta
	_progress[_active] += delta
	if _progress[_active] >= d.seconds_per_item:
		_progress[_active] -= d.seconds_per_item
		_counts[_active] -= 1
		count_changed.emit(_active, _counts[_active])
		if _counts[_active] <= 0:
			_progress[_active] = 0.0
			_stop()


## Adds amount units of kind, capped at the data's max_count. Returns the amount actually added
## (0 for unknown kind, non-positive amount, or full). Emits count_changed when it changes.
func add_substance(kind: StringName, amount: int) -> int:
	if not _data.has(kind) or amount <= 0:
		return 0
	var before: int = _counts[kind]
	_counts[kind] = mini(before + amount, get_max_count(kind))
	var added: int = _counts[kind] - before
	if added > 0:
		count_changed.emit(kind, _counts[kind])
	return added


## Story 053 (D4, online: a return after bleeding out): raises each kind's count to its data start_count, never
## lowers one (a player holding more keeps it). Emits count_changed for each count that changed.
func restore_start_counts() -> void:
	for kind: StringName in _data:
		var start: int = _data[kind].start_count
		if _counts[kind] < start:
			_counts[kind] = start
			count_changed.emit(kind, start)


## Ends a hold in progress exactly as letting go does: consume_ended is emitted, nothing is spent and
## nothing is lost (hold progress toward the next unit is kept). Does nothing when not consuming.
func stop_consuming() -> void:
	_stop()


## Units left of kind (0 for unknown kind).
func get_count(kind: StringName) -> int:
	return _counts.get(kind, 0)


## Cap on the count of kind with the run's upgrades applied (the data's max_count when there are none).
## 0 for unknown kind.
func get_max_count(kind: StringName) -> int:
	if not _data.has(kind):
		return 0
	var key: StringName = StringName(String(kind) + STAT_MAX_COUNT_SUFFIX)
	return roundi(RunUpgrades.apply_to(self, key, float(_data[kind].max_count)))


## Progress 0-1 toward using up the current unit of kind.
func get_hold_progress(kind: StringName) -> float:
	if not _data.has(kind):
		return 0.0
	return _progress[kind] / _data[kind].seconds_per_item


## True while kind is being consumed.
func is_consuming(kind: StringName) -> bool:
	return _active == kind and kind != &""


## The SubstanceData for kind, or null.
func get_substance_data(kind: StringName) -> SubstanceData:
	return _data.get(kind)


func _is_held(kind: StringName) -> bool:
	return _data.has(kind) and Input.is_action_pressed(_data[kind].input_action)


func _start(kind: StringName) -> void:
	_active = kind
	_held_time = 0.0
	consume_started.emit(kind)


func _stop() -> void:
	if _active == &"":
		return
	var kind: StringName = _active
	_active = &""
	_held_time = 0.0
	consume_ended.emit(kind)


func _on_upgrade_picked(card: UpgradeCardData, _level: int) -> void:
	if card.id != CARD_DEEP_POCKETS:
		return
	for kind: StringName in KINDS:
		add_substance(kind, 1)
