class_name EnemySyncData
extends Resource
## Tuning of the enemy stream (story 048, D1: the host decides). The host runs every enemy and sends their drawn state
## to each client at send_rate_hz; a client draws its puppets interpolation_delay_seconds behind the host's clock.
## Loaded from res://assets/data/net/enemy_sync.tres by EnemySync (a child of the WaveSpawner, made only online).
##
## Snapshot format (EnemySync, version 1): a 7-byte header (magic, version, kind, host physics stamp) and, for the
## state, a count and 22-byte records (id, position, yaw, walk speed, flags, attack / muzzle / hit counters, target).
## Only enemies whose record changed are sent (plus change_repeat_sends repeats and a keepalive_seconds keep-alive).
##
## Budget (estimate, story 055 measures it): 8 + 22 x n bytes per packet plus ~40 bytes of UDP/ENet headers. Ten
## moving enemies at 20 Hz: 228 B x 20 = 4.6 KB/s payload, about 5.4 KB/s on the wire, per client. A full canteen
## wave (24 alive, all moving) about 11.4 KB/s. Enemies at rest cost only their keep-alive (22 B a second each).
## Priority tiers: (1) reliable events: spawn, death, despawn, armour break, doors, wave counter, exit, travel;
## (2) the unreliable, ordered state stream (a late state is worthless; the next one replaces it).

@export_group("Sending")
## State packets per second, rounded to a whole number of physics ticks (20 Hz = every 3rd tick at 60). A running
## enemy (about 5 m/s) moves 0.25 m between two states; the client interpolates between them.
@export_range(1.0, 60.0, 0.5) var send_rate_hz: float = 20.0
## Metres an enemy must move since its last sent state before it is sent again (below this it is at rest).
@export_range(0.0, 1.0, 0.001) var position_epsilon: float = 0.005
## Degrees an enemy must turn since its last sent state before it is sent again.
@export_range(0.0, 10.0, 0.05) var yaw_epsilon_degrees: float = 0.5
## Seconds after which an enemy at rest is sent anyway, so a lost last state is repaired.
@export_range(0.1, 10.0, 0.1) var keepalive_seconds: float = 1.0
## Extra sends of an enemy after a change, so one lost packet does not leave it wrong until the keep-alive.
@export_range(0, 5) var change_repeat_sends: int = 1
## Records per state packet (22 B each; 48 keeps a packet under 1100 B, below a 1200 B path MTU).
@export_range(1, 60) var max_records_per_packet: int = 48

@export_group("Receiving")
## Seconds puppets are drawn behind the host's clock (on top of the network lag). Three send intervals at 20 Hz: one to
## interpolate across, and a lost state still leaves one around the drawn time. The player stream measured that 20 Hz
## at 100 ms ran out of margin (PlayerSyncData), so 150 ms here. Hits are decided on the host, so this delay is only
## how late a client sees an enemy, not how late it can be hit.
@export_range(0.0, 1.0, 0.005) var interpolation_delay_seconds: float = 0.15
## Seconds of states kept per puppet (older ones are dropped; the newest two are always kept).
@export_range(0.2, 5.0, 0.1) var buffer_seconds: float = 2.0
## Packets over which the smallest (arrival - sent) is taken as the clock offset (the least-delayed packet is the best
## estimate of the host's clock, so network jitter does not shake the puppets).
@export_range(1, 400) var clock_window_packets: int = 60
## Per second, the share of the gap between the drawn time and its target that is closed (eases clock changes in).
@export_range(0.1, 20.0, 0.1) var clock_correction_rate: float = 2.0
## A drawn time further than this from its target jumps instead of easing (a stall, a hitch).
@export_range(0.05, 2.0, 0.01) var clock_snap_seconds: float = 0.25
## Metres between two states above which a puppet jumps instead of gliding (a fall rescue, a teleport).
@export_range(0.5, 20.0, 0.1) var snap_distance: float = 4.0

@export_group("Visits")
## Client: seconds between two sends of LEVEL_READY for the loaded visit, until the host acknowledges it (a
## LEVEL_READY that could not be sent at level-ready is so never lost).
@export_range(0.1, 5.0, 0.1) var level_ready_resend_seconds: float = 0.5
## Client: seconds after its level is ready after which an unacknowledged LEVEL_READY is no longer resent.
@export_range(1.0, 600.0, 1.0) var level_ready_resend_max_seconds: float = 60.0
## Host: seconds a new visit's first wave waits for every client's LEVEL_READY. Then the wave starts anyway, the late
## peers are logged, and a late peer that reports afterwards gets a catch-up (every live enemy, the open doors, the wave
## and the exit). 20 s covers a slow disk; a peer that never loads is dropped by the Session's own timeout.
@export_range(1.0, 120.0, 0.5) var first_wave_hold_timeout_seconds: float = 20.0

@export_group("Diagnostics")
## Print spawn, travel and session lines (ENEMYSYNC ...). Off in the game; probes turn it on. Anomalies always print.
@export var log_events: bool = false
## Anomaly lines (malformed packets, unknown ids) are printed at most once per this many seconds; the rest are counted.
@export_range(0.1, 10.0, 0.1) var anomaly_log_interval_seconds: float = 1.0
