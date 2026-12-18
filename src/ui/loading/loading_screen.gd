class_name LoadingScreen
extends CanvasLayer
## Covers the change from the title screen to the run: a tip and LOADING on the title screen's backdrop. Once the
## screen has been drawn it loads the scene (a plain load that holds the main thread, unless
## LoadingScreenData.background_load is on and the build has threads), switches to it, lets the new scene's first
## frames run underneath, then fades out and frees itself.
##
## Session adds it to the tree's root, not to the current scene, so it survives the scene change, then calls
## load_scene(). Layout and look are in loading_screen.tscn; texts and timing in loading_screen.tres.

## Emitted once the new scene is the current scene (the screen still covers it).
signal scene_changed
## Emitted when the screen has faded out, just before it frees itself (also after cancel()).
signal finished

const PULSE_ANIMATION: StringName = &"pulse"
const FADE_ANIMATION: StringName = &"fade_out"

## Texts and timing.
@export var data: LoadingScreenData

@onready var _tip_block: Control = %TipBlock
@onready var _tip_heading: Label = %TipHeading
@onready var _tip_text: Label = %TipText
@onready var _loading_label: Label = %LoadingLabel
@onready var _pulse_player: AnimationPlayer = %PulsePlayer
@onready var _fade_player: AnimationPlayer = %FadePlayer

var _path: String = ""
var _started_msec: int = 0
var _cancelled: bool = false
var _changed: bool = false


func _ready() -> void:
	if data == null:
		push_error("LoadingScreen needs data assigned.")
		return
	layer = data.layer
	_loading_label.text = data.loading_text
	_tip_heading.text = data.tip_heading
	var tip: String = pick_tip(data.tips)
	_tip_text.text = tip
	_tip_block.visible = not tip.is_empty()
	_pulse_player.play(PULSE_ANIMATION)


## Loads the scene at [param path] and makes it the current scene, then fades out and frees itself. Call once,
## after adding the screen to the tree's root. A failed load falls back to change_scene_to_file (which reports why).
func load_scene(path: String) -> void:
	if not _path.is_empty() or data == null:
		return
	_path = path
	_started_msec = Time.get_ticks_msec()
	for i: int in data.draw_frames_before_load:
		await get_tree().process_frame
	if _cancelled:
		_finish()
		return
	var packed: PackedScene = await _load(path)
	if _cancelled:
		_finish()
		return
	var err: Error
	if packed == null:
		push_error("LoadingScreen: cannot load %s" % path)
		err = get_tree().change_scene_to_file(path)
	else:
		err = get_tree().change_scene_to_packed(packed)
	if err != OK:
		push_error("LoadingScreen: cannot change to %s (%s)" % [path, error_string(err)])
		_finish()
		return
	await get_tree().scene_changed
	_changed = true
	scene_changed.emit()
	for i: int in data.settle_frames:
		await get_tree().process_frame
	var left: float = data.min_seconds - float(Time.get_ticks_msec() - _started_msec) / 1000.0
	if left > 0.0 and not _cancelled:
		# process_always, ignore_time_scale: real seconds, whatever the new scene does with pause or time scale.
		await get_tree().create_timer(left, true, false, true).timeout
	if not _cancelled:
		_fade_player.play(FADE_ANIMATION)
		await _fade_player.animation_finished
	_finish()


## Stops waiting and frees the screen at the next step (Session calls it when it goes back to the menu mid-load).
## A threaded load already running finishes in the background; its scene is never switched to.
func cancel() -> void:
	_cancelled = true


## True from load_scene() until the new scene is the current scene (false again while the screen fades out).
func is_loading() -> bool:
	return not _path.is_empty() and not _changed and not _cancelled


## One tip from [param list] at random, or "" when there is none.
static func pick_tip(list: TipListData) -> String:
	if list == null or list.tips.is_empty():
		return ""
	return list.tips[randi() % list.tips.size()]


## A plain load, which holds the main thread (the screen was drawn before it starts); with data.background_load on a
## build with threads, the threaded loader instead, polled each frame so the screen keeps animating.
func _load(path: String) -> PackedScene:
	if not data.background_load or not OS.has_feature("threads"):
		return ResourceLoader.load(path) as PackedScene
	if ResourceLoader.load_threaded_request(path) != OK:
		return ResourceLoader.load(path) as PackedScene
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	return ResourceLoader.load_threaded_get(path) as PackedScene


func _finish() -> void:
	finished.emit()
	queue_free()
