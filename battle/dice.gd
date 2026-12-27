class_name Dice
extends RefCounted
## Chance for the fight (crits, dodges, procs, volleys): a seeded rng behind
## two calls, so tests can swap in fixed rolls (tests/helpers/fixed_dice.gd).

var rng := RandomNumberGenerator.new()


## A roll in [0, 1).
func roll() -> float:
	return rng.randf()


## A whole number from `low` to `high`, both included.
func between(low: int, high: int) -> int:
	return rng.randi_range(low, high)
