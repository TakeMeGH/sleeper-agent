class_name SlotReels
extends Node3D
## The three reels of the slot machine (stories 030 and 031), on the cabinet's front face: 3 x 3 pooled quads (a
## tier-coloured backing plate, a gun icon and a highlight overlay per cell) plus a pool of line bars, all built once.
## Icons are each eligible pool gun's world model rendered ONCE into a flat silhouette texture (cached across
## machines). While spinning, each reel advances a phase with its own speed (it slows before it stops, a teased reel
## longer) and shows the icon of the phase's step; each reel stops on its column of the grid at its stop time, left to
## right, dipping past its place and settling. The box drives it with the roll's age (world time); no node is made per
## step and a cell's material is only written when what it shows changes. In a headless run nothing can be rendered:
## the cells stay plates and nothing errors.

## Emitted when reel `reel` (0 = left) has just stopped.
signal reel_stopped(reel: int)
## Emitted once when every reel has stopped (before or after the final look, see start's auto_settle).
signal all_stopped
## Emitted when an icon passes the middle row of the last spinning reel; speed_ratio is its speed over full speed.
signal icon_passed(reel: int, speed_ratio: float)

const _NO_ID: StringName = &"#none"

## gun_id -> ImageTexture of the rendered silhouette, shared by every machine.
static var _icon_cache: Dictionary[StringName, Texture2D] = {}

var _data: WeaponBoxData
var _cues: SlotCuesData
var _box: WeaponBox
## Eligible pool gun ids (weight above 0, not infinite), in pool order: what the spinning reels show.
var _ids: Array[StringName] = []
var _plates: Array[MeshInstance3D] = []
var _icons: Array[MeshInstance3D] = []
var _overlays: Array[MeshInstance3D] = []
var _bars: Array[MeshInstance3D] = []
var _plate_mats: Array[StandardMaterial3D] = []
var _icon_mats: Array[StandardMaterial3D] = []
var _overlay_mats: Array[StandardMaterial3D] = []
var _bar_mats: Array[StandardMaterial3D] = []
var _icon_rest_y: PackedFloat32Array = PackedFloat32Array()
## What each cell should show (always kept) and what its material shows now (written only on a change).
var _want_id: Array[StringName] = []
var _want_bright: PackedFloat32Array = PackedFloat32Array()
var _want_plate: PackedFloat32Array = PackedFloat32Array()
var _want_alpha: PackedFloat32Array = PackedFloat32Array()
var _shown_id: Array[StringName] = []
var _shown_bright: PackedFloat32Array = PackedFloat32Array()
var _shown_plate: PackedFloat32Array = PackedFloat32Array()
var _shown_alpha: PackedFloat32Array = PackedFloat32Array()
var _overlay_color: Array[Color] = []
var _grid: Array[StringName] = []
var _winner: StringName = &""
var _active: bool = false
var _spinning: bool = false
var _auto_settle: bool = true
var _age: float = 0.0
var _stopped: Array[bool] = []
var _stop_times: PackedFloat32Array = PackedFloat32Array()
var _slow_seconds: PackedFloat32Array = PackedFloat32Array()
var _slow_factor: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _speed: PackedFloat32Array = PackedFloat32Array()
var _settle_age: PackedFloat32Array = PackedFloat32Array()


## Builds the cells for a machine and starts rendering the icons (call once, after the box is in the tree).
func setup(data: WeaponBoxData, box: WeaponBox) -> void:
	_data = data
	_cues = data.cues if data.cues != null else SlotCuesData.new()
	_box = box
	for e: WeaponBoxEntry in WeaponBoxPool.new(data.pool).get_eligible():
		_ids.append(e.gun.gun_id)
	_build_cells()
	show_idle()
	_render_icons()


## Idle look: the eligible guns in order on dimmed cells.
func show_idle() -> void:
	_active = false
	_spinning = false
	_winner = &""
	_stopped.clear()
	_clear_visuals()
	for i: int in _plates.size():
		_set_cell(i, _ids[i % _ids.size()] if not _ids.is_empty() else &"", _data.icon_idle_brightness, _data.plate_alpha)


## Starts a spin towards a grid (9 gun ids, row-major) whose winner is winner_id. stop_times (seconds from the
## start, one per reel; empty = the data's reel_stop_times) says when each reel stops; tease_reel (-1 = none) is the
## reel that slows on its own. With auto_settle the winners brighten and the others dim once every reel has stopped;
## without it the caller draws the look (set_cell_look) and calls finish() at the end.
func start(grid: Array[StringName], winner_id: StringName, stop_times: PackedFloat32Array = PackedFloat32Array(),
		tease_reel: int = -1, auto_settle: bool = true) -> void:
	_grid = grid
	_winner = winner_id
	_auto_settle = auto_settle
	_clear_visuals()
	var count: int = _data.reel_count
	_stop_times = stop_times if stop_times.size() >= count else _data.reel_stop_times.duplicate()
	_stopped.clear()
	_slow_seconds.resize(count)
	_slow_factor.resize(count)
	_phase.resize(count)
	_speed.resize(count)
	_settle_age.resize(count)
	for reel: int in count:
		_stopped.append(false)
		_phase[reel] = float(reel * 3)
		_speed[reel] = 1.0
		_settle_age[reel] = -1.0
		var teased: bool = reel == tease_reel
		_slow_seconds[reel] = _cues.tease_slow_seconds if teased else _cues.stop_slow_seconds
		_slow_factor[reel] = _cues.tease_slow_factor if teased else _cues.stop_slow_factor
	_age = 0.0
	_active = true
	_spinning = true
	for reel: int in count:
		_draw_spin(reel)


## Advances to `age` seconds since the spin began (world time): spins the reels that are still running, stops the
## ones whose time has come and plays the settle of the stopped ones.
func update(age: float) -> void:
	if not _active or _ids.is_empty():
		return
	var dt: float = maxf(age - _age, 0.0)
	_age = age
	var lead: int = _lead_reel()
	for reel: int in _data.reel_count:
		if _stopped[reel]:
			_advance_settle(reel, dt)
		elif age >= _stop_times[reel]:
			_stop_reel(reel)
		else:
			var ratio: float = _speed_ratio(reel, age)
			_speed[reel] = ratio
			var before: int = floori(_phase[reel])
			_phase[reel] += ratio / maxf(_data.reel_swap_interval, 0.001) * dt
			if floori(_phase[reel]) != before:
				_draw_spin(reel)
				if reel == lead:
					icon_passed.emit(reel, ratio)
	if _spinning and not _stopped.has(false):
		_spinning = false
		if _auto_settle:
			_settle()
		all_stopped.emit()


## Stops every reel still spinning (emitting reel_stopped for each), puts every icon at rest and draws the final
## look: winners lit in their tier colour, the others dimmed. Safe to call at any time during or after a spin.
func finish() -> void:
	if not _active:
		return
	for reel: int in _data.reel_count:
		if not _stopped[reel]:
			_stop_reel(reel)
		_settle_age[reel] = -1.0
		_rest_reel(reel)
	if _spinning:
		_spinning = false
		all_stopped.emit()
	_clear_visuals()
	_settle()


## True while the reels are spinning (some reel has not stopped).
func is_spinning() -> bool:
	return _spinning


## True when reel `reel` has stopped on its column of the grid.
func is_reel_stopped(reel: int) -> bool:
	return reel >= 0 and reel < _stopped.size() and _stopped[reel]


## The highest-index reel still spinning, or -1 when none.
func get_spinning_lead() -> int:
	return _lead_reel()


## Speed of the fastest spinning reel as a share of full speed (0 when none spins).
func get_speed_ratio() -> float:
	var best: float = 0.0
	for reel: int in _stopped.size():
		if not _stopped[reel]:
			best = maxf(best, _speed[reel])
	return best


## Local position of a cell's centre on the reel window (the reels node faces -Z, local +Z is toward the viewer).
func get_cell_position(cell: int) -> Vector3:
	var d: WeaponBoxData = _data
	var step: Vector2 = d.reel_cell_size + d.reel_cell_gap
	var reel: int = cell % d.reel_count
	var row: int = cell / d.reel_count
	return Vector3((float(reel) - (d.reel_count - 1) * 0.5) * step.x, ((d.row_count - 1) * 0.5 - float(row)) * step.y, 0.0)


## Sets how a cell looks while the caller drives the look: icon brightness and plate opacity (the gun and the plate's
## tier colour stay those of the grid). Only written when it differs from what the cell shows.
func set_cell_look(cell: int, brightness: float, plate_alpha: float) -> void:
	if cell >= 0 and cell < _grid.size():
		_set_cell(cell, _grid[cell], brightness, plate_alpha)


## Puts a highlight overlay of `color` on a cell (alpha 0 clears it). Only written when it changes.
func set_overlay(cell: int, color: Color) -> void:
	if cell < 0 or cell >= _overlays.size() or _overlay_color[cell] == color:
		return
	_overlay_color[cell] = color
	_overlays[cell].visible = color.a > 0.001
	_overlay_mats[cell].albedo_color = color


## Draws pooled bar `slot` from the centre of cell `from_cell` to the centre of `to_cell` (extended half a cell at
## both ends), grown to `grow` (0-1) of its length, in `color`.
func set_bar(slot: int, from_cell: int, to_cell: int, grow: float, color: Color) -> void:
	if _bars.is_empty():
		return
	var bar: MeshInstance3D = _bars[slot % _bars.size()]
	var a: Vector3 = get_cell_position(from_cell)
	var b: Vector3 = get_cell_position(to_cell)
	var dir: Vector3 = (b - a)
	var length: float = dir.length()
	dir = dir.normalized() if length > 0.0001 else Vector3.RIGHT
	var pad: float = _data.reel_cell_size.x * 0.5
	var start: Vector3 = a - dir * pad
	var full: float = length + pad * 2.0
	var shown: float = full * clampf(grow, 0.0, 1.0)
	bar.position = start + dir * shown * 0.5 + Vector3(0.0, 0.0, _cues.bar_depth)
	bar.rotation = Vector3(0.0, 0.0, atan2(dir.y, dir.x))
	bar.scale = Vector3(maxf(shown, 0.001), 1.0, 1.0)
	bar.visible = grow > 0.0
	_bar_mats[slot % _bars.size()].albedo_color = color


## Hides every line bar and clears every overlay.
func clear_marks() -> void:
	_clear_visuals()


func _clear_visuals() -> void:
	for i: int in _overlays.size():
		set_overlay(i, Color(0.0, 0.0, 0.0, 0.0))
	for bar: MeshInstance3D in _bars:
		bar.visible = false


func _lead_reel() -> int:
	for reel: int in range(_stopped.size() - 1, -1, -1):
		if not _stopped[reel]:
			return reel
	return -1


func _speed_ratio(reel: int, age: float) -> float:
	var left: float = _stop_times[reel] - age
	var slow: float = maxf(_slow_seconds[reel], 0.001)
	if left >= slow:
		return 1.0
	var u: float = clampf(left / slow, 0.0, 1.0)
	return lerpf(_slow_factor[reel], 1.0, u * u)


func _stop_reel(reel: int) -> void:
	_stopped[reel] = true
	_settle_age[reel] = 0.0
	_speed[reel] = 0.0
	for row: int in _data.row_count:
		var cell: int = row * _data.reel_count + reel
		_set_cell(cell, _grid[cell], _data.icon_win_brightness, _data.plate_alpha)
	reel_stopped.emit(reel)


## Draws the spinning icons of one reel for its current phase step.
func _draw_spin(reel: int) -> void:
	var step: int = floori(_phase[reel])
	for row: int in _data.row_count:
		var cell: int = row * _data.reel_count + reel
		var id: StringName = _ids[posmod(step + row + reel * 2, _ids.size())]
		_set_cell(cell, id, _data.icon_spin_brightness, _data.plate_alpha, _cues.spin_icon_alpha)


## The dip past the resting place and back, for the icons of a reel that just stopped.
func _advance_settle(reel: int, dt: float) -> void:
	if _settle_age[reel] < 0.0:
		return
	_settle_age[reel] += dt
	var u: float = _settle_age[reel] / maxf(_cues.stop_settle_seconds, 0.001)
	if u >= 1.0:
		_settle_age[reel] = -1.0
		_rest_reel(reel)
		return
	var off: float = -_cues.stop_overshoot * sin(TAU * _cues.stop_settle_swings * u * 0.5) * (1.0 - u) * (1.0 - u)
	for row: int in _data.row_count:
		var cell: int = row * _data.reel_count + reel
		_icons[cell].position.y = _icon_rest_y[cell] + off


func _rest_reel(reel: int) -> void:
	for row: int in _data.row_count:
		var cell: int = row * _data.reel_count + reel
		_icons[cell].position.y = _icon_rest_y[cell]


## The final look: the winner's cells lit, the others dimmed.
func _settle() -> void:
	for cell: int in _grid.size():
		var win: bool = _grid[cell] == _winner
		_set_cell(cell, _grid[cell], _data.icon_win_brightness if win else _data.icon_lose_brightness,
				_data.plate_win_alpha if win else _data.plate_lose_alpha)


func _build_cells() -> void:
	var d: WeaponBoxData = _data
	var count: int = d.reel_count * d.row_count
	var icon_w: float = d.reel_cell_size.x * d.reel_icon_width_share
	var icon_h: float = icon_w * float(d.icon_texture_size.y) / float(maxi(d.icon_texture_size.x, 1))
	position = d.reel_window_center
	# Faces -Z (yaw 180); the pitch leans the top of the window back (+Z) by the data's lean (story 071).
	rotation_degrees = Vector3(-d.reel_window_lean_degrees, 180.0, 0.0)
	for i: int in count:
		var p: Vector3 = get_cell_position(i)
		# The node faces -Z (rotated 180 degrees), so local +Z is toward the viewer.
		var plate_mat: StandardMaterial3D = _flat_material()
		var plate: MeshInstance3D = _quad(d.reel_cell_size, plate_mat)
		plate.position = Vector3(p.x, p.y, d.reel_plate_depth)
		var icon_mat: StandardMaterial3D = _flat_material()
		var icon: MeshInstance3D = _quad(Vector2(icon_w, icon_h), icon_mat)
		icon.position = Vector3(p.x, p.y, d.reel_icon_depth)
		var overlay_mat: StandardMaterial3D = _flat_material()
		overlay_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
		var overlay: MeshInstance3D = _quad(d.reel_cell_size, overlay_mat)
		overlay.position = Vector3(p.x, p.y, _cues.overlay_depth)
		overlay.visible = false
		_plates.append(plate)
		_icons.append(icon)
		_overlays.append(overlay)
		_plate_mats.append(plate_mat)
		_icon_mats.append(icon_mat)
		_overlay_mats.append(overlay_mat)
		_icon_rest_y.append(icon.position.y)
		_overlay_color.append(Color(0.0, 0.0, 0.0, 0.0))
		_want_id.append(&"")
		_want_bright.append(0.0)
		_want_plate.append(0.0)
		_want_alpha.append(1.0)
		_shown_id.append(_NO_ID)
		_shown_bright.append(-1.0)
		_shown_plate.append(-1.0)
		_shown_alpha.append(-1.0)
	for k: int in _cues.bar_pool_size:
		var bar_mat: StandardMaterial3D = _flat_material()
		var bar: MeshInstance3D = _quad(Vector2(1.0, _cues.bar_thickness), bar_mat)
		bar.visible = false
		_bars.append(bar)
		_bar_mats.append(bar_mat)


func _flat_material() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _quad(size: Vector2, mat: Material) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Shows gun_id on a cell with the given icon brightness, plate opacity (plate colour = the gun's tier colour) and
## icon opacity. The wish is always kept (so a late icon render can redraw it); the material is written only when
## the wish differs from what it shows.
func _set_cell(cell: int, gun_id: StringName, brightness: float, plate_a: float, icon_a: float = 1.0) -> void:
	_want_id[cell] = gun_id
	_want_bright[cell] = brightness
	_want_plate[cell] = plate_a
	_want_alpha[cell] = icon_a
	_apply_cell(cell)


func _apply_cell(cell: int) -> void:
	var gun_id: StringName = _want_id[cell]
	if gun_id != _shown_id[cell]:
		var tex: Texture2D = _icon_cache.get(gun_id) as Texture2D
		_icon_mats[cell].albedo_texture = tex
		_icons[cell].visible = tex != null
		_shown_id[cell] = gun_id
		_shown_plate[cell] = -1.0
	if _want_plate[cell] != _shown_plate[cell]:
		var tier: GunTier = _data.get_tier(_data.get_tier_of(gun_id)) if gun_id != &"" else null
		var plate_color: Color = tier.color if tier != null else Color.BLACK
		plate_color.a = _want_plate[cell]
		_plate_mats[cell].albedo_color = plate_color
		_shown_plate[cell] = _want_plate[cell]
	if _want_bright[cell] != _shown_bright[cell] or _want_alpha[cell] != _shown_alpha[cell]:
		var b: float = _want_bright[cell]
		_icon_mats[cell].albedo_color = Color(b, b, b, _want_alpha[cell])
		_shown_bright[cell] = _want_bright[cell]
		_shown_alpha[cell] = _want_alpha[cell]


## Renders each eligible pool gun's world model once into an ImageTexture (skipped when cached or headless).
func _render_icons() -> void:
	if DisplayServer.get_name() == "headless" or _ids.is_empty():
		return
	var pending: Dictionary[StringName, SubViewport] = {}
	var holder: Node = Node.new()
	add_child(holder)
	for e: WeaponBoxEntry in WeaponBoxPool.new(_data.pool).get_eligible():
		if e.world_model == null or _icon_cache.has(e.gun.gun_id):
			continue
		var vp: SubViewport = SubViewport.new()
		vp.size = _data.icon_texture_size
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var cam: Camera3D = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = _data.icon_ortho_height
		cam.position = Vector3(0.0, 0.0, 2.0)
		vp.add_child(cam)
		var pivot: Node3D = _box.build_model_pivot(e)
		pivot.visible = true
		_flatten(pivot)
		vp.add_child(pivot)
		holder.add_child(vp)
		cam.current = true
		pending[e.gun.gun_id] = vp
	if pending.is_empty():
		holder.queue_free()
		_refresh_all()
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	for id: StringName in pending:
		var vp: SubViewport = pending[id]
		var img: Image = vp.get_texture().get_image()
		if img != null and not img.is_empty():
			_icon_cache[id] = ImageTexture.create_from_image(img)
	holder.queue_free()
	_refresh_all()


## Gives every mesh under node the flat unshaded silhouette material.
func _flatten(node: Node) -> void:
	if node is MeshInstance3D:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = _data.icon_color
		(node as MeshInstance3D).material_override = m
	for child: Node in node.get_children():
		_flatten(child)


## Redraws every cell with what it last wanted to show, once the icon textures exist (a reel that already stopped
## keeps its stopped look; nothing is restarted from age 0).
func _refresh_all() -> void:
	for cell: int in _plates.size():
		_shown_id[cell] = _NO_ID
		_apply_cell(cell)
