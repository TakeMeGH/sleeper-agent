class_name PushablePropData
extends Resource
## Push behaviour of one kind of loose prop (canteen tables, plaza bins and railings). Used by PushableProp,
## which integrates planar rigid-body motion from these numbers when enemies push it (story 021) and tumbles as a
## Jolt rigid body when a grenade blast throws it (story 039); the values live in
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
## Seed of the generator that picks the spin direction of a dead-centre knock (deterministic).
@export var knock_seed: int = 1
## A prop tilted more than this (degrees; lying on its side or upside down after a blast, story 039) takes no knock:
## enemies only push it, at their walking pace (story 021).
@export var knock_max_tilt_degrees: float = 30.0

@export_group("Blast")
## Speed (m/s) a grenade blast gives this kind at falloff 1 (the blast's inner radius), along the blast's direction from
## its centre to the prop's nearest point; the blast's falloff scales it down toward the edge. 0 (with blast_lift_speed 0)
## = blasts do not move this kind. The throw goes in at the prop's point nearest the centre, so a low or off-centre blast
## also spins and tips it (story 039). Adds to the speed a prop that is still tumbling already has.
@export var blast_throw_speed: float = 0.0
## Upward speed (m/s) a blast gives at falloff 1, so it leaves the floor. Part of the same throw at the nearest point:
## the stronger it is against blast_throw_speed, the more a blast at the foot lifts the near side and flips the prop away
## from it; a weak lift lets a low blast kick the foot out instead (the top falls toward the blast).
@export var blast_lift_speed: float = 0.0
## How much the off-centre throw spins and tips the prop: 1 = the spin a real impulse at the nearest point gives a solid
## box of this mass, 0 = none (the prop only flies).
@export var blast_spin_factor: float = 0.5
## Speed cap (m/s) on a tumbling prop after each blast, so several blasts add up only to this.
@export var blast_speed_cap: float = 12.0
## Spin cap (degrees per second) on a tumbling prop after each blast.
@export var blast_spin_cap: float = 720.0

@export_group("Tumble")
## While a blast tumbles it, the prop is a Jolt rigid body with these surface values (story 039).
## Friction against floors, walls and other props (Jolt PhysicsMaterial friction).
@export var tumble_friction: float = 0.6
## Bounce on landing (PhysicsMaterial bounce, 0 = dead).
@export_range(0.0, 1.0, 0.05) var tumble_bounce: float = 0.1
## Linear damping while tumbling (per second, added to the project default).
@export var tumble_linear_damp: float = 0.2
## Angular damping while tumbling (per second, added to the project default).
@export var tumble_angular_damp: float = 0.6
## At rest when slower than this (m/s)...
@export var tumble_rest_speed: float = 0.08
## ...and turning slower than this (degrees per second)...
@export var tumble_rest_turn_rate: float = 6.0
## ...for this many seconds (world time) while something under it (floor, bench, another prop; not a person) holds it.
## Then it becomes the pushable prop again in the pose it landed in.
@export var tumble_rest_seconds: float = 0.25
## Seconds of tumbling after which the damping rises to tumble_settle_damp, so it cannot wobble or slide on forever.
@export var tumble_settle_after_seconds: float = 5.0
## Linear and angular damping (per second) once tumble_settle_after_seconds has passed.
@export var tumble_settle_damp: float = 6.0
## Metres: the rested prop is held when a ray from this far above to this far below one of its box's four lowest
## corners (or from its centre to this far under its lowest point) finds something on ledge_ground_mask that is not
## the player. Rays, so a thin railing lying flat on a one-sided floor counts too.
@export var tumble_support_probe: float = 0.05
## Metres: a tumbling prop that falls this far below where it started (out of the level) is put back there.
@export var tumble_fall_limit: float = 40.0
## Metres the pushable collider sits above where the tumbled body came to rest (Jolt lets bodies sink up to 0.02 m),
## so it slides clear of the floor when enemies push it.
@export var settle_lift: float = 0.03
## Metres the rested pose may be raised so its lowest corners sit on the surface under them instead of sunk into it.
@export var settle_floor_snap: float = 0.05
## Metres a rested box may sink into or touch geometry before it counts as poking into it (Jolt allows 0.02 m).
@export var settle_inside_tolerance: float = 0.03
## Speed (m/s) at which a rested body that pokes into geometry slides out of it while still a Jolt body (collisions
## respected, no jump)...
@export var settle_unstick_speed: float = 0.4
## ...for at most this many seconds (world time); then it settles where it is, with a warning naming what it hit.
@export var settle_unstick_max_seconds: float = 0.5
## What the rested box must not poke into (1 = world: floors, walls, benches, other props).
@export_flags_3d_physics var settle_clear_mask: int = 1

@export_group("Riders")
## Bottles and bowls on a table (LevelBase table_decor) fall off when the table's up axis tilts past this (degrees).
@export var rider_drop_degrees: float = 35.0
## kg of a fallen rider (a small Jolt rigid body around its mesh bounds).
@export var rider_mass: float = 0.4
## Friction of a fallen rider.
@export var rider_friction: float = 0.7
## Bounce of a fallen rider.
@export_range(0.0, 1.0, 0.05) var rider_bounce: float = 0.15
## Smallest side (metres) of a fallen rider's collider.
@export var rider_min_size: float = 0.04
## What a fallen rider lands on and rolls against (1 = world, which props and the player share). It is on no layer
## itself, so enemies, blasts and bullet rays never see it; the player, on layer 1, can kick it (Jolt pairs two bodies
## when either one's mask has the other's layer).
@export_flags_3d_physics var rider_collision_mask: int = 1
## Most speed (m/s) a rider falls off with. The table's surface speed where it sat (its spin times the lever arm can
## reach 20 m/s) would throw it across the room and out of an opening.
@export var rider_max_speed: float = 5.0
## Metres below the floor under the point where a rider fell off at which it counts as out of the level: it is put back
## on that floor (or removed when there was none), with a warning.
@export var rider_fall_limit: float = 1.0

@export_group("Landing sound")
## The thud a tumbling prop makes when it lands or strikes something (story 039; placeholder). Null = silent.
@export var thud_stream: AudioStream
## Audio bus of the thud.
@export var thud_bus: StringName = &"SFX"
## Impact speed (m/s: the velocity change of one physics step that gravity did not make) below which there is no thud.
@export var thud_min_speed: float = 1.5
## Impact speed (m/s) at which the thud is at full volume.
@export var thud_full_speed: float = 8.0
## Volume (dB) at thud_min_speed...
@export var thud_min_volume_db: float = -18.0
## ...rising to this at thud_full_speed.
@export var thud_max_volume_db: float = 0.0
## Seconds (world time) after a thud before the same prop thuds again.
@export var thud_cooldown_seconds: float = 0.12
## Pitch of this kind's thud (the one placeholder sound serves all kinds).
@export var thud_pitch: float = 1.0
## AudioStreamPlayer3D unit_size (metres at which it plays at full volume).
@export var thud_unit_size: float = 6.0
## AudioStreamPlayer3D max_distance (metres beyond which it is silent).
@export var thud_max_distance: float = 45.0
## Thuds one prop can play at once.
@export var thud_max_polyphony: int = 2
## Contact points the tumble body reports per step (contact monitoring, for the thud and chain hits). A box on the floor
## alone takes 4, so this must leave room for the floor, a wall and the prop it strikes.
@export var tumble_max_contacts: int = 16

@export_group("Chain hits")
## A tumbling prop that strikes a prop that is not tumbling hands its momentum on (story 039). Approach speed (m/s) at
## the contact from which the struck prop tumbles too...
@export var chain_tumble_speed: float = 2.5
## ...and from which (below chain_tumble_speed) it only gets the flat knock. Slower contacts (leaning, resting) do nothing.
@export var chain_knock_min_speed: float = 0.5
## Bounce kept in the hand-on (0 = the two meet and share the speed, 1 = elastic).
@export_range(0.0, 1.0, 0.05) var chain_bounce: float = 0.2
## Seconds during which the same two props cannot hand on again, either way round (no ping-pong).
@export var chain_pair_window_seconds: float = 0.5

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
