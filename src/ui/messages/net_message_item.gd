class_name NetMessageItem
extends Label
## Story 054: one short co-op message in the NetMessages stack. It appears (Anim "appear", 0.15 s), stays for the Hold
## timer, fades (Anim "fade", played at the data's fade length), then emits finished and NetMessages removes it.
## Real time: Hold ignores the time scale and the AnimationPlayer is advanced here by a RealClock (its scene keeps the
## idle mode so the editor can preview it); both run while the tree is paused, because the stack's layer is ALWAYS.
## The look (theme variation NetMessage, the 440x24 line, the ellipsis) is in net_message_item.tscn; the colour is the
## message kind's, set by setup().

## The fade ended: the message is gone from the screen.
signal finished

const ANIM_APPEAR: StringName = &"appear"
const ANIM_FADE: StringName = &"fade"

var _clock: RealClock = RealClock.new()
var _fade_speed: float = 1.0
var _done: bool = false

@onready var _hold: Timer = %Hold
@onready var _anim: AnimationPlayer = %Anim


func _ready() -> void:
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_hold.timeout.connect(_on_hold_timeout)
	_anim.animation_finished.connect(_on_animation_finished)
	set_process(false)


## Shows [param line] in [param color]: it appears, stays [param hold_seconds] real seconds (the appear included),
## then fades over [param fade_seconds]. Call after the item is in the tree.
func setup(line: String, color: Color, hold_seconds: float, fade_seconds: float) -> void:
	text = line
	add_theme_color_override(&"font_color", color)
	var fade: Animation = _anim.get_animation(ANIM_FADE)
	_fade_speed = (fade.length if fade != null else 0.5) / maxf(fade_seconds, 0.01)
	_done = false
	_clock = RealClock.new()
	_anim.play(ANIM_APPEAR)
	_anim.advance(0.0)
	_hold.start(maxf(hold_seconds, 0.01))
	set_process(true)


## True once the fade has ended (the stack removes the item then).
func is_finished() -> bool:
	return _done


func _process(delta: float) -> void:
	_anim.advance(_clock.step(delta))


func _on_hold_timeout() -> void:
	_anim.play(ANIM_FADE, -1.0, _fade_speed)
	_anim.advance(0.0)


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name != ANIM_FADE or _done:
		return
	_done = true
	set_process(false)
	finished.emit()
