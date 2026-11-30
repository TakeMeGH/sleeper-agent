class_name PointsData
extends Resource
## Rules numbers of the points economy (story 024): the starting balance, what a hit and a kill pay, and the
## heart bonus bands. Data file: assets/data/economy/points.tres. Plain functions, no scene needed, so the
## earning rule can be unit-tested.

## Heart bonus band the heart rate is in: CALM pays x1, EDGE (near a limit) x1.5, DANGER (past it) x2.
enum Band { CALM, EDGE, DANGER }

@export_group("Wallet")
## Points a run starts with. Nothing is saved; a restart starts again from this.
@export var start_points: int = 500

@export_group("Payouts")
## Paid once per shot that hits an enemy without killing it (a shotgun blast counts as one hit).
@export var hit_points: int = 10
## Paid instead of the hit amount to the shot that kills this enemy kind.
@export var kill_melee_points: int = 60
@export var kill_ranged_points: int = 80
@export var kill_boss_points: int = 400

@export_group("Heart bonus")
## Rates from calm_min_rate to calm_max_rate, both inclusive, pay the calm multiplier.
@export var calm_min_rate: float = 60.0
@export var calm_max_rate: float = 100.0
## Outside the calm band but from edge_min_rate to edge_max_rate (both inclusive) pays the edge multiplier;
## under edge_min_rate or over edge_max_rate (the danger countdown included) pays the danger multiplier.
@export var edge_min_rate: float = 30.0
@export var edge_max_rate: float = 170.0
@export var calm_multiplier: float = 1.0
@export var edge_multiplier: float = 1.5
@export var danger_multiplier: float = 2.0


## Kill amount of an enemy kind (the hit amount for an unknown kind).
func kill_points_for(kind: EnemyData.Kind) -> int:
	match kind:
		EnemyData.Kind.MELEE:
			return kill_melee_points
		EnemyData.Kind.RANGED:
			return kill_ranged_points
		EnemyData.Kind.BOSS:
			return kill_boss_points
	return hit_points


## The heart bonus band a heart rate (bpm) is in. 60 and 100 are calm; 30 and 170 are edge.
func band_for(rate: float) -> Band:
	if rate >= calm_min_rate and rate <= calm_max_rate:
		return Band.CALM
	if rate >= edge_min_rate and rate <= edge_max_rate:
		return Band.EDGE
	return Band.DANGER


## Multiplier of a band.
func multiplier_for_band(band: Band) -> float:
	match band:
		Band.EDGE:
			return edge_multiplier
		Band.DANGER:
			return danger_multiplier
	return calm_multiplier


## Multiplier for a heart rate (bpm).
func multiplier_for(rate: float) -> float:
	return multiplier_for_band(band_for(rate))


## A base amount times the multiplier of the rate, rounded to whole points.
func payout_for(base: int, rate: float) -> int:
	return roundi(float(base) * multiplier_for(rate))


## Problems with the values; empty when valid.
func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if start_points < 0:
		errors.append("start_points must not be negative")
	if hit_points < 0 or kill_melee_points < 0 or kill_ranged_points < 0 or kill_boss_points < 0:
		errors.append("payouts must not be negative")
	if calm_min_rate > calm_max_rate or edge_min_rate > calm_min_rate or edge_max_rate < calm_max_rate:
		errors.append("bands must nest: edge_min <= calm_min <= calm_max <= edge_max")
	return errors


## "1.5" or "2" for a multiplier (no trailing zeros).
static func format_multiplier(multiplier: float) -> String:
	var text: String = "%.2f" % multiplier
	return text.rstrip("0").rstrip(".")
