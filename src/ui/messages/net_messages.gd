class_name NetMessages
extends CanvasLayer
## Story 054: the short co-op messages ("<name> joined", "<name> left", "<name> is down", "<A> revived <B>"), stacked
## top-left, oldest first, at most NetMessagesData.max_visible; each appears, holds and fades in real time
## (NetMessageItem) and also runs while the tree is paused (process ALWAYS). Display only: it owns no state; others
## call post(). Every word, duration and colour is in NetMessagesData (net_messages.tres); the layout is this scene.
##
## Where it exists: online only. PlayerRoster makes one in the game scene (before LifeSync, which posts "is down" and
## "revived"); the main menu has one so the lobby shows joins and leaves (D2: joins happen only there). Solo never
## shows any: the game scene has none, and the menu's only listens to Session, which raises nothing in solo.
## "Connection to the host lost" is not posted here (decision C): the session ends and the game changes to the menu in
## the same frame, so the menu's own persistent message (Session.take_pending_message) carries it.
##
## Joined and left come from Session.player_joined / player_left. Skipped: this machine's own player (the host's own
## join when its lobby opens), and every player already in the list when the session opened (a client's first list
## raises player_joined for everyone already in the lobby; they did not just join). Each of those is skipped once.
##
## Layout at 1280x720: the stack starts at x 16, y 16 and is line_width wide (in the run 440: x 16-456; the main
## menu's instance 288: x 16-304); 4 lines of 24 px with 4 px gaps end at y 124. In the run it never reaches the
## crosshair (x 600-680 online), the exit count (centred), the gun-name banner (y about 143-203) or the cards' Waiting
## line (centred). A longer text is cut with an ellipsis.

## Group the instance joins (see find_for).
const GROUP: StringName = &"net_messages"
## The scene PlayerRoster instantiates online.
const SCENE_PATH: String = "res://src/ui/messages/net_messages.tscn"
## Where the timing, words and colours live when data is not assigned.
const DATA_PATH: String = "res://assets/data/ui/net_messages.tres"
## Message kinds (NetMessagesData.kind_colors keys).
const KIND_JOINED: StringName = &"joined"
const KIND_LEFT: StringName = &"left"
const KIND_DOWN: StringName = &"down"
const KIND_REVIVED: StringName = &"revived"
const KIND_LOST: StringName = &"lost"

@export var data: NetMessagesData
## One message line (net_message_item.tscn).
@export var item_scene: PackedScene
## Width of the stack and of each line, in pixels from the stack's left edge (x 16); a longer text ends in an
## ellipsis. 440 in the run (x 16-456, clear of the crosshair at x 600). The main menu's instance sets 288 (x 16-304),
## 16 px clear of the lobby panel's left edge at x 320 at 1280x720 (the panel is centred, so wider windows give more).
@export var line_width: float = 440.0

var _session: SessionService = null
## Peer ids in the player list when the session opened: their next player_joined is not news (skipped once each).
var _known_at_open: Dictionary[int, bool] = {}

@onready var _stack: VBoxContainer = %Stack


## The NetMessages of the running scene as seen from [param from_node], or null (solo game, or not in a tree).
static func find_for(from_node: Node) -> NetMessages:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as NetMessages


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	# The stack's lines in the scene are editor placeholders.
	for child: Node in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	_stack.offset_right = _stack.offset_left + line_width
	if data == null:
		data = load(DATA_PATH) as NetMessagesData
	if data == null:
		push_error("NetMessages: %s is missing or not NetMessagesData; using the built-in defaults." % DATA_PATH)
		data = NetMessagesData.new()
	if item_scene == null:
		push_error("NetMessages needs item_scene assigned; no message is shown.")
	_session = get_node_or_null(^"/root/Session") as SessionService
	if _session == null:
		return
	_session.session_opened.connect(_on_session_opened)
	_session.session_ended.connect(_on_session_ended)
	_session.player_joined.connect(_on_player_joined)
	_session.player_left.connect(_on_player_left)


func _exit_tree() -> void:
	if _session == null:
		return
	if _session.session_opened.is_connected(_on_session_opened):
		_session.session_opened.disconnect(_on_session_opened)
	if _session.session_ended.is_connected(_on_session_ended):
		_session.session_ended.disconnect(_on_session_ended)
	if _session.player_joined.is_connected(_on_player_joined):
		_session.player_joined.disconnect(_on_player_joined)
	if _session.player_left.is_connected(_on_player_left):
		_session.player_left.disconnect(_on_player_left)


## Shows [param text] as a new line at the bottom of the stack, in the colour of [param kind] (KIND_*), for
## NetMessagesData.hold_seconds then a fade of fade_seconds (real time). Past max_visible the oldest line goes at once.
## Empty text shows nothing.
func post(text: String, kind: StringName) -> void:
	if text.is_empty() or item_scene == null or _stack == null:
		return
	var live: Array[NetMessageItem] = _live_items()
	var keep: int = maxi(data.max_visible, 1) - 1
	for i: int in range(maxi(live.size() - keep, 0)):
		_remove(live[i])
	var item: NetMessageItem = item_scene.instantiate() as NetMessageItem
	if item == null:
		push_error("NetMessages: item_scene is not a NetMessageItem.")
		return
	var color: Color = data.kind_colors.get(kind, data.default_color)
	item.custom_minimum_size.x = line_width
	_stack.add_child(item)
	item.setup(text, color, data.hold_seconds, data.fade_seconds)
	item.finished.connect(_remove.bind(item))
	if data.log_events:
		print("NETMSG %s: %s" % [kind, text])


## The text of every line on screen now, oldest (top) first (for probes).
func get_visible_lines() -> Array[String]:
	var lines: Array[String] = []
	for item: NetMessageItem in _live_items():
		lines.append(item.text)
	return lines


## The screen rect of every line on screen now, oldest first, in the layer's canvas coordinates (for probes: they must
## miss the crosshair rect).
func get_visible_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for item: NetMessageItem in _live_items():
		rects.append(item.get_global_rect())
	return rects


## Removes every line at once.
func clear() -> void:
	for item: NetMessageItem in _live_items():
		_remove(item)


func _live_items() -> Array[NetMessageItem]:
	var items: Array[NetMessageItem] = []
	if _stack == null:
		return items
	for child: Node in _stack.get_children():
		var item: NetMessageItem = child as NetMessageItem
		if item != null and item.visible and not item.is_queued_for_deletion() and not item.is_finished():
			items.append(item)
	return items


## Takes [param item] off the screen now (hidden, so the stack closes up this frame) and frees it at the frame's end.
func _remove(item: NetMessageItem) -> void:
	if item == null or not is_instance_valid(item) or item.is_queued_for_deletion():
		return
	item.visible = false
	item.queue_free()


func _on_session_opened() -> void:
	_known_at_open.clear()
	for player: SessionPlayer in _session.get_players():
		_known_at_open[player.peer_id] = true


func _on_session_ended(_reason: String) -> void:
	_known_at_open.clear()


func _on_player_joined(player: SessionPlayer) -> void:
	if player == null:
		return
	if _known_at_open.has(player.peer_id):
		_known_at_open.erase(player.peer_id)
		return
	if player.peer_id == _session.get_local_peer_id():
		return
	post(data.joined_text.format({"name": _name_of(player)}), KIND_JOINED)


func _on_player_left(player: SessionPlayer) -> void:
	if player == null:
		return
	_known_at_open.erase(player.peer_id)
	if player.peer_id == _session.get_local_peer_id():
		return
	post(data.left_text.format({"name": _name_of(player)}), KIND_LEFT)


func _name_of(player: SessionPlayer) -> String:
	if player.display_name != "":
		return player.display_name
	return _session.data.default_name_format % player.slot
