class_name ShotSyncData
extends Resource
## Story 049: every number of the shot stream (ShotSync). Sized for 2-4 players at up to 150 ms of latency.

## The guns a shot can name on the wire: index + 1 (0 = none). Every machine runs the same build, so the same list.
@export var guns: Array[GunData] = []
## Fire-rate check: a player earns (1 + rate_tolerance) x the gun's fire rate shots a second, up to rate_burst_shots
## banked, and a shot costs one. The burst absorbs reliable packets that arrive bunched after a jitter spike (three
## shots: about 60 ms of bunching at the fastest gun, 14 shots/s); the tolerance absorbs clock drift.
@export var rate_tolerance: float = 0.25
@export var rate_burst_shots: float = 3.0
## A requested start further than this (m) from the shooter's eye as the host draws them is refused: 100 ms behind
## plus a round trip of 300 ms at a dive is about 3 m.
@export var max_origin_offset: float = 4.0
## Eye height above a teammate body's feet (m), for the origin check.
@export var eye_height: float = 1.6
## Requested damage per bullet is clamped to the gun's damage x this (grades and upgrades stay below it).
@export var max_damage_factor: float = 6.0
## Requested pierce count is clamped to this.
@export var max_pierce_count: int = 4
## A request with more bullets than this, or than the gun fires, is malformed.
@export var max_pellets: int = 16
## The capsule an enemy bullet tests a teammate's body with on the host (player.tscn: radius 0.35 m, height 1.8 m).
@export var teammate_hit_radius: float = 0.35
@export var teammate_hit_height: float = 1.8
## Client: a shot the host has not landed after this (s) is landed here with no more hits (a lost visit, a refusal
## that never came).
@export var pending_timeout_seconds: float = 5.0
## Grenades (part B1). A drawn grenade with no blast from the host after this (s) is taken back with none: a grenade
## flies at most GrenadeData.max_flight_seconds (4 s), plus a round trip of up to 300 ms and a margin.
@export var grenade_timeout_seconds: float = 6.0
## The most targets one blast's result carries to its shooter (31 bytes each); targets past it are counted and logged,
## not credited. A 5 m blast in the densest wave reaches far fewer.
@export var max_blast_hits: int = 32
## Prints stream events ("SHOTSYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
