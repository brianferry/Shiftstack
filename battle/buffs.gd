class_name Buffs
extends RefCounted
## Stacked, timed effects on a party member or a foe, such as Renew ×3 or a
## shield's HP. Adding a stack resets the timer; when it runs out, every stack
## goes at once. Pure data: Battle steps it on wall time.

## id -> stacks
var _stacks: Dictionary = {}
## id -> seconds left
var _left: Dictionary = {}
## id -> seconds it was set to, for drawing how much is left
var _full: Dictionary = {}


## Adds `n` stacks of `id` (at most `max_stacks` in all) and restarts its timer
## at `secs`. Returns the stacks it now has.
func add(id: StringName, max_stacks: int, secs: float, n: int = 1) -> int:
	_stacks[id] = clampi(stacks(id) + n, 0, max_stacks)
	_left[id] = secs
	_full[id] = secs
	return _stacks[id]


func stacks(id: StringName) -> int:
	return _stacks.get(id, 0)


func has(id: StringName) -> bool:
	return stacks(id) > 0


## 0..1 of its time left, for a timer bar.
func fraction(id: StringName) -> float:
	if not has(id):
		return 0.0
	return clampf(_left[id] / maxf(0.001, _full[id]), 0.0, 1.0)


## Seconds left on `id`'s timer (0 when it is not up).
func left(id: StringName) -> float:
	return maxf(0.0, _left.get(id, 0.0))


## Uses up to `n` stacks. Returns how many it used. The effect ends with its last.
func consume(id: StringName, n: int = 1) -> int:
	var used := mini(n, stacks(id))
	if used >= stacks(id):
		remove(id)
	else:
		_stacks[id] -= used
	return used


func remove(id: StringName) -> void:
	_stacks.erase(id)
	_left.erase(id)
	_full.erase(id)


## The active effects, in the order they were first added.
func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _stacks:
		out.append(id)
	return out


func step(delta: float) -> void:
	for id in ids():
		_left[id] -= delta
		if _left[id] <= 0.0:
			remove(id)


func clear() -> void:
	_stacks.clear()
	_left.clear()
	_full.clear()
