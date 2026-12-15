class_name MenuCapture
extends Node
## Debug-only capture driver for story 045 (child of a capture scene that instances main_menu.tscn). Not used by
## the game. It presses the menu's own buttons, waits for a second player (another process joining) and quits
## after a few settled frames, so --write-movie ends on the picture wanted.
##   lobby   : press Host, wait for a second player, settle, quit.
##   waiting : as lobby, then press Start and quit while the run waits for the other player to load.

@export var mode: StringName = &"lobby"
## Frames to let the picture settle after the wanted state is reached.
@export var settle_frames: int = 20
## Gives up (and quits with a FAIL line) after this many frames.
@export var give_up_frames: int = 3000

var _menu: MainMenu
var _frame: int = 0
var _phase: int = 0
var _settle: int = 0
var _start_button: Button


func _ready() -> void:
	_menu = get_parent() as MainMenu


func _process(_delta: float) -> void:
	_frame += 1
	if _frame > give_up_frames:
		print("CAPTURE FAIL: the wanted state was not reached in %d frames" % give_up_frames)
		get_tree().quit(1)
		return
	match _phase:
		0:
			if _frame == 5:
				(_menu.get_node("%HostButton") as Button).pressed.emit()
				_phase = 1
		1:
			if Session.get_player_count() >= 2:
				_phase = 2
		2:
			_settle += 1
			if _settle < settle_frames:
				return
			if mode == &"waiting":
				# Story 046: the lobby (and its Start) is the LobbyScreen instance inside the menu.
				_start_button = _menu.get_node("%LobbyScreen").get_node("%StartButton") as Button
				# The menu is freed when the run loads; this node has to outlive it until the picture is taken.
				reparent(get_tree().root)
				_start_button.pressed.emit()
				_settle = 0
				_phase = 3
			else:
				_finish()
		3:
			_settle += 1
			if _settle >= settle_frames * 6:
				_finish()


func _finish() -> void:
	print("CAPTURE ready: mode=%s players=%d frame=%d" % [mode, Session.get_player_count(), _frame])
	if is_instance_valid(_menu) and _menu.get_node("%LobbyScreen").visible:
		var lobby: LobbyScreen = _menu.get_node("%LobbyScreen") as LobbyScreen
		var start: Button = lobby.get_node("%StartButton") as Button
		var flags: Array[String] = []
		for player: SessionPlayer in Session.get_players():
			flags.append("slot %d %s" % [player.slot, "ready" if player.is_ready else "not ready"])
		print("CAPTURE lobby: mode label \"%s\", start visible=%s disabled=%s, %s"
				% [(lobby.get_node("%ModeLabel") as Label).text, start.visible, start.disabled, ", ".join(flags)])
	get_tree().quit()
