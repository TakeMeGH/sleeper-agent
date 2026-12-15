class_name PickupSyncData
extends Resource
## Story 051 part B: every number of the pickup stream (PickupSync). Sized for 2-4 players at up to 150 ms of latency
## (the studio's target; the project names no figure of its own).
##
## Bandwidth: every kind is reliable and event-driven, never periodic. A drop costs each client one SPAWN (31 bytes)
## and one REMOVE (19 bytes); a teammate's take adds a GIVE and an ANSWER (14 bytes each) between the host and the
## taker; a CARRY (10 bytes) goes to the host when a player's guns change. A heavy wave (about two drops a second) is
## under 100 bytes a second per client before transport overhead, so there are no priority tiers.

## The DropData a client's copies are drawn with and a taker's machine adds with (dose_amount, the pickup sounds, the
## Max Ammo banner and sting). Every enemy drops with this one today (EnemyBase.drop_data).
@export var drop_data: DropData
## The pickup kinds a packet can name: index + 1 (0 = none). Every machine runs the same build, so the same list; every
## kind DropRoller can roll must be in it (a kind outside it stays the host's alone, logged once).
@export var pickup_kinds: Array[StringName] = [&"ammo", &"smg", &"shotgun", &"coffee", &"cigarette", &"max_ammo"]
## Host: a pickup offered to a teammate (GIVE) that has no answer after this (real s) is let go and may be offered
## again. A round trip is 0.3 s at twice the latency target; the rest covers a hitch on the taker's machine. Kept well
## above the round trip, since a late TAKEN after the pickup was let go is a second grant (logged as late_answers).
@export var offer_timeout_seconds: float = 2.0
## Host: a teammate who answered FULL (nothing fit, today's solo rule) or did not answer is not offered the same pickup
## again for this long (real s), so one standing on it costs a GIVE this often, not every frame. They may have used a
## dose or picked up a gun meanwhile, so it is short. Others can take it at once.
@export var decline_retry_seconds: float = 0.5
## Client: a copy also expires on this machine's clock this long (s, the pickup's own time) after its lifetime, should
## the host's REMOVE never come (it is reliable, so only a dropped connection loses it).
@export var copy_expiry_grace_seconds: float = 0.5
## Client: SPAWN and REMOVE are drawn this far (s) behind this machine's view of the host clock, the same delay as the
## enemies (true: EnemySyncData.interpolation_delay_seconds), so a drop appears as its enemy's puppet falls.
@export var use_enemy_draw_delay: bool = true
## Client: the draw delay (s) when use_enemy_draw_delay is off or EnemySyncData cannot be loaded. 0.1 s is two enemy
## send intervals at 20 Hz.
@export var draw_delay_seconds: float = 0.1
## Client: how many recent packets the host-clock estimate keeps (the smallest arrival offset among them wins).
@export var clock_window_packets: int = 32
## A teammate's ammo or dose take plays the pickup sound at the pickup in 3D on every other machine (true), so nobody
## thinks they took it themselves; false plays today's flat sound. The taker always hears today's flat sound, and a Max
## Ammo take plays its sting flat on every machine (D5).
@export var teammate_take_sound_positional: bool = true
## AudioStreamPlayer3D unit_size of a teammate's take sound (m at which it is at full volume).
@export var teammate_take_unit_size: float = 4.0
## AudioStreamPlayer3D max_distance of a teammate's take sound (m; silent beyond).
@export var teammate_take_max_distance: float = 30.0
## Probe getters keep at most this many takes, removals and Max Ammo fills (the oldest go first).
@export var history_limit: int = 256
## Prints stream events ("PICKUPSYNC ...").
@export var log_events: bool = false
## Anomaly lines are rate-limited to one per this many seconds; the rest are counted.
@export var anomaly_log_interval_seconds: float = 1.0
## Probe only: seconds added to every incoming packet of this stream (0 = none).
@export var debug_incoming_delay_seconds: float = 0.0
