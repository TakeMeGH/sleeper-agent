class_name UpgradeOffer
extends CanvasLayer
## The upgrade offer between waves (story 038) and the gate the wave flow waits on.
##
## Flow: a cleared wave starts a hold at once (is_holding() is true from inside the wave_cleared emit, so the
## spawner and the level rotation, which check it right after, cannot slip past). After a beat in real seconds the
## tree is paused, the mouse is freed, any hold in progress is ended and the cards deal in. A click on a card or
## the 1/2/3 key picks one (there is no skip and no reroll); RunUpgrades applies it, the tree resumes, the mouse
## returns and `released` is emitted. No offer (the gate stays open) when the pool has no card left, the run has
## ended or the level is traveling. The root runs in PROCESS_MODE_ALWAYS and every timer here counts real seconds.

## Emitted when the hold ends: the pick is made, or the offer was cancelled (run ended, level left).
signal released
## Emitted when the tree is paused and the cards are on screen.
signal offer_opened(cards: Array[UpgradeCardData])
## Emitted when a card is picked, with its new level.
signal card_picked(card: UpgradeCardData, level: int)

@export var data: UpgradeOfferData
## Item scene of one card.
@export var card_scene: PackedScene
@export var spawner: WaveSpawner
@export var level_rotation: LevelRotation
@export var run_state: RunState
@export var run_upgrades: RunUpgrades
## Whose consume hold ends when the cards appear (optional).
@export var substances: SubstanceInventory
## Whose buy hold ends when the cards appear (optional).
@export var interactor: Interactor
## Print offer events.
@export var log_events: bool = true

@export_group("Debug")
## Starts an offer this many real seconds after the scene starts (0 = off).
@export var debug_offer_after_seconds: float = 0.0
## Picks the card at debug_pick_index this many real seconds after the cards accept input (0 = off).
@export var debug_pick_after_seconds: float = 0.0
@export var debug_pick_index: int = 0

var _holding: bool = false
var _open: bool = false
var _accepting: bool = false
var _resolving: bool = false
var _paused_by_offer: bool = false
var _mouse_taken: bool = false
## The tree this offer paused, kept so _exit_tree can unpause it when the node is already outside the tree.
var _paused_tree: SceneTree
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
## Bumped when an offer is cancelled; a coroutine of an older offer stops when it sees a newer value.
var _token: int = 0
var _cards: Array[UpgradeCardData] = []
var _card_nodes: Array[UpgradeCard] = []
var _dim_tween: Tween
var _picked_node: UpgradeCard

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _header: Label = %Header
@onready var _card_row: HBoxContainer = %CardRow
@onready var _deal_player: AudioStreamPlayer = %DealPlayer
@onready var _hover_player: AudioStreamPlayer = %HoverPlayer
@onready var _pick_player: AudioStreamPlayer = %PickPlayer


func _ready() -> void:
	# The editor shows placeholder cards in the row; the offer builds the real ones.
	_clear_cards()
	_root.visible = false
	_dim.color = Color(data.dim_color.r, data.dim_color.g, data.dim_color.b, data.dim_opacity)
	_header.text = data.header_text
	_setup_player(_deal_player, data.deal_sound, data.deal_volume_db)
	_setup_player(_hover_player, data.hover_sound, data.hover_volume_db)
	_setup_player(_pick_player, data.pick_sound, data.pick_volume_db)
	if run_state != null:
		run_state.run_ended.connect(_on_run_ended)
	if level_rotation != null:
		level_rotation.travel_started.connect(_on_travel_started)
	if debug_offer_after_seconds > 0.0:
		_debug_start_offer()


func _exit_tree() -> void:
	# A restart reloads the scene while an offer may be open: the tree must never stay paused.
	_token += 1
	if _paused_by_offer and _paused_tree != null:
		_paused_tree.paused = false
	_paused_by_offer = false
	_paused_tree = null
	_restore_mouse()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null:
		return
	# Every key is swallowed while the cards are up: the weapon slots and Escape never see it.
	get_viewport().set_input_as_handled()
	if key_event.pressed and not key_event.echo and _accepting:
		var index: int = data.pick_keycodes.find(key_event.physical_keycode)
		if index >= 0:
			pick_index(index)


## True from the wave being cleared until the pick is made (or the offer is cancelled). The spawner and the
## level rotation wait on this and on `released`.
func is_holding() -> bool:
	return _holding


## True while the cards are on screen and the tree is paused by this offer.
func is_open() -> bool:
	return _open


## True when a click or key can pick now (all cards dealt, guard time over).
func is_accepting() -> bool:
	return _accepting


## The cards of the current offer, left to right (empty when none).
func get_cards() -> Array[UpgradeCardData]:
	return _cards.duplicate()


## The card nodes of the current offer, left to right (empty when none).
func get_card_nodes() -> Array[UpgradeCard]:
	return _card_nodes.duplicate()


## Starts an offer as if a wave had just been cleared: draws the cards, starts the hold at once, and after the beat
## pauses and shows them. Returns false (and holds nothing) when an offer is already running, the pool has no card
## left, the run has ended or the level is traveling.
func start_offer() -> bool:
	if _holding or run_upgrades == null or run_upgrades.pool == null:
		return false
	if _is_blocked():
		return false
	var drawn: Array[UpgradeCardData] = run_upgrades.draw_offer()
	if drawn.is_empty():
		return false
	_cards = drawn
	_holding = true
	_token += 1
	_run_offer(_token)
	return true


## Picks the card at index (0 = leftmost) as a click on it would. False when the cards do not accept a pick now.
func pick_index(index: int) -> bool:
	if not _open or not _accepting or _resolving or index < 0 or index >= _cards.size():
		return false
	_resolving = true
	_accepting = false
	var card: UpgradeCardData = _cards[index]
	_picked_node = _card_nodes[index]
	var level: int = run_upgrades.pick(card)
	if log_events:
		print("OFFER picked %s level=%d" % [card.id, level])
	card_picked.emit(card, level)
	_resolve_pick(_token)
	return true


func _is_blocked() -> bool:
	if run_state != null and run_state.has_ended():
		return true
	return level_rotation != null and level_rotation.is_traveling()


func _wait(seconds: float) -> void:
	# process_always, not physics, ignore_time_scale: real seconds, also while the tree is paused.
	await get_tree().create_timer(maxf(seconds, 0.0), true, false, true).timeout


func _run_offer(token: int) -> void:
	await _wait(data.beat_seconds)
	if token != _token:
		return
	if _is_blocked():
		_finish()
		return
	_open_cards(token)


func _open_cards(token: int) -> void:
	if substances != null:
		substances.stop_consuming()
	if interactor != null:
		interactor.cancel_hold()
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_mouse_taken = true
	_paused_tree = get_tree()
	_paused_tree.paused = true
	_paused_by_offer = true
	_open = true
	_build_cards()
	_root.visible = true
	_fade_dim(true, 0.0)
	if log_events:
		var ids: Array[String] = []
		for card: UpgradeCardData in _cards:
			ids.append(String(card.id))
		print("OFFER open cards=%s" % ", ".join(ids))
	offer_opened.emit(_cards)
	for node: UpgradeCard in _card_nodes:
		node.play_deal()
		_play(_deal_player)
		await _wait(data.deal_gap_seconds)
		if token != _token:
			return
	await _wait(data.pick_guard_seconds)
	if token != _token:
		return
	_accepting = true
	for node: UpgradeCard in _card_nodes:
		node.set_hover_enabled(true)
	if debug_pick_after_seconds > 0.0:
		await _wait(debug_pick_after_seconds)
		if token == _token:
			pick_index(debug_pick_index)


func _build_cards() -> void:
	_clear_cards()
	for i: int in _cards.size():
		var node: UpgradeCard = card_scene.instantiate() as UpgradeCard
		_card_row.add_child(node)
		var level: int = run_upgrades.get_level(_cards[i].id) + 1
		var key_text: String = ""
		if i < data.pick_keycodes.size():
			key_text = OS.get_keycode_string(data.pick_keycodes[i] as Key)
		node.setup(_cards[i], level, key_text, data)
		node.set_dealt(false)
		node.picked.connect(_on_card_clicked)
		node.hover_changed.connect(_on_card_hover_changed)
		_card_nodes.append(node)


func _clear_cards() -> void:
	_card_nodes.clear()
	for child: Node in _card_row.get_children():
		_card_row.remove_child(child)
		child.queue_free()


func _resolve_pick(token: int) -> void:
	# The picked card pulses, the others fall away, the dim fades out over the last of pick_hold_seconds.
	var picked_index: int = _card_nodes.find(_picked_node)
	for i: int in _card_nodes.size():
		if i == picked_index:
			_card_nodes[i].play_picked()
		else:
			_card_nodes[i].play_dismissed(-1.0 if i < picked_index else 1.0)
	_play(_pick_player)
	_fade_dim(false, maxf(data.pick_hold_seconds - data.dim_fade_out_seconds, 0.0))
	if data.pick_hold_seconds > 0.0:
		await _wait(data.pick_hold_seconds)
		if token != _token:
			return
	_clear_cards()
	_root.visible = false
	_paused_tree.paused = false
	_paused_by_offer = false
	_paused_tree = null
	# The tree runs again with the mouse still free: the weapon holder drops the click that picked, so it fires no shot.
	for i: int in maxi(data.resume_physics_frames, 0):
		await get_tree().physics_frame
		if token != _token:
			return
	_restore_mouse()
	_finish()


## Fades the dim and the header in (true) or out (false) after delay real seconds.
func _fade_dim(fade_in: bool, delay: float) -> void:
	if _dim_tween != null and _dim_tween.is_valid():
		_dim_tween.kill()
	var start: float = 0.0 if fade_in else 1.0
	var target: float = 1.0 if fade_in else 0.0
	var seconds: float = data.dim_fade_in_seconds if fade_in else data.dim_fade_out_seconds
	_dim.modulate.a = start
	_header.modulate.a = start
	_dim_tween = create_tween()
	_dim_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dim_tween.set_ignore_time_scale(true)
	_dim_tween.set_parallel(true)
	_dim_tween.tween_property(_dim, "modulate:a", target, seconds).set_delay(delay)
	_dim_tween.tween_property(_header, "modulate:a", target, seconds).set_delay(delay)


func _setup_player(player: AudioStreamPlayer, stream: AudioStream, volume_db: float) -> void:
	player.stream = stream
	player.bus = data.sound_bus
	player.volume_db = volume_db


func _play(player: AudioStreamPlayer) -> void:
	if player.stream != null:
		player.play()


func _on_card_hover_changed(_card: UpgradeCard, hovering: bool) -> void:
	if hovering and _accepting:
		_play(_hover_player)


func _restore_mouse() -> void:
	if _mouse_taken:
		Input.mouse_mode = _previous_mouse_mode
		_mouse_taken = false


## Ends the offer and opens the gate.
func _finish() -> void:
	_open = false
	_accepting = false
	_resolving = false
	_holding = false
	_cards = []
	if log_events:
		print("OFFER released")
	released.emit()


## Stops an offer in any stage. restore_game false leaves the pause and the mouse to whoever took over (run end).
func _cancel(restore_game: bool) -> void:
	if not _holding:
		return
	_token += 1
	_clear_cards()
	_root.visible = false
	if restore_game:
		if _paused_by_offer and _paused_tree != null:
			_paused_tree.paused = false
		_paused_by_offer = false
		_paused_tree = null
		_restore_mouse()
	# restore_game false (run end): the flags stay, so _exit_tree still unpauses and restores the mouse.
	_finish()


func _debug_start_offer() -> void:
	await _wait(debug_offer_after_seconds)
	start_offer()


func _on_card_clicked(card: UpgradeCard) -> void:
	pick_index(_card_nodes.find(card))


func _on_run_ended(_reason: StringName) -> void:
	_cancel(false)


func _on_travel_started(_from_level_id: StringName) -> void:
	_cancel(true)
