extends Node
## Debug-only capture driver for story 024 (child of a capture scene that instances game.tscn). It stops the
## waves, holds the heart rate and plays a fixed script of payouts/spends through the REAL earner and wallet,
## so a windowed capture shows the points counter, the pops, the heart bonus indicator, the hint and the run
## end screen. Not used by the game.

## What to show: &"hud", &"pops", &"spend", &"hint" or &"end".
@export var mode: StringName = &"hud"
## Heart rate (bpm) held every physics frame (0 = leave it alone).
@export var hold_rate: float = 0.0

var _frame: int = 0
var _game: LevelRotation
var _earner: PointsEarner


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_earner = _game.get_node("PointsEarner") as PointsEarner
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if hold_rate > 0.0 and _game.heart != null and not _game.heart.has_ended():
		_game.heart.change_rate(hold_rate - _game.heart.get_rate())
	var wallet: PointsWallet = _game.run_state.get_wallet()
	match mode:
		&"hud":
			if _frame == 10:
				wallet.earn(1240)
		&"pops":
			# Three payouts just over the merge window apart: a white hit, an amber kill, a red boss kill.
			if _frame == 20:
				_pay(1, EnemyData.Kind.MELEE, false, 80.0)
			elif _frame == 45:
				_pay(2, EnemyData.Kind.MELEE, true, 45.0)
			elif _frame == 70:
				_pay(3, EnemyData.Kind.BOSS, true, 180.0)
		&"spend":
			if _frame == 10:
				wallet.earn(1240)
			elif _frame == 90:
				wallet.try_spend(350)
		&"hint":
			if _frame == 20:
				_pay(1, EnemyData.Kind.MELEE, false, 80.0)
		&"end":
			if _frame == 10:
				wallet.earn(2750)
			elif _frame == 690:
				var screen: RunEndScreen = _game.get_node("RunEndScreen") as RunEndScreen
				var panel: PanelContainer = screen._panel
				print("RUNEND shown=%s panel_min=%s panel_size=%s scale=%s view=%s" % [screen.is_shown(),
						panel.get_combined_minimum_size(), panel.size, panel.scale, panel.get_viewport().get_visible_rect().size])


func _pay(id: int, kind: EnemyData.Kind, killed: bool, rate: float) -> void:
	_earner.record_hit(id, kind, killed)
	_earner.close_shot(rate)
