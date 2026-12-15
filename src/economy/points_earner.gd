class_name PointsEarner
extends Node
## Pays points for the player's shots. Story 042: bullets fly, so the hits of a trigger pull arrive AFTER shot_fired,
## at impact. They are collected per shot id (WeaponHolder.get_hit_shot_id) and each shot is paid once when
## WeaponHolder.shot_landed closes it (every bullet of that pull has ended): a shotgun blast pays one hit however many
## pellets land, and overlapping shots (an SMG at full rate) are paid apart. A shot pays the kill amount of each enemy
## it killed, plus the hit amount once when it also hurt an enemy it did not kill. The payout is multiplied by the
## heart bonus band at the moment the shot closes and rounded to whole points. Hits on a dead body pay nothing (the
## bullet reports them as not damageable). A grenade blast (story 035) is paid the same way: its relayed hits share the
## blast's shot id and blast_landed closes it.

## Emitted once per paying shot, after the wallet got the points. killed: the shot killed at least one enemy.
signal payout_made(amount: int, killed: bool, band: PointsData.Band, multiplier: float)

@export var data: PointsData
@export var holder: WeaponHolder
@export var heart: HeartRate
## Owner of the wallet and the points data (optional when `wallet` and `data` are set directly).
@export var run_state: RunState

## The wallet that gets the points; taken from run_state when not set.
var wallet: PointsWallet

## Shot id -> {enemy instance id -> EnemyData.Kind}, and shot id -> {enemy instance id -> killed by that shot}, for
## every shot still being collected.
var _kinds: Dictionary[int, Dictionary] = {}
var _killed: Dictionary[int, Dictionary] = {}


func _ready() -> void:
	if run_state != null:
		if wallet == null:
			wallet = run_state.get_wallet()
		if data == null:
			data = run_state.points_data
	if holder != null:
		holder.shot_hit.connect(_on_shot_hit)
		holder.shot_landed.connect(_on_shot_landed)
		holder.blast_landed.connect(_on_blast_landed)


## Collects one damaging hit of the shot shot_id (0 for a caller without shot ids). Several hits at one enemy count as
## one target; a kill on any of them makes the target killed.
func record_hit(target_id: int, kind: EnemyData.Kind, killed: bool, shot_id: int = 0) -> void:
	if not _kinds.has(shot_id):
		_kinds[shot_id] = {}
		_killed[shot_id] = {}
	_kinds[shot_id][target_id] = kind
	_killed[shot_id][target_id] = bool(_killed[shot_id].get(target_id, false)) or killed


## Closes the shot shot_id and pays it at this heart rate (bpm). Returns the points paid (0 when no enemy was hit, or
## the run has ended). Public so the rule can be driven without a scene.
func close_shot(rate: float, shot_id: int = 0) -> int:
	var kinds: Dictionary = _kinds.get(shot_id, {})
	var killed: Dictionary = _killed.get(shot_id, {})
	_kinds.erase(shot_id)
	_killed.erase(shot_id)
	var base: int = 0
	var kill_points: int = 0
	var any_kill: bool = false
	var any_hit: bool = false
	if data != null:
		for id: int in kinds:
			if killed[id]:
				kill_points += data.kill_points_for(kinds[id] as EnemyData.Kind)
				any_kill = true
			else:
				any_hit = true
		base += roundi(RunUpgrades.apply_to(self, &"points.kill", float(kill_points)))
		if any_hit:
			base += data.hit_points
	if base <= 0 or wallet == null:
		return 0
	if run_state != null and run_state.has_ended():
		return 0
	var band: PointsData.Band = data.band_for(rate)
	var amount: int = data.payout_for(base, rate)
	wallet.earn(amount)
	payout_made.emit(amount, any_kill, band, data.multiplier_for_band(band))
	return amount


func _on_shot_hit(_position: Vector3, _normal: Vector3, collider: Object, damageable: bool,
		killed: bool, _direction: Vector3) -> void:
	if not damageable:
		return
	var enemy: EnemyBase = collider as EnemyBase
	if enemy == null:
		var node: Node = collider as Node
		if node != null:
			enemy = node.get_parent() as EnemyBase
	if enemy == null or enemy.data == null:
		return
	record_hit(enemy.get_instance_id(), enemy.data.kind, killed, holder.get_hit_shot_id())


func _on_shot_landed(_gun: GunData, shot_id: int) -> void:
	close_shot(heart.get_rate() if heart != null else 80.0, shot_id)


func _on_blast_landed(_gun: GunData, _position: Vector3) -> void:
	close_shot(heart.get_rate() if heart != null else 80.0, holder.get_hit_shot_id())
