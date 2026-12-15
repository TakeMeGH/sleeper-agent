class_name ZoneSyncData
extends Resource
## Story 050 part B: every number of the zone stream (ZoneSync). Sized for 2-4 players at up to 150 ms of latency (the
## studio's target; the project names no figure of its own). A zone costs each client one ADD (45 bytes) and one REMOVE
## (13 bytes) per Shift, reliable: a few bytes a second per player at most, so there are no priority tiers.

## The zone kinds a packet can name: index + 1 (0 = none). Every machine runs the same build, so the same list; the
## Shift ability's TimeZoneData (assets/data/player/time_zone.tres) must be in it.
@export var zone_kinds: Array[TimeZoneData] = []
## Host: a requested centre further than this (m) from the placer's body as the host draws it is refused (ORIGIN). The
## body is drawn PlayerSyncData.interpolation_delay_seconds (about 0.1 s) behind and the request is half a round trip
## late (75 ms at 150 ms): about 0.2 s, which at a superspeed dive (up to about 15 m/s) is 3 m.
@export var max_center_offset: float = 4.0
## Host: a requested duration (real s) is clamped to this. Shift's slow_seconds is 7 s and the long_shift upgrade
## stretches it; 30 s is above any stack and bounds a forged request.
@export var max_zone_seconds: float = 30.0
## Host: a player's requests closer together than this (real s) are refused (RATE). Shift's cooldown is 8 s and
## quick_recovery shortens it; 1 s stays below any stack and stops a forged flood. On top of it a player has one zone up
## at a time on the host: a new one replaces the old.
@export var min_request_interval_seconds: float = 1.0
## Client: a request the host has not answered after this (real s) is given up and the slow motion ends with no
## cooldown. A round trip is 0.3 s at twice the latency target; the rest covers a host hitch.
@export var request_timeout_seconds: float = 2.0
## Client: a mirrored zone also expires on this machine's clock this long (real s) after its time left, should the
## host's REMOVE never come (it is reliable, so only a dropped connection loses it).
@export var mirror_expiry_grace_seconds: float = 0.5
## Prints stream events ("ZONESYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
