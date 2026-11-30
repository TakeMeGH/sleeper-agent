class_name ScreenBloodData
extends Resource
## Tuning for the screen blood (port of the screen_* keys of Unity effects_blood.json and ScreenBloodConfig).
## UI sizes are in Unity reference pixels (a 1080-high panel) and are scaled to the view by reference_height.

## Master switch; false means a spray puts nothing on the screen.
@export var enabled: bool = true
## Overall strength 0..1, multiplied into every splat's alpha.
@export_range(0.0, 1.0) var opacity: float = 0.85
## A spray further than this (metres) from the camera puts no blood on the screen.
@export var blood_range: float = 3.0
## Pooled splats, so the most on screen at once. When all are in use the oldest is reused.
@export var pool_size: int = 24
## Splats for a point-blank hit.
@export var count_near: int = 8
## Splats for a hit at the range edge (rounded linear blend in between).
@export var count_far: int = 2
## Extra splats when the spray is a kill. The total is capped at pool_size.
@export var kill_extra_splats: int = 4
## Smallest and largest splat side, reference pixels.
@export var size_min: float = 90.0
@export var size_max: float = 220.0
## Seconds a splat holds at full strength, then seconds it takes to fade out (game time, like Unity Time.time).
@export var lifetime: float = 3.0
@export var fade_time: float = 1.5
## Splats never overlap a circle of this radius (reference pixels) around the view centre (the crosshair).
@export var clear_radius: float = 180.0
## Width of the edge strip splats gather in, as a fraction of the view width (0..0.5].
@export var side_band: float = 0.45
## A blood point within this many reference pixels of the centre has no clear side; the side alternates.
@export var side_tolerance_px: float = 10.0
## Seed of the scatter generator, so a run places its splats the same way every time.
@export var scatter_seed: int = 1337
## Tint multiplied onto the (white) splat sprites.
@export var splat_color: Color = Color(0.45, 0.03, 0.03, 1.0)
## Splat sprites (grey on black; converted to white with alpha from brightness). Used in turn per pool slot.
@export var splat_textures: Array[Texture2D] = []
## Height of the Unity reference panel the pixel sizes above are given in.
@export var reference_height: float = 1080.0
## CanvasLayer: above the world and viewmodel (and the ability look, 1), below the HUD and crosshair (3).
@export var layer: int = 2


## Splats for a spray at distance metres: rounded blend from count_near (0 m) to count_far (blood_range), plus
## kill_extra_splats for a kill, capped at pool_size. Zero beyond blood_range. Pure and deterministic.
func splat_count_for(distance: float, is_kill: bool) -> int:
	if distance > blood_range or blood_range <= 0.0:
		return 0
	var t: float = clampf(distance / blood_range, 0.0, 1.0)
	var count: int = roundi(lerpf(float(count_near), float(count_far), t))
	if is_kill:
		count += kill_extra_splats
	return mini(count, pool_size)


## Problems with the values; empty when valid (same rules as Unity ScreenBloodConfig.FromJson).
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if opacity < 0.0 or opacity > 1.0:
		errors.append("opacity must be 0 to 1")
	if blood_range <= 0.0 or pool_size < 1:
		errors.append("blood_range must be > 0 and pool_size >= 1")
	if count_near < 0 or count_far < 0 or kill_extra_splats < 0:
		errors.append("splat counts must be >= 0")
	if size_min <= 0.0 or size_max < size_min:
		errors.append("size_min must be > 0 and size_max >= size_min")
	if lifetime <= 0.0 or fade_time <= 0.0:
		errors.append("lifetime and fade_time must be > 0")
	if clear_radius < 0.0 or side_tolerance_px < 0.0:
		errors.append("clear_radius and side_tolerance_px must be >= 0")
	if side_band <= 0.0 or side_band > 0.5:
		errors.append("side_band must be > 0 and <= 0.5")
	if splat_color.a <= 0.0:
		errors.append("splat_color alpha must be > 0")
	if splat_textures.is_empty():
		errors.append("at least one splat texture is needed")
	if reference_height <= 0.0:
		errors.append("reference_height must be > 0")
	return errors
