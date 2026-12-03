class_name OverdoseFeelData
extends Resource
## Tuning of everything an Overdosed gun looks and sounds like (story 032, in hand): its colour, the glow on the
## viewmodel and its heartbeat pulse, the tracer and muzzle flash of its shots, the heavy shot layer, the far-side
## impact of a pierced enemy, the banner sting and the HUD slot glow. Data file: assets/data/weapons/overdose_feel.tres.

@export_group("Colour")
## The Overdose colour, apart from the five tier colours of the slot machine.
@export var color: Color = Color(1.0, 0.12, 0.38, 1.0)

@export_group("Glow (viewmodel)")
## Strength of the additive glow on the gun mesh between beats and at the peak of a beat.
@export_range(0.0, 2.0, 0.01) var glow_base_energy: float = 0.15
@export_range(0.0, 2.0, 0.01) var glow_peak_energy: float = 1.0
## Share of the glow that covers the whole gun evenly (the rest is the rim), the rim's falloff power and its strength.
@export_range(0.0, 1.0, 0.01) var glow_fill_share: float = 0.3
@export var glow_rim_power: float = 2.0
@export var glow_rim_strength: float = 2.5
## The glow rises with each beat and falls: energy = exp(-decay x beat fraction). A larger decay is a sharper beat.
@export var pulse_decay: float = 7.0
## A second, softer beat (the "dub" of lub-dub) this far into the beat (0-1 of the beat) and this strong (0-1).
@export_range(0.0, 1.0, 0.01) var second_beat_offset: float = 0.3
@export_range(0.0, 1.0, 0.01) var second_beat_strength: float = 0.6
## The pulse follows the heart rate (beats per minute), but never slower than this.
@export var min_bpm: float = 30.0
## Rate used when no heart rate source is set.
@export var fallback_bpm: float = 70.0

@export_group("Tracer and muzzle flash")
## Tracer colour, width (m), longest length (m), life (real s), and how many tracers the pool holds.
@export var tracer_color: Color = Color(1.0, 0.25, 0.5, 1.0)
@export var tracer_width: float = 0.03
@export var tracer_max_length: float = 60.0
@export var tracer_seconds: float = 0.09
@export var tracer_pool_size: int = 24
## Where a tracer starts, in camera space (the muzzle of the viewmodel gun as the main camera sees it).
@export var tracer_origin: Vector3 = Vector3(0.16, -0.14, -0.55)
## Colour of the muzzle flash of an Overdosed gun (replaces the gun's own flash colour).
@export var muzzle_flash_color: Color = Color(1.0, 0.2, 0.45, 1.0)

@export_group("Sound")
## The low, heavy layer played with each Overdosed gunshot: clip, linear volume, pitch relative to the shot's, and its voices.
@export var shot_layer_clip: AudioStream
@export_range(0.0, 1.0, 0.01) var shot_layer_volume: float = 0.85
@export var shot_layer_pitch_scale: float = 1.0
@export var shot_layer_voices: int = 4
## The sting played with the "OVERDOSED <GUN>" banner: clip and linear volume.
@export var sting_clip: AudioStream
@export_range(0.0, 1.0, 0.01) var sting_volume: float = 0.9

@export_group("Far-side impact")
## A second blood impact where the ray leaves each enemy it passes through (not the last one hit).
@export var far_impact_enabled: bool = true
## How far past the entry point (m) the exit is looked for, and how deep (m) the impact is put when none is found.
@export var exit_probe_length: float = 1.5
@export var exit_fallback_depth: float = 0.35

@export_group("HUD")
## Slot glow: the cell is tinted to colour x gain, pulsing with the heart rate between min_intensity and 1.
@export var hud_glow_color: Color = Color(1.0, 0.3, 0.5, 1.0)
@export var hud_glow_gain: float = 1.7
@export_range(0.0, 1.0, 0.01) var hud_glow_min_intensity: float = 0.3
## Fill of an Overdosed slot, its label colour and the banner colour.
@export var hud_fill_color: Color = Color(0.32, 0.04, 0.13, 1.0)
@export var hud_label_color: Color = Color(1.0, 0.45, 0.62, 1.0)
@export var banner_color: Color = Color(1.0, 0.2, 0.45, 1.0)


## Beats per second at a heart rate in bpm (never below min_bpm).
func beats_per_second(bpm: float) -> float:
	return maxf(bpm, min_bpm) / 60.0


## The shape of one heartbeat, 0-1: a sharp rise and fall at the start of the beat and a softer one after the offset.
## beat_phase counts beats (the fraction is the place within the beat).
func get_pulse(beat_phase: float) -> float:
	var t: float = fposmod(beat_phase, 1.0)
	var first: float = exp(-t * pulse_decay)
	var second: float = 0.0
	if t >= second_beat_offset:
		second = second_beat_strength * exp(-(t - second_beat_offset) * pulse_decay)
	return clampf(maxf(first, second), 0.0, 1.0)


## Glow strength at a place in the beat: base to peak along the pulse.
func get_glow_energy(beat_phase: float) -> float:
	return lerpf(glow_base_energy, glow_peak_energy, get_pulse(beat_phase))
