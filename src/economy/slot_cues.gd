class_name SlotCues
extends Node3D
## The slot machine's feel layer (story 031): plays back the outcome story 030 decided (SlotResult) and never
## changes it. The lever follows the hold, the bulbs chase, the reels spin, tick, stop and tease, then a highlight
## counts the winner's icons, each counted line or pair is drawn, the grade word pops and the landing sting plays.
## Runs on world time: the box passes its scaled _process age and delta; nothing here writes Engine.time_scale. Every
## node (voices, bulbs, label, overlays and bars in SlotReels) is built once in setup; a pull creates none. Every
## value is in SlotCuesData; every sound is a pooled AudioStreamPlayer3D on the data's SFX bus, its pitch times
## Engine.time_scale, and the idle loop ducks while the cues play.

## Emitted when the tease starts (true) and ends (false).
signal tease_changed(active: bool)
## Emitted when the grade word pops, before the offer.
signal grade_shown(grade: Gun.Grade)
## Emitted with the grade word: a camera shake of this strength (0-1) for this many seconds (0 = none).
signal shake_requested(strength: float, seconds: float)

enum BulbMode { IDLE, CHASE, TEASE, STEADY, DIM, FLASH, UPGRADE }

var _d: SlotCuesData
var _bd: WeaponBoxData
var _box: WeaponBox
var _reels: SlotReels
var _light: OmniLight3D
var _idle_voice: AudioStreamPlayer3D
var _idle_base_db: float = 0.0
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_next: int = 0
var _loop_voice: AudioStreamPlayer3D
## Base pitch (before Engine.time_scale) of each voice, so a running sound follows a hitstop starting or ending. Story 037:
## slow motion no longer sets Engine.time_scale (it is a zone), and the box is exempt from zones (BuyStation), so
## only the kill hitstop still bends these voices.
var _base_pitch: Dictionary[AudioStreamPlayer3D, float] = {}
var _last_time_scale: float = 1.0
var _loop_fade_t: float = -1.0
var _bulbs: Array[MeshInstance3D] = []
var _bulb_mats: Array[StandardMaterial3D] = []
var _bulb_energy: PackedFloat32Array = PackedFloat32Array()
var _bulb_color: Color = Color.BLACK
var _label: Label3D
var _vignette: SlotTeaseVignette
# Luck upgrade buys (story 033): own text label, bulb flash, marquee glow.
var _upgrade_label: Label3D
var _upgrade_color: Color = Color.WHITE
var _upgrade_text_t: float = -1.0
var _upgrade_flash_t: float = -1.0
var _marquee_mat: StandardMaterial3D
var _shake_entry: GunFeelData
# Lever.
var _rod: Node3D
var _knob: Node3D
var _rod_rest: Transform3D
var _knob_rest: Transform3D
var _rod_base: Vector3
var _lever_pos: float = 0.0
var _lever_vel: float = 0.0
var _lever_snap: bool = false
var _lever_drawn: float = 0.0
var _interactor: Interactor
var _targeted: bool = false
# The pull being played.
var _running: bool = false
var _result: SlotResult
var _age: float = 0.0
var _tier_color: Color = Color.WHITE
var _grade_color: Color = Color.WHITE
var _stop_times: PackedFloat32Array = PackedFloat32Array()
var _first_pair: bool = false
var _tease: bool = false
var _tease_hit: bool = false
var _tease_start: float = 0.0
var _tease_strength: float = 0.0
var _next_beat: float = 0.0
var _count_start: float = 0.0
var _count_step: float = 0.0
var _count_hold: float = 0.0
var _count_next: int = 0
var _count_n: int = 0
var _items: Array[PackedInt32Array] = []
var _item_start: float = 0.0
var _item_step: float = 0.0
var _item_next: int = 0
var _item_active: int = -1
var _grade_start: float = 0.0
var _grade_len: float = 0.0
var _grade_shown: bool = false
var _pop_t: float = -1.0
var _end: float = 0.0
var _near_cells: PackedInt32Array = PackedInt32Array()
var _near_color: Color = Color.WHITE
var _near_trigger: int = -1
var _flicker_t: float = -1.0
var _particles: CPUParticles3D
var _line_step_base: float = 0.0
# Landing and the sound mix.
var _burst_t: float = -1.0
var _duck_level: float = 0.0
var _duck_tail: float = 0.0


## Builds the pooled voices, bulbs, counter label and lever hooks once (call after the box's idle loop started).
func setup(box: WeaponBox, box_data: WeaponBoxData, reels: SlotReels, light: OmniLight3D, idle_voice: AudioStreamPlayer3D) -> void:
	_box = box
	_bd = box_data
	_d = box_data.cues
	_reels = reels
	_light = light
	_idle_voice = idle_voice
	if _idle_voice != null:
		_idle_base_db = _idle_voice.volume_db
	position = _bd.reel_window_center
	_build_voices()
	_build_bulbs()
	_build_label()
	_build_upgrade_label()
	_build_marquee()
	_find_lever()
	_build_vignette()
	_build_particles()
	if _d.shake_feel != null:
		_shake_entry = _d.shake_feel.duplicate() as GunFeelData
	shake_requested.connect(_on_shake_requested)
	if _reels != null:
		_reels.reel_stopped.connect(_on_reel_stopped)
		_reels.icon_passed.connect(_on_icon_passed)
	_set_bulbs(BulbMode.IDLE, 0.0)
	_find_interactor.call_deferred()
	get_tree().node_added.connect(_on_node_added)


# ---- public ----------------------------------------------------------------------------------------

## Starts the cues for a decided pull: plans the stops, the tease, the count and the pattern, starts the reels and
## the spin sounds and snaps the lever back. Call at the buy (the reels start here, not in the box).
func begin(result: SlotResult) -> void:
	_result = result
	_running = true
	_age = 0.0
	_tier_color = _bd.get_tier(result.tier).color if _bd.get_tier(result.tier) != null else Color.WHITE
	_grade_color = _d.grade_colors[mini(int(result.grade), _d.grade_colors.size() - 1)] if not _d.grade_colors.is_empty() else Color.WHITE
	_plan(result)
	_reels.start(result.grid, result.entry.gun.gun_id, _stop_times, _reels_count() - 1 if _tease else -1, false)
	_label.text = ""
	_label.visible = false
	_label.scale = Vector3.ONE
	_count_next = 0
	_count_n = 0
	_item_next = 0
	_item_active = -1
	_grade_shown = false
	_pop_t = -1.0
	_flicker_t = -1.0
	_burst_t = -1.0
	_tease_strength = 0.0
	_next_beat = _tease_start
	_lever_pos = 1.0
	_lever_vel = 0.0
	_lever_snap = true
	play_clip(_d.lever_clip, _d.lever_volume, 1.0, true)
	if _loop_voice != null and _d.spin_loop_clip != null:
		_loop_voice.stream = _d.spin_loop_clip
		_loop_voice.volume_db = linear_to_db(maxf(_d.spin_loop_volume, 0.0001))
		_loop_voice.pitch_scale = _scaled(_d.spin_loop_pitch_fast)
		_loop_voice.play()
	_loop_fade_t = -1.0
	_set_bulbs(BulbMode.CHASE, 0.0)


## Advances the cues to `age` seconds since the buy (world time, `delta` since the last call).
func update(age: float, delta: float) -> void:
	if not _running:
		return
	_age = age
	_sync_time_scale()
	_fade_loop(delta)
	_reels.update(age)
	_update_tease(age)
	_update_loop()
	_update_count(age, delta)
	_update_pattern(age)
	_update_grade(age, delta)
	_update_bulbs(age)
	_update_lever(delta)
	_update_upgrade(delta)
	_update_duck(delta, true)


## Seconds after the buy at which the last cue ends and the offer starts (planned in begin).
func get_end_time() -> float:
	return _end


## The cues for the landing: the tier sting, the burst of light for a high tier, the final reel look. Call at landing.
func on_landed(result: SlotResult) -> void:
	_running = false
	if _loop_voice != null and _loop_voice.playing and _loop_fade_t < 0.0:
		_loop_fade_t = 0.0
	_reels.finish()
	_end_tease()
	var tier: int = clampi(result.tier, 0, maxi(_d.tier_clips.size() - 1, 0))
	if tier < _d.tier_clips.size():
		play_clip(_d.tier_clips[tier], _d.tier_volumes[mini(tier, _d.tier_volumes.size() - 1)] if not _d.tier_volumes.is_empty() else 1.0, 1.0, true)
	_duck_tail = _d.duck_tail_seconds
	_set_bulbs(BulbMode.STEADY, 0.0)
	if result.tier >= _d.burst_min_tier or result.grade == Gun.Grade.JACKPOT:
		_burst_t = 0.0


## Per frame while the gun is offered: the light burst and the duck's fade.
func update_offer(delta: float) -> void:
	_sync_time_scale()
	_fade_loop(delta)
	if _burst_t >= 0.0:
		_burst_t += delta
		var u: float = _burst_t / maxf(_d.burst_seconds, 0.001)
		if _light != null:
			_light.light_energy = _bd.landed_light_energy + (_d.jackpot_burst_energy if _is_jackpot() else _d.burst_energy) * maxf(1.0 - u, 0.0)
		_set_bulbs(BulbMode.STEADY, 1.0 - clampf(u, 0.0, 1.0))
		if u >= 1.0:
			_burst_t = -1.0
			_set_bulbs(BulbMode.STEADY, 0.0)
	_update_upgrade(delta)
	_update_duck(delta, false)


## Per frame while the box is idle: the lever follows the hold, the duck fades out.
func update_idle(delta: float) -> void:
	_sync_time_scale()
	_update_lever(delta)
	_update_upgrade(delta)
	_update_duck(delta, false)


## True while the box must keep processing when idle (the lever is moving or the player is looking at the box, the
## idle loop is still ducked).
func wants_process() -> bool:
	return _running or _targeted or _upgrade_text_t >= 0.0 or _upgrade_flash_t >= 0.0 or absf(_lever_pos) > 0.002 or absf(_lever_vel) > 0.002 or _duck_level > 0.001


## Puts everything back to idle: lever, bulbs, label, overlays, voices, the idle loop's volume.
func reset() -> void:
	_running = false
	_result = null
	_lever_pos = 0.0
	_lever_vel = 0.0
	_lever_snap = false
	_apply_lever()
	_label.text = ""
	_label.visible = false
	_label.scale = Vector3.ONE
	_burst_t = -1.0
	_end_tease()
	_duck_tail = 0.0
	_duck_level = 0.0
	if _idle_voice != null:
		_idle_voice.volume_db = _idle_base_db
	if _loop_voice != null:
		_loop_voice.stop()
	_loop_fade_t = -1.0
	_set_bulbs(BulbMode.IDLE, 0.0)


## A luck upgrade was bought and is now at `level`: the chime on a sting voice, the upgrade's name and numeral on the
## cabinet's own label for a moment and the bulbs flashing in its colour. While the reels spin the bulb flash is skipped
## (the pull's own bulbs win), and while a result is shown (the offer's bulbs win); the text and the chime still play and the count and grade word are never touched.
func on_upgrade(upgrade: SlotUpgradeData, level: int) -> void:
	if upgrade == null:
		return
	_upgrade_color = upgrade.color
	_upgrade_label.text = upgrade.name_format.replace("{name}", upgrade.item_name).replace("{level}", upgrade.get_numeral(level))
	_upgrade_label.modulate = upgrade.color
	_upgrade_label.scale = Vector3.ONE * _d.upgrade_text_pop_scale
	_upgrade_label.visible = true
	_upgrade_text_t = 0.0
	_upgrade_flash_t = -1.0 if _running or _result != null else 0.0
	play_clip(_d.upgrade_clip, _d.upgrade_volume, 1.0, true)


## Sets the marquee's glow for the levels bought in total across the machine's upgrades (one step per level).
func set_marquee_level(total: int) -> void:
	if _marquee_mat == null or _d.marquee_energies.is_empty():
		return
	_marquee_mat.emission_energy_multiplier = _d.marquee_energies[clampi(total, 0, _d.marquee_energies.size() - 1)]


## Plays a clip once on a pooled positional voice on the SFX bus; pitch is multiplied by Engine.time_scale (and kept
## following it while the clip plays). sting true uses the voices reserved for stings.
func play_clip(clip: AudioStream, volume: float, pitch: float = 1.0, sting: bool = false) -> void:
	if clip == null or _voices.is_empty():
		return
	var voice: AudioStreamPlayer3D = _next_voice(sting)
	voice.stream = clip
	voice.volume_db = linear_to_db(maxf(volume, 0.0001))
	_base_pitch[voice] = pitch
	voice.pitch_scale = _scaled(pitch)
	voice.play()


## 0-1 strength of the tease (rises into the last reel, falls after it stops): the screen vignette reads this.
func get_tease_strength() -> float:
	return _tease_strength


## True while the tease runs (the strength above 0).
func is_tease_active() -> bool:
	return _tease_strength > 0.0


## True when this pull's last reel can still complete a winner line (decided at the buy).
func has_tease() -> bool:
	return _tease


## True when the teased reel lands the line (the tease hits).
func is_tease_hit() -> bool:
	return _tease_hit


## The counted lines and pairs this pull draws, each as its cells in order (full lines first, then pairs that are not
## inside a full line).
func get_pattern_items() -> Array[PackedInt32Array]:
	return _items


## Winner icons the count has reached so far.
func get_count() -> int:
	return _count_n


## Every pooled sound voice (probes check their bus).
func get_voices() -> Array[AudioStreamPlayer3D]:
	var out: Array[AudioStreamPlayer3D] = _voices.duplicate()
	if _loop_voice != null:
		out.append(_loop_voice)
	return out


## Seconds the lever (hold) follows, for tests: the lever's pull 0-1.
func get_lever_pull() -> float:
	return _lever_pos


## Moves the lever as the hold would (tests and captures; the interactor does it in play). Spring settles in update_idle.
func set_lever_target_for_test(pull: float) -> void:
	_lever_pos = pull
	_lever_snap = false
	_apply_lever()


## Ends the tease at once (landing, reset) and tells the vignette.
func _end_tease() -> void:
	var was: bool = _tease_strength > 0.0
	_tease_strength = 0.0
	if was:
		tease_changed.emit(false)


## A camera shake for a player near the machine: the strength falls off with the distance like the doors' shake.
func _on_shake_requested(strength: float, seconds: float) -> void:
	if _shake_entry == null or not is_inside_tree():
		return
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var distance: float = player.global_position.distance_to(global_position)
	var span: float = maxf(_d.shake_max_distance - _d.shake_full_distance, 0.01)
	var falloff: float = clampf(1.0 - (distance - _d.shake_full_distance) / span, 0.0, 1.0)
	var feel: GunFeel = player.find_child("GunFeel", true, false) as GunFeel
	if feel == null:
		return
	_shake_entry.shake_seconds = seconds
	feel.add_external_shake(_shake_entry, strength * falloff)


func _build_vignette() -> void:
	if _d.tease_vignette_shader == null:
		return
	_vignette = SlotTeaseVignette.new()
	add_child(_vignette)
	_vignette.setup(self, _d)


# ---- planning --------------------------------------------------------------------------------------

func _reels_count() -> int:
	return _bd.reel_count


func _winner_at(cell: int) -> bool:
	return _result.grid[cell] == _result.entry.gun.gun_id


## The cell of `line` on reel `reel`, or -1.
func _line_cell_at(line: PackedInt32Array, reel: int) -> int:
	for cell: int in line:
		if cell % _bd.reel_count == reel:
			return cell
	return -1


func _plan(result: SlotResult) -> void:
	var count: int = _bd.reel_count
	_stop_times = _bd.reel_stop_times.duplicate()
	while _stop_times.size() < count:
		_stop_times.append(_stop_times[_stop_times.size() - 1] + 0.5 if not _stop_times.is_empty() else 1.0)
	_first_pair = false
	_tease = false
	_tease_hit = false
	var last: int = count - 1
	for line: PackedInt32Array in _bd.lines:
		var open: bool = true
		for reel: int in last:
			var cell: int = _line_cell_at(line, reel)
			open = open and cell >= 0 and _winner_at(cell)
		if open and count >= 2:
			_tease = true
			var end_cell: int = _line_cell_at(line, last)
			_tease_hit = _tease_hit or (end_cell >= 0 and _winner_at(end_cell))
		if count >= 2:
			var c0: int = _line_cell_at(line, 0)
			var c1: int = _line_cell_at(line, 1)
			if c0 >= 0 and c1 >= 0 and _winner_at(c0) and _winner_at(c1):
				_first_pair = true
	if _tease:
		_stop_times[last] += _d.tease_extra_seconds
	_tease_start = _stop_times[maxi(last - 1, 0)]
	var last_stop: float = _stop_times[last]
	_items = _build_items(result.evaluation)
	var cells: int = _bd.reel_count * _bd.row_count
	_line_step_base = _d.jackpot_line_step_seconds if _is_jackpot() else _d.line_step_seconds
	var needed: float = cells * _d.count_step_seconds + _d.count_hold_seconds + _items.size() * _line_step_base + _d.grade_seconds
	_count_start = last_stop + _d.after_stops_seconds
	var extra: float = _d.plain_max_extra_seconds if result.grade == Gun.Grade.PLAIN else _d.max_extra_seconds
	var scale: float = clampf((_bd.roll_seconds + extra - _count_start) / maxf(needed, 0.001), _d.min_compress, 1.0)
	_count_step = _d.count_step_seconds * scale
	_count_hold = _d.count_hold_seconds * scale
	_item_step = _line_step_base * scale
	_grade_len = _d.grade_seconds * scale
	_item_start = _count_start + cells * _count_step + _count_hold
	_grade_start = _item_start + _items.size() * _item_step
	_end = minf(_grade_start + _grade_len, _bd.roll_seconds + extra)
	_grade_start = minf(_grade_start, _end)
	_plan_near_miss(result)


func _build_items(ev: SlotEvaluation) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	if ev == null:
		return out
	for line_index: int in ev.full_lines:
		out.append(_bd.lines[line_index])
	for pair: Vector2i in ev.pairs:
		var inside: bool = false
		for line_index: int in ev.full_lines:
			var line: PackedInt32Array = _bd.lines[line_index]
			inside = inside or (line.has(pair.x) and line.has(pair.y))
		if not inside:
			out.append(PackedInt32Array([pair.x, pair.y]))
	return out


## A stronger-tier gun short of the winner's count by near_miss_icons_short flickers once at its last cell.
func _plan_near_miss(result: SlotResult) -> void:
	_near_cells = PackedInt32Array()
	_near_trigger = -1
	var counts: Dictionary[StringName, int] = {}
	for id: StringName in result.grid:
		counts[id] = counts.get(id, 0) + 1
	var best_tier: int = result.tier
	var best_id: StringName = &""
	for id: StringName in counts:
		var tier: int = _bd.get_tier_of(id)
		if id != result.entry.gun.gun_id and tier > best_tier and counts[id] == result.winner_count - _d.near_miss_icons_short and counts[id] > 0:
			best_tier = tier
			best_id = id
	if best_id == &"":
		return
	for cell: int in result.grid.size():
		if result.grid[cell] == best_id:
			_near_cells.append(cell)
			_near_trigger = cell
	var tier_data: GunTier = _bd.get_tier(best_tier)
	_near_color = tier_data.color if tier_data != null else Color.WHITE
	_near_color.a = _d.near_miss_alpha


# ---- cues ------------------------------------------------------------------------------------------

func _on_reel_stopped(reel: int) -> void:
	if not _running:
		return
	var bright: bool = _first_pair and reel >= 1
	var pitch: float = _d.stop_pitch_start + _d.stop_pitch_step * reel
	play_clip(_d.stop_clip, _d.stop_bright_volume if bright else _d.stop_volume, pitch * (_d.stop_bright_pitch if bright else 1.0))
	if reel == _bd.reel_count - 1 and _tease and not _tease_hit:
		play_clip(_d.release_clip, _d.release_volume, 1.0)


func _on_icon_passed(_reel: int, ratio: float) -> void:
	if _running:
		play_clip(_d.tick_clip, _d.tick_volume, lerpf(_d.tick_pitch_slow, _d.tick_pitch_fast, ratio))


func _update_loop() -> void:
	if _loop_voice == null or not _loop_voice.playing:
		return
	if _reels.is_spinning():
		_loop_voice.pitch_scale = _scaled(lerpf(_d.spin_loop_pitch_slow, _d.spin_loop_pitch_fast, _reels.get_speed_ratio()))
	elif _loop_fade_t < 0.0:
		_loop_fade_t = 0.0


## Fades the spin loop out over spin_loop_fade_seconds, then stops it.
func _fade_loop(delta: float) -> void:
	if _loop_fade_t < 0.0 or _loop_voice == null:
		return
	_loop_fade_t += delta
	var u: float = _loop_fade_t / maxf(_d.spin_loop_fade_seconds, 0.001)
	if u >= 1.0:
		_loop_voice.stop()
		_loop_fade_t = -1.0
	else:
		_loop_voice.volume_db = linear_to_db(maxf(_d.spin_loop_volume * (1.0 - u), 0.0001))


## When Engine.time_scale changed, re-pitches every playing voice from its base pitch.
func _sync_time_scale() -> void:
	if Engine.time_scale == _last_time_scale:
		return
	_last_time_scale = Engine.time_scale
	for voice: AudioStreamPlayer3D in _base_pitch:
		if voice.playing and voice != _loop_voice:
			voice.pitch_scale = _scaled(_base_pitch[voice])


func _update_tease(age: float) -> void:
	var before: float = _tease_strength
	if not _tease:
		return
	var last_stop: float = _stop_times[_bd.reel_count - 1]
	if age < _tease_start:
		_tease_strength = 0.0
	elif age < last_stop:
		_tease_strength = clampf((age - _tease_start) / maxf(_d.tease_fade_in_seconds, 0.001), 0.0, 1.0)
		if _next_beat <= age:
			# One thump per frame, then the next beat on the grid (a long frame skips the thumps it missed).
			play_clip(_d.tease_clip, _d.tease_volume, _d.tease_beat_pitch)
			var beat: float = maxf(_d.tease_beat_seconds, 0.05)
			_next_beat = _tease_start + (floorf((age - _tease_start) / beat) + 1.0) * beat
	elif _tease_hit:
		_tease_strength = 0.0
	else:
		_tease_strength = 1.0 - clampf((age - last_stop) / maxf(_d.tease_fade_out_seconds, 0.001), 0.0, 1.0)
	if (before > 0.0) != (_tease_strength > 0.0):
		tease_changed.emit(_tease_strength > 0.0)


func _update_count(age: float, delta: float) -> void:
	var cells: int = _bd.reel_count * _bd.row_count
	while _count_next < cells and _count_start + _count_next * _count_step <= age:
		_reveal(_count_next)
		_count_next += 1
	if _count_next >= cells and age >= _count_start + cells * _count_step:
		_clear_cursor(cells - 1)
	if _flicker_t >= 0.0:
		_flicker_t += delta
		var u: float = _flicker_t / maxf(_d.near_miss_flicker_seconds, 0.001)
		var on: bool = u < 1.0 and sin(TAU * _d.near_miss_flicker_blinks * u) > 0.0
		for cell: int in _near_cells:
			_reels.set_overlay(cell, _near_color if on else Color(0.0, 0.0, 0.0, 0.0))
		if u >= 1.0:
			_flicker_t = -1.0


## The highlight reaches a cell: a winner lights in the tier colour with a rising tick and the counter climbs; any
## other icon dims.
func _reveal(cell: int) -> void:
	_clear_cursor(cell - 1)
	if _winner_at(cell):
		_count_n += 1
		var overlay: Color = _tier_color
		overlay.a = _d.count_overlay_alpha
		_reels.set_cell_look(cell, _bd.icon_win_brightness, _d.count_win_plate_alpha)
		_reels.set_overlay(cell, overlay)
		play_clip(_d.count_clip, _d.count_volume, _d.count_pitch_start + _d.count_pitch_step * (_count_n - 1))
		_label.text = _d.count_format.replace("{gun}", _result.entry.gun.display_name.to_upper()).replace("{n}", str(_count_n))
		_label.modulate = _tier_color
		_label.visible = true
	else:
		_reels.set_cell_look(cell, _d.count_dim_brightness, _bd.plate_lose_alpha)
		_reels.set_overlay(cell, _d.count_cursor_color)
	if cell == _near_trigger:
		_flicker_t = 0.0


func _clear_cursor(cell: int) -> void:
	if cell >= 0 and cell < _result.grid.size() and not _winner_at(cell):
		_reels.set_overlay(cell, Color(0.0, 0.0, 0.0, 0.0))


func _update_pattern(age: float) -> void:
	while _item_next < _items.size() and age >= _item_start + _item_next * _item_step:
		if _item_active >= 0:
			_finish_item(_item_active)
		_item_active = _item_next
		play_clip(_d.line_clip, _d.jackpot_line_volume if _is_jackpot() else _d.line_volume, _d.line_pitch_start + _d.line_pitch_step * _item_next)
		_item_next += 1
	if _item_active < 0:
		return
	var local: float = age - (_item_start + _item_active * _item_step)
	if local >= _item_step:
		_finish_item(_item_active)
		_item_active = -1
		return
	var cells: PackedInt32Array = _items[_item_active]
	var bar_color: Color = _line_color().lerp(Color.WHITE, _d.bar_whiten)
	bar_color.a = _d.bar_alpha
	_reels.set_bar(_item_active, cells[0], cells[cells.size() - 1], local / maxf(_item_step * _d.bar_draw_share, 0.001), bar_color)
	var pulse: float = absf(sin(PI * _d.cell_pulse_swings * local / maxf(_item_step, 0.001)))
	var overlay: Color = _line_color()
	overlay.a = lerpf(_d.count_overlay_alpha, _d.cell_pulse_alpha, pulse)
	for cell: int in cells:
		_reels.set_overlay(cell, overlay)


func _finish_item(index: int) -> void:
	var cells: PackedInt32Array = _items[index]
	var bar_color: Color = _line_color().lerp(Color.WHITE, _d.bar_whiten)
	bar_color.a = _d.bar_alpha
	_reels.set_bar(index, cells[0], cells[cells.size() - 1], 1.0, bar_color)
	var overlay: Color = _line_color()
	overlay.a = _d.count_overlay_alpha
	for cell: int in cells:
		_reels.set_overlay(cell, overlay)


func _update_grade(age: float, delta: float) -> void:
	if not _grade_shown and age >= _grade_start:
		_grade_shown = true
		if _item_active >= 0:
			_finish_item(_item_active)
			_item_active = -1
		var grade: int = int(_result.grade)
		_label.text = _d.jackpot_word if _is_jackpot() else (_bd.grade_names[grade] if grade < _bd.grade_names.size() else "")
		_label.modulate = _grade_color
		_label.visible = true
		_pop_t = 0.0
		if _is_jackpot() and _d.jackpot_clip != null:
			play_clip(_d.jackpot_clip, _d.jackpot_volume, 1.0, true)
			_burst_particles()
		elif grade < _d.grade_clips.size():
			play_clip(_d.grade_clips[grade], _d.grade_volume, _d.grade_pitch_by_grade[grade] if grade < _d.grade_pitch_by_grade.size() else 1.0, true)
		var strength: float = _d.shake_strength_by_grade[grade] if grade < _d.shake_strength_by_grade.size() else 0.0
		var seconds: float = _d.shake_seconds_by_grade[grade] if grade < _d.shake_seconds_by_grade.size() else 0.0
		grade_shown.emit(_result.grade)
		if strength > 0.0:
			shake_requested.emit(strength, seconds)
	if _pop_t >= 0.0:
		_pop_t += delta
		var u: float = clampf(_pop_t / maxf(_d.jackpot_pop_seconds if _is_jackpot() else _d.grade_pop_seconds, 0.001), 0.0, 1.0)
		var jackpot: bool = _is_jackpot()
		var from_scale: float = _d.jackpot_pop_scale if jackpot else _d.grade_pop_scale
		var s: float = lerpf(from_scale, 1.0, 1.0 - (1.0 - u) * (1.0 - u))
		_label.scale = Vector3.ONE * s * (_d.jackpot_word_scale if jackpot else 1.0)
		if u >= 1.0:
			_pop_t = -1.0


# ---- upgrades --------------------------------------------------------------------------------------

## Per frame: the upgrade text's pop and fade, and the bulb flash (not while a pull runs).
func _update_upgrade(delta: float) -> void:
	if _upgrade_text_t >= 0.0:
		_upgrade_text_t += delta
		var total: float = _d.upgrade_text_seconds + _d.upgrade_text_fade_seconds
		if _upgrade_text_t >= total:
			_upgrade_text_t = -1.0
			_upgrade_label.visible = false
		else:
			var u: float = clampf(_upgrade_text_t / maxf(_d.upgrade_text_pop_seconds, 0.001), 0.0, 1.0)
			_upgrade_label.scale = Vector3.ONE * lerpf(_d.upgrade_text_pop_scale, 1.0, 1.0 - (1.0 - u) * (1.0 - u))
			var m: Color = _upgrade_label.modulate
			m.a = 1.0 - clampf((_upgrade_text_t - _d.upgrade_text_seconds) / maxf(_d.upgrade_text_fade_seconds, 0.001), 0.0, 1.0)
			_upgrade_label.modulate = m
	if _upgrade_flash_t < 0.0:
		return
	if _running or _result != null:
		_upgrade_flash_t = -1.0
		return
	_upgrade_flash_t += delta
	var f: float = _upgrade_flash_t / maxf(_d.upgrade_flash_seconds, 0.001)
	if f >= 1.0:
		_upgrade_flash_t = -1.0
		_set_bulbs(BulbMode.STEADY if _result != null else BulbMode.IDLE, 0.0)
	else:
		_set_bulbs(BulbMode.UPGRADE, f)


func _build_upgrade_label() -> void:
	_upgrade_label = Label3D.new()
	_upgrade_label.pixel_size = _d.upgrade_label_pixel_size
	_upgrade_label.font_size = _d.upgrade_label_font_size
	_upgrade_label.outline_size = _d.upgrade_label_outline_size
	_upgrade_label.position = _d.upgrade_label_position - position
	_upgrade_label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_upgrade_label.visible = false
	add_child(_upgrade_label)


## Copies the marquee's material so its glow belongs to this machine, and sets the level-0 glow.
func _build_marquee() -> void:
	if _box.marquee_glow == null or _d.marquee_energies.is_empty():
		return
	var mesh: MeshInstance3D = _box.marquee_glow
	var source: StandardMaterial3D = mesh.get_surface_override_material(0) as StandardMaterial3D if mesh != null else null
	if source == null:
		return
	_marquee_mat = source.duplicate() as StandardMaterial3D
	mesh.set_surface_override_material(0, _marquee_mat)
	set_marquee_level(0)


# ---- bulbs -----------------------------------------------------------------------------------------

func _update_bulbs(age: float) -> void:
	var last_stop: float = _stop_times[_bd.reel_count - 1]
	if _is_jackpot() and age >= _item_start and age < _end:
		_set_bulbs(BulbMode.FLASH, age)
	elif _grade_shown and _result.grade == Gun.Grade.PLAIN and age < _grade_start + _d.plain_dim_seconds:
		_set_bulbs(BulbMode.DIM, age)
	elif age >= last_stop:
		_set_bulbs(BulbMode.STEADY, 0.0)
	elif _tease and age >= _tease_start:
		_set_bulbs(BulbMode.TEASE, age)
	else:
		_set_bulbs(BulbMode.CHASE, age)


## Lights the bulbs for a mode. `t` is the roll age (CHASE, TEASE) or the burst's extra share 0-1 (STEADY).
func _set_bulbs(mode: BulbMode, t: float) -> void:
	var color: Color = _d.bulb_idle_color
	match mode:
		BulbMode.CHASE:
			color = _d.bulb_chase_color
		BulbMode.TEASE:
			color = _d.tease_color
		BulbMode.STEADY:
			color = (_grade_color if _is_jackpot() else _tier_color) if _result != null else _d.bulb_idle_color
		BulbMode.FLASH:
			color = _grade_color
		BulbMode.DIM:
			color = _tier_color
		BulbMode.UPGRADE:
			color = _upgrade_color
	if color != _bulb_color:
		_bulb_color = color
		for m: StandardMaterial3D in _bulb_mats:
			m.albedo_color = color * 0.35
			m.emission = color
	var n: int = _bulbs.size()
	for i: int in n:
		var e: float = _d.bulb_idle_energy
		match mode:
			BulbMode.CHASE:
				var head: float = fmod(t * _d.bulb_chase_speed, float(n))
				var behind: float = fposmod(head - float(i), float(n))
				e = lerpf(_d.bulb_chase_floor, _d.bulb_chase_energy, clampf(1.0 - behind / maxf(_d.bulb_chase_tail, 0.01), 0.0, 1.0))
			BulbMode.TEASE:
				var u: float = fposmod(t - _tease_start, maxf(_d.tease_beat_seconds, 0.05)) / maxf(_d.tease_beat_seconds, 0.05)
				e = lerpf(_d.tease_min_energy, _d.bulb_chase_energy, exp(-u * 7.0) + 0.5 * exp(-absf(u - 0.28) * 22.0))
			BulbMode.STEADY:
				e = _d.bulb_win_energy + _d.burst_energy * 0.3 * t
			BulbMode.DIM:
				e = _d.bulb_dim_energy
			BulbMode.FLASH:
				# Each bulb flashes on its own phase, so the ring crackles instead of chasing.
				var phase: float = fposmod(t * _d.jackpot_flash_hz + fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0), 1.0)
				e = _d.jackpot_flash_energy if phase < 0.5 else _d.jackpot_flash_floor
			BulbMode.UPGRADE:
				# t is the flash's 0-1 progress: blinks that fade out, the off half-beat at a quarter of the peak.
				var beat: float = fposmod(t * _d.upgrade_flash_blinks, 1.0)
				e = lerpf(_d.bulb_idle_energy, _d.upgrade_flash_energy, (1.0 - t) * (1.0 if beat < 0.5 else 0.25))
		if absf(e - _bulb_energy[i]) > 0.02:
			_bulb_energy[i] = e
			_bulb_mats[i].emission_energy_multiplier = e


## True when the pull being played is an Overdose jackpot.
func _is_jackpot() -> bool:
	return _result != null and _result.grade == Gun.Grade.JACKPOT


## The colour of the counted lines' cells and bars: the Overdose colour on a jackpot, else the tier colour.
func _line_color() -> Color:
	return _grade_color if _is_jackpot() else _tier_color


## Builds the pooled particle burst once (one-shot, not emitting); a jackpot restarts it.
func _build_particles() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * _d.particle_size
	quad.material = mat
	_particles = CPUParticles3D.new()
	_particles.mesh = quad
	_particles.amount = _d.particle_count
	_particles.one_shot = true
	_particles.explosiveness = 1.0
	_particles.emitting = false
	_particles.lifetime = _d.particle_life
	_particles.direction = Vector3(0.0, 0.0, -1.0)
	_particles.spread = _d.particle_spread_degrees
	_particles.initial_velocity_min = _d.particle_speed_min
	_particles.initial_velocity_max = _d.particle_speed_max
	_particles.gravity = _d.particle_gravity
	_particles.position = _d.particle_origin - position
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var color: Color = _d.grade_colors[mini(int(Gun.Grade.JACKPOT), _d.grade_colors.size() - 1)] if not _d.grade_colors.is_empty() else Color.WHITE
	_particles.color = Color(color.r * _d.particle_brightness, color.g * _d.particle_brightness, color.b * _d.particle_brightness, 1.0)
	add_child(_particles)


## Restarts the pooled particle burst (a jackpot's grade word).
func _burst_particles() -> void:
	if _particles != null:
		_particles.restart()
		_particles.emitting = true


# ---- lever -----------------------------------------------------------------------------------------

func _update_lever(delta: float) -> void:
	var target: float = 0.0
	var follow: bool = _targeted and _box.get_state() == WeaponBox.State.IDLE and _interactor != null and is_instance_valid(_interactor) and _interactor.get_target() == _box
	if follow:
		target = pow(_interactor.get_hold_progress(), _d.lever_resistance_power)
	if follow and target > 0.0:
		_lever_snap = false
	var k: float = _d.lever_snap_stiffness if _lever_snap else _d.lever_follow_stiffness
	var c: float = _d.lever_snap_damping if _lever_snap else _d.lever_follow_damping
	var left: float = delta
	while left > 0.0:
		var h: float = minf(left, 0.01)
		_lever_vel += (k * (target - _lever_pos) - c * _lever_vel) * h
		_lever_pos += _lever_vel * h
		left -= h
	if target == 0.0 and absf(_lever_pos) < 0.002 and absf(_lever_vel) < 0.01:
		_lever_pos = 0.0
		_lever_vel = 0.0
		_lever_snap = false
	_apply_lever()


func _apply_lever() -> void:
	if _rod == null or absf(_lever_pos - _lever_drawn) < 0.0005 and _lever_pos != 0.0:
		return
	_lever_drawn = _lever_pos
	var angle: float = -deg_to_rad(_d.lever_pull_degrees) * _lever_pos
	var pivot: Transform3D = Transform3D(Basis.IDENTITY, _rod_base)
	var swing: Transform3D = pivot * Transform3D(Basis(Vector3.RIGHT, angle), Vector3.ZERO) * pivot.affine_inverse()
	_rod.transform = swing * _rod_rest
	if _knob != null:
		_knob.transform = swing * _knob_rest


## The lever while the machine is working: springs back (the snap) and settles; called by update during a pull too.
func update_lever_only(delta: float) -> void:
	_update_lever(delta)


func _find_lever() -> void:
	_rod = _box.get_node_or_null(_d.lever_rod_path) as Node3D
	_knob = _box.get_node_or_null(_d.lever_knob_path) as Node3D
	if _rod == null:
		return
	_rod_rest = _rod.transform
	# A plain cylinder rod has its origin in the middle, so it swings from half its height below; a lever model (story
	# 071, slot_lever.glb) has its origin at the foot of the rod and swings from there.
	var half: float = 0.0
	if _rod is MeshInstance3D and (_rod as MeshInstance3D).mesh is CylinderMesh:
		half = ((_rod as MeshInstance3D).mesh as CylinderMesh).height * 0.5
	_rod_base = _rod_rest.origin - _rod_rest.basis.y.normalized() * half
	if _knob != null:
		_knob_rest = _knob.transform


## Finds the Interactor through the player group and the data's path (no tree walk).
func _find_interactor() -> void:
	if not is_inside_tree():
		return
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player != null:
		_bind_interactor(player.get_node_or_null(_d.interactor_path) as Interactor)


## An Interactor that enters the tree later (a new player) is bound when it appears.
func _on_node_added(node: Node) -> void:
	if node is Interactor and (_interactor == null or not is_instance_valid(_interactor)):
		_bind_interactor(node as Interactor)


func _bind_interactor(interactor: Interactor) -> void:
	if interactor == null or interactor == _interactor:
		return
	_interactor = interactor
	_interactor.target_changed.connect(_on_target_changed)
	_interactor.tree_exiting.connect(_on_interactor_leaving)


func _on_interactor_leaving() -> void:
	_interactor = null
	_targeted = false


func _on_target_changed(station: BuyStation) -> void:
	_targeted = station == _box
	if _targeted:
		_box.set_process(true)


# ---- sound mix -------------------------------------------------------------------------------------

func _update_duck(delta: float, active: bool) -> void:
	var target: float = 0.0
	if active or _duck_tail > 0.0:
		target = 1.0
	_duck_tail = maxf(_duck_tail - delta, 0.0)
	var before: float = _duck_level
	_duck_level = move_toward(_duck_level, target, delta / maxf(_d.duck_fade_seconds, 0.001))
	if _idle_voice != null and _duck_level != before:
		_idle_voice.volume_db = _idle_base_db + _d.duck_db * _duck_level


func _scaled(pitch: float) -> float:
	return maxf(pitch * clampf(Engine.time_scale, 0.1, 4.0), 0.01)


func _next_voice(sting: bool) -> AudioStreamPlayer3D:
	var reserved: int = clampi(_d.sting_voice_count, 0, maxi(_voices.size() - 1, 0))
	var first: int = 0 if sting else reserved
	var last: int = reserved if sting else _voices.size()
	if sting and reserved == 0:
		first = 0
		last = _voices.size()
	for i: int in range(first, last):
		if not _voices[i].playing:
			return _voices[i]
	_voice_next = first + (_voice_next + 1) % (last - first)
	return _voices[_voice_next]


func _make_voice() -> AudioStreamPlayer3D:
	var v: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	v.bus = _bd.sound_bus
	v.unit_size = _bd.sound_unit_size
	v.max_distance = _bd.sound_max_distance
	add_child(v)
	return v


func _build_voices() -> void:
	for i: int in _d.voice_pool_size:
		_voices.append(_make_voice())
	_loop_voice = _make_voice()


func _build_bulbs() -> void:
	var hx: float = _d.bulb_ring_half_size.x
	var hy: float = _d.bulb_ring_half_size.y
	var perimeter: float = 4.0 * (hx + hy)
	var lean: float = deg_to_rad(_bd.reel_window_lean_degrees)
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = _d.bulb_radius
	mesh.height = _d.bulb_radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	for i: int in _d.bulb_count:
		var s: float = perimeter * float(i) / float(_d.bulb_count)
		var p: Vector2
		if s < 2.0 * hx:
			p = Vector2(-hx + s, hy)
		elif s < 2.0 * hx + 2.0 * hy:
			p = Vector2(hx, hy - (s - 2.0 * hx))
		elif s < 4.0 * hx + 2.0 * hy:
			p = Vector2(hx - (s - 2.0 * hx - 2.0 * hy), -hy)
		else:
			p = Vector2(-hx, -hy + (s - 4.0 * hx - 2.0 * hy))
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.albedo_color = _d.bulb_idle_color * 0.35
		mat.emission = _d.bulb_idle_color
		mat.emission_energy_multiplier = _d.bulb_idle_energy
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The ring lies in the window's plane: up the plane the window leans back (+Z) by its lean (story 071).
		mi.position = _d.bulb_ring_center + Vector3(p.x, p.y * cos(lean), p.y * sin(lean)) - position
		add_child(mi)
		_bulbs.append(mi)
		_bulb_mats.append(mat)
		_bulb_energy.append(_d.bulb_idle_energy)
	_bulb_color = _d.bulb_idle_color


func _build_label() -> void:
	_label = Label3D.new()
	_label.pixel_size = _d.label_pixel_size
	_label.font_size = _d.label_font_size
	_label.outline_size = _d.label_outline_size
	_label.position = _d.label_position - position
	_label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_label.visible = false
	_label.text = ""
	add_child(_label)


func _exit_tree() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
