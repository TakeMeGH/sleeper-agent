class_name VendingMachine
extends Node3D
## Vending machine: a lit front with a low hum and two buttons (coffee, cigarette), each a VendingButton with
## its own price. A buy presses the button, clunks, and drops the item into the tray where it stays a moment.

@export var machine_data: VendingMachineData
@export var coffee_button: VendingButton
@export var cigarette_button: VendingButton
## Visual of each item resting in the tray; hidden until a buy drops it.
@export var coffee_item_mesh: Node3D
@export var cigarette_item_mesh: Node3D
@export var beacon_anchor: StationBeacon

var _clock: RealClock = RealClock.new()
var _drops: Array[Dictionary] = []
var _presses: Array[Dictionary] = []


## Story 037: on normal time; a slow-motion zone never re-pitches its sounds.
func _init() -> void:
	add_to_group(TimeZones.EXEMPT_GROUP)


func _ready() -> void:
	if machine_data == null:
		return
	coffee_button.item_data = machine_data.coffee_item
	coffee_button.data = machine_data.coffee_item
	cigarette_button.item_data = machine_data.cigarette_item
	cigarette_button.data = machine_data.cigarette_item
	coffee_button.bought.connect(_on_button_bought.bind(coffee_item_mesh))
	cigarette_button.bought.connect(_on_button_bought.bind(cigarette_item_mesh))
	# Story 052: a teammate's buy presses the button and drops the item here too (online only).
	coffee_button.bought_by_teammate.connect(_on_teammate_bought.bind(coffee_item_mesh))
	cigarette_button.bought_by_teammate.connect(_on_teammate_bought.bind(cigarette_item_mesh))
	for mesh: Node3D in [coffee_item_mesh, cigarette_item_mesh]:
		mesh.visible = false
	beacon_anchor.setup(machine_data.beacon)
	set_process(false)


func _process(delta: float) -> void:
	var step: float = _clock.step(delta)
	var d: VendingMachineData = machine_data
	for i: int in range(_drops.size() - 1, -1, -1):
		var drop: Dictionary = _drops[i]
		var age: float = (drop[&"age"] as float) + step
		drop[&"age"] = age
		var mesh: Node3D = drop[&"mesh"] as Node3D
		var rest: Vector3 = drop[&"rest"] as Vector3
		var t: float = clampf(age / maxf(d.drop_seconds, 0.001), 0.0, 1.0)
		mesh.position = rest + Vector3(0.0, d.drop_height * (1.0 - t * t), 0.0)
		if age >= d.drop_seconds + d.drop_hold_seconds:
			mesh.visible = false
			_drops.remove_at(i)
	for i: int in range(_presses.size() - 1, -1, -1):
		var press: Dictionary = _presses[i]
		var age: float = (press[&"age"] as float) + step
		press[&"age"] = age
		var button: Node3D = press[&"node"] as Node3D
		var rest_z: float = press[&"rest_z"] as float
		var sink: float = sin(clampf(age / maxf(d.press_seconds, 0.001), 0.0, 1.0) * PI)
		button.position.z = rest_z + d.press_depth * sink
		if age >= d.press_seconds:
			button.position.z = rest_z
			_presses.remove_at(i)
	if _drops.is_empty() and _presses.is_empty():
		set_process(false)


## The two buttons: coffee first.
func get_buttons() -> Array[VendingButton]:
	return [coffee_button, cigarette_button]


## True while an item is dropping or resting visibly in the tray (probes and captures).
func is_item_showing() -> bool:
	return coffee_item_mesh.visible or cigarette_item_mesh.visible


func _on_teammate_bought(station: BuyStation, _peer_id: int, mesh: Node3D) -> void:
	_on_button_bought(station, mesh)


func _on_button_bought(_station: BuyStation, mesh: Node3D) -> void:
	var button: Node3D = coffee_button if mesh == coffee_item_mesh else cigarette_button
	for existing: Dictionary in _drops:
		if existing[&"mesh"] == mesh:
			_drops.erase(existing)
			break
	if not mesh.has_meta(&"rest"):
		mesh.set_meta(&"rest", mesh.position)
	mesh.visible = true
	_drops.append({&"mesh": mesh, &"age": 0.0, &"rest": mesh.get_meta(&"rest")})
	_presses.append({&"node": button, &"age": 0.0, &"rest_z": button.position.z})
	set_process(true)
