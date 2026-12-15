class_name ReviveData
extends Resource
## Story 053 (D4): every number of going down, reviving, bleeding out, returning, the shared run end and the fade-in
## after a travel, online. Read by LifeSync, which passes the revive reach to Revive as plain floats. Solo never reads
## it (story 018's death flow is unchanged there). Sized for 2-4 players at up to 150 ms of latency (the studio's
## target; the project names no figure of its own).

@export_group("Down and bleed out")
## Real seconds a downed player lies before bleeding out (D4: revived within 30 s).
@export var bleed_out_seconds: float = 30.0
## True: a downed player's bleed-out timer stops while a teammate holds the revive on them (and runs on if the hold
## is let go).
@export var pause_bleed_while_reviving: bool = true
## Client: real seconds this machine waits, once its heart failed and it went down here, for the host's LIFE about
## this player. With none by then the host did not count the failure (it came while the host was still loading a
## level this client had already loaded), so the player stands up here at stand_up_rate_bpm rather than lie there with
## the host saying PLAYING. The host answers in one round trip (150 ms at the target latency, plus a few frames on each
## side, 0.2 s each at 5 fps); 2 s is several times that, so a slow answer is not taken for none. 0 or less: never.
@export var unanswered_failure_seconds: float = 2.0

@export_group("Revive")
## Real seconds a teammate holds the action beside a downed player to revive them (D4: 3 s). The host counts them
## from the hold's start reaching it; the reviver's ring fills over the same time on their own machine.
@export var revive_hold_seconds: float = 3.0
## Horizontal metres from the reviver to the downed body within which the revive prompt shows (Revive). The same as
## the reach of a buy station (interactor.tres reach_meters 2.0).
@export var revive_radius_meters: float = 2.0
## Full width (degrees, half to each side, measured flat) of the cone in front of the reviver's view the downed body
## must be in.
@export var revive_cone_degrees: float = 90.0
## Host: metres added to the radius when it checks the distance every tick. The host sees the reviver through the
## newest snapshot: half a round trip (75 ms at 150 ms) plus a snapshot interval (33 ms at 30 Hz) late, and a reviver
## running at 5 m/s x a 1.5 heart speed multiplier covers about 0.9 m in that time; 1 m keeps a hold on the edge of
## the reach from being dropped by the lag.
@export var revive_distance_tolerance_meters: float = 1.0

@export_group("Standing up")
## The heart rate (bpm) a player gets up at: revived, returned at the next wave, and a DOWN or OUT player at a
## travel (D4: 80). A player still PLAYING at a travel keeps their rate, as in solo.
@export var stand_up_rate_bpm: float = 80.0

@export_group("Run end and travel")
## Real seconds the host waits, once every player is down or out, before it sends the results: the last downed
## player's STATS and the start of their collapse land first. The run's end is decided at that moment; nobody returns
## during the wait.
@export var results_grace_seconds: float = 0.5
## Real seconds a travel's fade-in may wait for the host's GO (every machine fades in together). The host sends GO
## once every client has loaded the level; a machine still black after this fades in anyway.
@export var fade_in_hold_max_seconds: float = 5.0
