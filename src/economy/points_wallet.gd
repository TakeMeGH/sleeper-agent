class_name PointsWallet
extends RefCounted
## The run's points: a balance that never goes below 0, a counter of everything earned, and an all-or-nothing
## spend. A plain object (no scene), owned by RunState and injected where it is used, so the earning and spend
## rules can be unit-tested. Stories 026, 027 and 029 spend through try_spend.

## Emitted after every change of the balance; delta is positive for a gain, negative for a spend.
signal points_changed(balance: int, delta: int)
## Emitted for every gain (also carried by points_changed).
signal points_earned(amount: int)
## Emitted when a spend took points (also carried by points_changed).
signal points_spent(amount: int)
## Emitted when a spend was refused because the balance is too low; nothing was taken.
signal spend_refused(amount: int)

var _balance: int = 0
var _earned: int = 0


func _init(start_balance: int = 0) -> void:
	_balance = maxi(start_balance, 0)


## Points now.
func get_balance() -> int:
	return _balance


## Points earned since the run (or the last reset) began; spending does not lower it.
func get_earned() -> int:
	return _earned


## True when a price can be paid in full.
func can_afford(price: int) -> bool:
	return price >= 0 and price <= _balance


## Adds points. Amounts of 0 or less are ignored.
func earn(amount: int) -> void:
	if amount <= 0:
		return
	_balance += amount
	_earned += amount
	points_earned.emit(amount)
	points_changed.emit(_balance, amount)


## Takes the whole price or nothing. Returns true when it was taken. A price over the balance, or a negative
## one, takes nothing, emits spend_refused and returns false. A price of 0 succeeds and changes nothing.
func try_spend(price: int) -> bool:
	if price < 0 or price > _balance:
		spend_refused.emit(price)
		return false
	if price == 0:
		return true
	_balance -= price
	points_spent.emit(price)
	points_changed.emit(_balance, -price)
	return true


## Starts again: the balance becomes start_balance and the earned counter 0 (a new run).
func reset(start_balance: int) -> void:
	var previous: int = _balance
	_balance = maxi(start_balance, 0)
	_earned = 0
	if _balance != previous:
		points_changed.emit(_balance, _balance - previous)
