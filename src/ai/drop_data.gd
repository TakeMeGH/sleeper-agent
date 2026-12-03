class_name DropData
extends Resource
## Pickup tuning shared by every drop (Unity ammo_drops.json + dose_drops.json values, and the look of the Unity
## pickups: AmmoDrops in Game.unity and the DosePickup_coffee / DosePickup_cigarette prefabs).

## Legacy per-gun ammo pickups (kinds smg/shotgun) are only kept for old test scenes; enemies drop &"ammo".
@export var smg_rounds: int = 30
@export var shotgun_rounds: int = 6
@export var dose_amount: int = 1
@export var pickup_lifetime: float = 20.0
## Seconds at the end of the lifetime in which the pickup blinks (0 = no blinking).
@export var blink_time: float = 4.0
## Flashes (off then on) per second while blinking: off for the second half of each 1 / blink_rate cycle.
@export var blink_rate: float = 3.0
## Horizontal distance from the player's root to the pickup's resting point at which it is collected.
@export var pickup_radius: float = 1.5
## Most height difference between the player's root and the resting point that still collects (Godot guard;
## Unity compares the horizontal distance only).
@export var pickup_height_tolerance: float = 2.5
@export var ammo_cap: int = 12
@export var dose_cap: int = 12
## Distance from the dead enemy at which a single drop lands.
@export var drop_offset: float = 0.6
## Radius over which several guaranteed drops (boss) are spread.
@export var drop_spread_radius: float = 1.2

@export_group("Floor")
## The floor probe starts this far above the drop position (Unity DoseDrops FloorProbeUp)...
@export var floor_probe_up: float = 1.0
## ...and reaches this far below it (Unity FloorProbeDown). No hit: the drop position is the floor.
@export var floor_probe_down: float = 3.0
## Physics layers a dropped pickup can rest on.
@export_flags_3d_physics var floor_collision_mask: int = 1
## Height of the resting point above the floor.
@export var hover_height: float = 0.6

@export_group("Motion")
## Height of the bob either side of the resting point.
@export var bob_height: float = 0.12
## Speed of the bob in radians per second (Unity: sin(age * bob_speed)).
@export var bob_speed: float = 2.0
## Degrees per second about the vertical axis, clockwise seen from above (Unity's positive Y turn).
@export var spin_speed_degrees: float = 90.0

@export_group("Look")
@export var ammo_model: PackedScene
@export var coffee_model: PackedScene
@export var cigarette_model: PackedScene
## Unlit manprop material every drop model draws with (Unity manpropUnlit.mat, the FBX slot remap).
@export var model_material: Material
## Extra rotation of each imported FBX so it faces the way Unity shows it (Unity mirrors X on import).
@export var fbx_rotation_degrees: Vector3 = Vector3(0.0, 180.0, 0.0)
## Scale of the ammo model (Unity ammo_drops.json box_size, applied to the drop_ammo mesh).
@export var ammo_model_scale: Vector3 = Vector3(0.35, 0.2, 0.25)
## Scale of the coffee and cigarette models (the Unity prefabs keep the FBX at its own size).
@export var dose_model_scale: Vector3 = Vector3.ONE
## Ammo tint per gun (ammo_drops.json pickups[].color), multiplied into the manprop texture.
@export var smg_color: Color = Color(0.95, 0.8, 0.2)
@export var shotgun_color: Color = Color(0.9, 0.25, 0.2)
## Tint of the general ammo pickup.
@export var ammo_color: Color = Color(0.45, 0.9, 0.35)
## Whether the blink also hides the dose model. Unity's dose prefabs list only the (inactive) Shape and the Glow
## renderers, so in Unity only the glow blinks and the model stays on; the ammo box always blinks.
@export var dose_blink_hides_model: bool = false
## Pickup renderers cast no shadows (Unity: shadow casting off, no receive).
@export var cast_shadows: bool = false

@export_group("Glow")
## Additive glow quad behind each dose pickup, always facing the camera (Unity DosePickupGlow_*.mat, flare_01).
@export var glow_texture: Texture2D
## Edge length of the glow quad (dose_drops.json glow_size; 0 hides it).
@export var glow_size: float = 0.9
@export var coffee_glow_color: Color = Color(1.0, 0.6, 0.15, 1.0)
@export var cigarette_glow_color: Color = Color(1.0, 0.45, 0.1, 0.7)
## Height of the glow centre above the pickup root (prefab Glow child local Y).
@export var coffee_glow_height: float = 0.055
@export var cigarette_glow_height: float = 0.128

@export_group("Sound")
## Played (non-spatial) when a dose pickup is collected (Unity DoseDrops _pickupClip). Unity ammo has no sound.
@export var dose_pickup_sound: AudioStream
@export var ammo_pickup_sound: AudioStream
## Linear volume of the pickup sound (dose_drops.json pickup_volume).
@export_range(0.0, 1.0, 0.01) var pickup_volume: float = 0.8
@export var pickup_sound_bus: StringName = &"SFX"

@export_group("Max Ammo")
## Story 034: the power-up lies this long (world seconds), blinks for the last max_ammo_blink_time, then vanishes.
@export var max_ammo_lifetime: float = 20.0
@export var max_ammo_blink_time: float = 5.0
@export var max_ammo_blink_rate: float = 3.0
## Plain body (part A): the ammo model scaled and tinted. Null max_ammo_model = the ammo model.
@export var max_ammo_model: PackedScene
@export var max_ammo_model_scale: Vector3 = Vector3(0.6, 0.35, 0.45)
@export var max_ammo_color: Color = Color(0.2, 0.8, 1.0)
## Played (non-spatial) on collecting: the announcement sting. Null = the ammo pickup sound.
@export var max_ammo_pickup_sound: AudioStream
## Linear volume of the sting (louder than pickup_volume, which every other pickup uses).
@export_range(0.0, 1.0, 0.01) var max_ammo_pickup_volume: float = 1.0
## Flashes per second at the very end of the blink window; the rate eases from max_ammo_blink_rate to this.
@export var max_ammo_blink_rate_end: float = 14.0

@export_group("Max Ammo Case")
## The case built from primitives (used while max_ammo_model is null): body, lid band, emissive stripe and a MAX mark.
@export var max_ammo_case_size: Vector3 = Vector3(0.7, 0.4, 0.45)
@export var max_ammo_case_body_color: Color = Color(0.05, 0.12, 0.18, 1.0)
@export var max_ammo_lid_height: float = 0.1
@export var max_ammo_lid_overhang: float = 0.03
@export var max_ammo_lid_color: Color = Color(0.1, 0.55, 0.75, 1.0)
@export var max_ammo_stripe_height: float = 0.07
@export var max_ammo_stripe_energy: float = 3.0
@export var max_ammo_mark_text: String = "MAX"
@export var max_ammo_mark_pixel_size: float = 0.0035
@export var max_ammo_mark_font_size: int = 96
## How far the MAX mark floats off the case face.
@export var max_ammo_mark_offset: float = 0.012
## Spin and bob of the case (the dose drops use spin_speed_degrees and bob_*).
@export var max_ammo_spin_degrees: float = 140.0
@export var max_ammo_bob_height: float = 0.2
@export var max_ammo_bob_speed: float = 3.0

@export_group("Max Ammo Light")
@export var max_ammo_light_color: Color = Color(0.2, 0.85, 1.0, 1.0)
@export var max_ammo_light_energy: float = 3.0
@export var max_ammo_light_range: float = 7.0
@export var max_ammo_light_attenuation: float = 1.0
@export var max_ammo_light_height: float = 0.5

@export_group("Max Ammo Pillar")
## A thin tall additive unshaded column over the pickup, so it can be seen across the level.
@export var max_ammo_pillar_height: float = 14.0
@export var max_ammo_pillar_radius: float = 0.07
@export var max_ammo_pillar_color: Color = Color(0.3, 0.9, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var max_ammo_pillar_alpha: float = 0.5
@export var max_ammo_pillar_segments: int = 12

@export_group("Max Ammo Hum")
@export var max_ammo_hum: AudioStream
@export_range(0.0, 1.0, 0.01) var max_ammo_hum_volume: float = 0.35
@export var max_ammo_hum_unit_size: float = 4.0
@export var max_ammo_hum_max_distance: float = 25.0

@export_group("Max Ammo Collect")
@export var max_ammo_banner_text: String = "MAX AMMO"
## Banner font size as a fraction of the viewport height.
@export_range(0.01, 0.5, 0.005) var max_ammo_banner_size_ratio: float = 0.14
@export var max_ammo_banner_color: Color = Color(0.4, 0.95, 1.0, 1.0)
@export var max_ammo_banner_outline_color: Color = Color(0.0, 0.1, 0.18, 1.0)
@export var max_ammo_banner_outline: int = 14
@export var max_ammo_banner_seconds: float = 1.8
@export var max_ammo_banner_fade_seconds: float = 0.5
## The banner starts this many times its size and settles to 1 over max_ammo_banner_punch_seconds.
@export var max_ammo_banner_punch_scale: float = 1.6
@export var max_ammo_banner_punch_seconds: float = 0.18
@export var max_ammo_banner_layer: int = 20

@export_group("Max Ammo Expiry")
@export var max_ammo_fizzle: AudioStream
@export_range(0.0, 1.0, 0.01) var max_ammo_fizzle_volume: float = 0.7
@export var max_ammo_puff_count: int = 32
@export var max_ammo_puff_seconds: float = 0.7
@export var max_ammo_puff_speed: float = 3.0
@export var max_ammo_puff_size: float = 0.35
## Cone of the burst in degrees (180 = a full sphere about the up axis).
@export var max_ammo_puff_spread: float = 180.0
@export var max_ammo_puff_damping_min: float = 2.0
@export var max_ammo_puff_damping_max: float = 3.0
@export var max_ammo_puff_scale_min: float = 0.6
@export var max_ammo_puff_scale_max: float = 1.0
## Scale over the puff's life: starts at max_ammo_puff_start_scale, peaks at 1 after max_ammo_puff_grow_fraction of it, ends at max_ammo_puff_end_scale.
@export var max_ammo_puff_start_scale: float = 0.3
@export var max_ammo_puff_grow_fraction: float = 0.3
@export var max_ammo_puff_end_scale: float = 0.2
@export var max_ammo_puff_color: Color = Color(0.2, 0.8, 1.0, 1.0)

## Runtime cache (not saved): the tinted ammo materials and glow materials built from this data, shared by
## every pickup of a kind.
var runtime_materials: Dictionary = {}


## Returns the ammo tint for a pickup kind (&"smg", &"shotgun"); white for the doses (untinted).
func get_color(kind: StringName) -> Color:
	match kind:
		&"max_ammo":
			return max_ammo_color
		&"ammo":
			return ammo_color
		&"smg":
			return smg_color
		&"shotgun":
			return shotgun_color
	return Color.WHITE


## Returns the model scene for a pickup kind, or null.
func get_model(kind: StringName) -> PackedScene:
	match kind:
		&"max_ammo":
			return max_ammo_model if max_ammo_model != null else ammo_model
		&"ammo", &"smg", &"shotgun":
			return ammo_model
		&"coffee":
			return coffee_model
	return cigarette_model


## Returns the glow colour of a dose kind; transparent (no glow) for ammo.
func get_glow_color(kind: StringName) -> Color:
	match kind:
		&"coffee":
			return coffee_glow_color
		&"cigarette":
			return cigarette_glow_color
	return Color(0.0, 0.0, 0.0, 0.0)


## Returns the glow height above the pickup root for a dose kind.
func get_glow_height(kind: StringName) -> float:
	return coffee_glow_height if kind == &"coffee" else cigarette_glow_height


## Returns the pickup sound for a kind, or null.
func get_pickup_sound(kind: StringName) -> AudioStream:
	if kind == &"max_ammo" and max_ammo_pickup_sound != null:
		return max_ammo_pickup_sound
	if kind == &"max_ammo" or kind == &"ammo" or kind == &"smg" or kind == &"shotgun":
		return ammo_pickup_sound
	return dose_pickup_sound


## Returns the linear volume of the pickup sound of this kind.
func get_pickup_volume(kind: StringName) -> float:
	return max_ammo_pickup_volume if kind == &"max_ammo" else pickup_volume


## Returns the blink cycles done after into_blink seconds of the blink window. Max Ammo's rate eases linearly from
## max_ammo_blink_rate to max_ammo_blink_rate_end over the window; every other kind blinks at a steady rate.
func get_blink_cycles(kind: StringName, into_blink: float) -> float:
	var start_rate: float = get_blink_rate(kind)
	if kind != &"max_ammo":
		return into_blink * start_rate
	var window: float = maxf(max_ammo_blink_time, 0.001)
	return start_rate * into_blink + (max_ammo_blink_rate_end - start_rate) * into_blink * into_blink / (2.0 * window)


## Returns how long a pickup of this kind lies, in seconds.
func get_lifetime(kind: StringName) -> float:
	return max_ammo_lifetime if kind == &"max_ammo" else pickup_lifetime


## Returns the seconds at the end of the lifetime in which a pickup of this kind blinks.
func get_blink_time(kind: StringName) -> float:
	return max_ammo_blink_time if kind == &"max_ammo" else blink_time


## Returns the flashes per second of a blinking pickup of this kind.
func get_blink_rate(kind: StringName) -> float:
	return max_ammo_blink_rate if kind == &"max_ammo" else blink_rate
