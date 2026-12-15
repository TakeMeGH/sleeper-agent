class_name PlayerSyncData
extends Resource
## Tuning of the player-state stream (story 047, D1: each player moves themselves). Every machine sends its own
## player's state to the others at send_rate_hz; a receiver draws each teammate interpolation_delay_seconds behind the
## sender's clock. Loaded from res://assets/data/net/player_sync.tres by PlayerRoster (the game scene's `Players`
## node) and RemotePlayer.
##
## Budget: one snapshot is 32 bytes of payload (PlayerSnapshot); at 30 Hz that is 960 B/s per stream, about 2.2 KB/s
## with UDP/ENet headers (an estimate of ~40 bytes a packet). A client sends one stream (to the host) and receives one
## per teammate; the host forwards, so at 4 players the host sends 3 x 3 streams (about 20 KB/s) and each client
## receives 3 (about 6.6 KB/s).
## Priority tiers: this stream is the only one in story 047 (unreliable, ordered: a late snapshot is worthless).

@export_group("Sending")
## Snapshots per second each machine sends of its own player, rounded to a whole number of physics ticks (30 Hz = every
## 2nd tick at 60). A walking player (5 m/s) moves 0.17 m between two snapshots.
@export_range(1.0, 60.0, 0.5) var send_rate_hz: float = 30.0

@export_group("Receiving")
## Seconds a teammate is drawn behind the sender's clock (on top of the network lag). Three send intervals at 30 Hz:
## one interval to interpolate across plus about two frames (33 ms) of delivery spread, and a lost snapshot still
## leaves two around the drawn time in most frames. Measured at 20 Hz / 100 ms: the spread used up the margin.
@export_range(0.0, 1.0, 0.005) var interpolation_delay_seconds: float = 0.1
## Seconds of snapshots kept (older ones are dropped; the newest two are always kept).
@export_range(0.2, 5.0, 0.1) var buffer_seconds: float = 1.0
## Snapshots over which the smallest (arrival - sent) is taken as the clock offset: the least-delayed one is the best
## estimate of the sender's clock, so network jitter does not shake the teammate.
@export_range(1, 200) var clock_window_snapshots: int = 40
## Per second, the share of the gap between the drawn time and its target that is closed (eases clock changes in).
@export_range(0.1, 20.0, 0.1) var clock_correction_rate: float = 2.0
## A gap between the drawn time and its target above this many seconds is jumped at once (first snapshot, a stall).
@export_range(0.05, 2.0, 0.01) var clock_snap_seconds: float = 0.25
## When a frame starves (the drawn time ran past the newest snapshot), the clock offset is moved back at once by the
## overrun plus this many seconds, and the offset window restarts from there. Just over one send interval at 30 Hz,
## so the next snapshot is normally in before the drawn time reaches it; the overrun alone would leave the drawn time
## on the newest snapshot and starve the very next frame. Then the min-over-window estimate takes over again.
@export_range(0.0, 0.5, 0.001) var starve_backoff_seconds: float = 0.035
## Metres between two consecutive snapshots that count as a teleport: the teammate jumps instead of gliding. A walk
## moves about 0.17 m and a dive under 1 m per snapshot at 30 Hz.
@export_range(0.5, 50.0, 0.1) var snap_distance: float = 4.0
## Horizontal speed (m/s) above which a player on the floor and not diving is sent as "walking".
@export_range(0.0, 2.0, 0.01) var walk_speed_threshold: float = 0.2

@export_group("Wire tables")
## Guns by wire index (index + 1 on the wire, 0 = none or unknown). The same on every machine: append only, and raise
## SessionData.protocol_version when it changes. A gun missing here is sent as 0 and logged once a second at most.
@export var gun_ids: Array[StringName] = [&"pistol", &"revolver", &"smg", &"shotgun", &"assault_rifle",
		&"marksman_rifle", &"lmg", &"grenade_launcher"]
## Substances by wire index (index + 1, 0 = not consuming). Append only, as gun_ids.
@export var consume_kinds: Array[StringName] = [&"coffee", &"cigarette"]

@export_group("Logging")
## Print teammates added and removed.
@export var log_events: bool = true
## At most one anomaly line (a malformed packet, an unknown gun) per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0

@export_group("Debug")
## Seconds every incoming snapshot is held before use, to test the smoothing under lag (probes). 0 in the game.
@export_range(0.0, 1.0, 0.005) var debug_incoming_delay_seconds: float = 0.0
