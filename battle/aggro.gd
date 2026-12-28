class_name Aggro
extends RefCounted
## Dual Mode's aggro (threat, in MMO terms): how much each party member has
## drawn the foe's attention. Damage and healing build it, a Tank builds it
## twice as fast and also from each guard orb, and the foe hits whoever has
## the most (Battle). It starts over with each foe. Pure: Battle feeds it and
## reads it; the party panel shows it. Never used with a party of one, so
## Normal Mode plays as before.

const PER_DAMAGE: float = 1.0  ## For each point of damage dealt.
const PER_HEAL: float = 0.5  ## For each point of HP restored.
const PER_GUARD: float = 10.0  ## A Tank's, for each guard orb (Shield).
const TANK_MULT: float = 2.0
## To take the foe from its target, a member needs this much more aggro
## (10%, as MMOs pull aggro at 110%), so a close race can't flip it to and
## fro.
const STEAL_MARGIN: float = 0.1
## The Dual roles that tank (D-015): they build aggro TANK_MULT times faster.
const TANKS: Array[StringName] = [Classes.KNIGHT]

## Each slot's aggro.
var points: Array[float] = []


## How much faster `role` builds aggro.
static func mult(role: StringName) -> float:
	return TANK_MULT if role in TANKS else 1.0


## Starts over for a party of `n` (a new foe).
func reset(n: int) -> void:
	points.resize(n)
	points.fill(0.0)


## The member in `slot` (class `role`) dealt `dealt` damage; `scale` is their
## own multiplier on it (DualKit.aggro_mult: Provoke, Focus).
func on_damage(slot: int, role: StringName, dealt: int, scale: float = 1.0) -> void:
	points[slot] += dealt * PER_DAMAGE * mult(role) * scale


## The member in `slot` (class `role`) restored `healed` HP, to anyone.
func on_heal(slot: int, role: StringName, healed: int) -> void:
	points[slot] += healed * PER_HEAL * mult(role)


## `orbs` guard orbs landed for the member in `slot`; only a Tank's count.
func on_guard(slot: int, role: StringName, orbs: int) -> void:
	if role in TANKS:
		points[slot] += orbs * PER_GUARD


## The slot the foe goes after: one with STEAL_MARGIN more aggro than
## `current` (the most such), else `current`.
func top(current: int) -> int:
	var best := current
	for i in points.size():
		if points[i] > points[current] * (1.0 + STEAL_MARGIN) and points[i] > points[best]:
			best = i
	return best


## The member in `slot`'s aggro, rounded, for the panel.
func shown(slot: int) -> int:
	return roundi(points[slot]) if slot < points.size() else 0
