class_name SlotSync
extends Node
## Story 052 part B (D10: the slot machine is one player at a time and the others see it spin; the gun goes to the
## player who pulled; Tier Luck and Line Luck are the machine's, so one player's buy helps everyone; D1, the host
## decides).
##
## Made by PlayerRoster only when the Session is online, after EconomySync (solo has no SlotSync, and the machine and its
## buttons pull and buy here as before).
##
## Paying. Every pull, take and luck level is asked of the host through EconomySync's payment API: the Interactor's hold
## on a WeaponBox or SlotUpgradeButton that is_host_checked (both say so online). On the host:
## - A pull (the machine's price) of an idle machine passes WeaponBox.check_shared. While a pull rolls or its gun is on
##   offer, anyone else is refused IN_USE (BuyStationData.refuse_in_use_text, "IN USE"). Requests are decided one at a
##   time and the first grant starts the pull at once, so of two pulls at once one is granted and the other refused
##   IN_USE, and only the granted one pays. This stream's host check also refuses a player whose heart has failed
##   (PlayerStateSync.get_failure).
## - A take (the offer's price, 0): only the puller (check_shared: IN_USE for anyone else). It is a request like a buy,
##   so the Interactor's wait, refusal line and timeout serve it too; its GRANT closes the offer on every machine.
## - A luck level: SlotUpgradeButton.check_shared refuses a maxed one, and the price the buyer saw must be the host's
##   (part A's PRICE check), so two buys of the same level at once pay once.
## The machine and its buttons are shared (is_shared): a grant is final, so the payer pays even after a timeout.
##
## The pull. At the grant the host's WeaponBox decides it with its own rng and the run's luck levels (host_pull: the
## same SlotPull as solo) and plays it; this stream sends START with the whole result to every client, which rebuilds
## it (WeaponBox.build_result) and plays the same lever, reels, count, lines, win and sounds (WeaponBox.play_pull),
## started ahead by the one-way latency (half ENet's round-trip time, capped at max_lead_seconds) so every machine
## shows it at about the same moment. Clients never roll their own. The puller's machine binds its own WeaponHolder (the
## prompt says TAKE, UPGRADE or OVERDOSE); every other machine says whose gun it is and refuses IN_USE.
## The take: the GRANT gives the gun on the puller's machine (WeaponHolder.give_gun or upgrade_gun with the pulled
## grade, so a jackpot is Overdosed), and every other machine shows it taken: the offer closes and the gun flies toward
## the puller (WeaponBox.taken_by_teammate). An offer that runs out untaken: the host closes it take_grace_seconds late
## (a take on its way still lands) and sends CLOSE; a client closes an offer on its own clock only when neither CLOSE nor
## the take's GRANT has come client_close_fallback_seconds after its timer. A puller who leaves (Session.player_left)
## or fails (PlayerStateSync.get_failure, polled) frees the machine: the host closes the pull or the offer at once and
## sends CLOSE.
## Luck levels. The host's RunState is raised at the decision (its own buy in apply_grant, a teammate's in
## show_teammate_buy); this stream sends LEVEL (the upgrade, its new level) to every client, whose RunState is raised to
## it one step at a time (the buttons' pips, prices and MAXED and the cue layer's chime update as in solo). The buyer's
## machine takes only the points on GRANT. LEVEL is run-wide: it is applied in any visit.
## Catch-up: when a client reports a level loaded (EnemySync's LEVEL_READY, read as it passes), the host sends it every
## luck level (LEVEL) and every machine of the level whose pull is running (BUSY: in use by that puller until CLOSE or
## the take's GRANT; not replayed), once per visit per peer.
##
## Machine ids are EconomySync's station ids (1 + index in the sorted BuyStation paths of the level); START, CLOSE and
## BUSY carry the u32 station table hash and are dropped and counted on a mismatch.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), reliable and ordered on channel 0 like
## EconomySync's, so a client gets a pull's GRANT before its START, and START before its CLOSE or its take's GRANT.
##
## Packet (little-endian), version 1: 0 u8 magic 0x4D | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   START (host to all)  u16 machine id | u32 station table hash | u16 pull id | u32 puller peer | u8 tier |
##                        u8 gun (WeaponBoxData.pool index + 1) | u8 grade (Gun.Grade) | u8 flags (bit 0 jackpot) |
##                        u16 full lines (bit i = WeaponBoxData.lines[i]) | u8 tier luck level | u8 line luck level |
##                        u8 cell count N | N x u8 cell (pool index + 1 of the first entry with that gun; 0 none)
##                        21 + N bytes (30 for the 3x3 grid)
##   CLOSE (host to all)  u16 machine id | u32 station table hash | u16 pull id | u8 CloseReason             9 bytes
##   LEVEL (host to all)  u8 upgrade (SlotSyncData.upgrades index + 1) | u8 level                         2 bytes
##   BUSY  (host to a late client) u16 machine id | u32 station table hash | u16 pull id | u32 puller peer |
##                        u8 WeaponBox.State                                                              13 bytes
## The host takes no packet of this stream (every request is EconomySync's BUY). A client drops another magic or
## version, a wrong size, a kind it does not take and a sender other than the host (rejected); a machine, gun, grade,
## grid size or upgrade it does not know (unknown); a START, CLOSE or BUSY of a visit other than its loaded level (stale).

## Host: a pull was decided and START sent. Client: a START was played here.
signal pull_started(box: WeaponBox, pull_id: int, puller_peer: int)
## Every machine: a pull closed with no take ([param reason] a CloseReason).
signal pull_closed(box: WeaponBox, pull_id: int, reason: int)
## Every machine: [param peer_id] took the gun of a pull (given on this machine when it is this machine's player).
signal gun_given(box: WeaponBox, peer_id: int, gun_id: StringName, grade: int)
## Client: a luck level came from the host and this machine's RunState holds it now.
signal luck_level_received(upgrade_id: StringName, level: int)

## Where the stream's numbers live.
const DATA_PATH: String = "res://assets/data/net/slot_sync.tres"
## Group the stream joins (SlotSync.find and probes find it here).
const GROUP: StringName = &"slot_sync"
## First byte of every packet of this stream ('M', machine).
const MAGIC: int = 0x4D
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 9
## Units of the header clock per second.
const TIME_UNITS_PER_SECOND: int = 10000
## Payload bytes per kind (START: before its cells).
const START_FIXED_SIZE: int = 21
const CLOSE_SIZE: int = 9
const LEVEL_SIZE: int = 2
const BUSY_SIZE: int = 13
## The most grid cells a START may carry.
const MAX_CELLS: int = 64

## Packet kinds (byte 2).
enum Kind { START = 1, CLOSE = 2, LEVEL = 3, BUSY = 4 }
## Why the host closed a pull with no take.
enum CloseReason { EXPIRED = 1, LEFT = 2, FAILED = 3 }

## The kinds a client takes, from the host only (read-only, so nothing is built per packet).
const CLIENT_TAKES: Array[int] = [Kind.START, Kind.CLOSE, Kind.LEVEL, Kind.BUSY]

@export var data: SlotSyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _rotation: LevelRotation = null
var _economy: EconomySync = null
var _player_states: PlayerStateSync = null
var _run_state: RunState = null
var _active: bool = false
var _is_host: bool = false
## The visit whose level is loaded here (-1 before the first).
var _loaded_visit: int = -1
## The loaded level's station table hash (EconomySync's numbering: the sorted BuyStation paths under the level root,
## joined), computed here once per level load.
var _station_hash: int = 0
## Host: machines whose pull runs (rolling or on offer), freed when the puller leaves or fails.
var _running: Array[WeaponBox] = []
## Host: the last visit each peer was caught up for.
var _caught_up_visits: Dictionary[int, int] = {}
var _last_catch_up: Dictionary = {}
var _host_check: Callable
## Pull, take and luck requests and their answers seen here, oldest first.
var _requests: Array[Dictionary] = []
## Machine id -> the last pull: {sent, shown, matches, msec}.
var _last_results: Dictionary[int, Dictionary] = {}
var _guns_given: Array[Dictionary] = []
var _closes: Array[Dictionary] = []
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _stats: Dictionary = {}
var _sent_bytes: int = 0
var _received_bytes: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


## The active slot stream of [param node]'s tree, or null (solo, or the stream stopped).
static func find(node: Node) -> SlotSync:
	if node == null or not node.is_inside_tree():
		return null
	var sync: SlotSync = node.get_tree().get_first_node_in_group(GROUP) as SlotSync
	return sync if sync != null and sync.is_active() else null


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		data = load(DATA_PATH) as SlotSyncData
	if data == null:
		push_error("SlotSync: %s is missing or not SlotSyncData; using the built-in defaults." % DATA_PATH)
		data = SlotSyncData.new()
	for key: String in ["starts_sent", "starts_received", "closes_sent", "closes_received", "close_unmatched",
			"levels_sent", "levels_received", "busy_sent", "busy_received", "catch_ups_sent", "expired", "freed_left",
			"freed_failed", "pulls_granted", "pulls_refused", "takes_granted", "takes_refused", "luck_granted",
			"luck_refused", "guns_given_here", "guns_seen_taken", "takes_lost", "fallback_closes", "result_mismatches",
			"draw_failed", "hash_mismatches", "rejected", "unknown", "stale"]:
		_stats[key] = 0
	for reason: String in BuyStation.Refusal.keys():
		if reason != "NONE":
			_stats["pulls_refused_%s" % reason.to_lower()] = 0
	_stats["lead_seconds_last"] = 0.0
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_rotation = roster.level_rotation if roster != null else null
	_economy = roster.get_node_or_null(^"EconomySync") as EconomySync if roster != null else null
	_player_states = roster.get_node_or_null(^"PlayerStateSync") as PlayerStateSync if roster != null else null
	_active = _session != null and _session.is_online() and _scene_mp != null and _rotation != null \
			and _economy != null and _economy.is_active()
	set_process(_active)
	if not _active:
		return
	_is_host = _session.is_host()
	_run_state = _rotation.run_state
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	_rotation.level_loaded.connect(_on_level_loaded)
	_economy.buy_granted.connect(_on_buy_granted)
	_economy.buy_refused.connect(_on_buy_refused)
	if _rotation.get_level() != null:
		_loaded_visit = _rotation.get_visit_index()
		_station_hash = _hash_level(_rotation.get_level())
	if _is_host:
		_session.player_left.connect(_on_player_left)
		if _run_state != null:
			_run_state.slot_upgrade_raised.connect(_on_host_level_raised)
		_host_check = _check_request
		_economy.add_host_check(_host_check)
	_log("%s: pulls %s" % ["host" if _is_host else "client", "decided here" if _is_host else "played from the host"])


func _exit_tree() -> void:
	if _scene_mp != null and _scene_mp.peer_packet.is_connected(_on_peer_packet):
		_scene_mp.peer_packet.disconnect(_on_peer_packet)
	if _session != null:
		if _session.session_ended.is_connected(_on_session_ended):
			_session.session_ended.disconnect(_on_session_ended)
		if _session.player_left.is_connected(_on_player_left):
			_session.player_left.disconnect(_on_player_left)
	if _rotation != null and is_instance_valid(_rotation) and _rotation.level_loaded.is_connected(_on_level_loaded):
		_rotation.level_loaded.disconnect(_on_level_loaded)
	if _run_state != null and is_instance_valid(_run_state) \
			and _run_state.slot_upgrade_raised.is_connected(_on_host_level_raised):
		_run_state.slot_upgrade_raised.disconnect(_on_host_level_raised)
	_release()


func _on_session_ended(_reason: String) -> void:
	_release()


## The stream stops: the machine and its buttons pull and buy here again, as in solo (find answers null).
func _release() -> void:
	if not _active:
		return
	_active = false
	set_process(false)
	_held.clear()
	_running.clear()
	if _economy != null and is_instance_valid(_economy):
		if _host_check.is_valid():
			_economy.remove_host_check(_host_check)
		if _economy.buy_granted.is_connected(_on_buy_granted):
			_economy.buy_granted.disconnect(_on_buy_granted)
		if _economy.buy_refused.is_connected(_on_buy_refused):
			_economy.buy_refused.disconnect(_on_buy_refused)


func _on_level_loaded(_level_id: StringName, visit: int) -> void:
	_loaded_visit = visit
	_station_hash = _hash_level(_rotation.get_level())
	_running.clear()


## The station table hash of [param level], as EconomySync numbers its stations: every BuyStation's path under the level
## root, sorted (at most 65535), joined with newlines.
func _hash_level(level: LevelBase) -> int:
	if level == null:
		return 0
	var paths: PackedStringArray = PackedStringArray()
	for node: Node in level.find_children("*", "", true, false):
		if node is BuyStation:
			paths.append(String(level.get_path_to(node)))
	paths.sort()
	if paths.size() > 65535:
		paths.resize(65535)
	return "\n".join(paths).hash() & 0xFFFFFFFF


# ---- the machine's side (WeaponBox calls these) -----------------------------------------------------------------

## This machine's peer id.
func get_local_peer() -> int:
	return _session.get_local_peer_id() if _session != null else SessionService.HOST_PEER_ID


## The name of the player with [param peer_id], upper case, for the prompt (unknown_player_name when unknown).
func get_player_name(peer_id: int) -> String:
	var player: SessionPlayer = _session.get_player(peer_id) if _session != null else null
	if player == null or player.display_name.strip_edges().is_empty():
		return data.unknown_player_name
	return player.display_name.to_upper()


## Where a teammate's taken gun flies: the teammate body's head height on this machine, or Vector3.INF when unknown.
func get_player_point(peer_id: int) -> Vector3:
	var remote: RemotePlayer = roster.get_remote_player(peer_id) if roster != null else null
	if remote == null or not remote.is_inside_tree():
		return Vector3.INF
	return remote.global_position + Vector3.UP * data.teammate_point_height


## Host: the economy granted [param peer_id] a pull of [param box] (WeaponBox calls this at the decision): the box plays
## the pull ([param drawn] when it drew it already, else one drawn now), and every client gets START. [param holder]: the
## puller's guns when the puller is the host's own player, else null. Returns false when no pull started.
func host_start_pull(box: WeaponBox, peer_id: int, holder: WeaponHolder, drawn: SlotResult = null) -> bool:
	if not _active or not _is_host or box == null:
		return false
	var tier_level: int = _level_of(box.box_data.tier_upgrade)
	var line_level: int = _level_of(box.box_data.line_upgrade)
	var result: SlotResult = box.host_pull(peer_id, holder, drawn)
	var machine_id: int = _economy.get_station_id(box)
	if result == null:
		_stats["draw_failed"] += 1
		_anomaly("machine %d could not draw a pull for peer %d; it closes" % [machine_id, peer_id])
		return false
	if not _running.has(box):
		_running.append(box)
	var payload: PackedByteArray = _encode_start(box, machine_id, box.get_pull_id(), peer_id, result, tier_level,
			line_level)
	if payload.is_empty():
		_anomaly("pull %d of machine %d cannot be sent (gun or grid not in the pool); only the host shows it" % [
				box.get_pull_id(), machine_id])
	else:
		_broadcast(Kind.START, payload)
		_stats["starts_sent"] += 1
	var sent: Dictionary = _describe_result(result, machine_id, box.get_pull_id(), peer_id, tier_level, line_level)
	_last_results[machine_id] = {"sent": sent, "shown": sent.duplicate(true), "matches": true,
			"msec": Time.get_ticks_msec()}
	_log("pull %d of machine %d for peer %d: %s %s, grade %s, lines %s (luck %d/%d)" % [box.get_pull_id(), machine_id,
			peer_id, sent["tier"], sent["gun"], sent["grade"], sent["lines"], tier_level, line_level])
	pull_started.emit(box, box.get_pull_id(), peer_id)
	return true


## Host: [param box]'s offer closed untaken, or its puller left or failed: every client closes it too.
func host_offer_closed(box: WeaponBox, reason: CloseReason) -> void:
	if not _active or not _is_host or box == null:
		return
	_send_close(box, box.get_pull_id(), reason)


## Every machine: [param peer_id] took [param entry] at [param grade] from [param box] ([param here]: given to this
## machine's player).
func note_taken(box: WeaponBox, peer_id: int, entry: WeaponBoxEntry, grade: int, here: bool) -> void:
	_running.erase(box)
	var gun_id: StringName = entry.gun.gun_id if entry != null and entry.gun != null else &""
	_stats["guns_given_here" if here else "guns_seen_taken"] += 1
	_push(_guns_given, {"machine_id": _economy.get_station_id(box) if _economy != null else 0,
			"pull_id": box.get_pull_id() if box != null else 0, "peer": peer_id, "gun": String(gun_id),
			"grade": str(Gun.Grade.find_key(grade)), "here": here, "msec": Time.get_ticks_msec()})
	_log("gun %s (%s) of pull %d taken by peer %d%s" % [gun_id, str(Gun.Grade.find_key(grade)),
			box.get_pull_id() if box != null else 0, peer_id, " (given here)" if here else ""])
	gun_given.emit(box, peer_id, gun_id, grade)


## This machine's take was granted but the offer had already closed here: nothing given.
func note_take_lost(box: WeaponBox) -> void:
	_stats["takes_lost"] += 1
	_anomaly("a granted take of machine %d found no offer here; nothing given" % _economy.get_station_id(box))


## Client: an offer closed on this machine's clock because the host's CLOSE did not come in time.
func note_fallback_close(box: WeaponBox) -> void:
	_stats["fallback_closes"] += 1
	_anomaly("pull %d of machine %d: no CLOSE from the host %.1f s after the offer; closed here" % [box.get_pull_id(),
			_economy.get_station_id(box), data.client_close_fallback_seconds])


# ---- host ------------------------------------------------------------------------------------------------------

## EconomySync host check: a player whose heart has failed cannot pull.
func _check_request(peer_id: int, station: BuyStation, price: int) -> int:
	if station is WeaponBox and price > 0 and _failure_of(peer_id) != &"":
		return BuyStation.Refusal.UNAVAILABLE
	return BuyStation.Refusal.NONE


func _failure_of(peer_id: int) -> StringName:
	return _player_states.get_failure(peer_id) if _player_states != null and is_instance_valid(_player_states) else &""


func _on_player_left(player: SessionPlayer) -> void:
	_caught_up_visits.erase(player.peer_id)
	_free_machines_of(player.peer_id, CloseReason.LEFT)


func _free_machines_of(peer_id: int, reason: CloseReason) -> void:
	for box: WeaponBox in _running.duplicate():
		if not is_instance_valid(box) or box.get_puller() != peer_id:
			continue
		var pull_id: int = box.get_pull_id()
		if box.host_free():
			_send_close(box, pull_id, reason)
		else:
			_running.erase(box)


func _send_close(box: WeaponBox, pull_id: int, reason: CloseReason) -> void:
	_running.erase(box)
	var machine_id: int = _economy.get_station_id(box)
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(CLOSE_SIZE)
	payload.encode_u16(0, machine_id & 0xFFFF)
	payload.encode_u32(2, _station_hash)
	payload.encode_u16(6, pull_id & 0xFFFF)
	payload.encode_u8(8, reason)
	_broadcast(Kind.CLOSE, payload)
	_stats["closes_sent"] += 1
	match reason:
		CloseReason.EXPIRED:
			_stats["expired"] += 1
		CloseReason.LEFT:
			_stats["freed_left"] += 1
		CloseReason.FAILED:
			_stats["freed_failed"] += 1
	_record_close(machine_id, pull_id, reason)
	pull_closed.emit(box, pull_id, reason)


## Host: the run's level of a luck upgrade was raised (a buy decided here): every client gets it.
func _on_host_level_raised(upgrade_id: StringName, level: int) -> void:
	var index: int = _upgrade_index(upgrade_id)
	if index < 0:
		_anomaly("luck upgrade %s is not in slot_sync.tres upgrades; its level is not sent" % upgrade_id)
		return
	_broadcast(Kind.LEVEL, _level_payload(index, level))
	_stats["levels_sent"] += 1
	_log("luck %s raised to %d" % [upgrade_id, level])


func _level_payload(index: int, level: int) -> PackedByteArray:
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(LEVEL_SIZE)
	payload.encode_u8(0, index + 1)
	payload.encode_u8(1, clampi(level, 0, 255))
	return payload


## Host: a client finished loading a level (EnemySync's LEVEL_READY, passing by): it gets every luck level and every
## machine whose pull runs.
func _on_enemy_packet(from_id: int, p: PackedByteArray) -> void:
	if p.size() < EnemySync.HEADER_SIZE + 2 or p.decode_u8(1) != EnemySync.VERSION \
			or p.decode_u8(2) != EnemySync.Kind.LEVEL_READY:
		return
	if from_id == SessionService.HOST_PEER_ID or _session.get_player(from_id) == null:
		return
	var visit: int = p.decode_u16(EnemySync.HEADER_SIZE)
	if visit != _current_visit() & 0xFFFF or _rotation.is_traveling() or _loaded_visit != _current_visit():
		return
	# Once per visit per peer: EnemySync resends LEVEL_READY until acknowledged, and each resend passes by here.
	if int(_caught_up_visits.get(from_id, -1)) >= _current_visit():
		return
	_caught_up_visits[from_id] = _current_visit()
	var levels: Dictionary = {}
	for i: int in data.upgrades.size():
		var upgrade: SlotUpgradeData = data.upgrades[i]
		if upgrade == null or _run_state == null:
			continue
		var level: int = _run_state.get_slot_upgrade_level(upgrade.upgrade_id)
		if _send(from_id, Kind.LEVEL, _level_payload(i, level)):
			levels[String(upgrade.upgrade_id)] = level
			_stats["levels_sent"] += 1
	var busy: Array[int] = []
	for box: WeaponBox in _boxes():
		var state: WeaponBox.State = box.get_state()
		if box.get_puller() == 0 or (state != WeaponBox.State.ROLLING and state != WeaponBox.State.OFFERING):
			continue
		var machine_id: int = _economy.get_station_id(box)
		var payload: PackedByteArray = PackedByteArray()
		payload.resize(BUSY_SIZE)
		payload.encode_u16(0, machine_id & 0xFFFF)
		payload.encode_u32(2, _station_hash)
		payload.encode_u16(6, box.get_pull_id() & 0xFFFF)
		payload.encode_u32(8, box.get_puller() & 0xFFFFFFFF)
		payload.encode_u8(12, state)
		if _send(from_id, Kind.BUSY, payload):
			busy.append(machine_id)
			_stats["busy_sent"] += 1
	_stats["catch_ups_sent"] += 1
	_last_catch_up = {"peer": from_id, "visit": visit, "levels": levels, "busy": busy, "msec": Time.get_ticks_msec()}
	_log("catch-up to peer %d, visit %d: levels %s, busy machines %s" % [from_id, visit, levels, busy])


# ---- client ----------------------------------------------------------------------------------------------------

## Client: the host's pull: rebuilt and played here.
func _on_start(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() < HEADER_SIZE + START_FIXED_SIZE:
		return false
	var at: int = HEADER_SIZE
	var count: int = p.decode_u8(at + 20)
	if count > MAX_CELLS or p.size() != HEADER_SIZE + START_FIXED_SIZE + count:
		return false
	var machine_id: int = p.decode_u16(at)
	var pull_id: int = p.decode_u16(at + 6)
	var puller: int = p.decode_u32(at + 8)
	if pull_id == 0 or puller == 0:
		return false
	if not visit_ok:
		_stats["stale"] += 1
		_anomaly("pull %d of machine %d for visit %d was dropped (this machine has loaded visit %d)" % [pull_id,
				machine_id, p.decode_u16(7), _loaded_visit])
		return true
	var box: WeaponBox = _find_box(machine_id, p.decode_u32(at + 2))
	if box == null:
		return true
	var d: WeaponBoxData = box.box_data
	var gun: int = p.decode_u8(at + 13)
	var grade: int = p.decode_u8(at + 14)
	var entry: WeaponBoxEntry = _entry_at(d, gun)
	if entry == null or Gun.Grade.find_key(grade) == null or count != d.reel_count * d.row_count:
		_stats["unknown"] += 1
		_anomaly("pull %d of machine %d names a gun, grade or grid this machine does not know; dropped" % [pull_id,
				machine_id])
		return true
	var grid: Array[StringName] = []
	for i: int in count:
		var cell: WeaponBoxEntry = _entry_at(d, p.decode_u8(at + START_FIXED_SIZE + i))
		grid.append(cell.gun.gun_id if cell != null else &"")
	var tier: int = p.decode_u8(at + 12)
	if tier >= d.tiers.size() or d.get_tier(tier) == null:
		_stats["unknown"] += 1
		_anomaly("pull %d of machine %d names tier %d; this machine has %d; dropped" % [pull_id, machine_id, tier,
				d.tiers.size()])
		return true
	var result: SlotResult = box.build_result(entry, tier, grade as Gun.Grade, grid)
	var mine: bool = puller == get_local_peer()
	var lead: float = _lead_seconds()
	_stats["lead_seconds_last"] = lead
	box.play_pull(result, puller, pull_id, _local_holder() if mine else null, lead)
	_stats["starts_received"] += 1
	var lines: Array[int] = []
	var mask: int = p.decode_u16(at + 16)
	for i: int in 16:
		if (mask & (1 << i)) != 0:
			lines.append(i)
	var sent: Dictionary = {"machine_id": machine_id, "pull_id": pull_id, "puller": puller, "tier": tier,
			"gun": String(entry.gun.gun_id), "grade": str(Gun.Grade.find_key(grade)),
			"jackpot": (p.decode_u8(at + 15) & 1) == 1, "lines": lines, "tier_level": p.decode_u8(at + 18),
			"line_level": p.decode_u8(at + 19), "grid": _grid_strings(grid)}
	var shown_result: SlotResult = box.get_result()
	var shown: Dictionary = _describe_result(shown_result, machine_id, pull_id, puller, sent["tier_level"],
			sent["line_level"]) if shown_result != null else {}
	var matches: bool = not shown.is_empty() and shown["gun"] == sent["gun"] and shown["tier"] == sent["tier"] \
			and shown["grade"] == sent["grade"] and shown["evaluated_grade"] == sent["grade"] \
			and shown["lines"] == sent["lines"] and shown["jackpot"] == sent["jackpot"] and shown["grid"] == sent["grid"] \
			and entry.tier == tier
	if not matches:
		_stats["result_mismatches"] += 1
		_anomaly("pull %d of machine %d reads differently here (sent %s, shown %s)" % [pull_id, machine_id, sent, shown])
	_last_results[machine_id] = {"sent": sent, "shown": shown, "matches": matches, "msec": Time.get_ticks_msec()}
	_log("pull %d of machine %d for peer %d played here %.3f s ahead%s" % [pull_id, machine_id, puller, lead,
			" (mine)" if mine else ""])
	pull_started.emit(box, pull_id, puller)
	return true


## Client: the host closed a pull with no take.
func _on_close(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + CLOSE_SIZE:
		return false
	var at: int = HEADER_SIZE
	var machine_id: int = p.decode_u16(at)
	var pull_id: int = p.decode_u16(at + 6)
	var reason: int = p.decode_u8(at + 8)
	if CloseReason.find_key(reason) == null:
		return false
	_stats["closes_received"] += 1
	if not visit_ok:
		_stats["stale"] += 1
		return true
	var box: WeaponBox = _find_box(machine_id, p.decode_u32(at + 2))
	if box == null:
		return true
	if not box.close_from_host(pull_id):
		_stats["close_unmatched"] += 1
		_anomaly("the host closed pull %d of machine %d, which is not running here" % [pull_id, machine_id])
	_record_close(machine_id, pull_id, reason)
	pull_closed.emit(box, pull_id, reason)
	return true


## Client: a luck level from the host: this machine's RunState is raised to it.
func _on_level(p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + LEVEL_SIZE:
		return false
	var index: int = p.decode_u8(HEADER_SIZE) - 1
	var level: int = p.decode_u8(HEADER_SIZE + 1)
	_stats["levels_received"] += 1
	if index < 0 or index >= data.upgrades.size() or data.upgrades[index] == null or _run_state == null:
		_stats["unknown"] += 1
		_anomaly("a luck level names upgrade %d, which this machine does not know; dropped" % (index + 1))
		return true
	var upgrade: SlotUpgradeData = data.upgrades[index]
	var have: int = _run_state.get_slot_upgrade_level(upgrade.upgrade_id)
	var target: int = mini(level, upgrade.max_level)
	while have < target:
		var after: int = _run_state.raise_slot_upgrade(upgrade.upgrade_id, upgrade.max_level)
		if after <= have:
			break
		have = after
	if have > level:
		_anomaly("luck %s is %d here but %d on the host; kept" % [upgrade.upgrade_id, have, level])
	luck_level_received.emit(upgrade.upgrade_id, have)
	return true


## Client catch-up: a machine whose pull runs on the host is in use here until the host closes it.
func _on_busy(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + BUSY_SIZE:
		return false
	var at: int = HEADER_SIZE
	var machine_id: int = p.decode_u16(at)
	var pull_id: int = p.decode_u16(at + 6)
	var puller: int = p.decode_u32(at + 8)
	if pull_id == 0 or puller == 0:
		return false
	_stats["busy_received"] += 1
	if not visit_ok:
		_stats["stale"] += 1
		return true
	var box: WeaponBox = _find_box(machine_id, p.decode_u32(at + 2))
	if box == null:
		return true
	box.mark_busy(puller, pull_id)
	_log("machine %d is in use by peer %d (pull %d, caught up)" % [machine_id, puller, pull_id])
	return true


## The machine with stream id [param machine_id] in the loaded level, checked against the station table hash.
func _find_box(machine_id: int, table_hash: int) -> WeaponBox:
	if table_hash != _station_hash:
		_stats["hash_mismatches"] += 1
		_anomaly("the host's station table (hash %08x) is not this machine's (%08x): machine %d dropped" % [table_hash,
				_station_hash, machine_id])
		return null
	var box: WeaponBox = _economy.find_station(machine_id) as WeaponBox
	if box == null:
		_stats["unknown"] += 1
		_anomaly("machine %d is not a slot machine of the loaded level; dropped" % machine_id)
	return box


# ---- requests (EconomySync's signals) --------------------------------------------------------------------------

func _on_buy_granted(station: BuyStation, peer_id: int, request_id: int, price: int) -> void:
	var kind: String = _kind_of(station)
	if kind.is_empty():
		return
	_stats["%s_granted" % ("pulls" if kind == "pull" else "takes" if kind == "take" else "luck")] += 1
	_push(_requests, {"peer": peer_id, "request": request_id, "machine_id": _economy.get_station_id(station),
			"kind": kind, "outcome": "granted", "reason": "NONE", "net_reason": "NONE", "price": price,
			"msec": Time.get_ticks_msec()})


func _on_buy_refused(peer_id: int, request_id: int, station_id: int, reason: int, net_reason: int) -> void:
	var station: BuyStation = _economy.find_station(station_id)
	var box: WeaponBox = station as WeaponBox
	var kind: String = "luck" if station is SlotUpgradeButton else ""
	if box != null:
		# By the machine's state at the refusal: its puller asking while the gun is on offer is a take.
		kind = "take" if box.get_state() == WeaponBox.State.OFFERING and box.get_puller() == peer_id else "pull"
	if kind.is_empty():
		return
	var reason_name: String = str(BuyStation.Refusal.find_key(reason))
	if kind == "pull":
		_stats["pulls_refused"] += 1
		var key: String = "pulls_refused_%s" % reason_name.to_lower()
		if _stats.has(key):
			_stats[key] += 1
	else:
		_stats["takes_refused" if kind == "take" else "luck_refused"] += 1
	_push(_requests, {"peer": peer_id, "request": request_id, "machine_id": station_id, "kind": kind,
			"outcome": "refused", "reason": reason_name, "net_reason": str(EconomySync.NetRefusal.find_key(net_reason)),
			"price": -1, "msec": Time.get_ticks_msec()})


## A grant just applied: "pull" or "take" as the machine applied it (by its state; WeaponBox.get_last_grant_kind), or
## "luck"; "" for any other station.
func _kind_of(station: BuyStation) -> String:
	if station is WeaponBox:
		return String((station as WeaponBox).get_last_grant_kind())
	if station is SlotUpgradeButton:
		return "luck"
	return ""


# ---- per frame and transport -----------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_usec() / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if not _is_host:
		return
	# A puller whose heart failed frees the machine (PlayerStateSync records it on the host).
	for box: WeaponBox in _running.duplicate():
		if not is_instance_valid(box) or not box.is_inside_tree() or box.get_puller() == 0 \
				or (box.get_state() != WeaponBox.State.ROLLING and box.get_state() != WeaponBox.State.OFFERING):
			_running.erase(box)
			continue
		if _failure_of(box.get_puller()) != &"":
			var pull_id: int = box.get_pull_id()
			if box.host_free():
				_send_close(box, pull_id, CloseReason.FAILED)


func _on_peer_packet(from_id: int, packet: PackedByteArray) -> void:
	if not _active or packet.size() < 1:
		return
	var magic: int = packet.decode_u8(0)
	if _is_host and magic == EnemySync.MAGIC:
		_on_enemy_packet(from_id, packet)
		return
	if magic != MAGIC:
		return
	if data.debug_incoming_delay_seconds > 0.0:
		_held.append([Time.get_ticks_usec() / 1000000.0 + data.debug_incoming_delay_seconds, from_id, packet])
		return
	_accept(from_id, packet)


func _accept(from_id: int, p: PackedByteArray) -> void:
	if not _active:
		return
	if p.size() < HEADER_SIZE or p.decode_u8(1) != VERSION:
		_reject("a slot packet of %d bytes, version %d, from peer %d" % [p.size(), p.decode_u8(1) if p.size() > 1 else -1,
				from_id])
		return
	var kind: int = p.decode_u8(2)
	if _is_host or from_id != SessionService.HOST_PEER_ID or not kind in CLIENT_TAKES:
		_reject("a slot packet of kind %d from peer %d (not taken here, or not from the host)" % [kind, from_id])
		return
	_received_bytes += p.size()
	var visit_ok: bool = _loaded_visit >= 0 and p.decode_u16(7) == _loaded_visit & 0xFFFF
	var ok: bool = true
	match kind:
		Kind.START:
			ok = _on_start(p, visit_ok)
		Kind.CLOSE:
			ok = _on_close(p, visit_ok)
		Kind.LEVEL:
			ok = _on_level(p)
		Kind.BUSY:
			ok = _on_busy(p, visit_ok)
	if not ok:
		_reject("a malformed slot packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])


## Host: to every connected client.
func _broadcast(kind: Kind, payload: PackedByteArray) -> void:
	for player: SessionPlayer in _session.get_players():
		if player.peer_id != SessionService.HOST_PEER_ID:
			_send(player.peer_id, kind, payload)


func _send(peer_id: int, kind: Kind, payload: PackedByteArray) -> bool:
	if not _active or _session.is_leaving() or not _scene_mp.has_multiplayer_peer() \
			or not _scene_mp.get_peers().has(peer_id):
		return false
	var packet: PackedByteArray = PackedByteArray()
	packet.resize(HEADER_SIZE)
	packet.encode_u8(0, MAGIC)
	packet.encode_u8(1, VERSION)
	packet.encode_u8(2, kind)
	# Whole 1/10000 s units of the physics clock: the integer division is meant.
	@warning_ignore("integer_division")
	packet.encode_u32(3, (Engine.get_physics_frames() * TIME_UNITS_PER_SECOND / Engine.physics_ticks_per_second) & 0xFFFFFFFF)
	packet.encode_u16(7, _current_visit() & 0xFFFF)
	packet.append_array(payload)
	var err: Error = _scene_mp.send_bytes(packet, peer_id, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	if err != OK:
		_anomaly("sending a %s packet to peer %d failed: %s" % [Kind.find_key(kind), peer_id, error_string(err)])
		return false
	_sent_bytes += packet.size()
	return true


# ---- helpers ---------------------------------------------------------------------------------------------------

func _encode_start(box: WeaponBox, machine_id: int, pull_id: int, puller: int, result: SlotResult, tier_level: int,
		line_level: int) -> PackedByteArray:
	var d: WeaponBoxData = box.box_data
	var gun: int = d.pool.find(result.entry) + 1
	if gun <= 0 or gun > 255 or result.grid.size() > MAX_CELLS:
		return PackedByteArray()
	var mask: int = 0
	if result.evaluation != null:
		for line: int in result.evaluation.full_lines:
			if line >= 0 and line < 16:
				mask |= 1 << line
	var p: PackedByteArray = PackedByteArray()
	p.resize(START_FIXED_SIZE + result.grid.size())
	p.encode_u16(0, machine_id & 0xFFFF)
	p.encode_u32(2, _station_hash)
	p.encode_u16(6, pull_id & 0xFFFF)
	p.encode_u32(8, puller & 0xFFFFFFFF)
	p.encode_u8(12, clampi(result.tier, 0, 255))
	p.encode_u8(13, gun)
	p.encode_u8(14, int(result.grade))
	p.encode_u8(15, 1 if result.grade == Gun.Grade.JACKPOT else 0)
	p.encode_u16(16, mask)
	p.encode_u8(18, clampi(tier_level, 0, 255))
	p.encode_u8(19, clampi(line_level, 0, 255))
	p.encode_u8(20, result.grid.size())
	for i: int in result.grid.size():
		p.encode_u8(START_FIXED_SIZE + i, _cell_index(d, result.grid[i]))
	return p


## Pool index + 1 of the first entry with [param gun_id] (0 for none).
func _cell_index(d: WeaponBoxData, gun_id: StringName) -> int:
	if gun_id == &"":
		return 0
	for i: int in mini(d.pool.size(), 255):
		var e: WeaponBoxEntry = d.pool[i]
		if e != null and e.gun != null and e.gun.gun_id == gun_id:
			return i + 1
	return 0


## The pool entry at [param index] + 1 (null for 0 or out of range).
func _entry_at(d: WeaponBoxData, index: int) -> WeaponBoxEntry:
	if index < 1 or index > d.pool.size():
		return null
	var e: WeaponBoxEntry = d.pool[index - 1]
	return e if e != null and e.gun != null else null


func _describe_result(result: SlotResult, machine_id: int, pull_id: int, puller: int, tier_level: int,
		line_level: int) -> Dictionary:
	var lines: Array[int] = []
	if result.evaluation != null:
		lines = result.evaluation.full_lines.duplicate()
		lines.sort()
	return {"machine_id": machine_id, "pull_id": pull_id, "puller": puller, "tier": result.tier,
			"gun": String(result.entry.gun.gun_id) if result.entry != null and result.entry.gun != null else "",
			"grade": str(Gun.Grade.find_key(result.grade)),
			"evaluated_grade": str(Gun.Grade.find_key(result.evaluation.grade)) if result.evaluation != null else "",
			"jackpot": result.grade == Gun.Grade.JACKPOT, "lines": lines, "tier_level": tier_level,
			"line_level": line_level, "grid": _grid_strings(result.grid)}


func _grid_strings(grid: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in grid:
		out.append(String(id))
	return out


## The run's level of [param upgrade] (0 without one).
func _level_of(upgrade: SlotUpgradeData) -> int:
	return _run_state.get_slot_upgrade_level(upgrade.upgrade_id) if _run_state != null and upgrade != null else 0


func _upgrade_index(upgrade_id: StringName) -> int:
	for i: int in data.upgrades.size():
		if data.upgrades[i] != null and data.upgrades[i].upgrade_id == upgrade_id:
			return i
	return -1


## Every slot machine of the loaded level, in machine id order.
func _boxes() -> Array[WeaponBox]:
	var out: Array[WeaponBox] = []
	if _economy == null:
		return out
	for i: int in _economy.get_station_paths().size():
		var box: WeaponBox = _economy.find_station(i + 1) as WeaponBox
		if box != null:
			out.append(box)
	return out


## Client: how far into a START to begin: half ENet's round-trip time to the host (fallback_one_way_seconds on another
## transport), plus the probe delay, capped at max_lead_seconds.
func _lead_seconds() -> float:
	var one_way: float = data.fallback_one_way_seconds
	var enet: ENetMultiplayerPeer = _scene_mp.multiplayer_peer as ENetMultiplayerPeer
	if enet != null:
		var host_peer: ENetPacketPeer = enet.get_peer(SessionService.HOST_PEER_ID)
		if host_peer != null:
			one_way = host_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 2000.0
	return clampf(one_way + data.debug_incoming_delay_seconds, 0.0, maxf(data.max_lead_seconds, 0.0))


func _local_holder() -> WeaponHolder:
	var player: PlayerController = roster.local_player if roster != null else null
	return player.weapon_holder if player != null else null


func _current_visit() -> int:
	return _rotation.get_visit_index() if _rotation != null else 0


func _record_close(machine_id: int, pull_id: int, reason: int) -> void:
	_push(_closes, {"machine_id": machine_id, "pull_id": pull_id, "reason": str(CloseReason.find_key(reason)),
			"msec": Time.get_ticks_msec()})
	_log("pull %d of machine %d closed: %s" % [pull_id, machine_id, str(CloseReason.find_key(reason))])


func _push(list: Array[Dictionary], entry: Dictionary) -> void:
	list.append(entry)
	while list.size() > maxi(data.history_size, 1):
		list.pop_front()


# ---- diagnostics (probes) --------------------------------------------------------------------------------------

## Every slot machine of the loaded level as this machine sees it: {machine_id, path, state (WeaponBox.State name),
## puller (0 none), pull_id, busy_peer (a catch-up's puller, 0 none), in_use_here (refused IN_USE to this machine's
## player)}.
func get_machines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var paths: PackedStringArray = _economy.get_station_paths() if _economy != null else PackedStringArray()
	for box: WeaponBox in _boxes():
		var id: int = _economy.get_station_id(box)
		out.append({"machine_id": id, "path": paths[id - 1] if id > 0 and id <= paths.size() else "",
				"state": str(WeaponBox.State.find_key(box.get_state())), "puller": box.get_puller(),
				"pull_id": box.get_pull_id(), "busy_peer": box.get_busy_peer(),
				"in_use_here": box.is_in_use_by_teammate()})
	return out


## Pull, take and luck requests and answers seen here, oldest first: {peer, request, machine_id (station id), kind
## ("pull", "take", "luck"), outcome ("granted", "refused"), reason (BuyStation.Refusal name), net_reason
## (EconomySync.NetRefusal name), price (-1 when refused), msec}. The host sees every decision; a client its own.
func get_requests() -> Array[Dictionary]:
	return _requests.duplicate()


## The refused entries of get_requests.
func get_refusals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _requests:
		if entry["outcome"] == "refused":
			out.append(entry)
	return out


## Machine id -> the last pull here: {sent, shown, matches, msec}. sent is the host's result (host: as decided; client:
## as decoded from START) and shown is what this machine's box plays; each is {machine_id, pull_id, puller, tier, gun,
## grade, jackpot, lines (WeaponBoxData.lines indices), tier_level, line_level, grid (gun ids, row-major)}, shown also
## evaluated_grade (the grid read back here).
func get_last_results() -> Dictionary[int, Dictionary]:
	return _last_results.duplicate(true)


## Guns taken from the machines, oldest first: {machine_id, pull_id, peer (the taker), gun, grade, here (given to this
## machine's player), msec}.
func get_guns_given() -> Array[Dictionary]:
	return _guns_given.duplicate()


## Pulls closed with no take, oldest first: {machine_id, pull_id, reason (CloseReason name), msec}.
func get_closes() -> Array[Dictionary]:
	return _closes.duplicate()


## Upgrade id -> this machine's RunState level, for every luck upgrade in the data.
func get_luck_levels() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for upgrade: SlotUpgradeData in data.upgrades:
		if upgrade != null:
			out[upgrade.upgrade_id] = _level_of(upgrade)
	return out


## Host: the last catch-up sent: {peer, visit, levels (upgrade id -> level), busy (machine ids), msec}; {} before any.
func get_last_catch_up() -> Dictionary:
	return _last_catch_up


## Counters by name: host starts_sent, closes_sent, levels_sent, busy_sent, catch_ups_sent, expired, freed_left,
## freed_failed, draw_failed; client starts_received, closes_received, close_unmatched, levels_received, busy_received,
## fallback_closes, result_mismatches, lead_seconds_last; every machine pulls_granted, pulls_refused and
## pulls_refused_<BuyStation.Refusal> (in_use...), takes_granted, takes_refused, luck_granted, luck_refused,
## guns_given_here, guns_seen_taken, takes_lost, hash_mismatches, rejected, unknown, stale; plus running (host: machines
## with a pull running), sent_bytes and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["running"] = _running.size()
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	return out


## True on the host.
func is_host_side() -> bool:
	return _is_host


## True while the stream runs (online).
func is_active() -> bool:
	return _active


func _reject(text: String) -> void:
	_stats["rejected"] += 1
	_anomaly("%s was dropped" % text)


func _log(text: String) -> void:
	if data.log_events:
		print("SLOTSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("SLOTSYNC anomaly: %s%s" % [text, extra])
