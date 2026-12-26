# gdlint: disable=max-public-methods
extends GutTest
## Scoring.points and Scoring.counters.


func test_three_tile_clear_is_thirty_points() -> void:
	assert_eq(Scoring.points(3, 1), 30)


func test_combo_adds_thirty_per_tile_over_three() -> void:
	assert_eq(Scoring.points(4, 1), 40 + 30)
	assert_eq(Scoring.points(6, 1), 60 + 90)


func test_chain_bonus_grows_quadratically() -> void:
	assert_eq(Scoring.points(3, 2), 30 + 100)
	assert_eq(Scoring.points(3, 3), 30 + 400)
	assert_eq(Scoring.points(4, 2), 70 + 100)


func test_break_points_reward_chains_and_big_combos_only() -> void:
	assert_eq(Scoring.break_points(3, 1), 0, "a plain match")
	assert_eq(Scoring.break_points(4, 1), 1)
	assert_eq(Scoring.break_points(5, 1), 2)
	assert_eq(Scoring.break_points(3, 2), 2)
	assert_eq(Scoring.break_points(3, 3), 4)
	assert_eq(Scoring.break_points(4, 2), 3)
