class_name CoopOverlay
extends CanvasLayer
## The co-op lines over the game (story 053, online only; LifeSync creates it, solo never has one): this machine's
## own state when down (bleed-out timer, who is reviving) or out (who the camera follows), the reviver's prompt with
## its ring, and the exit counter. Display only: LifeSync calls the show_ and hide_ methods and owns every state.
## Every word is in CoopOverlayData; the layout and look are in coop_overlay.tscn. Story 054 moved the message line
## to NetMessages (a stack of short messages, src/ui/messages/).
##
## The own-state box sits on the HUD bar's top edge, which online is higher than solo (story 054's teammate row):
## its anchors are set from Hud.get_bar_height_ratio() once the scene is ready (_place_own_state).

@export var data: CoopOverlayData
## Look of the bleed-out timer while it is paused (a revive is held).
@export var timer_paused_modulate: Color = Color(1.0, 1.0, 1.0, 0.45)

## The revive action's key as shown in the prompt.
var _key: String = "?"

@onready var _exit_count: Label = %ExitCount
@onready var _revive_prompt: Control = %RevivePrompt
@onready var _prompt_ring: ReviveRing = %PromptRing
@onready var _prompt_key: Label = %PromptKey
@onready var _prompt_text: Label = %PromptText
@onready var _own_state: Control = %OwnState
@onready var _down_box: Control = %DownBox
@onready var _down_title: Label = %DownTitle
@onready var _bleed_timer: Label = %BleedTimer
@onready var _reviver_row: Control = %ReviverRow
@onready var _reviver_ring: ReviveRing = %ReviverRing
@onready var _reviver_text: Label = %ReviverText
@onready var _out_box: Control = %OutBox
@onready var _out_title: Label = %OutTitle
@onready var _out_hint: Label = %OutHint
@onready var _out_return: Label = %OutReturn


func _ready() -> void:
	# Every piece shows in the editor; the game shows each only when asked.
	_exit_count.visible = false
	_revive_prompt.visible = false
	_down_box.visible = false
	_out_box.visible = false
	# After every _ready of the scene that made this overlay, so the Hud is in its group whatever the tree order.
	_place_own_state.call_deferred()
	if data == null:
		push_error("CoopOverlay needs data assigned.")
		return
	_down_title.text = data.down_title
	_out_hint.text = data.out_hint_text
	_out_return.text = data.out_return_text
	for event: InputEvent in InputMap.action_get_events(data.revive_action):
		var key_event: InputEventKey = event as InputEventKey
		if key_event != null:
			var code: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
			_key = OS.get_keycode_string(code)
			break
	_prompt_key.text = _key


## This machine's player is down: "DOWN", the bleed-out timer ([param seconds_left], dimmed while not
## [param running]) and, while [param reviver_name] is not empty, who is reviving with the ring at
## [param revive_progress] (0 to 1). Hides the out line.
func show_down(seconds_left: float, running: bool, reviver_name: String, revive_progress: float) -> void:
	_out_box.visible = false
	_down_box.visible = true
	var whole: int = ceili(maxf(seconds_left, 0.0))
	_bleed_timer.text = "%d:%02d" % [floori(whole / 60.0), whole % 60]
	_bleed_timer.modulate = Color.WHITE if running else timer_paused_modulate
	_reviver_row.visible = not reviver_name.is_empty()
	if _reviver_row.visible:
		_reviver_text.text = data.reviver_text.format({"name": reviver_name})
		_reviver_ring.progress = revive_progress


## This machine's player is out and its camera follows [param watching_name] ("" when there is nobody to watch).
## Hides the down lines.
func show_out(watching_name: String) -> void:
	_down_box.visible = false
	_out_box.visible = true
	_out_title.text = data.out_alone_text if watching_name.is_empty() else data.out_text.format({"name": watching_name})


## Hides the down and out lines (the player is up again).
func hide_own_state() -> void:
	_down_box.visible = false
	_out_box.visible = false


## The reviver's prompt for [param target_name] with the ring at [param progress] (0 to 1). While [param waiting]
## the hold is done and the host has not confirmed it: the ring stays full and the line says so.
func show_revive_prompt(target_name: String, progress: float, waiting: bool) -> void:
	_revive_prompt.visible = true
	_prompt_ring.progress = 1.0 if waiting else progress
	var line: String = data.revive_waiting_text if waiting else data.revive_prompt_text
	_prompt_text.text = line.format({"key": _key, "name": target_name})


## Hides the reviver's prompt.
func hide_revive_prompt() -> void:
	_revive_prompt.visible = false


## The exit counter: [param at] living players inside the exit out of [param needed].
func show_exit_count(at: int, needed: int) -> void:
	_exit_count.visible = true
	_exit_count.text = data.exit_count_text.format({"at": at, "needed": needed})


## Hides the exit counter.
func hide_exit_count() -> void:
	_exit_count.visible = false


## Every line on screen now, top to bottom (for probes). Messages are NetMessages.get_visible_lines() (story 054).
func get_visible_lines() -> Array[String]:
	var lines: Array[String] = []
	for label: Label in [_exit_count, _prompt_text, _down_title, _bleed_timer, _reviver_text, _out_title, _out_hint,
			_out_return]:
		if label.is_visible_in_tree():
			lines.append(label.text)
	return lines


## Puts the own-state box's bottom edge (still 20 px above, by its offsets) on the HUD bar's top edge:
## 1 - Hud.get_bar_height_ratio() of the screen height. Keeps the scene's anchors when there is no Hud.
func _place_own_state() -> void:
	if not is_inside_tree():
		return
	var hud: Hud = null
	for node: Node in get_tree().get_nodes_in_group(HeartRateScreen.CAMERA_MIRROR_GROUP):
		hud = node as Hud
		if hud != null:
			break
	if hud == null or hud.data == null:
		return
	var top: float = clampf(1.0 - hud.get_bar_height_ratio(), 0.0, 1.0)
	# The properties keep the offsets (set_anchor's default would keep the old position instead).
	_own_state.anchor_bottom = top
	_own_state.anchor_top = top
