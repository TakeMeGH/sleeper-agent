class_name EnemyData
extends Resource
## Stats for one enemy type (melee, ranged, boss). Defaults are the Unity values from
## docs/port/unity-reference/data/enemies_*.json; the .tres files under assets/data/enemies/ override them.

enum Kind { MELEE, RANGED, BOSS }

@export var id: StringName = &"melee"
@export var kind: Kind = Kind.MELEE
@export var display_name: String = "Enemy"

@export_group("Body")
@export var health: float = 50.0
@export var move_speed: float = 3.5
## Damage dealt to the player per hit (melee swing) or per landed bullet (ranged, boss).
@export var damage: float = 15.0
## Uniform scale of the placeholder body, hitbox and props.
@export var body_scale: float = 1.0
@export var body_height: float = 1.8
@export var body_radius: float = 0.4
## Height of the eyes / muzzle above the feet (before body_scale).
@export var eye_height: float = 1.5
@export var body_color: Color = Color(0.8, 0.45, 0.2)
@export var repath_interval: float = 0.25
## Story 068 fix 1: metres the baked navigation mesh sits above the floor, taken off every path point before the
## NavigationAgent3D's waypoint test (its path_height_offset). That test is a 3D distance under path_desired_distance
## (0.5 m), and the bake leaves the mesh one to three cell_heights (0.25-0.73 m measured on the carpark, canteen and
## test map) above the floor, highest on ramps: with no offset a waypoint 0.5 m or more over the floor is never counted
## as reached and the enemy circles under it (the carpark's spiral ramp). Steering ignores path heights, so this only
## changes when a waypoint counts as reached.
@export var nav_path_height_offset: float = 0.5
## Seconds a killed body keeps sliding along the shot before it is removed (story 011; ragdoll is story 020).
@export var death_slide_seconds: float = 0.45
## Rigged model, animation and corpse numbers (story 020). Null = the code-built capsule.
@export var visual: EnemyVisualData
## Prop push and detour numbers (story 021). Null = assets/data/enemies/enemy_push.tres.
@export var push: EnemyPushData

## Degrees. Steepest slope the body walks up (escalator ramps are 46 degrees).
@export_range(0.0, 85.0) var floor_max_angle_degrees: float = 50.0
## Story 043: metres below its level's lowest floor (LevelBase.get_lowest_floor_y, taken from the navigation mesh) at
## which a body counts as fallen out of the level. A living enemy is then put back on the navigation mesh at the
## reachable point nearest its spawn, with a warning (health, armour and its place in the wave kept); a dead body is
## removed. No floor lies below the lowest one, so nothing in play gets this deep; 4 m is reached about 0.9 s into a
## fall, so the rescue comes quickly.
@export var fall_rescue_depth: float = 4.0

@export_group("Facing")
## How fast the body turns to face its heading or the player (higher = snappier; the lerp weight per second).
@export var turn_rate: float = 12.0
## While walking, speed (m/s) of the wanted velocity above which the enemy faces where it walks.
@export var face_move_min_speed: float = 0.3
## Melee chase: within this many metres of the player the enemy squares up to the player instead of its path
## (0 = always faces its path while walking). Ranged kinds and the boss face their path while walking.
@export var face_player_distance: float = 2.5

@export_group("Navigation links")
## Metres (flat) from a navigation link's exit at which the enemy counts as across it (escalators).
@export var link_arrive_distance: float = 0.6
## Metres (vertical) from the link exit's height that count as across it.
@export var link_arrive_height: float = 1.0
## Seconds after which a link crossing is given up (the path is asked again), so a blocked link cannot trap the enemy.
@export var link_timeout_seconds: float = 6.0

@export_group("Melee")
@export var reach: float = 2.0
## Largest vertical gap (feet to feet, metres) at which a melee attack can start or land. A dive's leap peaks at
## 1.3 m, so 1.6 keeps diving players hittable while a player on a floor above is out of reach.
@export var reach_height: float = 1.6
@export var windup_seconds: float = 0.6
@export var swing_seconds: float = 0.25
## Fraction of the swing at which the hit lands (0-1).
@export var swing_hit_fraction: float = 0.5
## Seconds from the start of one attack to the start of the next.
@export var attack_interval: float = 1.8

@export_group("Ranged and boss")
@export var band_min: float = 8.0
@export var band_max: float = 15.0
@export var spot_arrive_distance: float = 0.4
## Ranged: a firing spot within this many metres of the navigation mesh is reached at the mesh's nearest point.
@export var spot_snap_max_distance: float = 2.0
## Story 065: a firing spot is taken only when the navigation path from the enemy ends within this many metres of the
## spot's goal (see spot_snap_max_distance), so spots the enemy cannot walk to (a crate top, a cut-off part) are skipped.
@export var spot_reach_tolerance: float = 0.5
## Story 065: seconds a ranged enemy with no firing spot waits after a pick that found none before it tries again (each
## try is a navigation path query per candidate spot); it keeps advancing on the player meanwhile.
@export var spot_retry_seconds: float = 0.4
@export var no_line_wait_seconds: float = 0.8
@export var spot_check_height: float = 1.4
@export var aim_seconds: float = 0.6
## Shots per second (ranged).
@export var fire_rate: float = 1.6
@export var spread_degrees: float = 3.0
@export var shot_range: float = 30.0
@export var magazine_size: int = 6
@export var reload_seconds: float = 2.2
## Firing pattern, gun prop and shot sound of a ranged kind (null = plain single shots).
@export var gun: RangedGunData

@export_group("Boss")
## Cue played when the armour breaks (null = the plates just vanish).
@export var armour_break: ArmourBreakData
@export var armour_points: float = 0.0
## Fraction of each hit absorbed by armour while armour_points remain.
@export var armour_absorb_fraction: float = 0.0
@export var orbit_step_degrees: float = 22.0
@export var orbit_flip_seconds: float = 4.5
@export var burst_size: int = 6
@export var shot_interval_seconds: float = 0.1
@export var burst_pause_seconds: float = 1.5
@export var plate_color: Color = Color(0.2, 0.21, 0.23)
## Armour plate centres in body space (metres, before body_scale) and matching box sizes.
@export var plate_offsets: PackedVector3Array = PackedVector3Array()
@export var plate_sizes: PackedVector3Array = PackedVector3Array()

@export_group("Knockback")
## Horizontal speed (m/s) added per unit of hit pushback (direction.length()).
@export var knockback_scale: float = 0.6
## Exponential decay rate of the knockback speed (per second).
@export var knockback_decay: float = 8.0
@export var max_knockback_speed: float = 10.0
## Story 035: how far a grenade blast throws this enemy's body when it kills it (1 = the blast's full throw; 0 = too
## heavy to fly: it falls over where it stood).
@export var blast_launch_scale: float = 1.0
## Exponential decay of a thrown body's horizontal speed while it is in the air (per second; on the floor
## knockback_decay applies).
@export var air_drag: float = 0.4

@export_group("Drops")
## Story 034: the general ammo drop is gone; kept at 0 in every .tres so the legacy test scenes still load.
@export_range(0.0, 1.0) var ammo_drop_chance: float = 0.0
## Story 034: chance per kill (0-1) that this enemy drops a Max Ammo power-up (at most one per wave, see WaveSpawner).
## 0 on every enemy since 2026-12-19: Max Ammo comes only from the boss (guaranteed_max_ammo).
@export_range(0.0, 1.0) var max_ammo_drop_chance: float = 0.0
## Story 034: true = always drops one Max Ammo (the boss); it does not count toward the wave's one.
@export var guaranteed_max_ammo: bool = false
## Weights for [smg, shotgun].
@export var ammo_weights: PackedFloat32Array = PackedFloat32Array([1.0, 1.0])
@export_range(0.0, 1.0) var dose_drop_chance: float = 0.5
## Weights for [coffee, cigarette].
@export var dose_weights: PackedFloat32Array = PackedFloat32Array([3.0, 1.0])
## Always-dropped counts for [smg, shotgun] (boss).
@export var guaranteed_ammo: PackedInt32Array = PackedInt32Array()
## Always-dropped counts for [coffee, cigarette] (boss).
@export var guaranteed_doses: PackedInt32Array = PackedInt32Array()
