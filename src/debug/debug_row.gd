class_name DebugRow
extends Control
## Story 070: base of every row on the debug panel (DebugRowButton, DebugRowToggle, DebugRowNumber, DebugRowReadout).
## The panel makes rows through its add_* methods and data entries, ties each to the node that added it, and calls
## refresh() on the shown page's rows while it is open. Each row kind is its own scene; this script holds what they share.

## The node that added the row; the panel removes the row when it leaves the tree. Null for a data entry's row, which
## lives as long as the panel.
var tied_owner: Node = null

var _label_text: String = ""


## The row's label as it was added (DebugPanel.find_row matches on it).
func get_label_text() -> String:
	return _label_text


## Re-reads what the row shows from its getters. The panel calls it while open; the base does nothing.
func refresh() -> void:
	pass
