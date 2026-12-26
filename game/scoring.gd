class_name Scoring
extends RefCounted
## Score and Break rules for a board clear. Pure functions.


## Points for clearing `size` tiles at once at chain level `chain`.
static func points(size: int, chain: int) -> int:
	var total := size * 10
	if size >= 4:
		total += (size - 3) * 30
	if chain >= 2:
		total += 100 * (chain - 1) * (chain - 1)
	return total


## How much a clear fills a foe's Break gauge: one per tile past three, and
## two per chain step. A plain 3-match gives nothing, so only good board play
## (combos and chains) breaks foes and counters heavy hits.
static func break_points(size: int, chain: int) -> int:
	return maxi(0, size - 3) + 2 * (chain - 1)
