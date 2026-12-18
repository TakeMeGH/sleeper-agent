class_name RunState
extends Node
## Run state: wave reached, enemies left, kills, time survived, how the run ended, and the session best.
## The session best lives in a static variable: it survives the scene reload for a restart but is never
## written to disk, so it resets when the game process exits.

## Emitted when a door is bought (story 029).
signal door_opened(level_id: StringName, door_id: StringName)
## Emitted when a slot machine upgrade is bought (story 033): its id and the new level.
signal slot_upgrade_raised(upgrade_id: StringName, level: int)
## Emitted once when the run ends, after the totals are final and the session best is updated.
signal run_ended(reason: StringName)
## Story 053 (online): player [param peer_id]'s life changed from [param previous] to [param state] (Life).
signal player_life_changed(peer_id: int, state: int, previous: int)

## Story 053 (D4, online): a player's life as the host decided it. Solo never sets one (everyone is PLAYING).
enum Life { PLAYING, DOWN, OUT }

## Story 053: the end reason of the shared online run end (every player down or out at once).
const REASON_TEAM_DOWN: StringName = &"team_down"

## Wave number shown by the HUD (the spawner writes it). Frozen once the run has ended: the spawner stops at the run
## end and publishes its own counter, which is still 0 while the first wave waits to begin, and the results must show
## the wave the run ended on, as the session best records it.
@export var wave: int = 1:
	set(value):
		if not _ended:
			wave = value
## Enemies left in the wave (the spawner writes it).
@export var enemies_left: int = 8
## Seconds survived so far. Advances while `counting` is true.
@export var time_survived: float = 0.0
## Whether time_survived advances (stops at run end).
@export var counting: bool = true
## Heart rate whose run_ended ends the run (optional).
@export var heart: HeartRate
## Spawner whose enemy_killed events are counted (optional).
@export var spawner: WaveSpawner
## Points rules (story 024): start balance, payouts, heart bonus. The run's wallet is built from it; null = no points.
@export var points_data: PointsData

## Best run of this session: {"time": float, "wave": int, "kills": int}; empty before the first run ends.
static var _session_best: Dictionary = {}

var _kills: int = 0
## "<level id>/<door id>" -> true for every door bought this run (story 029); a restart reloads the scene and clears it.
var _open_doors: Dictionary = {}
## "<level id>/<area id>" -> true for every LevelArea opened this run (story 065; the start areas are open without an
## entry). One place the co-op host can own later. A restart reloads the scene and clears it.
var _open_areas: Dictionary = {}
## upgrade id -> level of the slot machine upgrades bought this run (story 033); a restart reloads the scene and clears it.
var _slot_levels: Dictionary[StringName, int] = {}
var _wallet: PointsWallet
var _ended: bool = false
var _end_reason: StringName = &""
var _was_new_best: bool = false
## Story 053 (online): each player's Life by peer id (absent = PLAYING), and the shared end's rows.
var _lives: Dictionary[int, int] = {}
var _team_results: Array[Dictionary] = []


func _ready() -> void:
	if heart != null:
		heart.run_ended.connect(end_run)
	if spawner != null:
		spawner.enemy_killed.connect(_on_enemy_killed)


func _process(delta: float) -> void:
	if counting:
		time_survived += delta


## Ends the run with a reason (HeartRate.REASON_*): freezes the time, updates the session best, emits run_ended.
## Ignored when the run already ended.
func end_run(reason: StringName) -> void:
	if _ended:
		return
	_ended = true
	counting = false
	_end_reason = reason
	var result: Dictionary = {"time": time_survived, "wave": wave, "kills": _kills}
	_was_new_best = _session_best.is_empty() or is_better(result, _session_best)
	if _was_new_best:
		_session_best = result
	run_ended.emit(reason)


## Story 053 (online; LifeSync calls it): ends the run for the whole team with the host's numbers: [param seconds]
## survived and [param wave_reached] replace this machine's, [param rows] are the team results (one Dictionary per
## player, as RunEndScreen.set_team_results takes them). The reason is REASON_TEAM_DOWN; an online run never counts
## for the session best (it stays a solo record). Then run_ended goes out as in solo, so the death flow plays. Ignored
## when the run already ended.
func end_shared_run(seconds: float, wave_reached: int, rows: Array[Dictionary]) -> void:
	if _ended:
		return
	wave = wave_reached
	_ended = true
	counting = false
	time_survived = seconds
	_team_results = rows.duplicate(true)
	_end_reason = REASON_TEAM_DOWN
	_was_new_best = false
	run_ended.emit(REASON_TEAM_DOWN)


## Story 053: the team results of the shared run end (empty before it, and in solo).
func get_team_results() -> Array[Dictionary]:
	return _team_results.duplicate(true)


## Story 053 (online; LifeSync sets it): player [param peer_id]'s Life. Emits player_life_changed on a change.
func set_player_life(peer_id: int, state: int) -> void:
	var previous: int = get_player_life(peer_id)
	if state == previous:
		return
	_lives[peer_id] = state
	player_life_changed.emit(peer_id, state, previous)


## Story 053: player [param peer_id]'s Life (PLAYING for anyone never set, and always in solo).
func get_player_life(peer_id: int) -> int:
	return int(_lives.get(peer_id, Life.PLAYING))


## True once the run has ended.
func has_ended() -> bool:
	return _ended


## Kills so far this run.
func get_kills() -> int:
	return _kills


## The run's points wallet (story 024), built on first use from points_data with the start balance. It lives as
## long as this node, so points carry across levels; a restart reloads the scene and starts a new one. Null
## when points_data is not set.
func get_wallet() -> PointsWallet:
	if _wallet == null and points_data != null:
		_wallet = PointsWallet.new(points_data.start_points)
	return _wallet


## Points earned this run (0 without a wallet); spending does not lower it.
func get_points_earned() -> int:
	return _wallet.get_earned() if _wallet != null else 0


## True when the door was bought this run (kept across level visits, cleared by a restart).
func is_door_open(level_id: StringName, door_id: StringName) -> bool:
	return _open_doors.has("%s/%s" % [level_id, door_id])


## Records a bought door and emits door_opened. A door already recorded changes nothing.
func mark_door_open(level_id: StringName, door_id: StringName) -> void:
	var key: String = "%s/%s" % [level_id, door_id]
	if _open_doors.has(key):
		return
	_open_doors[key] = true
	door_opened.emit(level_id, door_id)


## True when the area was opened this run (kept across level visits, cleared by a restart). Story 065.
func is_area_open(level_id: StringName, area_id: StringName) -> bool:
	return _open_areas.has("%s/%s" % [level_id, area_id])


## Records an opened area (story 065). An area already recorded changes nothing.
func mark_area_open(level_id: StringName, area_id: StringName) -> void:
	_open_areas["%s/%s" % [level_id, area_id]] = true


## Level of a slot machine upgrade this run (0 = not bought). Every level's machine reads it at each pull.
func get_slot_upgrade_level(upgrade_id: StringName) -> int:
	return _slot_levels.get(upgrade_id, 0)


## Raises an upgrade by one level up to max_level and emits slot_upgrade_raised. Returns the level after
## (unchanged at max_level).
func raise_slot_upgrade(upgrade_id: StringName, max_level: int) -> int:
	var level: int = get_slot_upgrade_level(upgrade_id)
	if level >= max_level:
		return level
	level += 1
	_slot_levels[upgrade_id] = level
	slot_upgrade_raised.emit(upgrade_id, level)
	return level


## Number of doors bought this run.
func get_open_door_count() -> int:
	return _open_doors.size()


## Wave reached (the current wave number).
func get_wave() -> int:
	return wave


## Seconds survived (frozen at run end).
func get_time_survived() -> float:
	return time_survived


## How the run ended (&"passed_out" / &"heart_attack"; online REASON_TEAM_DOWN), or &"" while it runs.
func get_end_reason() -> StringName:
	return _end_reason


## The session best as {"time", "wave", "kills"}; empty before any run has ended.
func get_session_best() -> Dictionary:
	return _session_best.duplicate()


## True when the run that just ended beat the session best (or was the first).
func was_new_best() -> bool:
	return _was_new_best


## Debug/probe: sets kills, time survived and wave so a short capture shows non-trivial numbers (0 = leave as is).
func debug_set_totals(kills: int, seconds: float, wave_reached: int) -> void:
	if kills > 0:
		_kills = kills
	if seconds > 0.0:
		time_survived = seconds
	if wave_reached > 0:
		wave = wave_reached


## Forgets the session best (probes and tests).
static func clear_session_best() -> void:
	_session_best = {}


## Primary comparison: more time survived; a tie goes to more waves, then more kills.
static func is_better(a: Dictionary, b: Dictionary) -> bool:
	var keys: Array[String] = ["time", "wave", "kills"]
	for key: String in keys:
		var av: float = float(a.get(key, 0.0))
		var bv: float = float(b.get(key, 0.0))
		if av > bv:
			return true
		if av < bv:
			return false
	return false


func _on_enemy_killed(_enemy: EnemyBase) -> void:
	if not _ended:
		_kills += 1
