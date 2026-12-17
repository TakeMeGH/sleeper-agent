class_name DebugValueEntry
extends Resource
## Story 070: one tunable number on the debug panel, added with no code. Put it in DebugPanelData.entries
## (assets/data/debug/debug_panel.tres) and the panel shows it on its page as a slider row with a number field, the
## value in the resource's file as its default, and a Reset button. The panel writes resource.set(property, value) on
## the loaded resource, which every user of that file shares; nothing is ever written to the file.

## Page (tab) the row goes on. DebugPanelData.page_order places the page; a page not listed there goes at the end.
@export var page: StringName = &""
## Text shown in front of the row.
@export var label: String = ""
## The resource whose property is tuned. Pick the file itself, so the change reaches everyone who loaded it.
@export var resource: Resource
## Name of the property of resource that is tuned (a float or an int property).
@export var property: StringName = &""
## Lowest value the slider and the number field allow.
@export var min_value: float = 0.0
## Highest value the slider and the number field allow.
@export var max_value: float = 1.0
## Step of the slider and the number field.
@export var step: float = 0.01
## Optional RunUpgrades stat that changes this value on top of the base (for example &"heart.drop_per_second"). When
## set, the row also shows the value in effect after the upgrade cards whenever it differs. Empty: no such line.
@export var upgrade_stat: StringName = &""
