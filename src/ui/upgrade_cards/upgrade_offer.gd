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
##
## Online (story 052 part C, D8; CardSync drives it through set_online): every machine opens its own offer when the
## host clears a wave (open_round_offer), from its own RunUpgrades, and nothing pauses. While this machine's cards are
## up only its own player is held (CardSync's input blocker) and the mouse is free. After the pick the cards go, the
## player plays on and the Waiting label names who is still choosing; the hold (and `released`) lasts until CardSync
## ends the round (end_round: every pick in, or the timer). When the timer runs out here, a random card is picked.
## Solo never calls set_online, so every step of the solo flow above, its signals and its timings are unchanged.

## Emitted when the hold ends: the pick is made, or the offer was cancelled (run ended, level left).
signal released
## Emitted when the tree is paused and the cards are on screen.
signal offer_opened(cards: Array[UpgradeCardData])
## Emitted when a card is picked, with its new level.
signal card_picked(card: UpgradeCardData, level: int)
## Online only (story 052 part C), right after card_picked: this machine's player picked, by a click or key, or by the
## timer ([param by_timer]). [param card] is null (level 0) when this machine gave up its pick because its cards could
## not open (the run ended or the level is traveling during the beat). Never emitted in solo.
signal local_picked(card: UpgradeCardData, level: int, by_timer: bool)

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
## Story 052 part C: true while CardSync drives the offer (online). Nothing online runs while it is false (solo).
var _online: bool = false
## Host: what start_offer calls online (returns bool, the gate holds). Empty on a client.
var _round_starter: Callable = Callable()
## (blocked: bool) -> bool: holds or lets go of this machine's player; on letting go, whether the mouse may be captured.
var _input_blocker: Callable = Callable()
## Online: this machine's pick is made (or it had no card to pick) for the round being held.
var _local_done: bool = false
## Online: the round ended while this machine's pick was still showing; the gate opens when it has.
var _round_closed: bool = false
## Online: the pick being made is the timer's.
var _timer_pick: bool = false
## Online: the input blocker is holding the player.
var _blocking_input: bool = false
## Online: when the timer picks here (Time usec, 0 none).
var _deadline_usec: int = 0
var _waiting_names: Array[String] = []
## Online: the waiting count and whole seconds the Waiting line was last built with (-1: rebuild).
var _shown_count: int = -1
var _shown_seconds: int = -1
var _pick_rng: RandomNumberGenerator

@onready var _root: Control = %Root
@onready var _dim: ColorRect = %Dim
@onready var _header: Label = %Header
@onready var _card_row: HBoxContainer = %CardRow
@onready var _waiting: Label = %Waiting
@onready var _deal_player: AudioStreamPlayer = %DealPlayer
@onready var _hover_player: AudioStreamPlayer = %HoverPlayer
@onready var _pick_player: AudioStreamPlayer = %PickPlayer


func _ready() -> void:
	# The editor shows placeholder cards in the row; the offer builds the real ones.
	_clear_cards()
	_root.visible = false
	_waiting.visible = false
	# The online timer and countdown only (set_online turns it on).
	set_process(_online)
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


## True while the cards are on screen and the tree is paused by this offer (online: over the running game).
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
## left, the run has ended or the level is traveling. Online the host's CardSync opens a round on every machine
## instead (this one included), and a client opens none of its own.
func start_offer() -> bool:
	if _online:
		return bool(_round_starter.call()) if _round_starter.is_valid() else false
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
	_pick(index)
	return true


## Story 052 part C (D8): CardSync drives the offer online. [param round_starter] (host only, returns bool) is what
## start_offer calls instead of the solo offer; [param input_blocker] (blocked: bool) -> bool holds or lets go of this
## machine's player while the cards are up and answers, on letting go, whether the mouse may be captured again.
func set_online(round_starter: Callable, input_blocker: Callable) -> void:
	_online = true
	_round_starter = round_starter
	_input_blocker = input_blocker
	if _pick_rng == null:
		_pick_rng = RandomNumberGenerator.new()
		_pick_rng.randomize()
	set_process(true)


## Back to solo (the session ended): a round in progress is cancelled first, and the player let go.
func clear_online() -> void:
	if _online and _holding:
		_cancel(true)
	_online = false
	_round_starter = Callable()
	_input_blocker = Callable()
	set_process(false)


## True while CardSync drives the offer (online).
func is_online() -> bool:
	return _online


## Online: opens this machine's cards for a round (CardSync calls it on every machine). Draws from this machine's
## RunUpgrades, holds the gate, and after the beat shows the cards over the running game (no pause). The timer picks
## a random card [param seconds_left] real seconds from now. Returns the cards drawn; 0 when this machine has no card
## left (the hold starts and its pick counts as made); -1 when no round can open here (solo, already holding, the run
## has ended, the level is traveling).
func open_round_offer(seconds_left: float) -> int:
	if not _online or _holding or run_upgrades == null or run_upgrades.pool == null or _is_blocked():
		return -1
	_cards = run_upgrades.draw_offer()
	_holding = true
	_local_done = _cards.is_empty()
	_round_closed = false
	_timer_pick = false
	_waiting_names.clear()
	_deadline_usec = Time.get_ticks_usec() + roundi(maxf(seconds_left, 0.0) * 1000000.0)
	_token += 1
	if log_events:
		print("OFFER round open, %d card(s), %.1f s to pick" % [_cards.size(), seconds_left])
	if not _local_done:
		_run_offer(_token)
	return _cards.size()


## Online: the timer ran out before this machine's player picked: a card is picked at random (local_picked says
## by_timer). False when the pick is already made or no round holds here.
func pick_by_timer() -> bool:
	if not _online or not _holding or _local_done or _resolving or _cards.is_empty():
		return false
	var index: int = _pick_rng.randi_range(0, _cards.size() - 1)
	_timer_pick = true
	if _open and _card_nodes.size() == _cards.size():
		_pick(index)
		return true
	# Still in the beat (no card dealt yet): the card applies at once, with nothing to show.
	_token += 1
	var card: UpgradeCardData = _cards[index]
	var level: int = run_upgrades.pick(card)
	if log_events:
		print("OFFER picked %s level=%d by the timer" % [card.id, level])
	_local_done = true
	card_picked.emit(card, level)
	local_picked.emit(card, level, true)
	_after_local_pick()
	return true


## Online: the round is over on the host (every pick in, or its timer ran out). A player still choosing here gets the
## timer's random card first. The gate opens (`released`) once this machine's own pick has finished showing.
func end_round() -> void:
	if not _online or not _holding:
		return
	_round_closed = true
	if not _local_done and not _resolving:
		pick_by_timer()
	if _holding and _local_done and not _resolving:
		_finish()


## Online: travel, the run ending or the host cancelled the round: the cards go at once, the player is let go and the
## gate opens.
func cancel_round() -> void:
	if _online:
		_cancel(true)


## Online: who else is still choosing, by name (this machine's own player left out); empty hides the Waiting line.
func set_waiting(names: Array[String]) -> void:
	_waiting_names = names.duplicate()
	_shown_count = -1
	_update_waiting()


## Online: the Waiting line as shown now ("" when hidden).
func get_waiting_text() -> String:
	return _waiting.text if _waiting.visible else ""


## Online: true once this machine's pick is made (or it had none to make) in the round being held.
func is_local_pick_done() -> bool:
	return _local_done


## Online: real seconds until the timer picks here (0 when no round holds).
func get_seconds_left() -> float:
	if not _holding or _deadline_usec <= 0:
		return 0.0
	return maxf(float(_deadline_usec - Time.get_ticks_usec()) / 1000000.0, 0.0)


func _pick(index: int) -> void:
	_resolving = true
	_accepting = false
	var card: UpgradeCardData = _cards[index]
	_picked_node = _card_nodes[index]
	var level: int = run_upgrades.pick(card)
	if log_events:
		print("OFFER picked %s level=%d%s" % [card.id, level, " by the timer" if _timer_pick else ""])
	card_picked.emit(card, level)
	if _online:
		_local_done = true
		local_picked.emit(card, level, _timer_pick)
	_resolve_pick(_token)


func _is_blocked() -> bool:
	if run_state != null and run_state.has_ended():
		return true
	return level_rotation != null and level_rotation.is_traveling()


func _wait(seconds: float) -> void:
	# process_always, not physics, ignore_time_scale: real seconds, also while the tree is paused.
	await get_tree().create_timer(maxf(seconds, 0.0), true, false, true).timeout


func _run_offer(token: int) -> void:
	await _wait(data.beat_seconds)
	if token != _token or (_online and _local_done):
		return
	if _is_blocked():
		if _online:
			# Reported as no pick (card null) so the host's round does not wait for the timer; reporting may already
			# close the round here (end_round), so the gate opens only if it still holds.
			_local_done = true
			local_picked.emit(null, 0, false)
			if _holding:
				_finish()
			return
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
	if _online:
		# No pause online: only this machine's player is held.
		_blocking_input = true
		if _input_blocker.is_valid():
			_input_blocker.call(true)
	else:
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
		if token != _token or _resolving:
			return
	await _wait(data.pick_guard_seconds)
	if token != _token or _resolving:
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
	if not _online:
		_paused_tree.paused = false
		_paused_by_offer = false
		_paused_tree = null
	# The tree runs again with the mouse still free: the weapon holder drops the click that picked, so it fires no shot.
	for i: int in maxi(data.resume_physics_frames, 0):
		await get_tree().physics_frame
		if token != _token:
			return
	if _online:
		# The player plays on; the gate holds until the round ends (end_round), unless it already has.
		_open = false
		_accepting = false
		_resolving = false
		_unblock_input()
		_after_local_pick()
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


## Online: lets go of this machine's player, and captures the mouse again unless the blocker says not to.
func _unblock_input() -> void:
	var may_capture: bool = true
	if _blocking_input:
		_blocking_input = false
		if _input_blocker.is_valid():
			may_capture = bool(_input_blocker.call(false))
	if may_capture:
		_restore_mouse()
	else:
		_mouse_taken = false


## Online: this machine's pick is in; the gate opens now if the round already ended, else the Waiting line shows.
func _after_local_pick() -> void:
	if _round_closed:
		_finish()
	else:
		_update_waiting()


func _update_waiting() -> void:
	if not _online or not _holding or _waiting_names.is_empty():
		_waiting.visible = false
		return
	var count: int = _waiting_names.size()
	var seconds: int = ceili(get_seconds_left())
	# Rebuilt only when the count or the whole second changes (set_waiting forces it, for new names).
	if _waiting.visible and count == _shown_count and seconds == _shown_seconds:
		return
	_shown_count = count
	_shown_seconds = seconds
	var template: String = data.waiting_one_text if count == 1 else data.waiting_many_text
	_waiting.text = template.format({"count": count,
			"names": data.waiting_name_separator.join(PackedStringArray(_waiting_names)), "seconds": seconds})
	_waiting.visible = true


func _process(_delta: float) -> void:
	if not _online or not _holding:
		return
	if not _local_done and not _resolving and _deadline_usec > 0 and Time.get_ticks_usec() >= _deadline_usec:
		pick_by_timer()
	if _waiting.visible:
		_update_waiting()


## Ends the offer and opens the gate.
func _finish() -> void:
	_open = false
	_accepting = false
	_resolving = false
	_holding = false
	_cards = []
	if _online:
		_local_done = false
		_round_closed = false
		_timer_pick = false
		_deadline_usec = 0
		_waiting_names.clear()
		_shown_count = -1
		_shown_seconds = -1
		_waiting.visible = false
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
		if _online:
			_unblock_input()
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
