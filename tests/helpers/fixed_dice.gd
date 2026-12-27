class_name FixedDice
extends Dice
## Tests: dice that always roll `value` and always pick `pick` (or the low end).

var value: float = 0.0
var pick: int = -1


func roll() -> float:
	return value


func between(low: int, high: int) -> int:
	return clampi(pick, low, high) if pick >= 0 else low
