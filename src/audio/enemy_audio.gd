class_name EnemyAudio
extends Node
## Enemy event sounds (ported from Unity EnemyAudio): three 3D one-shots, each through its own small pool of
## AudioStreamPlayer3D voices on the SFX bus (so slow motion's bus effects apply). A full pool cuts its oldest voice.
## - Enemy death: at the enemy's position on every death (WaveSpawner.enemy_killed); the kill-burst impact keeps playing.
## - Swarming: at the spawn point when a group's spawn begins (WaveSpawner.group_spawning).
## - Melee hit: at a melee enemy each time its swing lands on the player (MeleeEnemy.melee_hit_landed), listened to
##   from the enemy's spawn until its death or free.
## Values come from AudioConfig's "Enemies" group. Unity's min distance (full volume) is the voice's unit_size, its max
## distance is max_distance, attenuation is logarithmic (inverse distance), and linear volume becomes
## volume_db = linear_to_db(volume). Presentation only: it never changes game state.

enum Kind { ENEMY_DEAD, SWARMING, MELEE_HIT }

## The spawner whose deaths, spawns and group spawns play the sounds. Required.
@export var spawner: WaveSpawner
## Clips, volumes, distances and voice counts. Required.
@export var config: AudioConfig

var _pools: Dictionary = {}
var _next: Dictionary = {}
var _listened: Array[MeleeEnemy] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if spawner == null or config == null:
		push_error("EnemyAudio: spawner or config is missing; it stays silent")
		return
	_build_pool(Kind.ENEMY_DEAD, &"EnemyDeadVoices", config.enemy_dead_voices,
			config.enemy_dead_min_distance, config.enemy_dead_max_distance)
	_build_pool(Kind.SWARMING, &"SwarmingVoices", config.swarming_voices,
			config.swarming_min_distance, config.swarming_max_distance)
	_build_pool(Kind.MELEE_HIT, &"MeleeHitVoices", config.melee_hit_voices,
			config.melee_hit_min_distance, config.melee_hit_max_distance)
	spawner.enemy_spawned.connect(_on_enemy_spawned)
	spawner.enemy_killed.connect(_on_enemy_killed)
	spawner.group_spawning.connect(_on_group_spawning)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		_listen(node)


## The voices of a pool (empty before _ready or when unconfigured).
func get_voices(kind: Kind) -> Array[AudioStreamPlayer3D]:
	var out: Array[AudioStreamPlayer3D] = []
	if _pools.has(kind):
		out.assign(_pools[kind])
	return out


## Plays the enemy death sound at a world position.
func play_enemy_dead(position: Vector3) -> void:
	_play(Kind.ENEMY_DEAD, config.enemy_dead_clip, config.enemy_dead_volume, position)


## Plays the group swarming sound at a world position (the spawn point).
func play_swarming(position: Vector3) -> void:
	_play(Kind.SWARMING, config.swarming_clip, config.swarming_volume, position)


## Plays the melee hit sound at a world position (the attacker).
func play_melee_hit(position: Vector3) -> void:
	_play(Kind.MELEE_HIT, config.melee_hit_clip, config.melee_hit_volume, position)


func _build_pool(kind: Kind, group_name: StringName, voices: int, min_distance: float, max_distance: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = group_name
	add_child(holder)
	var list: Array[AudioStreamPlayer3D] = []
	for i: int in maxi(voices, 1):
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		voice.bus = config.sfx_bus
		voice.unit_size = min_distance
		voice.max_distance = max_distance
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		holder.add_child(voice)
		list.append(voice)
	_pools[kind] = list
	_next[kind] = 0


func _play(kind: Kind, stream: AudioStream, volume: float, position: Vector3) -> void:
	if stream == null or not _pools.has(kind):
		return
	var list: Array[AudioStreamPlayer3D] = _pools[kind]
	var voice: AudioStreamPlayer3D = null
	for candidate: AudioStreamPlayer3D in list:
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		# Full: cut the oldest voice (the ring advances once per cut, so it is the one started longest ago).
		var index: int = int(_next[kind])
		voice = list[index]
		_next[kind] = (index + 1) % list.size()
	voice.stream = stream
	voice.volume_db = linear_to_db(maxf(volume, 0.0001))
	voice.global_position = position
	voice.play()


func _listen(node: Node) -> void:
	var melee: MeleeEnemy = node as MeleeEnemy
	if melee == null or _listened.has(melee):
		return
	melee.melee_hit_landed.connect(_on_melee_hit_landed)
	_listened.append(melee)


func _unlisten(node: Node) -> void:
	var melee: MeleeEnemy = node as MeleeEnemy
	if melee == null or not _listened.has(melee):
		return
	_listened.erase(melee)
	if melee.melee_hit_landed.is_connected(_on_melee_hit_landed):
		melee.melee_hit_landed.disconnect(_on_melee_hit_landed)


func _on_enemy_spawned(enemy: EnemyBase) -> void:
	_listen(enemy)


func _on_enemy_killed(enemy: EnemyBase) -> void:
	_unlisten(enemy)
	play_enemy_dead(enemy.global_position)


func _on_group_spawning(spawn_point: Node3D, _group_size: int) -> void:
	if is_instance_valid(spawn_point):
		play_swarming(spawn_point.global_position)


func _on_melee_hit_landed(position: Vector3) -> void:
	play_melee_hit(position)
