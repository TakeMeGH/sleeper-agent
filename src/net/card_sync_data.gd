class_name CardSyncData
extends Resource
## Story 052 part C (D8): every number of the card stream (CardSync). Sized for 2-4 players at up to 150 ms of latency
## (the studio's target; the project names no figure of its own). A round costs each client one OPEN (20-32 bytes),
## one PICKED the other way (14-78 bytes), a STATUS per pick (12-28 bytes) and one CLOSE (12 bytes), all reliable:
## under 200 bytes per player per cleared wave, so there are no priority tiers and no send rate.

## Real seconds every player has to pick, counted from the round opening on the host (the beat and the deal are
## inside it). When it runs out, each machine still choosing picks a random card itself and reports it. D8: 20 s.
@export var pick_timeout_seconds: float = 20.0
## Host: after its timer, how long (real s) it still waits for a healthy player's timer pick to be reported. A
## client's timer starts half a round trip after the host's (75 ms at 150 ms) and its report takes the other half:
## 0.15 s; the rest covers a hitch on either machine. A failed player (PlayerStateSync.get_failure) gets none of it:
## they are never waited on past the timer.
@export var timer_report_grace_seconds: float = 1.0
## Client: the seconds an OPEN gives are clamped to this, so a forged or broken packet cannot keep cards up for ever.
@export var max_pick_seconds: float = 60.0
## Input actions released on every press while this machine's cards are up online (there is no pause to stop them).
## These are the ones whose systems poll Input and do not read PlayerController.input_locked: Shift and the two
## consume holds. Move, look, dive, fire, the weapon keys and buy are held by the input lock. An action missing from
## the input map is skipped with a warning.
@export var blocked_actions: Array[StringName] = [&"shift_ability", &"dose_cigarette", &"dose_coffee"]
## Name shown in the Waiting line for a player whose name this machine does not know (RemotePlayer and the Session
## give every other one).
@export var unnamed_player_text: String = "a teammate"
## Prints stream events ("CARDSYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
