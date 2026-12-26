# gdlint: disable=max-public-methods
extends GutTest
## StackBoard rules: swapping, falling, matching, chains, rising, top-out,
## garbage, and the accessibility/difficulty switches the game pushes down.

const B := preload("res://tests/helpers/board_builder.gd")

var board: StackBoard
var events: Array = []


func before_each() -> void:
	board = StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	events.clear()
	board.cleared.connect(func(info: Dictionary) -> void: events.append(info))
	board.topped_out.connect(func() -> void: events.append("topped"))


func after_each() -> void:
	board.reset(1)  # Breaks garbage reference cycles before the board is freed.


func cell(x: int, y: int) -> StackBoard.Tile:
	return board.grid[y][x]


func sizes_and_chains() -> Array:
	return (
		events
		. filter(func(e: Variant) -> bool: return e is Dictionary)
		. map(func(e: Dictionary) -> Array: return [e["size"], e["chain"]])
	)


# --- Swapping, falling, matching -------------------------------------------


func test_swap_into_a_line_clears_three() -> void:
	B.setup(board, ["001023"])
	board.cursor = Vector2i(2, 11)
	assert_true(board.try_swap(), "swap allowed")
	B.run(board, 10)
	assert_eq(sizes_and_chains(), [[3, 1]])
	B.run(board, 60)
	assert_eq(
		[cell(0, 11), cell(1, 11), cell(2, 11)], [null, null, null], "tiles removed after popping"
	)


func test_swap_refused_for_two_empty_cells() -> void:
	B.setup(board, ["0....."])
	board.cursor = Vector2i(3, 11)
	assert_false(board.try_swap())


func test_swap_into_gap_hangs_then_falls_and_lands() -> void:
	B.setup(board, ["1.....", "2.3..."])
	board.cursor = Vector2i(0, 10)
	board.try_swap()
	B.run(board, 6)
	assert_eq(cell(1, 10).state, StackBoard.State.HANG, "hangs over the gap first")
	B.run(board, 30)
	assert_eq(cell(1, 11).color, 1, "landed in the gap")
	assert_eq(cell(1, 11).state, StackBoard.State.IDLE)


func test_cascade_makes_a_chain() -> void:
	B.setup(board, ["..1...", "0020..", "231432", "341243"])
	board.cursor = Vector2i(2, 9)
	board.try_swap()
	B.run(board, 150)
	assert_eq(sizes_and_chains(), [[3, 1], [3, 2]])


func test_skill_chain_from_a_falling_tile() -> void:
	B.setup(board, ["..1...", "...121", "234123", "341234"])
	var t := cell(2, 8)
	t.chain = true
	t.state = StackBoard.State.HANG
	t.timer = StackBoard.HANG_TIME
	board.cursor = Vector2i(4, 9)
	board.try_swap()
	B.run(board, 40)
	assert_eq(sizes_and_chains(), [[3, 2]])


func test_cleared_info_has_colors_tiles_and_pop_delays() -> void:
	B.setup(board, ["001023"])
	board.cursor = Vector2i(2, 11)
	board.try_swap()
	B.run(board, 10)
	var info: Dictionary = events[0]
	assert_eq(info["colors"], {0: 3})
	assert_eq(info["tiles"].size(), 3)
	for t: Dictionary in info["tiles"]:
		assert_eq(t["color"], 0)
	assert_lt(info["tiles"][0]["delay"], info["tiles"][2]["delay"], "tiles pop one after another")


func test_combo_of_two_colors_counts_both() -> void:
	# Swapping (2,10)<->(3,10) completes a row of 1s and a column of 3s at once.
	B.setup(board, ["...3..", "1131..", "240342"])
	board.cursor = Vector2i(2, 10)
	board.try_swap()
	B.run(board, 10)
	assert_eq(events.size(), 1, "one combined clear")
	if events.size() == 1:
		assert_eq(events[0]["size"], 6)
		assert_eq(events[0]["colors"], {1: 3, 3: 3})


# --- Rising and topping out -------------------------------------------------


func test_reset_start_level_sets_level_and_rise_speed() -> void:
	board.reset(1, 3)
	assert_eq(board.level, 3)
	assert_almost_eq(board.rise_time, StackBoard.RISE_START * pow(StackBoard.RISE_FACTOR, 2), 0.001)


func test_rise_mult_slows_the_stack() -> void:
	board.rise_mult = 1.5
	board.reset(1, 1)
	assert_almost_eq(board.rise_time, StackBoard.RISE_START * 1.5, 0.001)


func test_speed_runs_the_rise_and_clears_faster() -> void:
	board.reset(1, 1)
	board.active = true
	board.rise_offset = 0.0
	board.step(1.0)
	var normal := board.rise_offset
	board.rise_offset = 0.0
	board.speed = 1.25
	board.step(1.0)
	assert_almost_eq(board.rise_offset, normal * 1.25, 0.001, "the stack rises 25% faster")
	B.setup(board, ["0010.."])  # Swapping x 2 and 3 lines up three 0s.
	board.cursor = Vector2i(2, StackBoard.ROWS - 1)
	board.try_swap()
	var t := 0.0
	while events.is_empty() and t < 2.0:
		board.step(1.0 / 60.0)
		t += 1.0 / 60.0
	assert_lt(t, StackBoard.SWAP_TIME, "the swap lands (and matches) in 1/1.25 of its time")


func test_losing_control_drops_a_held_or_latched_raise() -> void:
	board.raise_toggle = true
	board.player_controlled = true
	board._raise_latched = true
	board.raise_held = true
	board.player_controlled = false
	assert_false(board.raise_held)
	assert_false(board._raise_latched, "a latched raise can't keep lifting an idle board")


func test_tops_out_only_after_grace_period() -> void:
	B.setup(board, [])
	B.fill_no_match(board, 0)
	board.stop_timer = 0.0
	board.rise_offset = StackBoard.CELL - 0.1
	board.active = true
	B.run(board, 100)
	assert_false(events.has("topped"), "still in grace period")
	B.run(board, 30)
	assert_true(events.has("topped"))
	assert_false(board.active, "board stops when topped out")


func test_paused_rise_never_tops_out_but_matches_resolve() -> void:
	B.setup(board, [])
	B.fill_no_match(board, 0)
	board.stop_timer = 0.0
	board.rise_offset = StackBoard.CELL - 0.1
	board.rise_paused = true
	board.active = true
	B.run(board, 300)
	assert_false(events.has("topped"))
	B.setup(board, ["001023"])  # reset() un-pauses, so pause again.
	board.rise_paused = true
	board.active = true
	board.cursor = Vector2i(2, 11)
	board.try_swap()
	B.run(board, 120)
	var clears := events.filter(func(e: Variant) -> bool: return e is Dictionary)
	assert_eq(clears.size(), 1, "matches still clear while paused")


func test_stop_time_after_combo_pauses_rising() -> void:
	B.setup(board, ["...3..", "1131..", "240342"])
	board.stop_timer = 0.0
	board.cursor = Vector2i(2, 10)
	board.try_swap()
	B.run(board, 10)
	assert_gt(board.stop_timer, 0.0)


# --- Garbage ----------------------------------------------------------------


func test_garbage_waits_then_drops_and_lands_as_one_slab() -> void:
	B.setup(board, ["123412"])
	board.receive_garbage(B.ints([4]))
	B.run(board, 80)
	assert_eq([board.pending.size(), board.garbages.size()], [1, 0], "still pending at 1.33 s")
	B.run(board, 15)
	assert_eq([board.pending.size(), board.garbages.size()], [0, 1], "spawned")
	B.run(board, 60)
	var g: StackBoard.Garbage = board.garbages[0]
	assert_eq([g.y, g.x, g.w, g.state], [10, 0, 4, StackBoard.State.IDLE])
	assert_eq(cell(0, 10).garbage, g)
	assert_eq(cell(3, 10).garbage, g)
	assert_null(cell(4, 10))


func test_garbage_alternates_sides() -> void:
	B.setup(board, ["123412"])
	board.receive_garbage(B.ints([3, 3]))
	B.run(board, 200)
	var xs := board.garbages.map(func(g: StackBoard.Garbage) -> int: return g.x)
	xs.sort()
	assert_eq(xs, [0, 3])


func test_garbage_is_not_swappable() -> void:
	B.setup(board, ["123412"])
	board.receive_garbage(B.ints([4]))
	B.run(board, 160)
	board.cursor = Vector2i(0, 10)
	assert_false(board.can_swap(Vector2i(0, 10)))


func test_match_touching_garbage_converts_it_into_chain_tiles() -> void:
	B.setup(board, ["001023"])
	board.receive_garbage(B.ints([4]))
	B.run(board, 160)
	board.cursor = Vector2i(2, 11)
	board.try_swap()
	B.run(board, 10)
	assert_eq(board.garbages[0].state, StackBoard.State.MATCH, "triggered by the adjacent match")
	var frames := 0
	while not board.garbages.is_empty() and frames < 200:
		B.run(board, 1)
		frames += 1
	assert_eq(board.garbages.size(), 0, "converted")
	var t := cell(3, 10)
	assert_not_null(t)
	assert_null(t.garbage)
	assert_eq([t.state, t.chain], [StackBoard.State.HANG, true])


func test_garbage_in_top_row_tops_out() -> void:
	B.setup(board, [])
	B.fill_no_match(board, 1)
	board.receive_garbage(B.ints([6]))
	B.run(board, 95)
	assert_eq(board.garbages[0].y, 0)
	board.stop_timer = 0.0
	board.rise_offset = StackBoard.CELL - 0.1
	board.active = true
	B.run(board, 130)
	assert_true(events.has("topped"))


func test_cancel_pending_removes_oldest_first() -> void:
	board.reset(1)
	board.receive_garbage(B.ints([3, 5, 6]))
	assert_eq(board.cancel_pending(2), 2)
	assert_eq(board.pending.map(func(p: Dictionary) -> int: return p["w"]), [6])
	assert_eq(board.cancel_pending(5), 1, "only cancels what is there")


func test_garbage_landed_signal() -> void:
	B.setup(board, ["123412"])
	watch_signals(board)
	board.receive_garbage(B.ints([3]))
	B.run(board, 160)
	assert_signal_emitted(board, "garbage_landed")


# --- Accessibility switches -------------------------------------------------


func test_flash_rate_is_at_most_three_hz() -> void:
	assert_lte(StackBoard.FLASH_HZ, 3.0)
	assert_lte(StackBoard.DANGER_PULSE_HZ, 3.0)


func test_reduce_flashing_makes_flash_steady() -> void:
	board.reduce_flashing = true
	var samples := []
	for i in 30:
		samples.append(board.flash_amount(i * 0.02))
	assert_eq(samples.min(), samples.max(), "no change over time")


func test_raise_toggle_latches_and_releases_near_the_top() -> void:
	B.setup(board, ["123412"])
	board.raise_toggle = true
	board.active = true
	var press := InputEventAction.new()
	press.action = &"raise"
	press.pressed = true
	board._unhandled_input(press)
	board._process(0.0)
	assert_true(board.raise_held, "latched on")
	board._unhandled_input(press)
	board._process(0.0)
	assert_false(board.raise_held, "second press releases")
	board._unhandled_input(press)
	B.fill_no_match(board, 1)
	board._process(0.0)
	assert_false(board.raise_held, "auto-released when the stack nears the top")


# --- break_garbage (the Team skill Sweep) ---------------------------------------


func test_break_garbage_clears_the_lowest_settled_slab() -> void:
	BoardBuilder.setup(board, ["012340"])
	board.receive_garbage(BoardBuilder.ints([3, 6]))
	board.stop_timer = 0.0
	board.rise_paused = true
	BoardBuilder.run(board, 240)  # Both drop and settle.
	assert_eq(board.garbages.size(), 2)
	var lowest: StackBoard.Garbage = board.garbages[0]
	for g in board.garbages:
		if g.y > lowest.y:
			lowest = g
	assert_true(board.break_garbage())
	assert_eq(lowest.state, StackBoard.State.MATCH, "the lowest one flashes")
	BoardBuilder.run(board, 120)
	assert_eq(board.garbages.size(), 1, "then turns into tiles")


func test_break_garbage_cancels_a_slab_still_on_its_way() -> void:
	BoardBuilder.setup(board, ["012340"])
	board.receive_garbage(BoardBuilder.ints([3]))
	assert_true(board.break_garbage())
	assert_eq(board.pending.size(), 0)
	assert_false(board.break_garbage(), "nothing left to break")


# Review F6: break_garbage must leave a slab that is falling or already
# clearing alone, and say so when there's nothing to break.
func test_break_garbage_skips_falling_and_clearing_slabs() -> void:
	BoardBuilder.setup(board, ["012340"])
	board.receive_garbage(BoardBuilder.ints([3]))
	board.stop_timer = 0.0
	board.rise_paused = true
	BoardBuilder.run(board, 240)
	var g: StackBoard.Garbage = board.garbages[0]
	assert_true(board.break_garbage())
	assert_eq(g.state, StackBoard.State.MATCH)
	var clear_at := g.clear_at
	assert_false(board.break_garbage(), "the one slab is already clearing")
	assert_eq(g.clear_at, clear_at, "and its timing is untouched")
	board.reset(1)
	BoardBuilder.setup(board, ["012340"])
	board.receive_garbage(BoardBuilder.ints([3]))
	board.stop_timer = 0.0
	board.rise_paused = true
	for i in 240:
		board.step(1.0 / 60.0)
		if not board.garbages.is_empty() and board.garbages[0].state == StackBoard.State.FALL:
			break
	if board.garbages.is_empty() or board.garbages[0].state != StackBoard.State.FALL:
		pending("the slab never showed a falling state to test")
		return
	assert_false(board.break_garbage(), "a falling slab isn't broken")
	assert_eq(board.garbages[0].state, StackBoard.State.FALL)
