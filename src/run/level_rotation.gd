class_name LevelRotation
extends Node3D
## Root of the game scene. Owns the persistent run (Player, HUD, RunState, WaveSpawner) and swaps level
## scenes in and out of `level_holder`: canteen -> plaza -> canteen ... Each visit runs
## `waves_per_visit` waves; the exit opens when the last one is cleared. Wave number, heart rate,
## ammo, substances and time survived live in nodes that are never freed, so they carry over.
## With `data.endless` (story 062: the carpark is the single map) the run never leaves the first level: the waves never
## stop, no exit opens and no travel happens. A level scene may then have no LevelExit at all.

signal level_loaded(level_id: StringName, visit_index: int)
signal exit_opened(level_id: StringName)
signal travel_started(from_level_id: StringName)
## Story 048: this machine finished loading the level of [param visit_index] (its collision and navmesh are in).
signal level_ready(level_id: StringName, visit_index: int)
## Story 053: release_fade_in let go of the fade-ins up to [param visit_index].
signal fade_in_released(visit_index: int)

## Shown over the first moments of an online run: who has loaded and who has not (story 045).
const WAITING_SCENE: PackedScene = preload("res://src/ui/main_menu/waiting_overlay.tscn")
## The meta TutorialHost.META_ENABLED reads (the same string; TutorialHost is an autoload and is not named here).
const TUTORIAL_META_ENABLED: StringName = &"tutorial_enabled"
## Probe-only (story 048): seconds a travel waits before loading the next level, as a slow machine would. Read only
## when a probe has set it on this node; the game never sets it.
const META_DEBUG_LOAD_SECONDS: StringName = &"debug_travel_load_seconds"

@export var data: LevelRotationData
@export var notice_data: LevelNoticeData
@export var spawner: WaveSpawner
@export var player: CharacterBody3D
@export var run_state: RunState
@export var heart: HeartRate
@export var level_holder: Node3D
## The single fade layer (story 018). Levels start black and fade in once ready; travel uses it too.
@export var screen_fade: ScreenFade
## Optional gate (story 038: the upgrade offer). The exit of a visit's last wave opens only after gate.released
## when gate.is_holding() at the wave's end. Empty = the exit opens at once.
@export var gate: UpgradeOffer
## Level id to start at (empty = first of the rotation).
@export var start_level_id: StringName = &""
## Print level and wave events.
@export var log_events: bool = true

@export_group("Debug")
## Keeps the screen black after the first level is ready (capture of the black loading screen).
@export var debug_hold_level_black: bool = false
## Opens the exit as soon as a level loads and runs no waves.
@export var debug_open_exit_immediately: bool = false
## Keeps the heart rate at or above this each physics frame (0 = off).
@export var debug_keep_heart_rate: float = 0.0
## Ends the run this many seconds after the scene starts by driving the real HeartRate (0 = off).
@export var debug_end_run_after_seconds: float = 0.0
## Reason to end with: HeartRate.REASON_PASSED_OUT or REASON_HEART_ATTACK.
@export var debug_end_reason: StringName = &"passed_out"
## Danger countdown used by the debug end (seconds; the real value is 5 s). Applied to a copy of the heart data.
@export var debug_end_countdown_seconds: float = 0.5
## Kills, time survived (seconds) and wave to preset just before the debug end (0 = leave as is).
@export var debug_preset_kills: int = 0
@export var debug_preset_time_seconds: float = 0.0
@export var debug_preset_wave: int = 0

## Places the player at debug_player_position facing debug_player_yaw_degrees once the first level is loaded.
@export var debug_override_player_pose: bool = false
@export var debug_player_position: Vector3 = Vector3.ZERO
@export var debug_player_yaw_degrees: float = 0.0
## Physics frame at which DiveState.try_start(debug_dive_input) is called (0 = off); prints DIVE phase lines.
@export var debug_dive_after_frames: int = 0
## Dive input in move_left/right/forward/back space (x right, y back); ZERO dives forward.
@export var debug_dive_input: Vector2 = Vector2.ZERO

## Debug only: enemies spawned (wave-free, with debug_open_exit_immediately) 2 physics frames after the
## level loads, at debug_spawn_positions (same index).
@export var debug_spawn_kinds: Array[EnemyData] = []
@export var debug_spawn_positions: PackedVector3Array = PackedVector3Array()

var _debug_frames: int = 0
var _level_index: int = 0
var _visit_index: int = 0
var _level: LevelBase
var _waves_cleared_in_visit: int = 0
var _last_cleared_wave: int = 0
var _visit_start_wave: int = 1
var _traveling: bool = false
var _level_ready: bool = false
## Set when the run ends: a level change in progress stops without touching the level or the fade.
var _run_over: bool = false
var _cleared_label: Label
var _exit_label: Label
var _notice_token: int = 0
## While true the visit's waves are not started (tutorial opening); they start on release.
var _wave_hold: bool = false
var _wave_start_pending: bool = false
## Story 048: the visit whose first wave the host holds until every client has loaded it (-1 = none).
var _client_hold_visit: int = -1
var _client_hold_msec: int = 0
## Story 053 (online; LifeSync sets it): asked by travel_from_exit, returns true when a walk-in may travel now. Empty
## (solo) = travel at once.
var exit_gate: Callable = Callable()
## Story 053: the highest visit whose travel fade-in is held, and the highest one released.
var _fade_hold_visit: int = -1
var _fade_released_visit: int = -1


func _enter_tree() -> void:
	# Story 045: the main scene is the menu now, so TutorialHost's "this is the main scene" test no longer matches
	# game.tscn and the solo tutorial would silently stop. Set the meta it already honours, for the real game scene
	# played solo (online the tutorial is off, D11). This runs before TutorialHost sees the node (node_added comes
	# after _enter_tree). A one-line change in tutorial_host.gd would be cleaner; that file is outside this story.
	var session: SessionService = _session()
	if session != null and scene_file_path == session.data.game_scene and not session.is_online():
		set_meta(TUTORIAL_META_ENABLED, true)


func _ready() -> void:
	_build_overlay()
	_hold_for_players()
	var sync: EnemySync = spawner.get_net_sync() if spawner != null else null
	if sync != null:
		sync.clients_ready.connect(_on_clients_ready)
	spawner.wave_cleared.connect(_on_wave_cleared)
	run_state.run_ended.connect(_on_run_ended)
	if log_events:
		spawner.wave_started.connect(func(n: int) -> void: print("WAVE started %d" % n))
		spawner.wave_cleared.connect(func(n: int) -> void: print("WAVE cleared %d" % n))
	var start_index: int = data.index_of(start_level_id)
	if start_level_id != &"" and start_index < 0:
		push_warning("LevelRotation: start_level_id '%s' is not in %s; loading '%s' instead." % [start_level_id, data.resource_path, data.level_ids[0]])
	_level_index = maxi(start_index, 0)
	_last_cleared_wave = spawner.start_wave - 1
	_load_level(_level_index)
	_fade_in_first_level()
	if debug_override_player_pose:
		player.global_position = debug_player_position
		player.rotation_degrees.y = debug_player_yaw_degrees
		player.velocity = Vector3.ZERO
	var dive: DiveState = player.get_node_or_null("DiveState") as DiveState
	if dive != null and debug_dive_after_frames > 0:
		dive.phase_changed.connect(_on_debug_dive_phase_changed)
	if debug_end_run_after_seconds > 0.0:
		_debug_end_run()
	if not debug_spawn_kinds.is_empty():
		_debug_spawn_enemies()


func _debug_spawn_enemies() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i: int in debug_spawn_kinds.size():
		var pos: Vector3 = debug_spawn_positions[i] if i < debug_spawn_positions.size() else Vector3.ZERO
		spawner.spawn_enemy(debug_spawn_kinds[i], pos, 1)


func _physics_process(_delta: float) -> void:
	_debug_frames += 1
	if debug_dive_after_frames > 0 and _debug_frames == debug_dive_after_frames:
		var dive: DiveState = player.get_node_or_null("DiveState") as DiveState
		var controller: PlayerController = player as PlayerController
		if dive != null and controller != null:
			var speed_multiplier: float = heart.get_speed_multiplier()
			if controller.shift_ability != null:
				speed_multiplier *= controller.shift_ability.get_speed_multiplier()
			dive.try_start(debug_dive_input, speed_multiplier)
	if debug_keep_heart_rate > 0.0 and heart != null and heart.get_rate() < debug_keep_heart_rate:
		heart.change_rate(debug_keep_heart_rate - heart.get_rate())


## Online, the first wave waits until every player's machine has loaded the level (story 045): hold now, before the
## first level loads, release when the Session says everybody has. Solo, and a run everyone already loaded, are untouched.
func _hold_for_players() -> void:
	var session: SessionService = _session()
	if session == null or not session.is_online() or session.are_all_loaded():
		return
	set_wave_hold(true)
	session.all_players_loaded.connect(_on_all_players_loaded, CONNECT_ONE_SHOT)
	add_child(WAITING_SCENE.instantiate())


func _on_all_players_loaded() -> void:
	set_wave_hold(false)


## The Session autoload, fetched by path: a script that names the autoload cannot be compiled by a `-s` probe, and
## every probe and capture scene loads this one (see SessionService). Null when a scene is built without the
## autoload: callers then behave as solo (no meta change, no hold, no report).
func _session() -> SessionService:
	return get_node_or_null("/root/Session") as SessionService


## Colour slot (1-4) of this machine's player, whose start marker it is placed at (story 047). 1 in solo, without the
## Session, and for a client not yet accepted.
func _local_slot() -> int:
	var session: SessionService = _session()
	if session == null:
		return 1
	var me: SessionPlayer = session.get_local_player()
	return me.slot if me != null else 1


## Holds (true) or releases (false) the start of the visit's waves. While held, a level load only
## remembers that the waves are due; releasing starts them (unless the run ended). Never held = old behaviour.
func set_wave_hold(held: bool) -> void:
	_wave_hold = held
	if not held and _wave_start_pending:
		_wave_start_pending = false
		if not _run_over and is_inside_tree():
			_start_visit_waves()


## True while the wave start is held.
func is_wave_held() -> bool:
	return _wave_hold


## Id of the level currently loaded.
func get_current_level_id() -> StringName:
	return StringName(data.level_ids[_level_index])


## Zero-based count of level changes so far (0 = first visit).
func get_visit_index() -> int:
	return _visit_index


## Waves cleared in the current visit (the exit opens at waves_per_visit).
func get_waves_cleared_in_visit() -> int:
	return _waves_cleared_in_visit


## First wave number of the next visit (last cleared wave + 1).
func get_next_first_wave() -> int:
	return _last_cleared_wave + 1


## True while a level change is in progress.
func is_traveling() -> bool:
	return _traveling


## The loaded level scene root.
func get_level() -> LevelBase:
	return _level


## True when the current level's exit is open.
func is_exit_open() -> bool:
	return _level != null and _level.get_exit() != null and _level.get_exit().is_exit_open()


func _on_debug_dive_phase_changed(phase: DiveState.Phase, _previous: DiveState.Phase) -> void:
	print("DIVE phase=%s frame=%d pos=%s" % [DiveState.Phase.keys()[phase], _debug_frames, player.global_position])


## Opens the current exit now (the wave-clear path and a debug shortcut). Does nothing in an endless run or for a level
## with no exit.
func open_exit() -> void:
	if data.endless or _level == null or _level.get_exit() == null or _level.get_exit().is_exit_open():
		return
	_level.get_exit().open()
	_show_exit_notice()
	exit_opened.emit(get_current_level_id())
	if log_events:
		print("EXIT open level=%s" % get_current_level_id())


## Debug: kills every living enemy (several hits so boss armour does not stop it).
func debug_kill_enemies() -> void:
	for i: int in 30:
		var alive: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
		if alive.is_empty():
			return
		for e: Node in alive:
			if is_instance_valid(e) and e.has_method(&"take_hit"):
				e.call(&"take_hit", 1000000.0, Vector3.ZERO)


## Debug: ends the visit as if all its waves were cleared: stops the spawner, removes enemies, sets the
## wave counter to the visit's last wave and opens the exit. Does nothing in an endless run (there is no visit to end).
func debug_force_visit_cleared() -> void:
	if data.endless:
		return
	spawner.stop()
	_free_dynamic_nodes()
	_last_cleared_wave = _visit_start_wave + data.waves_per_visit - 1
	_waves_cleared_in_visit = data.waves_per_visit
	run_state.wave = _last_cleared_wave
	run_state.enemies_left = 0
	open_exit()


## Leaves the current level through the exit: fade out, load the next level, fade in, start its waves.
## The next visit's first wave is the last cleared wave + 1. Does nothing in an endless run.
## Story 048: the one place a travel is decided. Solo and the host travel (the host first tells every client to load
## the same level and visit); a client ignores it and follows the host instead (follow_host_travel). Story 053: the
## exit's walk-in comes through travel_from_exit (every living player at the exit); this stays ungated.
func travel_to_next_level() -> void:
	if _traveling:
		return
	if _run_over or data.endless:
		return
	if not _is_authority():
		return
	var next_index: int = (_level_index + 1) % data.level_ids.size()
	var sync: EnemySync = spawner.get_net_sync() if spawner != null else null
	if sync != null:
		sync.send_travel(next_index, _visit_index + 1)
	await _travel_to(next_index, _visit_index + 1)


## Story 053: the exit's walk-in (LevelExit). Solo travels at once; online exit_gate decides (the host travels when
## every living player is inside, a client never by itself). travel_to_next_level stays ungated for cheats and probes.
func travel_from_exit() -> void:
	if exit_gate.is_valid() and not bool(exit_gate.call()):
		return
	travel_to_next_level()


## Story 053 (online): the fade-in of the travel to [param visit] waits for release_fade_in(visit), at most
## [param max_seconds] (real time). Nothing is held when that visit was already released (the host's GO came first).
func hold_fade_in(visit: int, max_seconds: float) -> void:
	if visit <= _fade_released_visit:
		return
	_fade_hold_visit = maxi(_fade_hold_visit, visit)
	get_tree().create_timer(maxf(max_seconds, 0.0), true, false, true).timeout.connect(release_fade_in.bind(visit))


## Story 053 (online): the fade-ins of the travels up to [param visit] may start (the host's GO, or the hold's limit).
func release_fade_in(visit: int) -> void:
	if visit <= _fade_released_visit:
		return
	_fade_released_visit = visit
	fade_in_released.emit(visit)


## Story 053: puts this machine's player at its slot's start of the current level, facing the start's way, at rest.
## The level load does it; a player returning after bleeding out gets it too.
func place_local_player_at_start() -> void:
	if _level == null:
		return
	var start: Transform3D = _level.get_player_start_transform(_local_slot())
	player.global_position = start.origin + Vector3(0.0, 0.05, 0.0)
	player.global_rotation = Vector3(0.0, start.basis.get_euler().y, 0.0)
	player.velocity = Vector3.ZERO


## Story 048: a client loads the level the host travelled to, as the same visit. Ignored on the host and in solo,
## and for a visit this machine already reached.
## Returns true when the travel has started here; false (logged) when it is refused, and this machine stays on its level.
func follow_host_travel(level_index: int, visit_index: int) -> bool:
	var refused: String = ""
	if _is_authority():
		refused = "this machine decides its own travel"
	elif _run_over:
		refused = "the run is over"
	elif _traveling:
		refused = "a travel is already under way"
	elif visit_index <= _visit_index:
		refused = "visit %d is not newer than this machine's visit %d" % [visit_index, _visit_index]
	elif level_index < 0 or level_index >= data.level_ids.size():
		refused = "this machine has no level %d" % level_index
	if not refused.is_empty():
		push_warning("LevelRotation: the host's travel to level %d visit %d was refused: %s" % [level_index, visit_index, refused])
		return false
	_travel_to(level_index, visit_index)
	return true


## Story 048: online, the host holds a new visit's first wave until every client has loaded its level (EnemySync's
## LEVEL_READY), so no client is sent an enemy, a door or a state before its level is there. Solo (no EnemySync), a
## client, and a visit every client has already loaded do not hold.
func _hold_for_clients(visit: int) -> void:
	var sync: EnemySync = spawner.get_net_sync() if spawner != null else null
	if sync == null or not sync.is_sender() or not sync.wait_for_clients(visit):
		return
	_client_hold_visit = visit
	_client_hold_msec = Time.get_ticks_msec()
	set_wave_hold(true)
	if log_events:
		print("WAVE hold: visit %d waits for every client to load %s" % [visit, data.level_ids[_level_index]])


func _on_clients_ready(visit: int) -> void:
	if visit != _client_hold_visit:
		return
	_client_hold_visit = -1
	if log_events:
		print("WAVE hold released for visit %d after %d ms (every client loaded it, or the hold timed out)"
				% [visit, Time.get_ticks_msec() - _client_hold_msec])
	set_wave_hold(false)


## True where the run is decided: solo (no Session, or no peer) and the host.
func _is_authority() -> bool:
	var session: SessionService = _session()
	return session == null or session.is_authority()


func _travel_to(level_index: int, visit_index: int) -> void:
	_traveling = true
	travel_started.emit(get_current_level_id())
	spawner.stop()
	_free_dynamic_nodes()
	await _fade_to(1.0, data.travel_fade_out_seconds)
	if has_meta(META_DEBUG_LOAD_SECONDS):
		await get_tree().create_timer(float(get_meta(META_DEBUG_LOAD_SECONDS))).timeout
	if _run_over:
		_traveling = false
		return
	_level_index = level_index
	_visit_index = visit_index
	_hold_for_clients(visit_index)
	_load_level(_level_index)
	await _wait_level_ready()
	if _run_over:
		_traveling = false
		return
	level_ready.emit(get_current_level_id(), _visit_index)
	# Story 053, online: every machine fades in together (the host's GO, or the hold's limit).
	while _fade_hold_visit >= visit_index and _fade_released_visit < visit_index:
		await fade_in_released
	if _run_over:
		_traveling = false
		return
	await _fade_to(0.0, data.travel_fade_in_seconds)
	_traveling = false


## Waits, presets the run totals, then pushes the heart rate out of range with a short countdown so
## HeartRate itself ends the run (nothing is faked on the results screen).
func _debug_end_run() -> void:
	await get_tree().create_timer(debug_end_run_after_seconds, false).timeout
	if not is_instance_valid(heart) or heart.has_ended():
		return
	run_state.debug_set_totals(debug_preset_kills, debug_preset_time_seconds, debug_preset_wave)
	var short: HeartRateData = heart.data.duplicate() as HeartRateData
	short.pass_out_seconds = debug_end_countdown_seconds
	short.heart_attack_seconds = debug_end_countdown_seconds
	heart.data = short
	if debug_end_reason == HeartRate.REASON_HEART_ATTACK:
		heart.change_rate(1000.0)
	else:
		heart.change_rate(-1000.0)


func _load_level(index: int) -> void:
	spawner.clear_extra_points()
	if _level != null:
		level_holder.remove_child(_level)
		_level.queue_free()
		_level = null
	_hide_notices()
	var scene: PackedScene = data.level_scenes[index]
	_level = scene.instantiate() as LevelBase
	if _level == null:
		push_error("LEVEL scene %d is not a LevelBase" % index)
		return
	level_holder.add_child(_level)
	_wire_doors()
	_wire_areas()
	_wire_boxes()
	if _level.get_exit() != null:
		_level.get_exit().close()
	place_local_player_at_start()
	_waves_cleared_in_visit = 0
	_visit_start_wave = _last_cleared_wave + 1
	if log_events:
		print("LEVEL loaded %s visit=%d first_wave=%d" % [get_current_level_id(), _visit_index, _visit_start_wave])
	level_loaded.emit(get_current_level_id(), _visit_index)
	if debug_open_exit_immediately:
		open_exit()
		return
	_wave_start_pending = false
	if _wave_hold:
		_wave_start_pending = true
		return
	_start_visit_waves()


## Binds the level's doors to the run: doors bought on an earlier visit open at once (their area's spawn points join
## the spawner, one navigation rebake for all), and a door bought later does the same through its opened signal.
func _wire_doors() -> void:
	for door: BuyDoor in _level.get_doors():
		door.bind_run(run_state, _level.level_id)
		door.passable.connect(_on_door_passable)
		if run_state.is_door_open(_level.level_id, door.door_id):
			door.restore_open()
			_add_area_points(door)


## Binds the level's areas to the run (story 065): an open area (the start area, or one the run opened on an earlier
## visit, re-opened here without animation) adds its spawn points to the spawner; an area opened later is recorded in
## the run and adds its points to the running wave through its opened signal.
func _wire_areas() -> void:
	for area: LevelArea in _level.get_areas():
		area.opened.connect(_on_area_opened)
		if area.is_open():
			spawner.add_spawn_points(area.get_spawn_points())
		elif run_state.is_area_open(_level.level_id, area.area_id):
			area.open(false)


func _on_area_opened(area: LevelArea, _animated: bool) -> void:
	run_state.mark_area_open(_level.level_id, area.area_id)
	spawner.add_spawn_points(area.get_spawn_points())
	if log_events:
		print("AREA opened %s/%s" % [_level.level_id, area.area_id])


## Binds each slot machine of the level to the run, so it reads the run's upgrade levels at each pull (story 033).
func _wire_boxes() -> void:
	for node: Node in _level.find_children("*", "WeaponBox", true, false):
		(node as WeaponBox).bind_run(run_state)


func _on_door_passable(door: BuyDoor) -> void:
	_add_area_points(door)
	if log_events:
		print("DOOR opened %s" % door.get_key())


func _add_area_points(door: BuyDoor) -> void:
	var area: DoorArea = door.get_parent() as DoorArea
	if area != null:
		spawner.add_spawn_points(area.get_spawn_points())


func _start_visit_waves() -> void:
	spawner.start_delay = data.first_wave_delay
	spawner.start(_visit_start_wave, 0 if data.endless else data.waves_per_visit)


func _free_dynamic_nodes() -> void:
	for group: StringName in [&"enemies", DropPickup.GROUP_AMMO, DropPickup.GROUP_DOSE, Grenade.GROUP, Explosion.GROUP,
			Explosion.SCORCH_GROUP]:
		for n: Node in get_tree().get_nodes_in_group(group):
			n.queue_free()


func _on_run_ended(_reason: StringName) -> void:
	_run_over = true
	spawner.stop()


func _on_wave_cleared(wave: int) -> void:
	_last_cleared_wave = wave
	_waves_cleared_in_visit += 1
	if data.endless:
		return
	if _waves_cleared_in_visit >= data.waves_per_visit:
		var level: LevelBase = _level
		if gate != null and gate.is_holding():
			await gate.released
			# The run ended or the level changed while the cards were up: nothing to open.
			if _run_over or _traveling or not is_inside_tree() or _level != level:
				return
		open_exit()


## True once the current level finished loading (collision and navmesh present).
func is_level_ready() -> bool:
	return _level_ready


## Fades through the shared ScreenFade (unscaled time). Without one it just waits a frame.
func _fade_to(alpha: float, seconds: float) -> void:
	if screen_fade == null:
		await get_tree().process_frame
	elif alpha >= 0.5:
		await screen_fade.fade_to_black(seconds)
	else:
		await screen_fade.fade_clear(seconds)


## The level fades in only after it is ready. A level that failed to load reports the error and fades in
## anyway, so the player is never stuck on black.
func _fade_in_first_level() -> void:
	await _wait_level_ready()
	if is_inside_tree():
		level_ready.emit(get_current_level_id(), _visit_index)
	var session: SessionService = _session()
	if session != null and is_inside_tree():
		session.report_loaded()
	if screen_fade == null or debug_hold_level_black or _run_over or not is_inside_tree():
		return
	await screen_fade.fade_clear(screen_fade.data.level_fade_in_seconds)


## Waits one physics frame (trimesh collision is in the space) and checks the level: it must exist and
## its navmesh must have polygons. Failures are pushed as errors; the caller fades in either way.
func _wait_level_ready() -> void:
	_level_ready = false
	var problem: String = ""
	if _level == null:
		problem = "level scene failed to load"
	elif _level.nav_region == null or _level.nav_region.navigation_mesh == null \
			or _level.nav_region.navigation_mesh.get_polygon_count() == 0:
		problem = "level has no baked navigation mesh"
	await get_tree().physics_frame
	if problem != "":
		push_error("LEVEL not ready (%s); fading in anyway." % problem)
		return
	_level_ready = true


func _build_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_cleared_label = _make_label(notice_data.cleared_font_size, notice_data.top_percent)
	_exit_label = _make_label(notice_data.exit_font_size, notice_data.top_percent + notice_data.exit_offset_percent)
	_cleared_label.text = notice_data.cleared_text
	_exit_label.text = notice_data.exit_open_text
	layer.add_child(_cleared_label)
	layer.add_child(_exit_label)
	_hide_notices()


func _make_label(font_size: int, top_percent: float) -> Label:
	var label: Label = Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.anchor_top = top_percent / 100.0
	label.anchor_bottom = top_percent / 100.0
	label.offset_top = 0.0
	label.offset_bottom = float(font_size) * 1.4
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", notice_data.text_color)
	label.add_theme_color_override(&"font_outline_color", notice_data.outline_color)
	label.add_theme_constant_override(&"outline_size", int(ceil(notice_data.outline_width * 4.0)))
	return label


func _hide_notices() -> void:
	_notice_token += 1
	_cleared_label.visible = false
	_exit_label.visible = false


func _show_exit_notice() -> void:
	_notice_token += 1
	var token: int = _notice_token
	_cleared_label.visible = true
	_exit_label.visible = true
	await get_tree().create_timer(notice_data.cleared_seconds, false).timeout
	if token == _notice_token and is_instance_valid(_cleared_label):
		_cleared_label.visible = false
