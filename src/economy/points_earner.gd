class_name PointsEarner
extends Node
## Pays points for the player's shots. WeaponHolder emits shot_hit for every ray of a shot BEFORE shot_fired, so
## the hits are collected and the shot is paid once when shot_fired closes it: a shotgun blast pays one hit
## however many pellets land. A shot pays the kill amount of each enemy it killed, plus the hit amount once when
## it also hurt an enemy it did not kill. The payout is multiplied by the heart bonus band at that moment and
## rounded to whole points. Hits on a dead body pay nothing (the gun reports them as not damageable).
## A grenade blast (story 035) is paid the same way: its relayed hits are collected and blast_landed closes it.

## Emitted once per paying shot, after the wallet got the points. killed: the shot killed at least one enemy.
signal payout_made(amount: int, killed: bool, band: PointsData.Band, multiplier: float)

@export var data: PointsData
@export var holder: WeaponHolder
@export var heart: HeartRate
## Owner of the wallet and the points data (optional when `wallet` and `data` are set directly).
@export var run_state: RunState

## The wallet that gets the points; taken from run_state when not set.
var wallet: PointsWallet

## Enemy instance id -> EnemyData.Kind, and whether the shot killed it, for the shot being collected.
var _kinds: Dictionary[int, int] = {}
var _killed: Dictionary[int, bool] = {}


func _ready() -> void:
	if run_state != null:
		if wallet == null:
			wallet = run_state.get_wallet()
		if data == null:
			data = run_state.points_data
	if holder != null:
		holder.shot_hit.connect(_on_shot_hit)
		holder.shot_fired.connect(_on_shot_fired)
		holder.blast_landed.connect(_on_blast_landed)


## Collects one damaging ray of the shot being collected. Several rays at one enemy count as one target; a
## kill on any of them makes the target killed.
func record_hit(target_id: int, kind: EnemyData.Kind, killed: bool) -> void:
	_kinds[target_id] = kind
	_killed[target_id] = _killed.get(target_id, false) or killed


## Closes the shot being collected and pays it at this heart rate (bpm). Returns the points paid (0 when no
## enemy was hit). Public so the rule can be driven without a scene.
func close_shot(rate: float) -> int:
	var base: int = 0
	var kill_points: int = 0
	var any_kill: bool = false
	var any_hit: bool = false
	if data != null:
		for id: int in _kinds:
			if _killed[id]:
				kill_points += data.kill_points_for(_kinds[id] as EnemyData.Kind)
				any_kill = true
			else:
				any_hit = true
		base += roundi(RunUpgrades.apply_to(self, &"points.kill", float(kill_points)))
		if any_hit:
			base += data.hit_points
	_kinds.clear()
	_killed.clear()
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
	record_hit(enemy.get_instance_id(), enemy.data.kind, killed)


func _on_shot_fired(_gun: GunData) -> void:
	close_shot(heart.get_rate() if heart != null else 80.0)


func _on_blast_landed(_gun: GunData, _position: Vector3) -> void:
	close_shot(heart.get_rate() if heart != null else 80.0)
