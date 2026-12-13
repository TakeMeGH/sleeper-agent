class_name BulletLookData
extends Resource
## Story 042: how bullets are drawn and pooled (Bullets), and the bullet of an enemy whose data has no gun.
## Data file: assets/data/weapons/bullet_look.tres. Each gun's own speed, colour and width are in its GunData.

@export_group("Streak")
## Seconds of travel a streak spans: its length is the bullet's speed x its zone scale x streak_seconds, clamped
## between min_streak_length and max_streak_length (m), and never longer than the distance it has travelled. A slowed
## bullet is a short streak. 0.005 s is 0.6 m at 120 m/s (chosen by Abdul 2026-12-13; it was 0.02 s, 2.4 m).
@export_range(0.001, 1.0, 0.001, "or_greater") var streak_seconds: float = 0.005
@export_range(0.0, 10.0, 0.01, "or_greater") var min_streak_length: float = 0.15
@export_range(0.01, 50.0, 0.01, "or_greater") var max_streak_length: float = 1.0
## Metres of travel over which a player bullet's streak blends from the gun's muzzle onto the crosshair line.
@export_range(0.01, 50.0, 0.01, "or_greater") var muzzle_join_distance: float = 6.0

@export_group("Pool")
## Most bullets in flight at once (the streak pool size). At the cap the oldest bullet is removed first.
@export_range(1, 4096, 1, "or_greater") var live_cap: int = 256

@export_group("Enemy fallback")
## The bullet of an enemy whose data has no gun: speed (m/s), streak colour and streak width (m).
@export_range(0.1, 1000.0, 0.1, "or_greater") var enemy_speed: float = 60.0
@export var enemy_color: Color = Color(1.0, 0.5, 0.3, 1.0)
@export_range(0.001, 1.0, 0.001, "or_greater") var enemy_width: float = 0.035
