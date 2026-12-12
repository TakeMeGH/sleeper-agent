class_name UpgradeCardsCapture
extends Node
## Debug-only capture driver for story 038 (child of a capture scene that instances game.tscn). It plays the real
## flow: waves spawn, their enemies are killed with LevelRotation.debug_kill_enemies() once all are in, the cleared
## wave opens the offer. Waves before the shown one are auto-picked (card 0). Then, per mode, it shows the cards
## (&"offer", &"level"), hovers a card with a real mouse-motion event (&"hover"), or picks with a real key event
## (&"pick", &"last_wave"), and quits `end_after_frames` frames later. Prints "CAP frame=N ..." lines so the
## Movie Maker frame of each moment is known. Not used by the game.

## &"offer", &"level" (same as offer; pre_picks give level II/III cards), &"hover", &"pick" or &"last_wave".
@export var mode: StringName = &"offer"
## Seed of the offer draws (fixed, so the cards are the same every run).
@export var draw_seed: int = 7
## Upgrades picked on RunUpgrades before the first offer (repeat a card to raise it further).
@export var pre_picks: Array[UpgradeCardData] = []
## Offers picked automatically (card 0) before the shown one; 2 brings the visit to its last wave.
@export var auto_pick_waves: int = 0
## Card (0 = leftmost) the hover mode moves the mouse onto, and the card the pick mode picks with its key.
@export var hover_card: int = 1
@export var pick_card: int = 1
## Frames the cards stay up (accepting) before the hover or pick action.
@export var hold_frames: int = 25
## Frames from the action to quit.
@export var end_after_frames: int = 90
## Frames all of a wave's enemies must stand before they are killed.
@export var kill_after_frames: int = 20
## Turn the player toward the level's exit once the first level loads (the exit notice is then in view).
@export var face_exit: bool = false

var _game: LevelRotation
var _offer: UpgradeOffer
var _ups: RunUpgrades
var _offers_seen: int = 0
var _accepting_frames: int = 0
var _acted: bool = false
var _action_frame: int = -1
var _enemies_in_frames: int = 0
var _aim_frames: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_parent() as LevelRotation
	_offer = _game.get_node("UpgradeOffer") as UpgradeOffer
	_ups = _game.get_node("RunUpgrades") as RunUpgrades
	_ups.set_draw_seed(draw_seed)
	for card: UpgradeCardData in pre_picks:
		_ups.pick(card)
	_offer.offer_opened.connect(_on_offer_opened)
	_offer.released.connect(func() -> void: _log("offer released"))
	_game.exit_opened.connect(func(_id: StringName) -> void: _log("exit opened"))
	_game.spawner.wave_cleared.connect(func(wave: int) -> void: _log("wave %d cleared" % wave))
	if face_exit:
		_game.level_loaded.connect(func(_id: StringName, _visit: int) -> void: _aim_frames = 3)


func _process(_delta: float) -> void:
	if _aim_frames > 0:
		_aim_frames -= 1
		if _aim_frames == 0:
			_aim_at_exit()
	if not get_tree().paused and not _offer.is_holding():
		_kill_when_all_in()
	if _acted and Engine.get_process_frames() - _action_frame >= end_after_frames:
		get_tree().quit()
	if not _offer.is_accepting():
		_accepting_frames = 0
		return
	_accepting_frames += 1
	if _offers_seen <= auto_pick_waves:
		if _accepting_frames == 3:
			_offer.pick_index(0)
		return
	if not _acted and _accepting_frames >= hold_frames:
		_acted = true
		_action_frame = Engine.get_process_frames()
		_act()


func _kill_when_all_in() -> void:
	var left: int = _game.spawner.get_enemies_left()
	if left > 0 and get_tree().get_nodes_in_group(&"enemies").size() >= left:
		_enemies_in_frames += 1
		if _enemies_in_frames >= kill_after_frames:
			_enemies_in_frames = 0
			_log("killing %d enemies" % left)
			_game.debug_kill_enemies()
	else:
		_enemies_in_frames = 0


func _act() -> void:
	match mode:
		&"hover":
			var card: UpgradeCard = _offer.get_card_nodes()[hover_card]
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.position = card.get_global_rect().get_center()
			motion.global_position = motion.position
			Input.parse_input_event(motion)
			_log("mouse moved onto card %d at %s" % [hover_card, motion.position])
		&"pick", &"last_wave":
			for pressed: bool in [true, false]:
				var key: InputEventKey = InputEventKey.new()
				key.physical_keycode = KEY_1 + pick_card
				key.keycode = KEY_1 + pick_card
				key.pressed = pressed
				Input.parse_input_event(key)
			_log("key %d sent" % (pick_card + 1))
		_:
			_log("showing the offer")


func _on_offer_opened(cards: Array[UpgradeCardData]) -> void:
	_offers_seen += 1
	var names: Array[String] = []
	for card: UpgradeCardData in cards:
		names.append("%s->%d" % [card.id, _ups.get_level(card.id) + 1])
	_log("offer %d opened: %s" % [_offers_seen, ", ".join(names)])


func _aim_at_exit() -> void:
	var exit_node: Node3D = _game.get_level().get_exit() as Node3D
	var player: Node3D = _game.player
	var head: Node3D = player.get_node("Head") as Node3D
	var delta: Vector3 = exit_node.global_position - head.global_position
	player.rotation.y = atan2(-delta.x, -delta.z)
	head.rotation.x = clampf(atan2(delta.y, Vector2(delta.x, delta.z).length()), -0.6, 0.6)
	_log("aimed at the exit %s" % exit_node.global_position)


func _log(text: String) -> void:
	print("CAP frame=%d %s" % [Engine.get_process_frames(), text])
