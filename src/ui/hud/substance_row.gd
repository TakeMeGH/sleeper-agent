@tool
class_name SubstanceRow
extends HBoxContainer
## One substance line of the status bar: its name on the left, "count/max" in glyphs on the right. The Hud spawns
## one per SubstanceInventory.KINDS into its substance box; the look is edited in substance_row.tscn.

## Name shown on the left (the Hud sets the substance's display name).
@export var display_name: String = "Coffee":
	set(value):
		display_name = value
		if is_node_ready():
			name_label.text = value
## Count the editor shows before the game sets one.
@export var preview_count: String = "3/5":
	set(value):
		preview_count = value
		if is_node_ready():
			count_row.preview_text = value

@onready var name_label: Label = %NameLabel
@onready var count_row: GlyphRow = %CountRow


func _ready() -> void:
	name_label.text = display_name
	count_row.preview_text = preview_count
