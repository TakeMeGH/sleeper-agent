class_name SpawnDoor
extends Node3D
## An enemy door at a spawn point: one or more door FBX instances (the canteen's door_a / door_b pair), each with
## its own AnimationPlayer. Closed at rest; the WaveSpawner calls open() burst_time seconds before a group's first
## enemy spawns at spawn_point, and close_when_clear() when the group's last member has spawned: the door then closes
## only once its doorway zone (SpawnDoorway, story 040) has held no living enemy for data.close_delay, so no enemy is
## ever behind a closed door. The leaves have no collider (enemies and the navmesh pass through the doorway); the
## doorway's barrier keeps the player out, open or closed.
## Unity: WaveSpawner.GroupSpawning ("a door at that point can open on it"), LevelLayout spawn points at the doors.

const GROUP: StringName = &"spawn_door"

## Story 048: the door started opening (true) or closing (false). The host sends it; a client's door mirrors it.
signal moved(opening: bool)

enum State { CLOSED, OPENING, OPEN, CLOSING }

## Physics ticks the doorway must read empty, at least, before close_when_clear() closes the door (see there). An
## engine timing guard, not a gameplay value.
const MIN_EMPTY_TICKS: float = 2.0

@export var data: SpawnDoorData
## The spawn_point marker this door belongs to.
@export var spawn_point: Node3D
## Door FBX instances whose AnimationPlayers play the clips (both leaves of the pair).
@export var doors: Array[Node3D] = []
## The doorway zone and player barrier of this door (story 040). Empty = the first SpawnDoorway child.
@export var doorway: SpawnDoorway

var _state: State = State.CLOSED
var _players: Array[AnimationPlayer] = []
## True from close_when_clear() until the door starts closing or open() is called again.
var _close_pending: bool = false
## Seconds the doorway must stay empty before this pending close, and how long it has been empty so far (game time:
## physics delta, so it pauses with the tree and slows only for the kill hitstop; story 037's slow-motion zones leave it
## on normal time, with the wave and spawn timers).
var _close_wait: float = 0.0
var _empty_for: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	set_physics_process(false)
	if doorway == null:
		for child: Node in get_children():
			if child is SpawnDoorway:
				doorway = child as SpawnDoorway
				break
	for door: Node3D in doors:
		if door == null:
			continue
		for node: Node in door.find_children("*", "AnimationPlayer", true, false):
			_players.append(node as AnimationPlayer)
	if _players.is_empty():
		push_warning("SpawnDoor %s: no AnimationPlayer under its doors" % name)
	else:
		_players[0].animation_finished.connect(_on_animation_finished)


## The door at a spawn point marker, or null when that point has none.
static func find_for_point(tree: SceneTree, point: Node3D) -> SpawnDoor:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var door: SpawnDoor = node as SpawnDoor
		if door != null and door.spawn_point == point:
			return door
	return null


## Seconds between open() and the moment the leaves burst open (when the first enemy should come through).
func get_open_lead() -> float:
	return data.burst_time if data != null else 0.0


## Plays the opening clip from the start on every leaf. A door already opening or open stays as it is; a pending
## close_when_clear() is cancelled (a later group uses the door).
func open() -> void:
	_cancel_pending_close()
	if _state == State.OPENING or _state == State.OPEN:
		return
	_play(data.open_animation)
	_state = State.OPENING
	moved.emit(true)


## Plays the closing clip now, unless the door is already closed or closing. Does not look at the doorway: callers that
## must not close on an enemy use close_when_clear().
func close() -> void:
	_cancel_pending_close()
	if _state == State.CLOSED or _state == State.CLOSING:
		return
	_play(data.close_animation)
	_state = State.CLOSING
	moved.emit(false)


## Closes the door once its doorway zone has held no living enemy for `wait` seconds of game time (data.close_delay
## when wait < 0). A living enemy in the zone restarts the wait, so an enemy stepping back in keeps the door open; a
## body does not count. open() cancels it. A door with no doorway waits the time and closes, as before story 040.
## The wait is never shorter than MIN_EMPTY_TICKS physics ticks: an enemy spawned this frame enters the zone's overlap
## list only after the next physics step, so an empty list for one tick does not mean an empty doorway.
func close_when_clear(wait: float = -1.0) -> void:
	if _state == State.CLOSED or _state == State.CLOSING:
		return
	_close_pending = true
	var minimum: float = MIN_EMPTY_TICKS / float(Engine.physics_ticks_per_second)
	_close_wait = maxf(data.close_delay if wait < 0.0 else wait, minimum)
	_empty_for = 0.0
	set_physics_process(true)


## True while a close_when_clear() is waiting for the doorway to be empty long enough.
func is_close_pending() -> bool:
	return _close_pending


## Seconds the doorway has been empty during the pending close (0 when none is pending).
func get_empty_time() -> float:
	return _empty_for if _close_pending else 0.0


## Living enemies in this door's doorway zone now (0 when the door has no doorway).
func count_enemies_in_doorway() -> int:
	return doorway.count_living_enemies() if doorway != null else 0


func get_state() -> State:
	return _state


## CLOSED / OPENING / OPEN / CLOSING, for logs.
func get_state_name() -> String:
	return State.keys()[_state]


func _physics_process(delta: float) -> void:
	if not _close_pending:
		set_physics_process(false)
		return
	if count_enemies_in_doorway() > 0:
		_empty_for = 0.0
		return
	_empty_for += delta
	if _empty_for >= _close_wait:
		close()


func _cancel_pending_close() -> void:
	_close_pending = false
	_empty_for = 0.0
	set_physics_process(false)


func _play(animation: StringName) -> void:
	for player: AnimationPlayer in _players:
		if player.has_animation(animation):
			player.play(animation)
			player.seek(0.0, true)
		else:
			push_warning("SpawnDoor %s: %s has no clip %s" % [name, player.get_path(), animation])


func _on_animation_finished(animation: StringName) -> void:
	if animation == data.open_animation and _state == State.OPENING:
		_state = State.OPEN
	elif animation == data.close_animation and _state == State.CLOSING:
		_state = State.CLOSED
