@tool
class_name GunSlot
extends HudFrame
## One gun slot cell of the status bar: a frame with the slot's number, gun name and grade pips. The Hud spawns one
## per weapon slot into its gun box and sets the text, colour and fill; the look is edited in gun_slot.tscn.

## Text the editor shows before the game sets one.
@export var preview_text: String = "1 PISTOL":
	set(value):
		preview_text = value
		if is_node_ready():
			label.text = value

@onready var label: Label = %Label


func _ready() -> void:
	label.text = preview_text
