class_name GrenadeData
extends Resource
## Data of a projectile gun's grenade (story 035): how it flies and how its blast reaches and hurts. A GunData with a
## GrenadeData in `projectile` launches grenades instead of firing hitscan rays. The blast's damage at the centre is
## the gun's damage (Gun.get_damage(), so pair, line and Overdose boosts apply) and its push is the gun's pushback.
## The look and sound of the grenade and the blast live in their scenes (grenade_scene, explosion_scene).

@export_group("Scenes")
## The flying grenade (root script Grenade).
@export var grenade_scene: PackedScene
## The blast's flash, fire, smoke, scorch and boom (root script Explosion).
@export var explosion_scene: PackedScene

@export_group("Flight")
## Launch speed in m/s along the aim.
@export var launch_speed: float = 35.0
## Downward acceleration in m/s² (world time).
@export var gravity: float = 12.0
## Seconds of flight after which a grenade that touched nothing explodes where it is.
@export var max_flight_seconds: float = 4.0
## Where the grenade appears, in camera space (x right, y up, -z forward): near the viewmodel's muzzle.
@export var spawn_offset: Vector3 = Vector3(0.12, -0.1, -0.45)
## Physics layers the grenade can touch (the interact layer is always left out, as for hitscan rays).
@export_flags_3d_physics var collision_mask: int = 0xFFFFFFFF

@export_group("Blast")
## Radius in metres of the blast. Every enemy (and the player who fired) reached inside it takes one hit.
@export var blast_radius: float = 5.0
## Inside this radius the hit takes the full damage and push.
@export var inner_radius: float = 1.0
## Share of the full damage and push at the blast radius (linear from inner_radius to blast_radius).
@export_range(0.0, 1.0, 0.01) var edge_fraction: float = 0.25
## The player's own blast lowers their heart rate by the falloff damage times this factor (through the hit path).
@export var self_damage_factor: float = 0.3
## Speed change in m/s the blast gives a pushable prop (story 021) at full falloff, away from the centre.
@export var prop_push_speed: float = 3.0
## Blast radius multiplier of an Overdosed launcher (story 032's piercing does not apply to grenades).
@export var overdose_radius_multiplier: float = 1.3
## Metres the blast centre is lifted off the surface it hit, along the surface normal, for the line-of-sight rays.
@export var center_lift: float = 0.15
## Colliders the blast reads per overlap query; the query repeats until it has them all (Blast.MAX_BATCHES).
@export var max_overlap_results: int = 128

@export_group("Thrown bodies")
## Upward and outward speed (m/s) a kill at the blast's centre gives the body. Each enemy kind scales it again
## (EnemyData.blast_launch_scale; the boss's is 0).
@export var launch_up_speed: float = 6.5
@export var launch_out_speed: float = 5.0
## Share of that throw a kill at the blast's edge still gets (the throw runs from this at falloff 0 to 1 at the
## centre), so every blast kill visibly flies.
@export_range(0.0, 1.0) var launch_min_fraction: float = 0.6
## Whole turns a thrown body tumbles before it lies down.
@export var launch_turns: float = 1.0

@export_group("Camera shake")
## Shake of the blast on the player's camera (GunFeel's external channel: only the shake_* values are used).
@export var shake: GunFeelData
## Full shake within this distance of the blast, fading to none at shake_max_distance.
@export var shake_full_distance: float = 4.0
@export var shake_max_distance: float = 18.0
