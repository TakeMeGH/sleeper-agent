class_name SlotCuesData
extends Resource
## Every value of the slot machine's feel layer (story 031): the lever, the spin, the stops, the tease, the count and
## pattern cues, the landing stings and the sound mix. Read by SlotCues and SlotReels; lives in
## assets/data/economy/slot_cues.tres and is referenced from WeaponBoxData.cues.

@export_group("Lever")
## Cabinet node names (relative to the box) of the lever rod and knob that follow the hold.
## Path from the player node (group "player") to the Interactor whose hold the lever follows.
@export var interactor_path: NodePath = ^"Head/Camera3D/Interactor"
@export var lever_rod_path: NodePath = ^"LeverRod"
@export var lever_knob_path: NodePath = ^"LeverKnob"
## Degrees the lever tips toward the player at a full hold.
@export var lever_pull_degrees: float = 70.0
## Exponent of the hold's progress: above 1 the lever pulls slowly at first, "against resistance".
@export var lever_resistance_power: float = 1.7
## Spring of the lever while following the hold, and after the buy while it snaps back (1/s^2, 1/s).
@export var lever_follow_stiffness: float = 260.0
@export var lever_follow_damping: float = 26.0
@export var lever_snap_stiffness: float = 520.0
@export var lever_snap_damping: float = 8.0

@export_group("Spin")
## Seconds the last reel keeps spinning longer in a tease.
@export var tease_extra_seconds: float = 1.0
## A reel slows over this many seconds before it stops, down to this share of full speed.
@export var stop_slow_seconds: float = 0.3
@export_range(0.01, 1.0, 0.01) var stop_slow_factor: float = 0.3
## The same for the teased last reel (it slows on its own, longer and further).
@export var tease_slow_seconds: float = 1.1
@export_range(0.01, 1.0, 0.01) var tease_slow_factor: float = 0.1
## A stopping reel dips this many metres past its place and settles back over settle_seconds in this many swings.
@export var stop_overshoot: float = 0.035
@export var stop_settle_seconds: float = 0.28
@export var stop_settle_swings: float = 1.5
## Opacity of an icon while its reel spins (the blur).
@export_range(0.0, 1.0, 0.01) var spin_icon_alpha: float = 0.7
## Seconds after the last stop before the count starts (the last settle).
@export var after_stops_seconds: float = 0.2

@export_group("Budget")
## Most seconds the cues may run past the pull's roll_seconds before the offer starts (any grade), and for a plain pull.
@export var max_extra_seconds: float = 2.0
@export var plain_max_extra_seconds: float = 1.0
## The count and pattern steps shrink to fit the budget, but never below this share of their data length.
@export_range(0.1, 1.0, 0.05) var min_compress: float = 0.4

@export_group("Count")
## Seconds the highlight stays on each of the 9 cells, and the hold on the final number.
@export var count_step_seconds: float = 0.09
@export var count_hold_seconds: float = 0.2
## Counter text: {gun} is the winner's name (upper case), {n} the count so far.
@export var count_format: String = "{gun} ×{n}"
@export var count_cursor_color: Color = Color(1.0, 1.0, 1.0, 0.35)
## Brightness of an icon that is not the winner once the highlight has passed it.
@export_range(0.0, 1.0, 0.01) var count_dim_brightness: float = 0.3
@export_range(0.0, 1.0, 0.01) var count_win_plate_alpha: float = 0.75
@export_range(0.0, 1.0, 0.01) var count_overlay_alpha: float = 0.35
## Pitch of the first count tick and the rise per winner icon.
@export var count_pitch_start: float = 0.9
@export var count_pitch_step: float = 0.07
## Near miss: a stronger-tier gun with this many icons fewer than the winner flickers once (seconds, blinks).
@export var near_miss_icons_short: int = 1
@export var near_miss_flicker_seconds: float = 0.26
@export var near_miss_flicker_blinks: float = 2.0
@export_range(0.0, 1.0, 0.01) var near_miss_alpha: float = 0.6

@export_group("Pattern")
## Seconds each counted line or pair takes to draw, and the share of it spent growing the bar.
@export var line_step_seconds: float = 0.34
@export_range(0.05, 1.0, 0.05) var bar_draw_share: float = 0.45
## Thickness of the bar in metres and how many bars are pooled (more lines than that reuse the oldest).
@export var bar_thickness: float = 0.05
@export var bar_pool_size: int = 8
@export var bar_alpha: float = 0.9
## Share the bar is whitened from the tier colour, so it stands out from the lit cells under it.
@export_range(0.0, 1.0, 0.05) var bar_whiten: float = 0.7
## Overlay pulse on the line's cells: swings during the step and peak opacity.
@export var cell_pulse_swings: float = 2.0
@export_range(0.0, 1.0, 0.01) var cell_pulse_alpha: float = 0.55
## Chime pitch of the first line and the rise per line.
@export var line_pitch_start: float = 1.0
@export var line_pitch_step: float = 0.12
## Seconds the grade word shows before the offer starts, and its pop: scale it starts at and the seconds to settle.
@export var grade_seconds: float = 0.5
@export var grade_pop_scale: float = 1.7
@export var grade_pop_seconds: float = 0.18
## Counter / grade word colour per grade (plain, pair, line, jackpot).
@export var grade_colors: PackedColorArray = PackedColorArray([Color(0.7, 0.7, 0.7), Color(0.4, 1.0, 0.55), Color(1.0, 0.85, 0.3), Color(1.0, 0.12, 0.38)])
## Camera shake the grade word asks for (strength, seconds), per grade; 0 = none. Story 031 part B plays it.
@export var shake_strength_by_grade: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.5, 1.0])
@export var shake_seconds_by_grade: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.25, 0.8])
## A plain pull: seconds the bulbs dim.
@export var plain_dim_seconds: float = 0.5
## Pitch of the grade sting per grade (the jackpot reuses the line sting for now).
@export var grade_pitch_by_grade: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.15])

@export_group("Tease")
## The tease fades in from the moment the last reel is the only one left, and out over tease_fade_out after it stops.
@export var tease_fade_in_seconds: float = 0.4
@export var tease_fade_out_seconds: float = 0.3
## Seconds between heartbeat thumps, and the pitch of the thump (below 1 = lower).
@export var tease_beat_seconds: float = 0.75
@export var tease_beat_pitch: float = 0.95
@export var tease_color: Color = Color(1.0, 0.1, 0.08)
@export var tease_min_energy: float = 0.15

@export_group("Tease vignette")
## The light screen vignette while the tease runs (SlotTeaseVignette): a tiny radial shader, its colour, the peak opacity,
## the radii (0 = centre, 1 = the edge midpoints; the light fades in between) and the canvas layer (below the heart-rate
## vignette's layer 2 on purpose: it never covers it).
@export var tease_vignette_shader: Shader
@export var tease_vignette_color: Color = Color(0.85, 0.02, 0.02, 1.0)
@export_range(0.0, 1.0, 0.01) var tease_vignette_max_alpha: float = 0.28
@export var tease_vignette_inner_radius: float = 0.55
@export var tease_vignette_outer_radius: float = 1.3
@export var tease_vignette_layer: int = 1
## Tease strength (0-1) below which the vignette shows nothing; above it the strength is rescaled to 0-1.
@export_range(0.0, 0.95, 0.01) var tease_vignette_threshold: float = 0.05
## Story 014's vignette intensity (0-1) at which this one starts to give way and at which it is gone.
@export_range(0.0, 1.0, 0.01) var tease_vignette_heart_fade_start: float = 0.15
@export_range(0.0, 1.0, 0.01) var tease_vignette_heart_fade_end: float = 0.6

@export_group("Shake")
## Camera shake of the grade word on its own channel (GunFeel.add_external_shake): only the shake_* values are used
## (the seconds come from shake_seconds_by_grade, the strength from shake_strength_by_grade times the distance falloff).
@export var shake_feel: GunFeelData
## Full strength within this many metres of the machine, fading to none at shake_max_distance.
@export var shake_full_distance: float = 4.0
@export var shake_max_distance: float = 12.0

@export_group("Bulbs")
## Bulbs around the reel frame: how many, the half size of the rectangle they ring (box-local), its centre, depth and bulb radius.
@export var bulb_count: int = 26
@export var bulb_ring_center: Vector3 = Vector3(0.0, 1.05, -0.36)
@export var bulb_ring_half_size: Vector2 = Vector2(0.455, 0.405)
@export var bulb_radius: float = 0.014
@export var bulb_idle_color: Color = Color(1.0, 0.8, 0.35)
@export var bulb_idle_energy: float = 0.5
@export var bulb_chase_color: Color = Color(1.0, 0.85, 0.3)
@export var bulb_chase_energy: float = 4.0
@export var bulb_chase_floor: float = 0.08
## Chase speed in bulbs per second and the length of the bright tail in bulbs.
@export var bulb_chase_speed: float = 22.0
@export var bulb_chase_tail: float = 6.0
@export var bulb_win_energy: float = 3.0
@export var bulb_dim_energy: float = 0.05

@export_group("Landing")
## Brightest tier index (0-based) at which the cabinet bursts with light, the burst's extra light energy and its seconds.
@export var burst_min_tier: int = 4
@export var burst_energy: float = 14.0
@export var burst_seconds: float = 0.9

@export_group("Counter label")
## Where the counter ("{gun} ×{n}") and the grade word sit, in machine space: the middle of the header band.
@export var label_position: Vector3 = Vector3(0.0, 1.745, -0.33)
@export var label_pixel_size: float = 0.0016
@export var label_font_size: int = 60
@export var label_outline_size: int = 12

@export_group("Overlays")
## Depth (m toward the viewer) of the highlight overlay and of the bars in front of the reel window centre.
@export var overlay_depth: float = 0.012
@export var bar_depth: float = 0.016

@export_group("Sound mix")
@export var voice_pool_size: int = 10
## Voices at the front of the pool kept for stings (lever, grade, tier) so ticks and thumps never steal them.
@export var sting_voice_count: int = 2
## Seconds the spin loop fades out when the reels stop.
@export var spin_loop_fade_seconds: float = 0.25
## The idle loop's drop (dB) while the machine's cues play, the seconds the duck takes to fade, and the seconds it
## stays after the landing sting.
@export var duck_db: float = -14.0
@export var duck_fade_seconds: float = 0.25
@export var duck_tail_seconds: float = 1.2
@export var lever_clip: AudioStream
@export var lever_volume: float = 0.8
@export var spin_loop_clip: AudioStream
@export var spin_loop_volume: float = 0.35
## Spin loop pitch at a standstill and at full speed.
@export var spin_loop_pitch_slow: float = 0.7
@export var spin_loop_pitch_fast: float = 1.0
@export var tick_clip: AudioStream
@export var tick_volume: float = 0.35
@export var tick_pitch_slow: float = 0.75
@export var tick_pitch_fast: float = 1.1
@export var stop_clip: AudioStream
@export var stop_volume: float = 0.8
## Clunk pitch of reel 0 and the rise per reel; the multiplier and volume when the first two reels make a winner pair.
@export var stop_pitch_start: float = 0.85
@export var stop_pitch_step: float = 0.15
@export var stop_bright_pitch: float = 1.3
@export var stop_bright_volume: float = 1.0
@export var tease_clip: AudioStream
@export var tease_volume: float = 0.9
@export var release_clip: AudioStream
@export var release_volume: float = 0.6
@export var count_clip: AudioStream
@export var count_volume: float = 0.5
@export var line_clip: AudioStream
@export var line_volume: float = 0.7
## Grade stings (plain, pair, line, jackpot) and tier stings (T1 to T5).
@export var grade_clips: Array[AudioStream] = []
@export var grade_volume: float = 0.8
@export var tier_clips: Array[AudioStream] = []
@export var tier_volumes: PackedFloat32Array = PackedFloat32Array([0.6, 0.7, 0.8, 0.9, 1.0])


@export_group("Jackpot")
## Story 032: the Overdose jackpot on the cabinet. The jackpot's colour is grade_colors[3], set equal to overdose_feel.color
## (assets/data/weapons/overdose_feel.tres) in slot_cues.tres.
## The word that fills the cabinet, its size multiplier over the other grade words, and its pop (start scale, seconds).
@export var jackpot_word: String = "OVERDOSE"
@export var jackpot_word_scale: float = 1.8
@export var jackpot_pop_scale: float = 2.8
@export var jackpot_pop_seconds: float = 0.35
## Seconds each counted line takes to draw on a jackpot (shorter than line_step_seconds) and the chime's volume.
@export var jackpot_line_step_seconds: float = 0.17
@export var jackpot_line_volume: float = 0.9
## Wild bulbs from the first line through the grade word: flashes per second, the bright and dark energy, and the share of
## bulbs (0-1) that start out of step with their neighbours.
@export var jackpot_flash_hz: float = 11.0
@export var jackpot_flash_energy: float = 9.0
@export var jackpot_flash_floor: float = 0.1
## The fanfare (replaces the grade sound) and its volume.
@export var jackpot_clip: AudioStream
@export var jackpot_volume: float = 1.0
## The light burst plays on every jackpot whatever the tier, with this much extra energy.
@export var jackpot_burst_energy: float = 24.0

@export_group("Jackpot particles")
## One pooled CPUParticles3D burst from the cabinet at the grade word: count, quad size (m), speed range (m/s), life (s),
## cone half angle (degrees), gravity (m/s^2), box-local origin and the colour's brightness multiplier.
@export var particle_count: int = 160
@export var particle_size: float = 0.035
@export var particle_speed_min: float = 1.2
@export var particle_speed_max: float = 3.6
@export var particle_life: float = 1.4
@export var particle_spread_degrees: float = 70.0
@export var particle_gravity: Vector3 = Vector3(0.0, -2.2, 0.0)
@export var particle_origin: Vector3 = Vector3(0.0, 1.05, -0.4)
@export var particle_brightness: float = 2.5

@export_group("Upgrades")
## The rising power-up chime of a luck upgrade buy (plays on a sting voice) and its volume.
@export var upgrade_clip: AudioStream
@export var upgrade_volume: float = 0.8
## The bulbs flash in the upgrade's colour: seconds, blinks over them and the peak energy (idle energy is the floor).
## Skipped while the reels spin (the pull's own bulbs win).
@export var upgrade_flash_seconds: float = 0.9
@export var upgrade_flash_blinks: float = 3.0
@export var upgrade_flash_energy: float = 6.0
## The cabinet text of a buy ("TIER LUCK II"): its own label so the count and grade words are never touched.
## Box-local position, label size, seconds shown, fade-out seconds, and the pop (start scale, seconds).
@export var upgrade_label_position: Vector3 = Vector3(0.0, 2.1, -0.372)
@export var upgrade_label_pixel_size: float = 0.002
@export var upgrade_label_font_size: int = 72
@export var upgrade_label_outline_size: int = 12
@export var upgrade_text_seconds: float = 1.8
@export var upgrade_text_fade_seconds: float = 0.4
@export var upgrade_text_pop_scale: float = 1.6
@export var upgrade_text_pop_seconds: float = 0.25
## Marquee emission energy by total levels bought (index 0-7); the last entry holds for more.
@export var marquee_energies: PackedFloat32Array = PackedFloat32Array([0.6, 1.0, 1.5, 2.2, 3.0, 4.0, 5.2, 6.5])
