class_name DownState
extends Node
## Story 053 (D4, online only; LifeSync creates it, the host decides every life state): this machine's own player going
## down, bleeding out and standing back up.
##
## - go_down(): the death collapse (story 018) plays and stays on the floor; input is locked (no moving, shooting or
##   consuming: the failed heart stops the consuming), the crosshair is hidden, and the player is not targetable.
## - go_out(): the player bled out; the collapse stops writing the camera, which SpectateCamera takes over.
## - stand_up(): the heart beats again at the given rate, the collapse rises (DeathFlowData.stand_up_seconds, or the
##   seconds given; 0 = at once), and when it is up the crosshair shows, the player is targetable, and input unlocks
##   (with the mouse captured) unless the caller holds it (CardSync's card round).
## Solo never makes one: there the collapse is RunFlow's, as in story 018.

## The player went down (the collapse started) for [param reason] (HeartRate.REASON_PASSED_OUT / REASON_HEART_ATTACK,
## or &"" when LifeSync put them down without a local failure).
signal went_down(reason: StringName)
## The player bled out (the camera is free for SpectateCamera).
signal went_out
## The stand-up finished: the camera, arms and gun are back (input unlocked if stand_up was asked to).
signal stood_up

var _player: PlayerController
var _collapse: DeathCollapse
var _crosshair: Control
var _down: bool = false
var _out: bool = false
## True between stand_up() and the collapse's stood_up.
var _standing: bool = false
var _unlock_on_stand: bool = false
## Asked when a rise ends and input would unlock; true = something else holds input (see set_input_gate).
var _input_gate: Callable = Callable()


## Wires the local player, the scene's DeathCollapse and the HUD crosshair (hidden while down). Call once.
func setup(player: PlayerController, collapse: DeathCollapse, crosshair: Control) -> void:
	_player = player
	_collapse = collapse
	_crosshair = crosshair
	_collapse.stood_up.connect(_on_collapse_stood_up)


## [param gate] is called (no arguments) when a stand-up finishes and input would unlock. If it returns true, input is
## held by something else (CardSync's card round opened during the rise), so it stays locked and that holder unlocks
## it later. An invalid Callable (the default) unlocks as before. Asked at the end of the rise, not at stand_up(), so a
## card round that opens or closes during the rise is seen.
func set_input_gate(gate: Callable) -> void:
	_input_gate = gate


## The player goes down: the collapse starts from the current view (the fall side from the last hit, as in solo), input
## locks, the crosshair hides, and enemies stop picking the player. Does nothing while already down.
func go_down(reason: StringName) -> void:
	if _down:
		return
	_down = true
	_out = false
	_standing = false
	_player.set_targetable(false)
	if _crosshair != null:
		_crosshair.visible = false
	_collapse.start(reason)
	_player.set_input_locked(true)
	went_down.emit(reason)


## The player bled out: the collapse stays on the floor but stops writing the camera (SpectateCamera writes it). A
## player not down yet goes down first. Does nothing while already out.
func go_out() -> void:
	if not _down:
		go_down(&"")
	if _out:
		return
	_out = true
	_collapse.set_camera_suspended(true)
	went_out.emit()


## The player stands back up (revived, returned, or travelling): the heart beats at [param rate] bpm
## (HeartRate.revive), the player is targetable again, and the collapse rises over [param rise_seconds] (-1 =
## DeathFlowData.stand_up_seconds, 0 = at once). When it is up, the crosshair shows and, when [param unlock_input] is
## true, input unlocks and the mouse is captured. Does nothing unless the player is down or out.
func stand_up(rate: float, rise_seconds: float, unlock_input: bool) -> void:
	if not _down:
		return
	_down = false
	_out = false
	_standing = true
	_unlock_on_stand = unlock_input
	_player.heart_rate.revive(rate)
	_player.set_targetable(true)
	if _collapse.is_active() and not _collapse.is_rising():
		_collapse.stand_up(rise_seconds)
	elif not _collapse.is_rising():
		_finish_stand_up()


## True while the player is down or out (false again from stand_up() on).
func is_down() -> bool:
	return _down


## True while the player is out (bled out, spectating).
func is_out() -> bool:
	return _out


## True from stand_up() until the rise ends (stood_up).
func is_standing_up() -> bool:
	return _standing


func _on_collapse_stood_up() -> void:
	# A new go_down during a rise ends the rise at once; that stood_up is not this stand-up finishing.
	if _standing and not _down:
		_finish_stand_up()


func _finish_stand_up() -> void:
	_standing = false
	if _crosshair != null:
		_crosshair.visible = true
	if _unlock_on_stand and not (_input_gate.is_valid() and bool(_input_gate.call())):
		_player.set_input_locked(false)
		# PlayerStateSync freed the mouse when the heart failed; the player takes it back as PlayerController does.
		if not OS.has_feature("web"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	stood_up.emit()
