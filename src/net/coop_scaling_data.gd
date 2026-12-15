class_name CoopScalingData
extends Resource
## Co-op tuning (story 048 part B): how waves grow with the player count (epic decision D9) and how the host's enemies
## choose which player to go after. Loaded from res://assets/data/net/coop_scaling.tres by the WaveSpawner (wave sizes,
## boss health) and by EnemyBase (targeting). Every factor is 1 + per-player value x (players - 1), so one player (solo,
## or a host whose teammates left) gives exactly 1 and today's numbers.

@export_group("Waves (D9)")
## Extra share of each enemy kind's wave count per player beyond the first (D9: 0.5). Applied per kind at each wave
## start to that kind's count from the wave table, then rounded half up: count x (1 + this x (players - 1)), so
## 6 melee at 2 players are 9, 7 are 11 (10.5 rounds up). A boss wave's boss stays one (its health scales instead);
## its escort scales like any other kind. Applied after the table's per-kind max_count.
@export_range(0.0, 2.0, 0.05) var enemies_per_extra_player: float = 0.5
## Extra share of the boss's health per player beyond the first (D9: 1.0, boss health x the player count). Multiplies
## the boss's wave health scaling: health x (1 + this x (players - 1)).
@export_range(0.0, 4.0, 0.05) var boss_health_per_player: float = 1.0

@export_group("Targeting")
## Seconds between an enemy's checks for the nearest reachable player. Each enemy starts at its own phase within the
## interval, so the checks spread over frames. One shared value: the rule is about choosing between players, the same
## for every kind.
@export_range(0.1, 10.0, 0.05) var target_recheck_seconds: float = 2.0
## Seconds: a target that leaves or becomes untargetable (D4) is dropped at once (the enemy holds still, a swing aimed
## at them misses), and a new one is chosen after a delay between these two, at the enemy's own phase, so a whole wave
## that loses one player spreads its path queries over many frames instead of one.
@export_range(0.0, 2.0, 0.01) var lost_target_repick_min_seconds: float = 0.05
## See lost_target_repick_min_seconds (the longest delay; at 60 Hz, 0.05-0.3 s spreads a wave over 15 frames).
@export_range(0.0, 2.0, 0.01) var lost_target_repick_max_seconds: float = 0.3
## Seconds between tries while no player can be targeted at all (every player down or gone).
@export_range(0.05, 5.0, 0.05) var no_target_retry_seconds: float = 0.25
## Metres above a target's floor position that enemies aim at and check their line of fire to (the player's chest).
## A client's puppets aim there too. Here because it belongs to the target, not to an enemy kind.
@export_range(0.0, 3.0, 0.05) var target_chest_height: float = 1.0
## Metres: a player counts as reachable when the navigation path from the enemy towards the player's floor position
## ends this close to it. Above a dive's 1.3 m peak, so a diving player stays reachable; a player on a floor or in an
## area the mesh does not join is not. When no player is reachable the nearest in a straight line is chosen.
@export_range(0.1, 10.0, 0.05) var target_reach_tolerance: float = 1.5
## Metres of path an enemy's current target is favoured by at a check, so two players at about the same distance do
## not make it turn back and forth. 0 always takes the strictly nearest.
@export_range(0.0, 10.0, 0.1) var target_switch_margin: float = 1.0


## Multiplier of each kind's enemy count for [param players] players (1 for one player).
func enemy_count_factor(players: int) -> float:
	return 1.0 + enemies_per_extra_player * float(maxi(players - 1, 0))


## One kind's wave count [param count] for [param players] players, rounded half up (see enemies_per_extra_player).
func scale_enemy_count(count: int, players: int) -> int:
	if players <= 1:
		return count
	return floori(float(count) * enemy_count_factor(players) + 0.5)


## Multiplier of the boss's health for [param players] players (D9: the player count; 1 for one player).
func boss_health_factor(players: int) -> float:
	return 1.0 + boss_health_per_player * float(maxi(players - 1, 0))
