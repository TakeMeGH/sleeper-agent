class_name SlotSyncData
extends Resource
## Story 052 part B: every number and text of the slot stream (SlotSync). Sized for 2-4 players at up to 150 ms of
## latency (the studio's target; the project names no figure of its own).
##
## Bandwidth: per pull each client gets START (39 bytes for the 3x3 grid) and CLOSE (18 bytes) or the take's economy
## GRANT (25 bytes, EconomySync's); per luck buy LEVEL (11 bytes); at a catch-up one LEVEL per luck upgrade and one BUSY
## (22 bytes) per machine in use. A pull lasts seconds, so this is a few bytes a second per player at most: one tier,
## reliable and ordered on channel 0, no priority tiers.

## The luck upgrades a LEVEL packet can name: index + 1. Every machine runs the same build, so the same list; every
## WeaponBoxData's tier_upgrade and line_upgrade must be in it.
@export var upgrades: Array[SlotUpgradeData] = []
## Host: an offer that runs out untaken closes this long (real s) after its timer, so a take the puller completed at
## the last moment on their machine, half a round trip away (75 ms at 150 ms), still lands. The gun is hidden
## meanwhile.
@export var take_grace_seconds: float = 0.3
## Client: an offer whose timer ran out here closes on its own only if neither the host's CLOSE nor the take's GRANT has
## come this long (real s) after: take_grace_seconds + a round trip at twice the latency target, with room for a hitch.
@export var client_close_fallback_seconds: float = 2.0
## Client: a START is played ahead by the one-way latency (half ENet's round-trip time to the host), so the reels run
## at about the moment they run on the host, capped at this (s): a quarter second covers a 500 ms round trip.
@export var max_lead_seconds: float = 0.25
## Client: the one-way latency assumed (s) when the transport gives no round-trip time (Steam).
@export var fallback_one_way_seconds: float = 0.05
## Prompt line of a teammate's gun on offer: {name} is the puller's name, {gun} the gun (the refusal line says IN USE).
@export var owner_prompt_format: String = "{name}'S {gun}"
## Height (m) above a teammate body's origin that their taken gun flies toward on the other machines (head height).
@export var teammate_point_height: float = 1.5
## The puller's name when the session does not know it.
@export var unknown_player_name: String = "TEAMMATE"
## Every machine: how many requests, closes and guns given are kept for probes, oldest dropped first.
@export var history_size: int = 64
## Prints stream events ("SLOTSYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none). A client adds it to the START lead.
@export var debug_incoming_delay_seconds: float = 0.0
