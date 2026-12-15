class_name LifeSyncData
extends Resource
## Story 053 (D4): the life stream's own numbers and words (LifeSync). The gameplay numbers (bleed out, revive hold
## and reach, stand-up rate, results grace, fade-in hold) are in ReviveData, revive.tres.
##
## Bandwidth: every kind is reliable and event-driven, so there is no send rate and no priority tiers. A LIFE is 28
## bytes (to every client, on each life change and each revive hold starting or stopping), REVIVE_HOLD 14, STATS 17
## (on going down, and again only if a bullet still in flight pays after it), EXIT 11 (on a change of the count while
## the exit is open), GO 9 (once per travel), RESULTS 16 + 15 per player (once per run). A busy minute with four
## players stays under 100 bytes per second per player.

## Host: how often per real second it counts the living players inside an open exit (story 053: 10 Hz). A walk-in by
## the host's own player recounts at once.
@export var exit_poll_hz: float = 10.0
## The status line under a downed teammate's name (PlayerNameTag.set_status). {time}: the bleed-out timer, m:ss
## rounded up (as the downed player's own timer).
@export var down_tag_text: String = "DOWN {time}"
## Story 054: the message the other screens post to NetMessages when a teammate goes down. {name}: the downed player.
@export var down_message_text: String = "{name} is down"
## The message every screen posts to NetMessages when a player is revived. {reviver}, {target}: names.
@export var revived_message_text: String = "{reviver} revived {target}"
## The name used for a player this machine does not know (left, or not in its list yet).
@export var unnamed_player_text: String = "a teammate"
## Prints stream events ("LIFESYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
