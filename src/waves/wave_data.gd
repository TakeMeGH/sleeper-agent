class_name WaveData
extends Resource
## Wave table and timings (Unity waves_arena.json). Pure queries: no node access.

@export var delay_between_waves: float = 5.0
## Seconds between spawn groups.
@export var spawn_interval: float = 0.75
@export var group_size: int = 3
## Seconds between enemies inside one group.
@export var group_spawn_interval: float = 0.4
@export var entries: Array[WaveEnemyEntry] = []
## Boss scaling; boss.enemy is the boss type. base_count and the count fields are unused.
@export var boss: WaveEnemyEntry
## A boss wave happens every this many waves (4, 8, ...).
@export var boss_interval: int = 4
@export var escort_enemies: Array[EnemyData] = []
@export var escort_counts: PackedInt32Array = PackedInt32Array()
## Story 064: the fastest any enemy in this table moves, in m/s (the boss and escorts included): get_scaling caps
## the speed multiplier so move_speed x multiplier never exceeds it. Keep it below the player's normal run speed
## (PlayerController.move_speed, 5.0 m/s), so no enemy outruns the player at any wave.
@export var max_enemy_speed: float = 4.8
## Story 064: the most enemies alive at once. At the cap the spawner holds the wave's next spawn (and the door
## opening of its next group) until one dies; the wave still counts every enemy.
@export_range(1, 64, 1, "or_greater") var max_alive: int = 22
## Story 065, levels with areas: open spawn points nearer to the player than this walking distance (metres along the
## navigation path) are skipped, so enemies do not appear beside the player. When every reachable open point is nearer,
## the farthest reachable one is used.
@export var spawn_min_distance: float = 8.0
## Story 065, levels with areas: groups take turns through this many of the nearest points left after the skip (a
## wave's first group the nearest, the second the next one, ... wrapping round within this many).
@export_range(1, 16, 1, "or_greater") var spawn_nearest_count: int = 3
## Story 065, levels with areas: a spawn point whose navigation path from the player ends further than this (metres)
## from the point's place on the navigation mesh has no path to the player: it is never chosen while any point has a
## path (with none, the points are taken in tree order).
@export var spawn_reach_tolerance: float = 0.5
## Every enemy's health (the boss and escorts included) is multiplied by this, on top of its per-wave scaling: 1 keeps
## each EnemyData.health as it is. Read at each spawn, so enemies already alive keep theirs. The debug panel's Balance
## page tunes it.
@export_range(0.01, 100.0, 0.01, "or_greater") var health_multiplier: float = 1.0


## True when this wave is a boss wave.
func is_boss_wave(wave: int) -> bool:
	return boss != null and boss_interval > 0 and wave > 0 and wave % boss_interval == 0


## Returns {enemy id (StringName): count}. A boss wave is the boss plus its escort only.
func get_wave_mix(wave: int) -> Dictionary:
	var mix: Dictionary = {}
	if is_boss_wave(wave):
		mix[boss.enemy.id] = 1
		for i: int in mini(escort_enemies.size(), escort_counts.size()):
			var id: StringName = escort_enemies[i].id
			mix[id] = int(mix.get(id, 0)) + escort_counts[i]
		return mix
	for entry: WaveEnemyEntry in entries:
		var count: int = entry.get_count(wave)
		if count > 0:
			mix[entry.enemy.id] = count
	return mix


## Returns {health, speed, damage} multipliers for an enemy id at a wave: 1 + per_wave * (wave - 1), the health one
## times health_multiplier. The speed multiplier stops where the enemy's move_speed x multiplier reaches
## max_enemy_speed (story 064).
func get_scaling(wave: int, id: StringName) -> Dictionary:
	var entry: WaveEnemyEntry = _find_entry(id)
	var steps: float = float(maxi(wave - 1, 0))
	var speed: float = 1.0 + entry.speed_scale_per_wave * steps if entry != null else 1.0
	var enemy_data: EnemyData = get_enemy_data(id)
	if enemy_data != null:
		speed = minf(speed, max_enemy_speed / enemy_data.move_speed)
	if entry == null:
		return {"health": health_multiplier, "speed": speed, "damage": 1.0}
	return {
		"health": (1.0 + entry.health_scale_per_wave * steps) * health_multiplier,
		"speed": speed,
		"damage": 1.0 + entry.damage_scale_per_wave * steps,
	}


## Returns the EnemyData for an id (regular, boss or escort), or null.
func get_enemy_data(id: StringName) -> EnemyData:
	var entry: WaveEnemyEntry = _find_entry(id)
	if entry != null:
		return entry.enemy
	for e: EnemyData in escort_enemies:
		if e.id == id:
			return e
	return null


## Total enemies in a wave.
func get_wave_total(wave: int) -> int:
	var total: int = 0
	for id: StringName in get_wave_mix(wave):
		total += int(get_wave_mix(wave)[id])
	return total


func _find_entry(id: StringName) -> WaveEnemyEntry:
	if boss != null and boss.enemy != null and boss.enemy.id == id:
		return boss
	for entry: WaveEnemyEntry in entries:
		if entry.enemy != null and entry.enemy.id == id:
			return entry
	return null
