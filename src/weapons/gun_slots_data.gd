class_name GunSlotsData
extends Resource
## Tuning of the three gun slots (story 025): how many slots, the starting guns, the ammo share, the heavier raise
## of a new gun, the toss of a replaced gun, and the look and sound of getting a gun and an ammo pickup.

@export_group("Slots")
## Number of gun slots; slot 1 is the pistol and is never replaced.
@export var slot_count: int = 3
## Guns that fill slots 2, 3 at the start of a run (empty in the real game; capture and test scenes may fill it).
@export var starting_guns: Array[GunData] = []

@export_group("Ammo")
## Share of a gun's max spare that one general ammo pickup adds to every carried non-pistol gun.
@export_range(0.0, 1.0, 0.01) var ammo_share: float = 0.25

@export_group("Raise of a new gun")
## Multiplier on the viewmodel's raise time after getting a gun (slower, heavier than a normal switch).
@export var raise_seconds_scale: float = 2.4
## Multiplier on how far the gun dips before it rises.
@export var raise_depth_scale: float = 1.5
## Played when a gun is acquired (a rack or cock), linear volume.
@export var acquire_sound: AudioStream
@export_range(0.0, 1.0, 0.01) var acquire_volume: float = 0.8

@export_group("Toss")
## Speed along the camera's forward direction, up, and to the right (m/s) when the old gun leaves the hand.
@export var toss_forward: float = 2.2
@export var toss_up: float = 1.6
@export var toss_side: float = 0.8
## Spin about the camera's forward axis (degrees per second).
@export var toss_spin_degrees: float = 540.0
@export var toss_mass: float = 1.0
@export var toss_linear_damp: float = 0.1
@export var toss_angular_damp: float = 0.4
@export var toss_bounce: float = 0.25
@export var toss_friction: float = 0.8
## Physics layer number the prop lives on, and the layers it collides with (mask bits; story 018's gun: 8 and 1).
@export_range(1, 32) var toss_collision_layer: int = 8
@export_flags_3d_physics var toss_collision_mask: int = 1
## Smallest size of the prop's box on any axis.
@export var toss_min_size: float = 0.04
## Spawn pulled this far off a wall between the camera and the gun.
@export var toss_wall_margin: float = 0.2
## Seconds the prop lies before it starts to fade, the fade length, and the most props alive at once.
@export var toss_lifetime: float = 8.0
@export var toss_fade_seconds: float = 1.5
@export var toss_max_props: int = 3
## Clatter played once when a prop first lands hard enough: sound, linear volume, bus, and the slowest speed (m/s)
## the prop may have just before the contact for it to count.
@export var toss_clatter_sound: AudioStream
@export_range(0.0, 1.0, 0.01) var toss_clatter_volume: float = 0.9
@export var toss_clatter_bus: StringName = &"SFX"
@export var toss_clatter_min_speed: float = 1.0

@export_group("HUD")
## Seconds the gun's name shows big, its fade-out, font size (reference px), colour and height (share of the screen).
@export var banner_seconds: float = 1.3
@export var banner_fade_seconds: float = 0.35
@export var banner_font_size: float = 78.0
@export var banner_color: Color = Color(1.0, 0.84, 0.4, 1.0)
@export_range(0.0, 1.0, 0.01) var banner_height_ratio: float = 0.3
## The slot cell flashes to this colour and back over this time.
@export var slot_flash_seconds: float = 0.6
@export var slot_flash_color: Color = Color(1.0, 0.95, 0.7, 1.0)
## Height of the slot row (reference px), fills of the active and other slots, and the dash shown in an empty slot.
@export var slot_row_height: float = 44.0
@export var slot_active_fill: Color = Color(0.36, 0.28, 0.08, 1.0)
@export var slot_idle_fill: Color = Color(0.1, 0.1, 0.11, 1.0)
@export var empty_slot_text: String = "-"
@export var slot_font_size: float = 16.0
## The slot label shrinks to fit its slot, but never below this size (reference px).
@export var slot_font_min_size: float = 9.0
## The "+N" on a slot an ammo pickup filled: lives this long (s), rises this far (reference px), font and colour.
@export var pop_seconds: float = 1.1
@export var pop_rise: float = 26.0
@export var pop_font_size: float = 26.0
@export var pop_color: Color = Color(0.55, 1.0, 0.45, 1.0)
## Seconds the active gun's spare count takes to roll up to its new value.
@export var ammo_roll_seconds: float = 0.45


## Returns problems with the values (empty when valid).
func validate() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if slot_count < 2:
		out.append("slot_count must be at least 2")
	if starting_guns.size() > slot_count - 1:
		out.append("more starting guns than free slots")
	if ammo_share < 0.0 or ammo_share > 1.0:
		out.append("ammo_share outside 0-1")
	if toss_max_props < 0:
		out.append("toss_max_props negative")
	return out
