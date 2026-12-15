class_name EconomySync
extends Node
## Story 052 part A (D5: each player earns and spends their own points; a door bought by one opens for all; D1, the
## host decides): every buy online is asked of the host.
##
## Made by PlayerRoster only when the Session is online (solo has no EconomySync, and every station buys as before).
##
## Who holds the points. Each player's PointsWallet stays on their own machine, where the points are paid (story 049
## relays every hit to the shooter's machine, whose PointsEarner pays its own player with its own heart bonus). The host
## keeps a ledger per player: start points + the earned total that player's machine reports (EARN, coalesced; every
## BUY carries it too) - the price of every grant + the price of every grant returned. On a BUY the host checks the
## station, the price the buyer saw against the station's own, and min(ledger, the balance the buyer saw) against the
## price; it takes the price from the ledger and broadcasts GRANT. On GRANT the buyer's machine checks the goods again
## (they may have changed in the round trip), takes the price from its wallet (the HUD rolls down, the cash sound
## plays) and gives the goods (BuyStation.apply_grant). The host's own player goes through the same decision and
## ledger, locally, at once.
## - A buy the two machines disagree on never gives without taking, nor takes twice: a grant is applied once (by
##   request id; one request pending per machine); a personal grant the buyer cannot apply (goods gone, answered too
##   late, the station freed) gives nothing, takes nothing, and is RETURNed, so the host gives the ledger the price back
##   once. A client's shared grant (a door) is final: the host has already changed the shared thing for everyone, so
##   the buyer pays it even when it comes after the timeout, and should the buyer's apply_grant still fail, the shared
##   state is shown there anyway (show_teammate_buy: the door opens on that machine too), unpaid, and counted
##   (grant_unpaid, shared_shown_unpaid). The host's own request whose apply_grant fails changed nothing on the host, so
##   the ledger takes the price back at once (shared or not; part B's pull that cannot start ends here). Its GRANT has
##   already gone to the clients (GRANT always goes before the host's station applies it, so a client gets it before
##   anything the station sends on its own stream); a client then shows the teammate feel for a buy that did not happen
##   on the host. A door cannot reach this (the host reads its own wallet and the door's state at the decision).
## - A free take (price 0) is never returnable: there are no points to give back.
## - Left for a security pass (known, no behaviour here): the host cannot verify a RETURN (a modified client could
##   return a grant it did apply and keep the goods), and EARN has no plausibility band (a forged earned total gives the
##   ledger any number of points). Both rest on each machine reporting its own points honestly, as the points are paid
##   there.
## - Every other machine plays the station's own feel for a teammate's buy (BuyStation.show_teammate_buy: the sounds,
##   the crate's lid, the vending drop) and a shared station changes there too (a door opens, animated, and is marked
##   open in that machine's RunState). The refuse feel (sound, prompt text) plays on the buyer's machine only.
## - Catch-up: when a client reports a level loaded (EnemySync's LEVEL_READY, read as it passes), the host sends it every
##   station of the level that needs_catch_up (an open door) as OPEN, once per visit per peer; the client restores it
##   with no feel (BuyStation.restore_from_host: a door's restore_open, marked in RunState).
##
## Station ids: 1 + the index of the station's path under the level root in the sorted list of every BuyStation's path
## (found when the level loads, as PropSync numbers its props). Every machine runs the same build and the same level,
## so the ids match; every BUY and GRANT carries the u32 hash of the sorted paths, and a mismatch is refused or dropped
## and counted (hash_mismatches).
##
## ---- Payment API (part B, the slot machine, builds on this) ----
## Buyer's machine:
## - A station opts in with BuyStation.is_host_checked() -> true; the Interactor then asks the host at the end of a hold
##   (the crate, the vending buttons and the doors do). A station can also ask on its own:
##     BuyStation.get_economy() (null in solo) .request_buy(station, price, context, on_answer) -> request id
##   on_answer.call(request_id: int, granted: bool, reason: BuyStation.Refusal) is called exactly once, maybe before
##   request_buy returns (the host's own player, or a request that could not be sent: then the id is 0).
## - On GRANT, the buyer's machine calls station.apply_grant(context, price) before on_answer. The default checks the
##   goods, takes the price from the wallet, gives the goods and plays the feel (as BuyStation.buy). A station whose
##   goods come from the host (a pull) overrides it to take the points only and wait for its own stream.
## - On REFUSED or a timeout: station.refuse(reason) (the buyer's refuse feel), then on_answer(id, false, reason).
## Host:
## - Before GRANT: station.check_shared(peer_id) (a station's own shared check; a door refuses when not closed), then
##   every Callable added with add_host_check: check.call(peer_id: int, station: BuyStation, price: int) -> int, a
##   BuyStation.Refusal (NONE passes; IN_USE is there for "the machine is in use").
## - At the decision the host's own station runs at once: apply_grant when the host's player bought, else
##   show_teammate_buy(peer_id); so a shared station's state changes on the host before the next request is decided.
## Every machine:
## - buy_granted(station, peer_id, request_id, price) says "X was bought by peer N", after the station has applied it
##   (the host at the decision, a client on GRANT; its own buys too).
## - Non-buyers run station.show_teammate_buy(peer_id) -> the virtual _on_teammate_bought(peer_id) (default: the buy
##   sounds) and the station's bought_by_teammate signal.
## - BuyStation.is_shared() marks a grant as final (never returned); needs_catch_up / restore_from_host serve a late
##   client.
##
## Transport: raw packets (SceneMultiplayer.send_bytes / peer_packet), as ZoneSync and PickupSync: a raw packet nobody
## listens to is dropped. Every kind is reliable and ordered (channel 0), so a buyer's EARN arrives before its BUY.
##
## Packet (little-endian), version 1: 0 u8 magic 0x42 | 1 u8 version | 2 u8 kind | 3 u32 sender physics clock
## (1/10000 s, wraps) | 7 u16 visit (LevelRotation visit index) | 9 payload:
##   EARN    (client to host)  u32 earned total (PointsWallet.get_earned) | u32 balance                        8 bytes
##   BUY     (client to host)  u16 request id | u16 station id | u32 station table hash | u32 price seen |
##                             u32 balance | u32 earned total                                                 20 bytes
##   GRANT   (host to all)     u16 request id | u16 station id | u32 station table hash | u32 buyer peer |
##                             u32 price taken                                                                16 bytes
##   REFUSED (host to buyer)   u16 request id | u16 station id | u8 BuyStation.Refusal | u8 NetRefusal           6 bytes
##   RETURN  (client to host)  u16 request id: a grant this machine did not apply; the ledger gets the price back 2 bytes
##   OPEN    (host to a late client) u16 station id | u32 station table hash: a shared station already bought      6 bytes
## A receiver drops another magic or version, a wrong size, a kind it does not take, and a sender other than the host
## (on a client) or outside the session (on the host); each is counted (rejected) and logged, rate-limited. The host
## refuses a BUY of another visit or during travel (STALE). A client drops a teammate's GRANT or an OPEN of a visit other
## than the level it has loaded (stale; the catch-up brings a door); its own GRANT is settled from any visit.

## Every machine: a buy went through ("X was bought by peer N"), after the station applied it here.
signal buy_granted(station: BuyStation, peer_id: int, request_id: int, price: int)
## Host: a request was refused. Buyer's machine: its own was (also a timeout). [param station_id] is the stream id.
signal buy_refused(peer_id: int, request_id: int, station_id: int, reason: int, net_reason: int)

## Where the stream's numbers live.
const DATA_PATH: String = "res://assets/data/net/economy_sync.tres"
## Group the stream joins (BuyStation.get_economy and probes find it here).
const GROUP: StringName = &"economy_sync"
## First byte of every packet of this stream ('B', buy).
const MAGIC: int = 0x42
## Packet format version.
const VERSION: int = 1
## Header bytes before the payload.
const HEADER_SIZE: int = 9
## Units of the header clock per second.
const TIME_UNITS_PER_SECOND: int = 10000
## Payload bytes per kind.
const EARN_SIZE: int = 8
const BUY_SIZE: int = 20
const GRANT_SIZE: int = 16
const REFUSED_SIZE: int = 6
const RETURN_SIZE: int = 2
const OPEN_SIZE: int = 6

## Packet kinds (byte 2).
enum Kind { EARN = 1, BUY = 2, GRANT = 3, REFUSED = 4, RETURN = 5, OPEN = 6 }
## Why a buy was not granted, beyond the station's own BuyStation.Refusal (which the buyer shows).
## Host: CANNOT_AFFORD (the ledger), PRICE (the price seen is not the station's), STATION (unknown id or another station
## table), SHARED (the station's check_shared), HOOK (an add_host_check), STALE (another visit, or travel), ENDED (the
## run), RATE, MALFORMED. Buyer's machine: BUSY (a buy is already pending), NOT_SENT, TIMEOUT, GOODS (the grant could
## not be applied here; returned).
enum NetRefusal { NONE = 0, CANNOT_AFFORD = 1, PRICE = 2, STATION = 3, SHARED = 4, HOOK = 5, STALE = 6, ENDED = 7,
		RATE = 8, MALFORMED = 9, BUSY = 10, NOT_SENT = 11, TIMEOUT = 12, GOODS = 13 }

## The kinds the host takes, from a player in the session (read-only, so nothing is built per packet).
const HOST_TAKES: Array[int] = [Kind.EARN, Kind.BUY, Kind.RETURN]
## The kinds a client takes, from the host only (read-only, so nothing is built per packet).
const CLIENT_TAKES: Array[int] = [Kind.GRANT, Kind.REFUSED, Kind.OPEN]


## Host: one player's points as the host sees them.
class Ledger:
	extends RefCounted
	## Start points of the run (PointsData.start_points).
	var start: int = 0
	## The highest earned total the player's machine reported.
	var earned: int = 0
	## Prices granted minus prices returned.
	var spent: int = 0
	## The balance the player's machine last reported (EARN or BUY).
	var reported_balance: int = -1
	## request id -> price, for the last grants that can still be returned (never a free take).
	var returnable: Dictionary[int, int] = {}
	## The request ids of returnable, oldest first (eviction order).
	var returnable_order: Array[int] = []
	var last_request_usec: int = -1
	var grants: int = 0
	var refusals: int = 0
	var returns: int = 0

	## The ledger balance.
	func balance() -> int:
		return start + earned - spent


## Buyer's machine: the one buy waiting for the host.
class Pending:
	extends RefCounted
	var request_id: int = 0
	var station: BuyStation
	var station_id: int = 0
	var price: int = 0
	var context: BuyContext
	var on_answer: Callable
	var since_usec: int = 0
	## The station's is_shared() when asked (the station may be freed by the answer).
	var shared: bool = false


@export var data: EconomySyncData
## The roster that made this stream (set before adding it).
var roster: PlayerRoster

var _session: SessionService = null
var _scene_mp: SceneMultiplayer = null
var _rotation: LevelRotation = null
var _active: bool = false
var _is_host: bool = false
## The station table of the loaded level: index + 1 is the id.
var _table: Array[BuyStation] = []
## Station instance id -> station id.
var _id_by_instance: Dictionary[int, int] = {}
var _table_paths: PackedStringArray = PackedStringArray()
var _table_hash: int = 0
## The visit whose level is indexed (-1 before the first).
var _table_visit: int = -1
## Buyer's machine: the buy waiting for the host (null none).
var _pending: Pending = null
var _next_request: int = 1
## Client: earnings to report, and when the last report went.
var _earn_dirty: bool = false
var _last_earn_usec: int = -1000000000
var _wallet: PointsWallet = null
## Host: peer id -> ledger.
var _ledgers: Dictionary[int, Ledger] = {}
## Host: Callables run before a GRANT (add_host_check).
var _host_checks: Array[Callable] = []
## Host: the last visit each peer was caught up for.
var _caught_up_visits: Dictionary[int, int] = {}
var _last_catch_up: Dictionary = {}
## Requests and answers seen here, oldest first (probes).
var _history: Array[Dictionary] = []
## Doors opened while this stream ran: {key, station_id, peer, visit, catch_up, msec}.
var _doors_opened: Array[Dictionary] = []
## Debug lag: [release time (s), sender id, packet], oldest first.
var _held: Array[Array] = []
var _stats: Dictionary = {}
var _sent_bytes: int = 0
var _received_bytes: int = 0
var _last_anomaly_msec: int = -1000000
var _suppressed_anomalies: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if data == null:
		data = load(DATA_PATH) as EconomySyncData
	if data == null:
		push_error("EconomySync: %s is missing or not EconomySyncData; using the built-in defaults." % DATA_PATH)
		data = EconomySyncData.new()
	for key: String in ["requests", "grants", "refused", "returns", "returns_unknown", "earn_reports", "catch_ups_sent",
			"catch_up_stations", "hash_mismatches", "requests_sent", "answered", "grants_received", "refused_received",
			"timed_out", "late_grants", "returns_sent", "earn_reports_sent", "teammate_buys", "opens", "grant_unpaid",
			"shared_shown_unpaid", "hook_bad_refusals", "rejected", "unknown", "stale"]:
		_stats[key] = 0
	for reason: String in NetRefusal.keys():
		if reason != "NONE":
			_stats["refused_%s" % reason.to_lower()] = 0
	_stats["answer_seconds_max"] = 0.0
	_session = get_node_or_null(^"/root/Session") as SessionService
	_scene_mp = multiplayer as SceneMultiplayer
	_rotation = roster.level_rotation if roster != null else null
	_active = _session != null and _session.is_online() and _scene_mp != null and roster != null and _rotation != null
	set_process(_active)
	if not _active:
		return
	_is_host = _session.is_host()
	_scene_mp.peer_packet.connect(_on_peer_packet)
	_session.session_ended.connect(_on_session_ended)
	_rotation.level_loaded.connect(_on_level_loaded)
	_wallet = _rotation.run_state.get_wallet() if _rotation.run_state != null else null
	if _is_host:
		_session.player_left.connect(_on_player_left)
		for player: SessionPlayer in _session.get_players():
			_ledger(player.peer_id)
	elif _wallet != null:
		_wallet.points_earned.connect(_on_points_earned)
	if _rotation.get_level() != null:
		_index_level(_rotation.get_level(), _rotation.get_visit_index())
	_log("%s: buys %s; start points %d" % ["host" if _is_host else "client",
			"decided here" if _is_host else "asked of the host", _start_points()])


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
	_release()


func _on_session_ended(_reason: String) -> void:
	_release()


## The stream stops: a buy waiting for the host is refused for the buyer (nothing taken), and every station buys here
## again as in solo (get_economy answers null).
func _release() -> void:
	if not _active:
		return
	_active = false
	set_process(false)
	_held.clear()
	if _wallet != null and _wallet.points_earned.is_connected(_on_points_earned):
		_wallet.points_earned.disconnect(_on_points_earned)
	if _pending != null:
		var pending: Pending = _pending
		_pending = null
		_answer(pending, false, BuyStation.Refusal.UNAVAILABLE, NetRefusal.NOT_SENT)


# ---- the station table -----------------------------------------------------------------------------------------

func _on_level_loaded(_level_id: StringName, visit: int) -> void:
	if _rotation.get_level() != null:
		_index_level(_rotation.get_level(), visit)


## Numbers the level's stations by their sorted paths under the level root.
func _index_level(level: LevelBase, visit: int) -> void:
	_table.clear()
	_id_by_instance.clear()
	var by_path: Dictionary[String, BuyStation] = {}
	var paths: PackedStringArray = PackedStringArray()
	for node: Node in level.find_children("*", "", true, false):
		var station: BuyStation = node as BuyStation
		if station == null:
			continue
		var path: String = String(level.get_path_to(station))
		by_path[path] = station
		paths.append(path)
	paths.sort()
	if paths.size() > 65535:
		_anomaly("level %s has %d buy stations; only the first 65535 are numbered" % [level.level_id, paths.size()])
		paths.resize(65535)
	for i: int in paths.size():
		var station: BuyStation = by_path[paths[i]]
		_table.append(station)
		_id_by_instance[station.get_instance_id()] = i + 1
	_table_paths = paths
	_table_hash = "\n".join(paths).hash() & 0xFFFFFFFF
	_table_visit = visit
	_log("level %s, visit %d: %d buy station(s) (path hash %08x)" % [level.level_id, visit, paths.size(), _table_hash])


## The stream id of [param station] on this machine (0 when it is not in the loaded level's table).
func get_station_id(station: BuyStation) -> int:
	if station == null or not is_instance_valid(station):
		return 0
	return int(_id_by_instance.get(station.get_instance_id(), 0))


## The station with stream id [param station_id] in the loaded level, or null.
func find_station(station_id: int) -> BuyStation:
	if station_id < 1 or station_id > _table.size():
		return null
	var station: BuyStation = _table[station_id - 1]
	return station if is_instance_valid(station) and station.is_inside_tree() else null


# ---- the payment API -------------------------------------------------------------------------------------------

## Buyer's machine: asks the host to buy [param station] for [param price] points, paid by this machine's player, with
## [param context] (the wallet, guns and substances the goods go to). [param on_answer] is called exactly once, as
## on_answer.call(request_id: int, granted: bool, reason: BuyStation.Refusal), maybe before this returns (the host's own
## player is decided at once; a request that cannot be sent is refused at once). On a grant, station.apply_grant has
## already run. Returns the request id (0 when refused without asking: not online, a buy already pending, the station
## not in the level).
func request_buy(station: BuyStation, price: int, context: BuyContext, on_answer: Callable) -> int:
	var pending: Pending = Pending.new()
	pending.station = station
	pending.price = price
	pending.context = context
	pending.on_answer = on_answer
	if not _active or _pending != null:
		_answer(pending, false, BuyStation.Refusal.UNAVAILABLE, NetRefusal.BUSY if _active else NetRefusal.NOT_SENT)
		return 0
	pending.station_id = get_station_id(station)
	if pending.station_id == 0:
		_stats["unknown"] += 1
		_anomaly("%s is not in this level's station table; the buy was not asked" % _describe(station))
		_answer(pending, false, BuyStation.Refusal.UNAVAILABLE, NetRefusal.NOT_SENT)
		return 0
	pending.shared = station.is_shared()
	pending.request_id = _next_request
	_next_request = _next_request % 0xFFFF + 1
	pending.since_usec = Time.get_ticks_usec()
	var wallet: PointsWallet = context.wallet if context != null and context.wallet != null else _wallet
	var balance: int = wallet.get_balance() if wallet != null else 0
	var earned: int = wallet.get_earned() if wallet != null else 0
	if _is_host:
		_stats["requests_sent"] += 1
		_decide(SessionService.HOST_PEER_ID, pending.request_id, pending.station_id, _table_hash, price, balance, earned,
				true, pending)
		return pending.request_id
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(BUY_SIZE)
	payload.encode_u16(0, pending.request_id)
	payload.encode_u16(2, pending.station_id)
	payload.encode_u32(4, _table_hash)
	payload.encode_u32(8, clampi(price, 0, 0x7FFFFFFF))
	payload.encode_u32(12, clampi(balance, 0, 0x7FFFFFFF))
	payload.encode_u32(16, clampi(earned, 0, 0x7FFFFFFF))
	if not _send(SessionService.HOST_PEER_ID, Kind.BUY, payload):
		_answer(pending, false, BuyStation.Refusal.UNAVAILABLE, NetRefusal.NOT_SENT)
		return 0
	_pending = pending
	_earn_dirty = false
	_last_earn_usec = pending.since_usec
	_stats["requests_sent"] += 1
	_remember(SessionService.HOST_PEER_ID if _is_host else _session.get_local_peer_id(), pending.request_id,
			pending.station_id, price, "asked", BuyStation.Refusal.NONE, NetRefusal.NONE)
	_log("buy %d: %s for %d (balance %d)" % [pending.request_id, _describe(station), price, balance])
	return pending.request_id


## Host: adds [param check], run before every GRANT after the station's own check_shared:
## check.call(peer_id: int, station: BuyStation, price: int) -> int, a BuyStation.Refusal (NONE lets the buy through).
func add_host_check(check: Callable) -> void:
	if check.is_valid() and not _host_checks.has(check):
		_host_checks.append(check)


## Host: removes a check added with add_host_check.
func remove_host_check(check: Callable) -> void:
	_host_checks.erase(check)


## True while a buy of this machine waits for the host.
func is_waiting() -> bool:
	return _pending != null


# ---- host ------------------------------------------------------------------------------------------------------

func _ledger(peer_id: int) -> Ledger:
	var ledger: Ledger = _ledgers.get(peer_id) as Ledger
	if ledger == null:
		ledger = Ledger.new()
		ledger.start = _start_points()
		_ledgers[peer_id] = ledger
	return ledger


## Host: takes a reported earned total (only ever up: a lower one is an old or reset report) and balance.
func _report(peer_id: int, earned: int, balance: int) -> void:
	var ledger: Ledger = _ledger(peer_id)
	ledger.earned = maxi(ledger.earned, earned)
	ledger.reported_balance = balance


## Host: the decision on one buy. [param own] is the host's own player's request (resolved here at once).
func _decide(peer_id: int, request_id: int, station_id: int, table_hash: int, price: int, balance: int, earned: int,
		visit_ok: bool, own: Pending) -> void:
	_stats["requests"] += 1
	_report(peer_id, earned, balance)
	var ledger: Ledger = _ledger(peer_id)
	var station: BuyStation = find_station(station_id) if table_hash == _table_hash else null
	var reason: BuyStation.Refusal = BuyStation.Refusal.UNAVAILABLE
	var net: NetRefusal = NetRefusal.NONE
	var now: int = Time.get_ticks_usec()
	if not visit_ok or _rotation.is_traveling():
		net = NetRefusal.STALE
		_stats["stale"] += 1
	elif table_hash != _table_hash:
		net = NetRefusal.STATION
		_stats["hash_mismatches"] += 1
	elif station == null:
		net = NetRefusal.STATION
		_stats["unknown"] += 1
	elif _rotation.run_state != null and _rotation.run_state.has_ended():
		net = NetRefusal.ENDED
	elif price < 0 or price > data.max_price:
		net = NetRefusal.MALFORMED
	elif ledger.last_request_usec >= 0 \
			and now - ledger.last_request_usec < roundi(data.min_request_interval_seconds * 1000000.0):
		net = NetRefusal.RATE
	elif price != station.get_price():
		net = NetRefusal.PRICE
	else:
		var shared: BuyStation.Refusal = station.check_shared(peer_id)
		if shared != BuyStation.Refusal.NONE:
			net = NetRefusal.SHARED
			reason = shared
		else:
			for check: Callable in _host_checks:
				if not check.is_valid():
					continue
				var result: Variant = check.call(peer_id, station, price)
				var hooked: int = int(result) if result is int else BuyStation.Refusal.UNAVAILABLE
				if hooked != BuyStation.Refusal.NONE and BuyStation.Refusal.find_key(hooked) == null:
					# A byte the buyer would reject (it would wait for the timeout): refused as UNAVAILABLE instead.
					_stats["hook_bad_refusals"] += 1
					_anomaly("a host check returned %s, which is not a BuyStation.Refusal; refused as UNAVAILABLE"
							% str(result))
					hooked = BuyStation.Refusal.UNAVAILABLE
				if hooked != BuyStation.Refusal.NONE:
					net = NetRefusal.HOOK
					reason = hooked as BuyStation.Refusal
					break
		if net == NetRefusal.NONE and mini(ledger.balance(), balance) < price:
			net = NetRefusal.CANNOT_AFFORD
			reason = BuyStation.Refusal.CANNOT_AFFORD
	if net != NetRefusal.STALE and net != NetRefusal.MALFORMED:
		ledger.last_request_usec = now
	if net != NetRefusal.NONE:
		_stats["refused"] += 1
		_stats["refused_%s" % str(NetRefusal.find_key(net)).to_lower()] += 1
		ledger.refusals += 1
		_remember(peer_id, request_id, station_id, price, "refused", reason, net)
		buy_refused.emit(peer_id, request_id, station_id, reason, net)
		_anomaly("buy %d of peer %d (%s, %d points) refused: %s" % [request_id, peer_id, _describe(station), price,
				str(NetRefusal.find_key(net))])
		if own != null:
			_answer(own, false, reason, net)
		else:
			var payload: PackedByteArray = PackedByteArray()
			payload.resize(REFUSED_SIZE)
			payload.encode_u16(0, request_id & 0xFFFF)
			payload.encode_u16(2, station_id & 0xFFFF)
			payload.encode_u8(4, reason)
			payload.encode_u8(5, net)
			_send(peer_id, Kind.REFUSED, payload)
		return
	# Granted: the ledger takes the price now, the clients hear it, and the host's own station applies it at once (so
	# a shared station's state has changed before the next request is decided).
	ledger.spent += price
	ledger.grants += 1
	if price > 0:
		if ledger.returnable.has(request_id):
			ledger.returnable_order.erase(request_id)
		ledger.returnable[request_id] = price
		ledger.returnable_order.append(request_id)
		while ledger.returnable_order.size() > maxi(data.returnable_grants_kept, 1):
			ledger.returnable.erase(ledger.returnable_order.pop_front())
	_stats["grants"] += 1
	_remember(peer_id, request_id, station_id, price, "granted", BuyStation.Refusal.NONE, NetRefusal.NONE)
	var grant: PackedByteArray = PackedByteArray()
	grant.resize(GRANT_SIZE)
	grant.encode_u16(0, request_id & 0xFFFF)
	grant.encode_u16(2, station_id & 0xFFFF)
	grant.encode_u32(4, _table_hash)
	grant.encode_u32(8, peer_id & 0xFFFFFFFF)
	grant.encode_u32(12, price)
	_broadcast(Kind.GRANT, grant)
	_log("buy %d of peer %d granted: %s for %d (ledger now %d)" % [request_id, peer_id, _describe(station), price,
			ledger.balance()])
	if own != null:
		if not _settle_own_grant(own, price):
			# The host's own apply failed: nothing changed here, and the ledger already took the price back.
			return
	else:
		_teammate_bought(station, station_id, peer_id, false)
	buy_granted.emit(station, peer_id, request_id, price)


## Host: a client's BUY.
func _on_buy(from_id: int, p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + BUY_SIZE:
		return false
	var at: int = HEADER_SIZE
	var request_id: int = p.decode_u16(at)
	if request_id == 0:
		return false
	_decide(from_id, request_id, p.decode_u16(at + 2), p.decode_u32(at + 4), p.decode_u32(at + 8),
			p.decode_u32(at + 12), p.decode_u32(at + 16), visit_ok, null)
	return true


## Host: a client's EARN.
func _on_earn(from_id: int, p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + EARN_SIZE:
		return false
	_stats["earn_reports"] += 1
	_report(from_id, p.decode_u32(HEADER_SIZE), p.decode_u32(HEADER_SIZE + 4))
	return true


## Host: a client's RETURN: a grant it did not apply; the ledger gets the price back once.
func _on_return(from_id: int, p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + RETURN_SIZE:
		return false
	_refund(from_id, p.decode_u16(HEADER_SIZE))
	return true


func _refund(peer_id: int, request_id: int) -> void:
	var ledger: Ledger = _ledger(peer_id)
	if not ledger.returnable.has(request_id):
		_stats["returns_unknown"] += 1
		_anomaly("peer %d returned buy %d, which is not a grant it can return; ignored" % [peer_id, request_id])
		return
	var price: int = ledger.returnable[request_id]
	ledger.returnable.erase(request_id)
	ledger.returnable_order.erase(request_id)
	ledger.spent -= price
	ledger.returns += 1
	_stats["returns"] += 1
	_remember(peer_id, request_id, 0, price, "returned", BuyStation.Refusal.NONE, NetRefusal.GOODS)
	_log("buy %d of peer %d returned: %d points back (ledger now %d)" % [request_id, peer_id, price, ledger.balance()])


func _on_player_left(player: SessionPlayer) -> void:
	_ledgers.erase(player.peer_id)
	_caught_up_visits.erase(player.peer_id)


## Host: a client finished loading a level (EnemySync's LEVEL_READY, passing by): it gets every station of the level
## that a late machine must restore (an open door).
func _on_enemy_packet(from_id: int, p: PackedByteArray) -> void:
	if p.size() < EnemySync.HEADER_SIZE + 2 or p.decode_u8(1) != EnemySync.VERSION \
			or p.decode_u8(2) != EnemySync.Kind.LEVEL_READY:
		return
	if from_id == SessionService.HOST_PEER_ID or _session.get_player(from_id) == null:
		return
	var visit: int = p.decode_u16(EnemySync.HEADER_SIZE)
	if visit != _current_visit() & 0xFFFF or _rotation.is_traveling() or _table_visit != _current_visit():
		return
	# Once per visit per peer: EnemySync resends LEVEL_READY until acknowledged, and each resend passes by here.
	if int(_caught_up_visits.get(from_id, -1)) >= _current_visit():
		return
	_caught_up_visits[from_id] = _current_visit()
	var ids: Array[int] = []
	for i: int in _table.size():
		var station: BuyStation = find_station(i + 1)
		if station == null or not station.needs_catch_up():
			continue
		var payload: PackedByteArray = PackedByteArray()
		payload.resize(OPEN_SIZE)
		payload.encode_u16(0, i + 1)
		payload.encode_u32(2, _table_hash)
		if _send(from_id, Kind.OPEN, payload):
			ids.append(i + 1)
	_stats["catch_ups_sent"] += 1
	_stats["catch_up_stations"] += ids.size()
	_last_catch_up = {"peer": from_id, "visit": visit, "ids": ids, "msec": Time.get_ticks_msec()}
	if not ids.is_empty():
		_log("catch-up to peer %d, visit %d: stations %s" % [from_id, visit, ids])


# ---- buyer's machine and every machine --------------------------------------------------------------------------

## This machine's own grant (the pending request): the station applies it (points taken, goods given), or it is given
## back. Returns true when the station's state changed here: applied, or (a client's shared grant the station could not
## apply) shown anyway, unpaid.
func _settle_own_grant(pending: Pending, price: int) -> bool:
	var station: BuyStation = pending.station
	var valid: bool = station != null and is_instance_valid(station) and station.is_inside_tree()
	var ok: bool = valid and station.apply_grant(pending.context, price)
	var changed: bool = ok
	if not ok:
		if _is_host or not pending.shared:
			# Host: its own request, so no shared state changed anywhere it decides; the ledger takes the price back.
			# Client: a personal grant gives nothing and is RETURNed.
			_return_grant(pending.request_id, price)
		elif valid:
			# Client, shared: the host already changed it for everyone; it changes here too, unpaid.
			changed = _show_shared_unpaid(station, pending.request_id)
		else:
			_stats["grant_unpaid"] += 1
			_anomaly("the shared buy %d came for a station no longer here; not returned" % pending.request_id)
	if changed:
		_record_door(station, pending.station_id, _session.get_local_peer_id(), false)
	_answer(pending, ok, BuyStation.Refusal.NONE if ok else _goods_reason(station if valid else null, pending.context),
			NetRefusal.NONE if ok else NetRefusal.GOODS, false)
	return changed


## Client: a shared grant of this player that the station could not apply (the wallet or the goods changed in the round
## trip): the host already changed it for everyone, so it changes here too (show_teammate_buy, idempotent: a door that
## is not closed stays as it is), unpaid. Returns true.
func _show_shared_unpaid(station: BuyStation, request_id: int) -> bool:
	_stats["grant_unpaid"] += 1
	_stats["shared_shown_unpaid"] += 1
	_anomaly("the shared buy %d (%s) could not be applied here; shown unpaid, not returned" % [request_id,
			_describe(station)])
	station.show_teammate_buy(_session.get_local_peer_id())
	return true


## Gives a grant this machine could not apply back to the ledger (a free take has nothing to give back).
func _return_grant(request_id: int, price: int) -> void:
	if price <= 0:
		return
	if _is_host:
		_refund(SessionService.HOST_PEER_ID, request_id)
		return
	var payload: PackedByteArray = PackedByteArray()
	payload.resize(RETURN_SIZE)
	payload.encode_u16(0, request_id & 0xFFFF)
	if _send(SessionService.HOST_PEER_ID, Kind.RETURN, payload):
		_stats["returns_sent"] += 1


## A teammate's buy: the station's own feel plays here, and a shared station changes here too.
func _teammate_bought(station: BuyStation, station_id: int, peer_id: int, catch_up: bool) -> void:
	if station == null:
		return
	_stats["teammate_buys"] += 1
	station.show_teammate_buy(peer_id)
	_record_door(station, station_id, peer_id, catch_up)


## Client: the host's GRANT (to everyone).
func _on_grant(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + GRANT_SIZE:
		return false
	var at: int = HEADER_SIZE
	var request_id: int = p.decode_u16(at)
	var station_id: int = p.decode_u16(at + 2)
	var table_hash: int = p.decode_u32(at + 4)
	var buyer: int = p.decode_u32(at + 8)
	var price: int = p.decode_u32(at + 12)
	if request_id == 0 or buyer == 0 or price > data.max_price:
		return false
	var same_table: bool = visit_ok and table_hash == _table_hash
	if visit_ok and table_hash != _table_hash:
		_stats["hash_mismatches"] += 1
		_anomaly("the host's station table (hash %08x) is not this machine's (%08x): buy %d dropped" % [table_hash,
				_table_hash, request_id])
	var station: BuyStation = find_station(station_id) if same_table else null
	if buyer == _session.get_local_peer_id():
		_stats["grants_received"] += 1
		if _pending != null and _pending.request_id == request_id:
			var pending: Pending = _pending
			_pending = null
			if _settle_own_grant(pending, price):
				buy_granted.emit(pending.station, buyer, request_id, price)
			return true
		# Answered after this machine gave up: a personal buy is returned (nothing given, nothing taken); a shared one
		# is final (the host changed it for everyone), so it is applied and paid here, or shown unpaid.
		_stats["late_grants"] += 1
		if station != null and station.is_shared():
			if station.apply_grant(_local_context(), price) or _show_shared_unpaid(station, request_id):
				_record_door(station, station_id, buyer, false)
				buy_granted.emit(station, buyer, request_id, price)
		else:
			_return_grant(request_id, price)
			_anomaly("buy %d was granted after this machine gave up; returned" % request_id)
		return true
	if not visit_ok:
		_stats["stale"] += 1
		_anomaly("a teammate's buy %d for visit %d was dropped (this machine has loaded visit %d)" % [request_id,
				p.decode_u16(7), _table_visit])
		return true
	if station == null:
		_stats["unknown"] += 1
		return true
	_teammate_bought(station, station_id, buyer, false)
	buy_granted.emit(station, buyer, request_id, price)
	return true


## Client: the host refused this machine's buy.
func _on_refused(p: PackedByteArray) -> bool:
	if p.size() != HEADER_SIZE + REFUSED_SIZE:
		return false
	var request_id: int = p.decode_u16(HEADER_SIZE)
	var reason: int = p.decode_u8(HEADER_SIZE + 4)
	var net: int = p.decode_u8(HEADER_SIZE + 5)
	if BuyStation.Refusal.find_key(reason) == null or NetRefusal.find_key(net) == null:
		return false
	_stats["refused_received"] += 1
	if _pending == null or _pending.request_id != request_id:
		_anomaly("the host refused buy %d, which no longer waits here" % request_id)
		return true
	var pending: Pending = _pending
	_pending = null
	_answer(pending, false, reason as BuyStation.Refusal, net as NetRefusal)
	return true


## Client: a shared station already bought, sent as a catch-up: restored with no feel.
func _on_open(p: PackedByteArray, visit_ok: bool) -> bool:
	if p.size() != HEADER_SIZE + OPEN_SIZE:
		return false
	var station_id: int = p.decode_u16(HEADER_SIZE)
	if not visit_ok:
		_stats["stale"] += 1
		return true
	if p.decode_u32(HEADER_SIZE + 2) != _table_hash:
		_stats["hash_mismatches"] += 1
		_anomaly("a catch-up of station %d names another station table; dropped" % station_id)
		return true
	var station: BuyStation = find_station(station_id)
	if station == null:
		_stats["unknown"] += 1
		return true
	_stats["opens"] += 1
	station.restore_from_host()
	_record_door(station, station_id, 0, true)
	return true


## Ends a request on the buyer's machine: a refusal plays the station's refuse feel (only here), then on_answer.
func _answer(pending: Pending, granted: bool, reason: BuyStation.Refusal, net: NetRefusal, play_refusal: bool = true) -> void:
	var seconds: float = float(Time.get_ticks_usec() - pending.since_usec) / 1000000.0 if pending.since_usec > 0 else 0.0
	if pending.request_id != 0:
		_stats["answered"] += 1
		_stats["answer_seconds_max"] = maxf(float(_stats["answer_seconds_max"]), seconds)
	if not granted:
		var me: int = _session.get_local_peer_id() if _session != null else 0
		if not _is_host or pending.request_id == 0 or net in [NetRefusal.GOODS, NetRefusal.TIMEOUT]:
			# The host records its own decisions in _decide; everything else is recorded here.
			_remember(me, pending.request_id, pending.station_id, pending.price, "refused", reason, net)
		buy_refused.emit(me, pending.request_id, pending.station_id, reason, net)
		if play_refusal and pending.station != null and is_instance_valid(pending.station) \
				and pending.station.is_inside_tree():
			pending.station.refuse(reason)
	elif not _is_host:
		_remember(_session.get_local_peer_id(), pending.request_id, pending.station_id, pending.price, "granted",
				BuyStation.Refusal.NONE, NetRefusal.NONE)
	if pending.on_answer.is_valid():
		pending.on_answer.call(pending.request_id, granted, reason)


## Why a grant could not be applied here (shown to the buyer): the goods' own reason, or the points.
func _goods_reason(station: BuyStation, context: BuyContext) -> BuyStation.Refusal:
	if station == null or not is_instance_valid(station):
		return BuyStation.Refusal.UNAVAILABLE
	var reason: BuyStation.Refusal = station.can_buy(context)
	return reason if reason != BuyStation.Refusal.NONE else BuyStation.Refusal.UNAVAILABLE


## This machine's player's context (a late shared grant has no request context any more).
func _local_context() -> BuyContext:
	var player: PlayerController = roster.local_player if roster != null else null
	var holder: WeaponHolder = player.weapon_holder if player != null else null
	var inventory: SubstanceInventory = player.get_node_or_null(^"SubstanceInventory") as SubstanceInventory \
			if player != null else null
	return BuyContext.new(_wallet, holder, inventory)


func _record_door(station: BuyStation, station_id: int, peer_id: int, catch_up: bool) -> void:
	var door: BuyDoor = station as BuyDoor
	if door == null:
		return
	_doors_opened.append({"key": door.get_key(), "station_id": station_id, "peer": peer_id, "visit": _table_visit,
			"catch_up": catch_up, "msec": Time.get_ticks_msec()})
	_log("door %s opened%s (peer %d)" % [door.get_key(), " (catch-up)" if catch_up else "", peer_id])


func _on_points_earned(_amount: int) -> void:
	_earn_dirty = true


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var now: float = now_usec / 1000000.0
	while not _held.is_empty() and float(_held[0][0]) <= now:
		var item: Array = _held.pop_front()
		_accept(int(item[1]), item[2] as PackedByteArray)
	if _is_host:
		return
	if _earn_dirty and _wallet != null \
			and now_usec - _last_earn_usec >= roundi(data.earn_report_interval_seconds * 1000000.0):
		var payload: PackedByteArray = PackedByteArray()
		payload.resize(EARN_SIZE)
		payload.encode_u32(0, clampi(_wallet.get_earned(), 0, 0x7FFFFFFF))
		payload.encode_u32(4, clampi(_wallet.get_balance(), 0, 0x7FFFFFFF))
		if _send(SessionService.HOST_PEER_ID, Kind.EARN, payload):
			_earn_dirty = false
			_last_earn_usec = now_usec
			_stats["earn_reports_sent"] += 1
	if _pending != null and now_usec - _pending.since_usec > roundi(data.request_timeout_seconds * 1000000.0):
		var pending: Pending = _pending
		_pending = null
		_stats["timed_out"] += 1
		_anomaly("buy %d had no answer from the host in %.1f s; refused, nothing taken" % [pending.request_id,
				data.request_timeout_seconds])
		_answer(pending, false, BuyStation.Refusal.UNAVAILABLE, NetRefusal.TIMEOUT)


# ---- transport -------------------------------------------------------------------------------------------------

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
		_reject("an economy packet of %d bytes, version %d, from peer %d" % [p.size(),
				p.decode_u8(1) if p.size() > 1 else -1, from_id])
		return
	var kind: int = p.decode_u8(2)
	var allowed: bool = (from_id != SessionService.HOST_PEER_ID and _session.get_player(from_id) != null) if _is_host \
			else from_id == SessionService.HOST_PEER_ID
	var takes: bool = kind in HOST_TAKES if _is_host else kind in CLIENT_TAKES
	if not allowed or not takes:
		_reject("an economy packet of kind %d from peer %d (not taken here, or not from %s)" % [kind, from_id,
				"a player" if _is_host else "the host"])
		return
	_received_bytes += p.size()
	var loaded: int = _current_visit() if _is_host else _table_visit
	var visit_ok: bool = loaded >= 0 and p.decode_u16(7) == loaded & 0xFFFF
	var ok: bool = true
	match kind:
		Kind.EARN:
			ok = _on_earn(from_id, p)
		Kind.BUY:
			ok = _on_buy(from_id, p, visit_ok)
		Kind.RETURN:
			ok = _on_return(from_id, p)
		Kind.GRANT:
			ok = _on_grant(p, visit_ok)
		Kind.REFUSED:
			ok = _on_refused(p)
		Kind.OPEN:
			ok = _on_open(p, visit_ok)
	if not ok:
		_reject("a malformed economy packet (kind %s, %d bytes) from peer %d" % [Kind.find_key(kind), p.size(), from_id])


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


# ---- helpers and diagnostics -----------------------------------------------------------------------------------

func _current_visit() -> int:
	return _rotation.get_visit_index() if _rotation != null else 0


func _start_points() -> int:
	var run_state: RunState = _rotation.run_state if _rotation != null else null
	return run_state.points_data.start_points if run_state != null and run_state.points_data != null else 0


func _describe(station: BuyStation) -> String:
	if station == null or not is_instance_valid(station):
		return "a station no longer here"
	var id: int = get_station_id(station)
	return "station %d (%s)" % [id, _table_paths[id - 1] if id > 0 and id <= _table_paths.size() else str(station.name)]


func _remember(peer_id: int, request_id: int, station_id: int, price: int, outcome: String, reason: int,
		net: int) -> void:
	_history.append({"peer": peer_id, "request": request_id, "station_id": station_id,
			"station": _table_paths[station_id - 1] if station_id > 0 and station_id <= _table_paths.size() else "",
			"price": price, "outcome": outcome, "reason": str(BuyStation.Refusal.find_key(reason)),
			"net_reason": str(NetRefusal.find_key(net)), "visit": _table_visit, "msec": Time.get_ticks_msec()})
	while _history.size() > maxi(data.history_size, 1):
		_history.pop_front()


## Counters by name (host: requests, grants, refused and refused_<net reason> per NetRefusal, returns,
## returns_unknown, earn_reports, catch_ups_sent, catch_up_stations; buyer's machine: requests_sent, answered,
## answer_seconds_max, grants_received, refused_received, timed_out, late_grants, returns_sent, earn_reports_sent,
## grant_unpaid (a shared grant not paid here), shared_shown_unpaid (of those, shown here anyway); host:
## hook_bad_refusals (a host check returned an int that is not a Refusal); every machine: teammate_buys, opens, hash_mismatches, rejected, unknown, stale), plus pending (the
## request id waiting, 0 none), stations (the loaded level's table size), table_hash, sent_bytes and received_bytes.
func get_stats() -> Dictionary:
	var out: Dictionary = _stats.duplicate()
	out["pending"] = _pending.request_id if _pending != null else 0
	out["stations"] = _table.size()
	out["table_hash"] = _table_hash
	out["sent_bytes"] = _sent_bytes
	out["received_bytes"] = _received_bytes
	return out


## Requests and answers seen on this machine, oldest first: {peer, request, station_id, station (path), price, outcome
## ("asked", "granted", "refused", "returned"), reason (BuyStation.Refusal name), net_reason (NetRefusal name), visit,
## msec}. The host records every decision; a client its own requests and answers.
func get_requests() -> Array[Dictionary]:
	return _history.duplicate()


## The refused entries of get_requests.
func get_refusals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _history:
		if entry["outcome"] == "refused":
			out.append(entry)
	return out


## Host: the ledger per peer id: {balance, start, earned, spent, reported_balance (-1 before a report), drift
## (reported_balance - balance; 0 when settled, positive while a grant is on its way to the buyer), grants, refusals,
## returns}. A client answers {}.
func get_ledger() -> Dictionary[int, Dictionary]:
	var out: Dictionary[int, Dictionary] = {}
	for peer_id: int in _ledgers:
		var ledger: Ledger = _ledgers[peer_id]
		out[peer_id] = {"balance": ledger.balance(), "start": ledger.start, "earned": ledger.earned,
				"spent": ledger.spent, "reported_balance": ledger.reported_balance,
				"drift": ledger.reported_balance - ledger.balance() if ledger.reported_balance >= 0 else 0,
				"grants": ledger.grants, "refusals": ledger.refusals, "returns": ledger.returns}
	return out


## Doors opened on this machine while the stream ran, oldest first: {key ("<level id>/<door id>"), station_id, peer
## (who paid; 0 for a catch-up), visit, catch_up, msec}.
func get_doors_opened() -> Array[Dictionary]:
	return _doors_opened.duplicate()


## The loaded level's station table: stream id -> path under the level root.
func get_station_paths() -> PackedStringArray:
	return _table_paths


## Host: the last catch-up sent: {peer, visit, ids (station ids sent), msec}; {} before any.
func get_last_catch_up() -> Dictionary:
	return _last_catch_up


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
		print("ECONSYNC %s" % text)


## Rate-limited: at most one line per data.anomaly_log_interval_seconds; the rest are counted into the next line.
func _anomaly(text: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_anomaly_msec < roundi(data.anomaly_log_interval_seconds * 1000.0):
		_suppressed_anomalies += 1
		return
	var extra: String = " (+%d more since the last line)" % _suppressed_anomalies if _suppressed_anomalies > 0 else ""
	_suppressed_anomalies = 0
	_last_anomaly_msec = now
	print("ECONSYNC anomaly: %s%s" % [text, extra])
