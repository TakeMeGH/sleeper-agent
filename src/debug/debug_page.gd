class_name DebugPage
extends ScrollContainer
## Story 070: one page (tab) of the debug panel: a column of rows that scrolls when they do not fit.

## The page's name: its key in DebugPanel's add_* calls and in DebugPanelData.page_order, and its tab title.
var page_name: StringName = &""

@onready var _rows: VBoxContainer = %Rows


## Adds [param row] at the bottom of the page. Its nodes are ready once this returns, so set it up after.
func add_row(row: DebugRow) -> void:
	_rows.add_child(row)


## The page's rows, top to bottom.
func get_rows() -> Array[DebugRow]:
	var rows: Array[DebugRow] = []
	for child: Node in _rows.get_children():
		var row: DebugRow = child as DebugRow
		if row != null:
			rows.append(row)
	return rows


## Re-reads every row on the page (see DebugRow.refresh).
func refresh() -> void:
	for row: DebugRow in get_rows():
		row.refresh()
