class_name DebugPanel
extends CanvasLayer
## Story 070: the debug panel. F1 (input action debug_panel) opens and closes it: pages (tabs) of cheats and tunable
## values, on the side of the screen with the game running beside it.
##
## It exists exactly when the cheats do (Cheats.is_allowed: debug builds, and release builds while
## CheatData.enabled_in_release). Otherwise it never joins its group and frees itself at once: find_for returns null
## and F1 does nothing.
##
## While open, this machine's player is held through PlayerController.set_debug_hold, a flag of its own, so closing the
## panel leaves input_locked and the online Esc menu's hold alone. The mouse is free (set again every frame) and goes
## back to its mode from before on close, unless another screen holds the player or pauses the tree then. Nothing
## pauses; the panel also runs while the tree is paused (the solo upgrade cards). It closes by itself when the run ends,
## and F1 is ignored after that. It reopens on the page it was closed on.
##
## Two ways to add a value; neither touches this panel's scene or script.
##
## 1. A number on a resource, no code: add a DebugValueEntry to DebugPanelData.entries
##    (assets/data/debug/debug_panel.tres) in the inspector. For example page Heart, label "Fall per second", resource
##    heart_rate.tres, property drop_per_second, 0 to 20 in steps of 0.1, upgrade_stat heart.drop_per_second. It shows
##    as a slider row with the file's value as its default and a Reset button.
##
## 2. From the system that owns the value, one call each (in its _ready). A page appears with its first row; each row
##    goes away when the node passed last leaves the tree:
## [codeblock]
## var panel: DebugPanel = DebugPanel.find_for(self)
## if panel != null:
##     panel.add_button(&"Enemies", "Kill all", kill_all, self)
##     panel.add_toggle(&"Enemies", "Frozen", is_frozen, set_frozen, self)
##     panel.add_number(&"Enemies", "Speed", func() -> float: return speed,
##             func(value: float) -> void: speed = value, 0.0, 10.0, 0.1, self)
##     panel.add_readout(&"Enemies", "Alive", func() -> String: return str(count_alive()), self)
## [/codeblock]

## The panel opened: the player is held and the mouse is free.
signal opened
## The panel closed (F1, close(), or by itself at the run's end).
signal closed

## Group the panel joins while the cheats are on (see find_for).
const GROUP: StringName = &"debug_panel"
## The input action that opens and closes the panel (F1).
const TOGGLE_ACTION: StringName = &"debug_panel"
const PAGE_SCENE: PackedScene = preload("res://src/debug/debug_page.tscn")
const BUTTON_ROW_SCENE: PackedScene = preload("res://src/debug/debug_row_button.tscn")
const TOGGLE_ROW_SCENE: PackedScene = preload("res://src/debug/debug_row_toggle.tscn")
const NUMBER_ROW_SCENE: PackedScene = preload("res://src/debug/debug_row_number.tscn")
const READOUT_ROW_SCENE: PackedScene = preload("res://src/debug/debug_row_readout.tscn")

## Page order, data entries, poll rate, blocked actions.
@export var data: DebugPanelData
## The cheats' data: the panel exists exactly when the cheats do.
@export var cheat_data: CheatData
## This machine's player, held while the panel is open.
@export var player: PlayerController
## The run: F1 is ignored once it has ended, and the panel closes when it ends.
@export var run_state: RunState

## Every resource a data entry tunes, held for as long as the game runs. Without it, a return to the main menu frees the
## tuned file from the resource cache and the next run reads the file again; with it, a tuned value lasts until the
## game is closed (restart, level change, main menu).
static var _held_resources: Array[Resource] = []

@onready var _root: Control = %Root
@onready var _tabs: TabContainer = %Tabs

var _enabled: bool = false
var _open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
## The page shown, as last chosen (a tab click or show_page); &"" until then, which shows the first tab.
var _current_page: StringName = &""
var _pages: Dictionary[StringName, DebugPage] = {}
## Place of each page among the tabs: its index in data.page_order, or after them in arrival order.
var _ranks: Dictionary[StringName, int] = {}
## True while a page is being added: the tab moves that causes are not a page choice.
var _arranging: bool = false
## add_* calls made before _ready (a system readied before the panel), run in _ready.
var _pending: Array[Callable] = []
## Rows of each owner node, removed when it leaves the tree.
var _rows_by_owner: Dictionary[Node, Array] = {}
var _blocked_actions: Array[StringName] = []
var _next_poll_msec: int = 0


func _enter_tree() -> void:
	_enabled = Cheats.is_allowed(cheat_data)
	if _enabled:
		add_to_group(GROUP)


func _ready() -> void:
	if not _enabled:
		queue_free()
		return
	visible = false
	set_process(false)
	for action: StringName in data.blocked_actions:
		if InputMap.has_action(action):
			_blocked_actions.append(action)
		else:
			push_warning("DebugPanel: input action %s (DebugPanelData.blocked_actions) is not in the input map; not blocked."
					% action)
	_tabs.tab_changed.connect(_on_tab_changed)
	if run_state != null:
		run_state.run_ended.connect(_on_run_ended)
	for pending: Callable in _pending:
		pending.call()
	_pending.clear()
	for entry: DebugValueEntry in data.entries:
		_add_entry(entry)


func _exit_tree() -> void:
	if _open:
		_open = false
		_hold_player(false)


# ---- finding the panel -----------------------------------------------------------------------------------------

## The debug panel of the running scene as seen from [param from_node], or null when the cheats are off (or the node
## is not in a tree). Every caller checks for null.
static func find_for(from_node: Node) -> DebugPanel:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as DebugPanel


# ---- the code way in -------------------------------------------------------------------------------------------

## Adds a button row to [param page]: [param label] on it, [param action] called on a press. [param enabled_check] is
## optional and returns "" while the button may act, else the reason it cannot (the button is greyed out with the
## reason as its tooltip). The row goes when [param owner_node] leaves the tree.
func add_button(page: StringName, label: String, action: Callable, owner_node: Node,
		enabled_check: Callable = Callable()) -> void:
	if not is_node_ready():
		_pending.append(add_button.bind(page, label, action, owner_node, enabled_check))
		return
	var row: DebugRowButton = BUTTON_ROW_SCENE.instantiate() as DebugRowButton
	_place(row, page, owner_node)
	row.setup(label, action, enabled_check)


## Adds an on/off row to [param page]: [param getter] returns whether it is on (polled while the panel is open, so the
## row follows changes made elsewhere), [param setter] takes the new state. The row goes when [param owner_node]
## leaves the tree.
func add_toggle(page: StringName, label: String, getter: Callable, setter: Callable, owner_node: Node) -> void:
	if not is_node_ready():
		_pending.append(add_toggle.bind(page, label, getter, setter, owner_node))
		return
	var row: DebugRowToggle = TOGGLE_ROW_SCENE.instantiate() as DebugRowToggle
	_place(row, page, owner_node)
	row.setup(label, getter, setter)


## Adds a number row to [param page]: a slider and a field from [param min_value] to [param max_value] in steps of
## [param step]. [param getter] returns the value (polled while open), [param setter] takes a new one. Its default
## and Reset are the value the getter returns now. The row goes when [param owner_node] leaves the tree.
func add_number(page: StringName, label: String, getter: Callable, setter: Callable, min_value: float,
		max_value: float, step: float, owner_node: Node) -> void:
	if not is_node_ready():
		_pending.append(add_number.bind(page, label, getter, setter, min_value, max_value, step, owner_node))
		return
	var row: DebugRowNumber = NUMBER_ROW_SCENE.instantiate() as DebugRowNumber
	_place(row, page, owner_node)
	row.setup(label, getter, setter, min_value, max_value, step, float(getter.call()), Callable())


## Adds a read-only row to [param page]: [param label] and the value [param getter] returns, shown with str() and
## polled while the panel is open. The row goes when [param owner_node] leaves the tree.
func add_readout(page: StringName, label: String, getter: Callable, owner_node: Node) -> void:
	if not is_node_ready():
		_pending.append(add_readout.bind(page, label, getter, owner_node))
		return
	var row: DebugRowReadout = READOUT_ROW_SCENE.instantiate() as DebugRowReadout
	_place(row, page, owner_node)
	row.setup(label, getter)


# ---- open and close --------------------------------------------------------------------------------------------

## True while the panel is open.
func is_open() -> bool:
	return _open


## True when F1 may open the panel now: it is in the tree and the run has not ended.
func can_open() -> bool:
	return is_inside_tree() and not (run_state != null and run_state.has_ended())


## Opens the panel on the page it was closed on: holds this machine's player, frees the mouse and releases the
## blocked actions. Never pauses. Does nothing when already open.
func open() -> void:
	if _open:
		return
	_open = true
	_previous_mouse_mode = Input.mouse_mode
	_hold_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_release_blocked_actions()
	visible = true
	set_process(true)
	refresh()
	opened.emit()


## Closes the panel: lets go of the player and puts the mouse back as it was before opening, unless another screen now
## holds the player or pauses the tree, or this is the web build (the next click captures there). Does nothing when
## closed.
func close() -> void:
	_close(true)


## Opens the panel when closed (if can_open()), closes it when open. What F1 does.
func toggle() -> void:
	if _open:
		close()
	elif can_open():
		open()


# ---- pages and rows --------------------------------------------------------------------------------------------

## The pages, in tab order.
func get_page_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for i: int in _tabs.get_tab_count():
		names.append((_tabs.get_tab_control(i) as DebugPage).page_name)
	return names


## The page shown (also while closed: the one the panel opens on); &"" while there is none.
func get_current_page() -> StringName:
	var page: DebugPage = _tabs.get_current_tab_control() as DebugPage
	return page.page_name if page != null else &""


## Shows [param page_name], as a tab click does. False when there is no such page.
func show_page(page_name: StringName) -> bool:
	if not _pages.has(page_name):
		return false
	_current_page = page_name
	_tabs.current_tab = _tabs.get_tab_idx_from_control(_pages[page_name])
	return true


## The row labelled [param label] on [param page_name], or null. Cast it to its kind to drive it from a script:
## DebugRowButton.press(), DebugRowToggle.set_value(bool), DebugRowNumber.set_value(float) / reset(),
## DebugRowReadout.get_value_text().
func find_row(page_name: StringName, label: String) -> DebugRow:
	if not _pages.has(page_name):
		return null
	for row: DebugRow in _pages[page_name].get_rows():
		if row.get_label_text() == label:
			return row
	return null


## Re-reads every row on the shown page now. The panel does it every DebugPanelData.poll_seconds while open.
func refresh() -> void:
	_next_poll_msec = Time.get_ticks_msec() + int(data.poll_seconds * 1000.0)
	var page: DebugPage = _tabs.get_current_tab_control() as DebugPage
	if page != null:
		page.refresh()


# ---- input and polling -----------------------------------------------------------------------------------------

## F1 is read here, before the GUI, so it closes the panel even while a number field has focus.
func _input(event: InputEvent) -> void:
	if _open:
		_release_pressed(event)
	if not event.is_action_pressed(TOGGLE_ACTION):
		return
	if not _open and not can_open():
		return
	toggle()
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _open:
		set_process(false)
		return
	# Another screen may capture the mouse while the panel is open (the Esc menu closing, the cards after a pick).
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Time.get_ticks_msec() >= _next_poll_msec:
		refresh()


# ---- internals -------------------------------------------------------------------------------------------------

## [param restore_mouse]: apply close()'s mouse rule; false leaves the mouse to whoever comes next (the results).
func _close(restore_mouse: bool) -> void:
	if not _open:
		return
	_open = false
	set_process(false)
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner != null and _root.is_ancestor_of(focus_owner):
		focus_owner.release_focus()
	visible = false
	_hold_player(false)
	if restore_mouse and (_previous_mouse_mode != Input.MOUSE_MODE_CAPTURED or _may_capture()):
		Input.mouse_mode = _previous_mouse_mode
	closed.emit()


## True when closing may capture the mouse again: not the web build, the tree is not paused, and nothing else holds
## the player.
func _may_capture() -> bool:
	if OS.has_feature("web") or get_tree().paused:
		return false
	return player != null and is_instance_valid(player) and not player.is_input_blocked()


func _hold_player(held: bool) -> void:
	if player != null and is_instance_valid(player):
		player.set_debug_hold(held)


func _release_blocked_actions() -> void:
	for action: StringName in _blocked_actions:
		if Input.is_action_pressed(action):
			Input.action_release(action)


## Releases a blocked action the moment [param event] presses it. The event itself goes on, so a click still reaches
## the panel's buttons.
func _release_pressed(event: InputEvent) -> void:
	for action: StringName in _blocked_actions:
		if event.is_action(action) and Input.is_action_pressed(action):
			Input.action_release(action)


## A data entry's slider row. An entry whose resource or property is missing, or whose property is not a number, is
## skipped with a warning.
func _add_entry(entry: DebugValueEntry) -> void:
	if entry == null or entry.resource == null or not (entry.property in entry.resource):
		push_warning("DebugPanel: an entry in %s has no resource or no property '%s'; skipped."
				% [data.resource_path, entry.property if entry != null else &""])
		return
	var resource: Resource = entry.resource
	var property: StringName = entry.property
	var current: Variant = resource.get(property)
	if typeof(current) != TYPE_FLOAT and typeof(current) != TYPE_INT:
		push_warning("DebugPanel: %s.%s is not a number; its entry is skipped." % [resource.resource_path, property])
		return
	if not _held_resources.has(resource):
		_held_resources.append(resource)
	var whole: bool = typeof(current) == TYPE_INT
	var getter: Callable = func() -> float: return float(resource.get(property))
	var setter: Callable = func(value: float) -> void:
		if whole:
			resource.set(property, roundi(value))
		else:
			resource.set(property, value)
	var effect: Callable = Callable()
	if entry.upgrade_stat != &"":
		var stat: StringName = entry.upgrade_stat
		effect = func(base: float) -> float: return RunUpgrades.apply_to(self, stat, base)
	var row: DebugRowNumber = NUMBER_ROW_SCENE.instantiate() as DebugRowNumber
	_place(row, entry.page, null)
	row.setup(entry.label, getter, setter, entry.min_value, entry.max_value, entry.step,
			_file_value(resource, property), effect)


## The value [param property] has in the resource's file on disk: the default and Reset of a data entry. A tuned value
## lasts across scenes, so the value in memory may no longer be the file's. A resource with no file of its own gives
## its value now.
func _file_value(resource: Resource, property: StringName) -> float:
	var path: String = resource.resource_path
	if path.is_empty() or path.contains("::"):
		return float(resource.get(property))
	var on_disk: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	return float(on_disk.get(property)) if on_disk != null else float(resource.get(property))


## Puts [param row] at the bottom of its page (made on first use) and ties it to [param owner_node].
func _place(row: DebugRow, page_name: StringName, owner_node: Node) -> void:
	_page(page_name).add_row(row)
	row.tied_owner = owner_node
	if owner_node == null:
		return
	if not _rows_by_owner.has(owner_node):
		_rows_by_owner[owner_node] = []
		owner_node.tree_exiting.connect(_on_owner_exiting.bind(owner_node), CONNECT_ONE_SHOT)
	_rows_by_owner[owner_node].append(row)


## The page [param page_name], made and placed among the tabs (data.page_order, unknown pages last) the first time.
func _page(page_name: StringName) -> DebugPage:
	if _pages.has(page_name):
		return _pages[page_name]
	var order: int = data.page_order.find(page_name)
	_ranks[page_name] = order if order >= 0 else data.page_order.size() + _pages.size()
	var index: int = 0
	for other: StringName in _pages:
		if _ranks[other] < _ranks[page_name]:
			index += 1
	var page: DebugPage = PAGE_SCENE.instantiate() as DebugPage
	page.page_name = page_name
	page.name = String(page_name).validate_node_name()
	_arranging = true
	_tabs.add_child(page)
	_tabs.move_child(page, index)
	_tabs.set_tab_title(index, String(page_name))
	_pages[page_name] = page
	_tabs.current_tab = _tabs.get_tab_idx_from_control(_pages[_current_page]) if _current_page != &"" else 0
	_arranging = false
	return page


func _on_owner_exiting(owner_node: Node) -> void:
	var rows: Array = _rows_by_owner.get(owner_node, [])
	_rows_by_owner.erase(owner_node)
	if not is_inside_tree():
		return
	for row: DebugRow in rows:
		row.get_parent().remove_child(row)
		row.queue_free()


func _on_tab_changed(tab: int) -> void:
	if _arranging:
		return
	var page: DebugPage = _tabs.get_tab_control(tab) as DebugPage
	if page != null:
		_current_page = page.page_name
	if _open:
		refresh()


## The results take over the screen and the mouse.
func _on_run_ended(_reason: StringName) -> void:
	_close(false)
