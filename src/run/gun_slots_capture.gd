extends Node
## Debug-only capture driver for story 025 (child of a capture scene that instances game.tscn). It stops the waves
## and plays a fixed script through the REAL holder so a windowed capture shows the slot row, the new-gun banner,
## a tossed gun and an ammo pickup. Not used by the game.

## What to show: &"slots", &"banner", &"toss" or &"ammo".
@export var mode: StringName = &"slots"

var _frame: int = 0
var _game: LevelRotation
var _holder: WeaponHolder


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_holder = _game.get_node("Player/Head/Camera3D/WeaponHolder") as WeaponHolder
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	var smg: GunData = load("res://assets/data/weapons/smg.tres") as GunData
	var shotgun: GunData = load("res://assets/data/weapons/shotgun.tres") as GunData
	match mode:
		&"slots":
			if _frame == 4:
				_holder.give_gun(smg, false)
		&"banner":
			if _frame == 6:
				_holder.give_gun(smg, true)
		&"toss":
			if _frame == 4:
				_holder.give_gun(smg, false)
				_holder.give_gun(shotgun, false)
				_holder.switch_to(1)
			elif _frame == 8:
				var revolver: GunData = shotgun.duplicate() as GunData
				revolver.gun_id = &"revolver"
				revolver.display_name = "Revolver"
				revolver.short_name = "REVOLVER"
				_holder.give_gun(revolver, true)
			elif _frame == 12:
				_game.get_node("Player/Head").rotation_degrees.x = -40.0
			elif _frame == 70:
				var toss: GunToss = _game.get_node("Player/Head/Camera3D/GunToss") as GunToss
				print("TOSS props=", toss.get_prop_count(), " at ", toss.get_last_body().global_position if toss.get_last_body() != null else Vector3.ZERO)
		&"ammo":
			if _frame == 4:
				_holder.give_gun(smg, false)
				_holder.give_gun(shotgun, false)
				_holder.switch_to(1)
				_holder.guns[1].spare = 10
				_holder.guns[2].spare = 4
			elif _frame == 8:
				print("AMMO added=", _holder.add_general_ammo())
