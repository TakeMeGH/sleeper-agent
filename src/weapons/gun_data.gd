class_name GunData
extends Resource
## Data definition of one gun. All gun tuning lives in the .tres instances.

## Stable identifier used by ammo pickups (for example &"smg").
@export var gun_id: StringName = &""
@export var display_name: String = ""
## Short name shown in the HUD slot row and as the big banner on pickup; falls back to display_name when empty.
@export var short_name: String = ""
@export_group("Firing")
## Damage per pellet passed to take_hit().
@export var damage: float = 1.0
## Shots per second.
@export var fire_rate: float = 1.0
## True: keeps firing while the button is held. False: one shot per press.
@export var automatic: bool = false
## Bullets per shot (each pellet is its own bullet, story 042).
@export var pellets: int = 1
## Half-angle of the spread cone, in degrees.
@export var spread_degrees: float = 0.0
## Range of a bullet in metres of its own travel (story 042).
@export var max_range: float = 200.0
## Strength of the push per pellet. take_hit() receives the unit shot direction
## multiplied by this value, so direction.length() is the pushback strength.
@export var pushback: float = 1.0
@export_group("Bullet")
## Speed of this gun's bullets in m/s of their own time (story 042). Inside a slow-motion zone it is scaled by the
## zone's time scale; the bullet keeps it across the zone's edge.
@export_range(0.1, 1000.0, 0.1, "or_greater") var bullet_speed: float = 120.0
## Colour of the short bright streak each bullet is drawn as (an Overdosed gun's bullets take the Overdose colour).
@export var bullet_color: Color = Color(1.0, 0.9, 0.6, 1.0)
## Width of the streak in metres.
@export_range(0.001, 1.0, 0.001, "or_greater") var bullet_width: float = 0.025
@export_group("Ammo")
@export var magazine_size: int = 1
## Spare ammo the gun starts with (ignored when infinite_spare).
@export var starting_spare: int = 0
## Cap on spare ammo that pickups can add up to.
@export var max_spare: int = 0
## True: reloads never run out (the pistol).
@export var infinite_spare: bool = false
## Seconds a reload takes (magazine guns; ignored when shell_load_time > 0).
@export var reload_time: float = 1.0
## Seconds per shell for a shell-by-shell reload (the shotgun, Unity shell_load_time). 0 = magazine reload.
## A shell reload loads one shell each interval until full or out of spare, and a shot interrupts it.
@export var shell_load_time: float = 0.0
@export_group("Projectile")
## When set, each pellet launches this grenade instead of a bullet (story 035: the grenade launcher). Null for
## every bullet gun. A projectile gun's damage is the blast's damage at the centre, and pushback its full push.
@export var projectile: GrenadeData
