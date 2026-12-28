extends GutTest
## Aggro (D-016): damage and healing build it, a Tank twice as fast and from
## its guard orbs too, and the foe's target is whoever has the most.

var aggro: Aggro


func before_each() -> void:
	aggro = Aggro.new()
	aggro.reset(2)


func test_damage_builds_it_and_a_tank_twice_as_fast() -> void:
	aggro.on_damage(0, Classes.KNIGHT, 10)
	aggro.on_damage(1, Classes.MAGE, 10)
	assert_eq(aggro.points, [20.0, 10.0] as Array[float])


func test_healing_builds_half_as_much() -> void:
	aggro.on_heal(1, Classes.HEALER, 10)
	assert_eq(aggro.points[1], 10 * Aggro.PER_HEAL)


func test_only_a_tanks_guard_orbs_count() -> void:
	aggro.on_guard(0, Classes.KNIGHT, 2)
	aggro.on_guard(1, Classes.ROGUE, 2)
	assert_eq(aggro.points, [2 * Aggro.PER_GUARD, 0.0] as Array[float])


func test_the_top_wins_and_a_tie_keeps_the_target() -> void:
	assert_eq(aggro.top(1), 1, "a tie keeps the current target")
	aggro.on_damage(0, Classes.MAGE, 1)
	assert_eq(aggro.top(1), 0)


func test_each_foe_starts_over() -> void:
	aggro.on_damage(0, Classes.MAGE, 5)
	aggro.reset(2)
	assert_eq(aggro.points, [0.0, 0.0] as Array[float])
	assert_eq(aggro.shown(5), 0, "a slot out of range shows 0")
