class_name SlotPull
extends RefCounted
## One pull of the slot machine (story 030), plain so a probe can check it without a scene. The whole outcome is
## decided first: a tier from the tier chances, a gun of that tier by weight, a grade from the grade chances and
## how many icons the winner shows. Then a grid is built to show exactly that: the winner has strictly the most
## icons, no other gun shows a full line, and evaluate() reads the grid back as the decided grade. Carried guns are
## not excluded; the pistol never appears. The random source is injected; nothing else is random.

var _data: WeaponBoxData
var _pool: WeaponBoxPool
var _rng: RandomNumberGenerator
## Gun ids that can show on the grid (the eligible pool guns), in pool order.
var _icons: Array[StringName] = []
var _cell_count: int = 0

## How many times a random grid builder ran out of tries and the fixed build was used (for probes).
var fallback_count: int = 0
var _fallback_reported: bool = false


## box_data is the machine's data; rng is the random source (null makes a freshly seeded one).
func _init(box_data: WeaponBoxData, rng: RandomNumberGenerator = null) -> void:
	_data = box_data
	_rng = rng
	if _rng == null:
		_rng = RandomNumberGenerator.new()
		_rng.randomize()
	_pool = WeaponBoxPool.new(_data.pool, _rng)
	for e: WeaponBoxEntry in _pool.get_eligible():
		_icons.append(e.gun.gun_id)
	_cell_count = _data.reel_count * _data.row_count


## True when at least one gun can land.
func can_pull() -> bool:
	return not _icons.is_empty()


## Pulls once with the run's upgrade levels (0 = the base row of each chance table). Returns the decided outcome
## with its grid, or null when no gun can land or the data allows no grid for the drawn grade.
func pull(tier_level: int = 0, line_level: int = 0) -> SlotResult:
	var entry: WeaponBoxEntry = _draw_entry(_data.get_tier_chances(tier_level))
	var grade_index: int = _draw_index(_data.get_grade_chances(line_level))
	# A grade chance row longer than the grades would index out of range: no pull (reported at load).
	if entry == null or grade_index < 0 or grade_index >= _data.grade_min_icons.size() or grade_index >= _data.grade_icon_weights.size():
		return null
	var grade: Gun.Grade = grade_index as Gun.Grade
	var winner_id: StringName = entry.gun.gun_id
	var count: int = _data.grade_min_icons[grade] + maxi(_draw_index(_data.grade_icon_weights[grade]), 0)
	var cells: Array[int] = _pick_winner_cells(winner_id, grade, count)
	if cells.is_empty():
		return null
	# A jackpot's icon count is the size of its shape, not a draw.
	count = cells.size()
	var result: SlotResult = SlotResult.new()
	result.entry = entry
	result.tier = entry.tier
	result.grade = grade
	result.winner_count = count
	result.grid = _fill_grid(cells, winner_id, grade)
	result.evaluation = evaluate(result.grid, winner_id)
	return result


## Reads a grid for one winning gun. Only the winner's icons count: a full line is every cell of a line the
## winner's, a pair is two winner icons side by side on a line. The grade is the best: two or more full lines
## jackpot, one line, a pair, else plain. Pure: changes nothing.
func evaluate(grid: Array[StringName], winner_id: StringName) -> SlotEvaluation:
	var out: SlotEvaluation = SlotEvaluation.new()
	for id: StringName in grid:
		if id == winner_id:
			out.winner_count += 1
	for line_index: int in _data.lines.size():
		var line: PackedInt32Array = _data.lines[line_index]
		if _line_owner(grid, line) == winner_id:
			out.full_lines.append(line_index)
			_add_cells(out.cells, line)
		for k: int in line.size() - 1:
			if grid[line[k]] == winner_id and grid[line[k + 1]] == winner_id:
				out.pairs.append(Vector2i(line[k], line[k + 1]))
				_add_cells(out.cells, PackedInt32Array([line[k], line[k + 1]]))
	out.cells.sort()
	if out.full_lines.size() >= _data.jackpot_min_lines:
		out.grade = Gun.Grade.JACKPOT
	elif out.full_lines.size() == 1:
		out.grade = Gun.Grade.LINE
	elif not out.pairs.is_empty():
		out.grade = Gun.Grade.PAIR
	return out


## Draws a tier by the chances (tiers with a 0 chance or no eligible gun are skipped, the rest renormalised),
## then a gun of the tier by weight. Null when no tier can be drawn.
func _draw_entry(tier_chances: PackedFloat32Array) -> WeaponBoxEntry:
	var weights: PackedFloat32Array = PackedFloat32Array()
	for tier: int in tier_chances.size():
		weights.append(tier_chances[tier] if not _pool.get_tier_entries(tier).is_empty() else 0.0)
	var tier_index: int = _draw_index(weights)
	return _pool.draw_in_tier(tier_index) if tier_index >= 0 else null


## Index drawn by weight (weights need not add up to 1), or -1 when no weight is above 0.
func _draw_index(weights: PackedFloat32Array) -> int:
	var total: float = 0.0
	var last: int = -1
	for i: int in weights.size():
		if weights[i] > 0.0:
			total += weights[i]
			last = i
	if last < 0:
		return -1
	var pick: float = _rng.randf() * total
	for i: int in weights.size():
		if weights[i] > 0.0:
			pick -= weights[i]
			if pick < 0.0:
				return i
	return last


## Cells for the winner's icons that show exactly the grade: random sets until one evaluates to the grade, then
## (when max_grid_attempts is used up) the first such set in cell order. Empty when no set exists.
func _pick_winner_cells(winner_id: StringName, grade: Gun.Grade, count: int) -> Array[int]:
	if grade == Gun.Grade.JACKPOT and not _data.jackpot_shapes.is_empty():
		return _pick_jackpot_cells(winner_id)
	for attempt: int in _data.max_grid_attempts:
		var cells: Array[int] = _random_cells(count)
		if _cells_show(cells, winner_id, grade):
			return cells
	fallback_count += 1
	for mask: int in 1 << _cell_count:
		var cells: Array[int] = []
		for cell: int in _cell_count:
			if mask & (1 << cell) != 0:
				cells.append(cell)
		if cells.size() == count and _cells_show(cells, winner_id, grade):
			return cells
	push_error("SlotPull: no grid of %d icons shows grade %d" % [count, grade])
	return []


## The cells of a random jackpot shape (picked by weight): every cell of every line of the shape. Empty when the
## shape does not evaluate as a jackpot.
func _pick_jackpot_cells(winner_id: StringName) -> Array[int]:
	var shape: PackedInt32Array = _data.jackpot_shapes[maxi(_draw_index(_data.jackpot_shape_weights), 0)]
	var into: Array[int] = []
	for line_index: int in shape:
		_add_cells(into, _data.lines[line_index])
	into.sort()
	if not _cells_show(into, winner_id, Gun.Grade.JACKPOT):
		push_error("SlotPull: jackpot shape %s does not show a jackpot" % [shape])
		return []
	return into


## count distinct random cells (partial shuffle with the injected random source).
func _random_cells(count: int) -> Array[int]:
	var order: Array[int] = []
	for cell: int in _cell_count:
		order.append(cell)
	for i: int in count:
		var j: int = _rng.randi_range(i, _cell_count - 1)
		var held: int = order[i]
		order[i] = order[j]
		order[j] = held
	return order.slice(0, count)


## True when a grid with only the winner on these cells evaluates to the grade.
func _cells_show(cells: Array[int], winner_id: StringName, grade: Gun.Grade) -> bool:
	return evaluate(_grid_with(cells, winner_id), winner_id).grade == grade


## A grid with the winner on the cells and every other cell empty.
func _grid_with(cells: Array[int], winner_id: StringName) -> Array[StringName]:
	var grid: Array[StringName] = []
	grid.resize(_cell_count)
	grid.fill(&"")
	for cell: int in cells:
		grid[cell] = winner_id
	return grid


## Fills the other cells with the other guns: random fills until one is valid, then (when max_grid_attempts is
## used up) the other guns in turn. Both keep every other gun's icons below the winner's.
func _fill_grid(cells: Array[int], winner_id: StringName, grade: Gun.Grade) -> Array[StringName]:
	var others: Array[StringName] = []
	for id: StringName in _icons:
		if id != winner_id:
			others.append(id)
	for attempt: int in _data.max_grid_attempts:
		var grid: Array[StringName] = _grid_with(cells, winner_id)
		for cell: int in _cell_count:
			if grid[cell] == &"":
				grid[cell] = others[_rng.randi_range(0, others.size() - 1)]
		if _is_valid(grid, winner_id, grade):
			return grid
	fallback_count += 1
	var fixed: Array[StringName] = _grid_with(cells, winner_id)
	var turn: int = 0
	for cell: int in _cell_count:
		if fixed[cell] == &"":
			fixed[cell] = others[turn % others.size()]
			turn += 1
	# The fixed fill is not re-checked by the loop above: report a fixed grid that is not valid (once), still return it.
	if not _fallback_reported and not _is_valid(fixed, winner_id, grade):
		_fallback_reported = true
		push_error("SlotPull: the fixed fallback grid is not valid (too few other guns? %d eligible)" % _icons.size())
	return fixed


## True when the winner has strictly the most icons, no other gun shows a full line, and the grid evaluates to the grade.
func _is_valid(grid: Array[StringName], winner_id: StringName, grade: Gun.Grade) -> bool:
	var counts: Dictionary[StringName, int] = {}
	for id: StringName in grid:
		counts[id] = counts.get(id, 0) + 1
	for id: StringName in counts:
		if id != winner_id and counts[id] >= counts[winner_id]:
			return false
	for line: PackedInt32Array in _data.lines:
		var owner_id: StringName = _line_owner(grid, line)
		if owner_id != &"" and owner_id != winner_id:
			return false
	return evaluate(grid, winner_id).grade == grade


## The gun that holds every cell of the line, or &"" when the line is mixed or empty.
func _line_owner(grid: Array[StringName], line: PackedInt32Array) -> StringName:
	var first: StringName = grid[line[0]]
	for k: int in range(1, line.size()):
		if grid[line[k]] != first:
			return &""
	return first


func _add_cells(into: Array[int], cells: PackedInt32Array) -> void:
	for cell: int in cells:
		if not into.has(cell):
			into.append(cell)
