class_name PlayerStateSyncData
extends Resource
## Story 051: every number of the teammate state stream (PlayerStateSync). Sized for 2-4 players at up to 150 ms of
## latency (the studio's target; the project names no figure of its own).
##
## Budget: one STATE is 29 bytes (10 header + 19 payload with two substances) before ENet/UDP overhead. At 10 Hz a
## client sends 290 B/s to the host and receives 290 B/s per teammate (870 B/s with four players); the host sends its
## own state plus the forwards, 870 B/s per client at four players. One priority tier: this is display data for the
## teammate panel (story 054), far below the 30 Hz movement stream (PlayerSnapshot), and every STATE carries the whole
## state, so a lost one is repaired by the next. Events that must not wait for that (a zone change, a danger countdown
## starting or stopping, a failure) are sent reliable at once; a failure also sends FAILED to the host.

## STATE sends per second, unreliable. 10 Hz keeps a teammate's number on the panel within 0.1 s plus the latency of
## the truth (the heart falls 3 bpm/s, so about 0.3 bpm stale), at a third of the snapshot stream's packet rate.
## Rounded to whole physics ticks (6 at 60 ticks), as the snapshot stream.
@export_range(1.0, 30.0, 0.5) var send_rate_hz: float = 10.0
## A STATE is also sent reliable when the heart's zone changes (the panel's colour must not stay wrong for a lost
## packet's worth of time, and a teammate in danger must be seen).
@export var reliable_on_zone_change: bool = true
## A STATE is also sent reliable when a danger countdown starts or stops (the "how close to the edge" the story asks
## teammates to see).
@export var reliable_on_danger_change: bool = true
## Reliable STATEs triggered by a zone or danger change closer together than this (real s) are merged into one sent
## when the interval is up: a heart hovering on a zone edge while a coffee ramps would otherwise flood the reliable
## channel. A failure is never delayed. 0.25 s is under two round trips at the 150 ms target.
@export var min_reliable_interval_seconds: float = 0.25
## The substance counts a STATE carries, in this order (wire index). Every machine runs the same build, so the same
## list; append only. The kinds are SubstanceInventory's (coffee, cigarette).
@export var substance_kinds: Array[StringName] = [&"coffee", &"cigarette"]
## A STATE whose sequence is not newer than the last one taken from that player is dropped (an unreliable packet that
## arrived after a newer one). After this long (real s) with nothing taken from that player, any sequence is taken
## again, so a sender whose stream restarted is not ignored for the 16-bit wrap. 2 s is 20 sends at 10 Hz.
@export var sequence_reset_seconds: float = 2.0
## Online, until story 053's down state exists: a player whose heart failed has their input locked where they fell
## (as the solo death collapse does), so they cannot keep playing on a stopped heart. Off: they can still move and
## shoot (the heart stays stopped either way).
@export var lock_input_on_failure: bool = true
## Online, with the input locked: the mouse is released too, since a locked player cannot press Esc to free it (the
## controller ignores input while locked) and the game has no in-run menu yet.
@export var release_mouse_on_failure: bool = true
## Prints stream events ("PLAYERSTATE ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
