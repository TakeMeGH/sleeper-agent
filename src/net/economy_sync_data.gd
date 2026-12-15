class_name EconomySyncData
extends Resource
## Story 052 part A: every number of the economy stream (EconomySync). Sized for 2-4 players at up to 150 ms of latency
## (the studio's target; the project names no figure of its own).
##
## Bandwidth per player: EARN is 17 bytes at most once per earn_report_interval_seconds while points come in (68 B/s at
## the default), BUY 29 bytes per completed hold, GRANT 25 bytes to every client per buy, REFUSED 15 bytes to the
## buyer, RETURN 11 bytes, OPEN 15 bytes per open door at a catch-up. Well under 100 B/s per player, every kind
## reliable, so there are no priority tiers: one tier, reliable and ordered on channel 0.

## Client: a buy the host has not answered after this (real s) is refused for the buyer, with nothing taken. A round
## trip is 0.3 s at twice the latency target; the rest covers a host hitch. A GRANT that comes later is returned (a
## personal buy: nothing given, the host gives the points back) or honoured (a shared buy, a door: the host already
## opened it for everyone, so the buyer pays).
@export var request_timeout_seconds: float = 2.0
## Host: a player's buys closer together than this (real s) are refused (RATE). The interact hold is 0.4 s
## (assets/data/economy/interactor.tres), so no real hold is ever refused; it stops a forged flood.
@export var min_request_interval_seconds: float = 0.2
## Client: earnings are reported to the host's ledger at most this often (real s), coalesced (the report carries the
## running total, so none is lost). Every BUY also carries the total, so the ledger is current at each decision.
@export var earn_report_interval_seconds: float = 0.25
## Host: a price (seen by the buyer, or the station's own) above this is malformed. The dearest thing in the game (a
## door, the slot machine) costs a few thousand.
@export var max_price: int = 1000000
## Host: how many of a player's last grants can still be returned (RETURN) after the buyer could not apply them. One
## buy is pending per machine at a time, so a few are plenty; an older RETURN is counted and ignored.
@export var returnable_grants_kept: int = 16
## Every machine: how many requests (and their answers) get_requests keeps for probes, oldest dropped first.
@export var history_size: int = 64
## Prints stream events ("ECONSYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
