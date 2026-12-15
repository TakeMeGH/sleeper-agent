class_name TeammatePanel
extends Control
## The teammate row of the status bar (story 054): one TeammateItem per other player in the session, in slot order,
## at most TeammatePanelData.max_items. Online only: the Hud shows it and calls setup; in solo it stays hidden and idle.
## Each item shows the name and slot colour (Session), the heart rate tinted by its zone and pulsing in danger
## (PlayerStateSync.get_state), or DOWN with the bleed-out timer and OUT (RunState.get_player_life,
## LifeSync.get_bleed_left and get_reviver).
## Display only: every value comes from a getter or a signal; it sends nothing and changes no game state.
## PlayerStateSync and LifeSync are made by PlayerRoster after the Hud's _ready, so they are looked up lazily (find_for)
## on each refresh until found. The Session is reached as /root/Session, never by its autoload name (probes run with
## -s, where autoload names do not compile). The layout is in teammate_panel.tscn and teammate_item.tscn; texts,
## colours and timing in TeammatePanelData.

## Texts, colours, timing and limits (also given to every item).
@export var data: TeammatePanelData
## One per teammate, into %Items.
@export var item_scene: PackedScene

var _hud_data: HudData = null
var _run_state: RunState = null
var _session: SessionService = null
var _states: PlayerStateSync = null
var _life: LifeSync = null
## The item of each teammate shown, by peer id.
var _items: Dictionary[int, TeammateItem] = {}
## Real time, so the bleed-out timer redraws at refresh_hz whatever Engine.time_scale holds.
var _clock: RealClock = RealClock.new()
var _refresh_left: float = 0.0

@onready var _items_box: Container = %Items


func _ready() -> void:
	# The placeholders show the row in the editor; the game spawns one item per teammate.
	for child: Node in _items_box.get_children():
		_items_box.remove_child(child)
		child.queue_free()
	set_process(false)


func _process(delta: float) -> void:
	_refresh_left -= _clock.step(delta)
	if _refresh_left > 0.0:
		return
	_refresh_left = 1.0 / maxf(data.refresh_hz, 0.1)
	_find_streams()
	refresh()


## Starts the panel; the Hud calls it once, online only. [param hud_data] gives the heart zone colours,
## [param run_state] every player's life. Builds the items and keeps them current until the scene ends.
func setup(hud_data: HudData, run_state: RunState) -> void:
	if _hud_data != null:
		return
	if data == null or item_scene == null or hud_data == null or run_state == null:
		push_error("TeammatePanel needs data and item_scene assigned, and HudData and RunState given to setup.")
		return
	_hud_data = hud_data
	_run_state = run_state
	_session = get_node_or_null(^"/root/Session") as SessionService
	if _session != null:
		_session.player_joined.connect(_on_player_joined)
		_session.player_left.connect(_on_player_left)
	_run_state.player_life_changed.connect(_on_player_life_changed)
	_find_streams()
	_rebuild()
	set_process(true)


## Redraws every item from the getters now (also done at TeammatePanelData.refresh_hz and on each signal).
func refresh() -> void:
	for peer_id: int in _items:
		_refresh_item(peer_id)


## The item of teammate [param peer_id], or null when none is shown.
func get_item(peer_id: int) -> TeammateItem:
	return _items.get(peer_id, null) as TeammateItem


## How many teammate items are shown.
func get_item_count() -> int:
	return _items.size()


## One line per item in row order, "<name>: <state>" (probes).
func get_lines() -> Array[String]:
	var lines: Array[String] = []
	for child: Node in _items_box.get_children():
		var item: TeammateItem = child as TeammateItem
		if item != null and not item.is_queued_for_deletion():
			lines.append(": ".join(item.get_lines()))
	return lines


## m:ss of [param seconds], rounded up (a downed teammate's name tag rounds the same way).
static func format_clock(seconds: float) -> String:
	var whole: int = ceili(maxf(seconds, 0.0))
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


# --- Items -------------------------------------------------------------------------------------------------------

## The session's other players in slot order, at most max_items.
func _teammates() -> Array[SessionPlayer]:
	var list: Array[SessionPlayer] = []
	if _session == null or not _session.is_online():
		return list
	var me: int = _session.get_local_peer_id()
	for player: SessionPlayer in _session.get_players():
		if player.peer_id == me:
			continue
		if list.size() >= data.max_items:
			break
		list.append(player)
	return list


## Makes the items match the session: removes those of players gone, adds the new ones, orders them by slot.
## Spawn order: instantiate, add_child, setup.
func _rebuild() -> void:
	var wanted: Array[SessionPlayer] = _teammates()
	var wanted_ids: Array[int] = []
	for player: SessionPlayer in wanted:
		wanted_ids.append(player.peer_id)
	for peer_id: int in _items.keys():
		if not wanted_ids.has(peer_id):
			var gone: TeammateItem = _items[peer_id]
			_items.erase(peer_id)
			_items_box.remove_child(gone)
			gone.queue_free()
	for i: int in wanted.size():
		var player: SessionPlayer = wanted[i]
		var item: TeammateItem = _items.get(player.peer_id, null) as TeammateItem
		if item == null:
			item = item_scene.instantiate() as TeammateItem
			item.data = data
			item.name = "Teammate%d" % player.peer_id
			_items_box.add_child(item)
			_items[player.peer_id] = item
		item.setup(player.peer_id, player.display_name, _session.get_slot_color(player.slot))
		_items_box.move_child(item, i)
	refresh()


## One item from the getters: OUT, DOWN (bleed-out timer, dimmed while a revive pauses it), no state yet, or the
## heart rate (zone colour, pulsing in danger, dimmed when stale).
func _refresh_item(peer_id: int) -> void:
	var item: TeammateItem = get_item(peer_id)
	if item == null:
		return
	var life: int = _run_state.get_player_life(peer_id) if is_instance_valid(_run_state) else RunState.Life.PLAYING
	match life:
		RunState.Life.OUT:
			item.show_out(data.out_text)
		RunState.Life.DOWN:
			var bleed: float = _life.get_bleed_left(peer_id) if _life != null else 0.0
			item.show_down(data.down_format.format({"time": format_clock(bleed)}), _is_bleed_paused(peer_id))
		_:
			var state: PlayerStateSync.TeammateState = _states.get_state(peer_id) if _states != null else null
			if state == null:
				item.show_no_state()
				return
			var danger: bool = state.danger_reason != &"" or data.danger_zones.has(state.zone)
			var stale: bool = _states.get_state_age_seconds(peer_id) > data.stale_seconds
			item.show_heart(state.heart_rate, _zone_color(state.zone), danger, stale)


## True while a revive is held on [param peer_id] and holding one pauses the bleed-out timer.
func _is_bleed_paused(peer_id: int) -> bool:
	if _life == null or _life.get_reviver(peer_id) == 0:
		return false
	return _life.revive_data == null or _life.revive_data.pause_bleed_while_reviving


func _zone_color(zone: HeartRate.Zone) -> Color:
	var index: int = int(zone)
	if index < 0 or index >= _hud_data.zone_colors.size():
		return _hud_data.number_color
	return _hud_data.zone_colors[index]


## Finds the two streams once PlayerRoster has made them (and again if one was freed).
func _find_streams() -> void:
	if _states != null and not is_instance_valid(_states):
		_states = null
	if _states == null:
		_states = PlayerStateSync.find_for(self)
		if _states != null:
			_states.teammate_state_changed.connect(_on_teammate_state_changed)
			_states.teammate_state_removed.connect(_on_teammate_state_changed)
	if _life != null and not is_instance_valid(_life):
		_life = null
	if _life == null:
		_life = LifeSync.find_for(self)


# --- Signals -----------------------------------------------------------------------------------------------------

func _on_player_joined(_player: SessionPlayer) -> void:
	_rebuild()


func _on_player_left(_player: SessionPlayer) -> void:
	_rebuild()


func _on_player_life_changed(peer_id: int, _state: int, _previous: int) -> void:
	_refresh_item(peer_id)


func _on_teammate_state_changed(peer_id: int) -> void:
	_refresh_item(peer_id)
