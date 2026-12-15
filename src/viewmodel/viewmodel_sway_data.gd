class_name ViewmodelSwayData
extends Resource
## Gun sway tuning (story 041): the viewmodel (gun and both hands) trails a view turn and springs back, rolls into a
## strafe, and bobs while walking on the ground. Only the viewmodel moves: the world camera, the crosshair and the
## shots never do. Angles are degrees, distances metres in camera space (Godot axes: -Z forward, +X right, +Y up).
## Each gun scales the turn lag and slows the spring by its ViewmodelGunData.sway_weight.

## Off: the viewmodel never sways (no lag, roll or bob).
@export var enabled: bool = true
## Point in the viewmodel's own frame (camera space at its base pose) the lag and roll turn it about (zero = the eye,
## so the gun trails the view like a gun held from the shoulders; a point near the gun turns it more in place).
@export var pivot: Vector3 = Vector3.ZERO

@export_group("Turn lag")
## Degrees of lag per degree per second of view turn (yaw against a left or right turn, pitch against an up or down
## look), before the gun's sway weight. A steady pan settles at this times the turn rate.
@export_range(0.0, 0.1, 0.001, "or_greater") var lag_per_degree_per_second: float = 0.015
## Largest lag in degrees on each of yaw and pitch, before the gun's sway weight.
@export_range(0.0, 30.0, 0.1, "or_greater") var lag_cap_degrees: float = 5.0
## The turn rate read from the camera is clamped to this (degrees per second), so a one-frame jump of the view (a level
## start, a restart) cannot throw the gun. Mouse flicks below it all lag the same for the same angle.
@export_range(1.0, 5000.0, 1.0, "or_greater") var max_turn_rate_degrees: float = 1080.0

@export_group("Spring")
## Spring stiffness (1/s^2) that pulls the lag and roll back to their targets, for a gun of sway weight 1. A gun of
## weight w uses stiffness / w, so heavier guns settle slower. sqrt(stiffness) is the spring's angular frequency.
@export_range(1.0, 2000.0, 1.0, "or_greater") var spring_stiffness: float = 150.0
## Damping ratio of the spring: 1 = critically damped (no overshoot), below 1 swings a little past rest and back.
@export_range(0.05, 1.0, 0.01) var spring_damping_ratio: float = 0.8

@export_group("Roll")
## Degrees the gun rolls into a strafe at full_roll_speed sideways (right strafe = roll right). No roll moving forward
## or back, and none during a dive (the dive rolls the camera itself).
@export_range(0.0, 30.0, 0.1, "or_greater") var strafe_roll_degrees: float = 3.0
## Sideways speed (m/s) that gives the full strafe roll; slower strafes roll in proportion.
@export_range(0.1, 20.0, 0.1, "or_greater") var full_roll_speed: float = 5.0
## Degrees the gun rolls into a turn when the turn's lag reaches the cap (in proportion below it).
@export_range(0.0, 30.0, 0.1, "or_greater") var turn_roll_degrees: float = 2.0

@export_group("Walk bob")
## Side swing of the bob (metres, half the full swing). The side moves at half the rate of the up and down, so the gun
## traces a figure of eight.
@export_range(0.0, 0.1, 0.001, "or_greater") var bob_side: float = 0.012
## Up and down bob (metres, half the full travel).
@export_range(0.0, 0.1, 0.001, "or_greater") var bob_up: float = 0.008
## Up-and-down cycles per second for each m/s of ground speed (superspeed bobs faster).
@export_range(0.0, 2.0, 0.01, "or_greater") var bob_rate_per_speed: float = 0.36
## Ground speed (m/s) below which the player counts as standing and the bob eases out.
@export_range(0.0, 5.0, 0.05, "or_greater") var bob_min_speed: float = 0.3
## Seconds for the bob to ease in once the player walks on the ground.
@export_range(0.01, 2.0, 0.01, "or_greater") var bob_ease_in_seconds: float = 0.3
## Seconds for the bob to ease out to rest when the player stops, leaves the ground or dives.
@export_range(0.01, 2.0, 0.01, "or_greater") var bob_ease_out_seconds: float = 0.2

@export_group("Death")
## Seconds for all sway to fade out once the player dies (story 018).
@export_range(0.01, 2.0, 0.01, "or_greater") var death_fade_seconds: float = 0.25
