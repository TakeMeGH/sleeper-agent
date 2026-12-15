class_name PropSyncData
extends Resource
## Tuning of the prop stream (story 050, D1: the host decides). The host simulates every pushable prop (tables,
## railings, bins) and sends the ones that move at send_rate_hz; a client draws its copies interpolation_delay_seconds
## behind the host's clock. Loaded from res://assets/data/net/prop_sync.tres by PropSync (a child of PlayerRoster, made
## only online).
##
## Snapshot format (PropSync, version 1): a 9-byte header (magic, version, kind, host physics stamp, visit) and, for
## STATE and REST, a count and 37-byte records (id, flags, drawn position as 3 x f32, drawn rotation as a quaternion of
## 4 x s16, the Pose child's offset as 3 x s16 of pose_offset_quantum metres and its rotation as 4 x s16).
## Only props that moved since their last send are sent (moved = position_epsilon or rotation_epsilon_degrees); a prop
## that comes to rest sends its final pose once, reliably; a prop at rest sends nothing.
##
## Budget (estimate, story 055 measures it): 10 + 37 x n bytes per state packet plus ~40 bytes of UDP/ENet headers, only
## while something moves. One table pushed by an enemy at 30 Hz: 47 B x 30 = 1.4 KB/s payload, about 2.6 KB/s on the
## wire, per client. A grenade throwing eight railings: 306 B x 30 = 9.2 KB/s payload (about 10.4 KB/s on the wire) for
## the two or three seconds they tumble. Everything at rest: 0 B/s.
## Priority tiers: (1) reliable: the final pose of a prop that came to rest, riders dropped, the late client's catch-up,
## LEVEL_READY; (2) the unreliable, ordered state stream (a late state is worthless; the next one replaces it).

@export_group("Sending")
## State packets per second while a prop moves, rounded to a whole number of physics ticks (30 Hz = every 2nd tick at
## 60). Faster than the enemies' 20 Hz: a tumbling prop spins up to 720 deg/s (PushablePropData.blast_spin_cap), 24 deg
## between two states at 30 Hz, which a slerp follows; a railing falling off the balcony (~18 m/s at the bottom) moves
## 0.6 m between two states.
@export_range(1.0, 60.0, 0.5) var send_rate_hz: float = 30.0
## Metres the drawn pose (or the Pose child's offset) must move since the prop's last sent state to count as moved.
@export_range(0.0, 0.1, 0.0005) var position_epsilon: float = 0.002
## Degrees the drawn pose (or the Pose child) must turn since the prop's last sent state to count as moved.
@export_range(0.0, 5.0, 0.05) var rotation_epsilon_degrees: float = 0.25
## Records per packet (37 B each; 28 keeps a packet at 1046 B, below a 1200 B path MTU).
@export_range(1, 30) var max_records_per_packet: int = 28
## Metres per step of the Pose child's offset under the prop on the wire (s16: 0.5 mm reaches +-16.4 m, far beyond any
## prop's size). The drawn position itself is sent as f32.
@export_range(0.0001, 0.01, 0.0001) var pose_offset_quantum: float = 0.0005

@export_group("Receiving")
## Seconds copies are drawn behind the host's clock (on top of the network lag). Keep it equal to
## EnemySyncData.interpolation_delay_seconds, so an enemy pushing a table is drawn against it: three send intervals at
## 20 Hz (the enemies' rate), so a lost state still leaves one around the drawn time.
@export_range(0.0, 1.0, 0.005) var interpolation_delay_seconds: float = 0.15
## Seconds of states kept per copy (older ones are dropped; the newest two are always kept).
@export_range(0.2, 5.0, 0.1) var buffer_seconds: float = 2.0
## Packets over which the smallest (arrival - sent) is taken as the clock offset (the least-delayed packet is the best
## estimate of the host's clock, so network jitter does not shake the copies).
@export_range(1, 400) var clock_window_packets: int = 60
## Per second, the share of the gap between the drawn time and its target that is closed (eases clock changes in).
@export_range(0.1, 20.0, 0.1) var clock_correction_rate: float = 2.0
## A drawn time further than this from its target jumps instead of easing (a stall, a hitch).
@export_range(0.05, 2.0, 0.01) var clock_snap_seconds: float = 0.25
## Metres between two states above which a copy jumps instead of gliding (the host's out-of-level guard putting a prop
## back). A railing falling 16.8 m off the balcony moves about 0.6 m a state, well under it.
@export_range(0.5, 20.0, 0.1) var snap_distance: float = 4.0
## A state arriving more than this many send intervals after the copy's previous one starts a new movement: the copy
## lay still until one interval before it (a hold is inserted) instead of gliding across the whole gap. 1.5 tolerates a
## state half an interval late (network jitter) without inserting a hold; a prop at rest sends nothing, so any longer
## gap is a rest.
@export_range(1.0, 10.0, 0.1) var rest_gap_intervals: float = 1.5

@export_group("Visits")
## Client: seconds between two sends of LEVEL_READY for the loaded visit, until the host acknowledges it (the host
## answers it with the catch-up: every prop not at its level-start pose, and the riders already dropped).
@export_range(0.1, 5.0, 0.1) var level_ready_resend_seconds: float = 0.5
## Client: seconds after its level is ready after which an unacknowledged LEVEL_READY is no longer resent.
@export_range(1.0, 600.0, 1.0) var level_ready_resend_max_seconds: float = 60.0

@export_group("Diagnostics")
## Print level, catch-up and rest lines (PROPSYNC ...). Off in the game; probes turn it on. Anomalies always print.
@export var log_events: bool = false
## Anomaly lines (malformed packets, unknown ids) are printed at most once per this many seconds; the rest are counted.
@export_range(0.1, 10.0, 0.1) var anomaly_log_interval_seconds: float = 1.0
