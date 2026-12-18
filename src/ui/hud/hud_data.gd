class_name HudData
extends Resource
## Behaviour, text and state colours of the status-bar HUD. The layout, sizes, fonts and base look live in
## src/ui/hud/hud.tscn, assets/data/ui/hud_theme.tres and assets/data/ui/hud_styles/ (edit them in the editor).
## Values first came from the Unity StatusBar prefab (Assets/_Game/Prefabs/UI/StatusBar.prefab) and hud.json.

@export_group("Layout")
## Share of the screen height taken by the bottom bar. The HUD applies it to the bar, the 3D view, the viewmodel and
## the crosshair, and the screen overlays read it too, so it lives here rather than in the scene.
@export_range(0.1, 0.4, 0.01) var bar_height_ratio: float = 0.2
## Online (story 054) the bar also holds the 38 px teammate row above the boxes, so it takes this share instead and the
## boxes keep their solo height at 1280x720. Read through Hud.get_bar_height_ratio(), never directly.
@export_range(0.1, 0.5, 0.01) var team_bar_height_ratio: float = 0.26

@export_group("Art")
## Face picture per level (0 sleepy to face_from_bpm.size(), panicked) and substance icon per kind.
@export var face_path_format: String = "res://assets/art/ui/hud/hud_face_%d.png"
@export var icon_path_format: String = "res://assets/art/ui/hud/hud_icon_%s.png"

@export_group("Face")
## Heart rate (bpm) at which each face from 1 up starts, rising. Below the first bound the HUD shows face 0; from the
## last bound up, the last face. The artist's bands (story 072): 0-40, 40-60, 60-120, 120-160, 160 and up.
@export var face_from_bpm: PackedFloat32Array = PackedFloat32Array([40.0, 60.0, 120.0, 160.0])
## A falling rate changes the face only this many bpm below the band's bound, so a rate on a bound does not flicker.
@export var face_hysteresis_bpm: float = 2.0
@export var flinch_seconds: float = 0.45

@export_group("Text")
## Indexed by HeartRate.Zone.
@export var zone_names: PackedStringArray = []
@export var bpm_unit: String = "BPM"
## Unit shown in place of BPM while the pass-out / heart-attack countdown replaces the number.
@export var countdown_unit: String = "SEC"
@export var wave_format: String = "WAVE {wave}"
## {time} is replaced by mm:ss.
@export var time_format: String = "TIME {time}"
## {percent} is the held item's whole percent left.
@export var item_left_format: String = "{percent}%"
@export var item_empty_text: String = "EMPTY"

@export_group("Shift ability")
## Unity's status bar has no ability text; set true to show it as a small line at the top of the heart box.
@export var show_shift_text: bool = false
## Effect kind (ShiftAbility.KIND_*) to a "%.1f" format receiving real seconds left.
@export var shift_active_formats: Dictionary = {}
@export var shift_cooldown_format: String = "COOLDOWN %.1f"
@export var shift_ready_text: String = "SHIFT READY"

@export_group("Points")
## Feel numbers of the points counter (roll, punch, flash, bonus pulse, colours) (story 024). Null hides the points box.
@export var points_feel: PointsFeelData

@export_group("State colours")
## Colours the HUD switches between at runtime. The resting look is in hud_theme.tres.
@export var label_color: Color = Color(0.92, 0.92, 0.9)
## Glyph numbers and icons.
@export var number_color: Color = Color.WHITE
@export var dim_color: Color = Color(0.4, 0.4, 0.42)
@export var highlight_color: Color = Color(1.0, 0.84, 0.4)
## Indexed by HeartRate.Zone.
@export var zone_colors: PackedColorArray = PackedColorArray()

@export_group("Count punch")
## A substance count that goes up (a vending buy, a pickup) punches: scale and seconds (story 026).
@export var count_punch_scale: float = 1.4
@export var count_punch_seconds: float = 0.3
