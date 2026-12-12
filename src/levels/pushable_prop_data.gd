class_name PushablePropData
extends Resource
## Push behaviour of one kind of loose prop (canteen tables, plaza bins and railings). Used by PushableProp,
## which integrates planar rigid-body motion from these numbers; the values live in
## assets/data/levels/table_push.tres, loose_prop_push.tres and railing_push.tres.

## Text the level builder looks for in an imported prop scene's file path to turn it into a PushableProp.
@export var scene_token: String = "dynamic_table"

@export_group("Mass and friction")
## kg. Heavier = a shove moves it less and pushers need longer to bring it up to speed.
@export var mass: float = 25.0
## Floor friction coefficient (Coulomb): the free slide decelerates at friction x g. Sets how far it coasts.
@export var friction: float = 0.5
## Metres: effective radius of the floor friction torque that brakes spinning (about a third of the length).
@export var spin_friction_radius: float = 0.6
## Extra viscous slowdown per second (fraction of speed), softens the last part of a slide.
@export var linear_damping: float = 1.0
## Extra viscous slowdown of the spin per second (fraction of the turn rate).
@export var angular_damping: float = 1.5
## Bounce kept along the contact normal when it knocks into a wall or another prop (0 = dead stop).
@export_range(0.0, 1.0, 0.05) var restitution: float = 0.15
## Approach speeds (m/s) below this get no bounce, so a prop pushed against a wall rests on it instead of
## buzzing back and forth.
@export var bounce_min_speed: float = 0.6

@export_group("Limits")
## Hard cap on the prop's speed, metres per second.
@export var max_speed: float = 4.0
## Hard cap on the turn rate, degrees per second (no wild spins).
@export var max_turn_rate: float = 120.0
## Below this speed (and turn rate) with no push the prop is at rest and stops processing.
@export var rest_speed: float = 0.03
## Degrees per second.
@export var rest_turn_rate: float = 1.0
## Moved less than this fraction of the wanted distance while pushed = counted as blocked.
@export_range(0.0, 1.0, 0.05) var blocked_fraction: float = 0.25
## Collision slides per physics frame (each hit exchanges an impulse, then the rest of the motion slides).
@export var max_slides: int = 3

@export_group("Knock")
## Speed (m/s) a prop is shot away at when an enemy first touches it. 0 = no knock (the prop is only pushed
## at walking pace, as for railings and loose props).
@export var knock_speed: float = 0.0
## Spin (degrees per second) given by a knock. The sign follows the side of the contact point off the prop's
## centre; a dead-centre contact takes the sign from the prop's seeded generator (knock_seed).
@export var knock_spin_degrees: float = 0.0
## Speed cap (m/s) used instead of max_speed while the prop is knocked (until it slows below max_speed).
@export var knock_max_speed: float = 12.0
## Seconds after a knock during which the same prop cannot be knocked again (it is only pushed).
@export var knock_cooldown_seconds: float = 0.5
## Seed of the generator that picks the spin direction of a dead-centre knock or blast (deterministic).
@export var knock_seed: int = 1

@export_group("Blast")
## Speed (m/s) a grenade blast gives this kind at falloff 1 (the blast's inner radius), away from the centre; the
## blast's falloff scales it down toward the edge. 0 = blasts do not move this kind. Adds to the speed the prop
## already has, up to blast_speed_cap. How far it slides follows from this speed and the floor friction.
@export var blast_shove_speed: float = 0.0
## Spin (degrees per second) a blast gives at falloff 1 when it lands as far off the prop's centre as it can; also
## the most spin the blasts can add up to. The sign follows the side of the prop the blast centre is on (a dead-centre
## blast takes it from knock_seed).
@export var blast_spin_degrees: float = 0.0
## Share of blast_spin_degrees a blast aimed dead at the prop's centre still gives; the share grows to 1 as the blast
## lands further off the centre.
@export_range(0.0, 1.0, 0.05) var blast_spin_centre_share: float = 0.3
## Speed cap (m/s) used instead of max_speed while a blast shove is sliding the prop (until it slows below max_speed).
@export var blast_speed_cap: float = 12.0

@export_group("Body")
## The turned box is shrunk by this much per side for the overlap check, so touching things do not veto it.
@export var rotate_shrink: float = 0.015
## Gap kept between the floor and the collider (metres).
@export var ground_clearance: float = 0.02
## Body safe margin (metres).
@export var skin: float = 0.004
## Physics layer of the prop (1 = world: the player, dive and bullets treat it like the old static prop).
@export var collision_layer: int = 1
## What stops the prop: world, enemies, player (1 | 2).
@export var collision_mask: int = 3

@export_group("Ledge")
## Physics layers that count as ground under the prop for the ledge check (1 = world).
@export_flags_3d_physics var ledge_ground_mask: int = 1
## Metres: ground must be found within this far above and below the floor the prop stands on, under each support
## point of its footprint. A deeper drop is a ledge (a balcony edge): the prop stops there like at a wall.
@export var ledge_drop: float = 0.25
## Metres the support points sit outside the footprint, so a prop stops this short of the edge instead of with its
## rim exactly on it.
@export var ledge_margin: float = 0.03
## Metres around the support point that goes over a ledge in which ground is looked for, to tell which way the
## ledge faces (so a prop pushed at an angle slides along the edge instead of stopping dead).
@export var ledge_probe_radius: float = 0.2

@export_group("Navigation")
## Cut this prop's footprint out of the level's navigation mesh, so enemies path around it instead of into it
## (LevelBase re-bakes after a pushed prop settles). Off for small props enemies just shove aside.
@export var carve_navigation: bool = false
