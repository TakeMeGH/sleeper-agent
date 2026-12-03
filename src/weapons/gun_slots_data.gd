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

@export_group("Slot machine grades")
## Damage multiplier of a gun won with each grade (index = Gun.Grade: plain, pair, line, jackpot = Overdose, story 032).
@export var grade_damage_multipliers: PackedFloat32Array = PackedFloat32Array([1.0, 1.25, 1.5, 2.0])
## Multiplier on the spare ammo a won gun arrives with and on its max spare, per grade (rounded up).
@export var grade_spare_multipliers: PackedFloat32Array = PackedFloat32Array([1.0, 1.5, 2.0, 2.5])
## Multiplier on the magazine size per grade (rounded up).
@export var grade_magazine_multipliers: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.5])
## How many more enemies a ray or pellet goes on through after the first, per grade (0 = no piercing).
@export var grade_pierce_counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 2])
## Damage multiplier of each enemy after the first a piercing ray hits (flat per enemy, not compounding).
@export_range(0.0, 1.0, 0.01) var pierce_damage_multiplier: float = 0.7
## Per grade: true when a gun of that grade arrives with a full magazine and a full (max) spare.
@export var grade_arrives_full: Array[bool] = [false, false, false, true]
## Subtracted before rounding up a boosted amount, so an exact product stays exact (30 x 1.5 = 45, not 46).
@export var rounding_epsilon: float = 0.0001

@export_group("Raise of a new gun")
## Multiplier on the viewmodel's raise time after getting a gun (slower, heavier than a normal switch).
@export var raise_seconds_scale: float = 2.4
## Multiplier on how far the gun dips before it rises.
@export var raise_depth_scale: float = 1.5
## Played when a gun is acquired (a rack or cock), linear volume.
@export var acquire_sound: AudioStream
@export_range(0.0, 1.0, 0.01) var acquire_volume: float = 0.8

@export_group("Overdose")
## Look and sound of an Overdosed gun in hand (story 032): glow, tracer, muzzle flash, shot layer, sting, HUD glow.
@export var overdose_feel: OverdoseFeelData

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
## The slot machine's data, read for the tier of a carried gun (WeaponBoxData.get_tier_of / get_tier). Empty = no tier colours.
@export var tier_source: WeaponBoxData
## A filled non-pistol slot's name takes its gun's tier colour.
@export var tier_colors_enabled: bool = true
## Tier colour of the name in a slot that is not the active one is scaled by this (the active slot shows it in full,
## on its highlighted fill).
@export_range(0.0, 1.0, 0.01) var slot_inactive_tier_scale: float = 0.75
## Mark shown after the short name in the slot of an Overdosed gun (the name keeps its full form in the banner).
@export var overdose_slot_mark: String = "OD"
## One grade pip glyph, and how many follow the name per grade (index = Gun.Grade: plain, pair, line, jackpot).
@export var grade_pip_glyph: String = "*"
@export var grade_pip_counts: PackedInt32Array = PackedInt32Array([0, 1, 2, 2])
## The "+N" on a slot an ammo pickup filled: lives this long (s), rises this far (reference px), font and colour.
@export var pop_seconds: float = 1.1
@export var pop_rise: float = 26.0
@export var pop_font_size: float = 26.0
@export var pop_color: Color = Color(0.55, 1.0, 0.45, 1.0)
## Seconds the active gun's spare count takes to roll up to its new value.
@export var ammo_roll_seconds: float = 0.45
## Upgrade variant (story 031): a carried gun that wins a higher grade flashes its slot in this colour over this
## time, and its grade pips fill one by one, one per pip_step_seconds.
@export var upgrade_flash_seconds: float = 0.9
@export var upgrade_flash_color: Color = Color(0.6, 1.0, 0.5, 1.0)
@export var pip_step_seconds: float = 0.3


## Damage multiplier of a grade (1.0 when the list has no entry for it).
func get_damage_multiplier(grade: Gun.Grade) -> float:
	return grade_damage_multipliers[grade] if grade < grade_damage_multipliers.size() else 1.0


## Spare ammo multiplier of a grade (1.0 when the list has no entry for it).
func get_spare_multiplier(grade: Gun.Grade) -> float:
	return grade_spare_multipliers[grade] if grade < grade_spare_multipliers.size() else 1.0


## Magazine multiplier of a grade (1.0 when the list has no entry for it).
func get_magazine_multiplier(grade: Gun.Grade) -> float:
	return grade_magazine_multipliers[grade] if grade < grade_magazine_multipliers.size() else 1.0


## How many more enemies a shot of a gun of this grade pierces (0 when the list has no entry for it).
func get_pierce_count(grade: Gun.Grade) -> int:
	return grade_pierce_counts[grade] if grade < grade_pierce_counts.size() else 0


## True when a gun of this grade arrives full (magazine and spare to the max).
func arrives_full(grade: Gun.Grade) -> bool:
	return grade < grade_arrives_full.size() and grade_arrives_full[grade]


## Sets a gun instance's grade with every boost of that grade from this data (damage, spare, magazine, piercing).
func apply_grade(gun: Gun, grade: Gun.Grade) -> void:
	gun.set_grade(grade, get_damage_multiplier(grade), get_spare_multiplier(grade), get_magazine_multiplier(grade),
		get_pierce_count(grade), pierce_damage_multiplier, rounding_epsilon)


## The name of a gun for the HUD and the banner: its short name, or "OVERDOSED <short name>" for an Overdosed gun
## (the format lives in tier_source, the slot machine's data). Plain name when the data has no tier_source.
func get_gun_name(gun: GunData, grade: Gun.Grade) -> String:
	var text: String = gun.short_name if gun.short_name != "" else gun.display_name.to_upper()
	if grade == Gun.Grade.JACKPOT and tier_source != null:
		return tier_source.get_overdosed_name(text)
	return text


## The pips (glyph repeated) shown after a gun's name for a grade ("" for plain).
func get_grade_pips(grade: Gun.Grade) -> String:
	var count: int = grade_pip_counts[grade] if grade < grade_pip_counts.size() else 0
	return grade_pip_glyph.repeat(maxi(count, 0))


## Number of pips a grade shows.
func get_pip_count(grade: int) -> int:
	return maxi(grade_pip_counts[grade], 0) if grade >= 0 and grade < grade_pip_counts.size() else 0


## `count` pips as text.
func get_pips_text(count: int) -> String:
	return grade_pip_glyph.repeat(maxi(count, 0))


## The tier colour of a gun's name, or Color(0, 0, 0, 0) when it has none (the pistol, or no tier source).
func get_tier_color(gun_id: StringName) -> Color:
	if not tier_colors_enabled or tier_source == null:
		return Color(0.0, 0.0, 0.0, 0.0)
	var index: int = tier_source.get_tier_of(gun_id)
	if index < 0:
		return Color(0.0, 0.0, 0.0, 0.0)
	var tier: GunTier = tier_source.get_tier(index)
	return tier.color if tier != null else Color(0.0, 0.0, 0.0, 0.0)


## Returns problems with the values (empty when valid).
func validate() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if grade_damage_multipliers.size() != Gun.Grade.size() or grade_spare_multipliers.size() != Gun.Grade.size() \
			or grade_magazine_multipliers.size() != Gun.Grade.size() or grade_pierce_counts.size() != Gun.Grade.size() \
			or grade_arrives_full.size() != Gun.Grade.size():
		out.append("grade multipliers need one value per grade")
	if grade_pip_counts.size() != Gun.Grade.size():
		out.append("grade_pip_counts needs one value per grade")
	if slot_count < 2:
		out.append("slot_count must be at least 2")
	if starting_guns.size() > slot_count - 1:
		out.append("more starting guns than free slots")
	if ammo_share < 0.0 or ammo_share > 1.0:
		out.append("ammo_share outside 0-1")
	if toss_max_props < 0:
		out.append("toss_max_props negative")
	return out
