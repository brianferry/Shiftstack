extends GutTest
## Autopilot (the Team tree's tier 2): one swap that matches at once, every
## Skills.AUTOPILOT_EVERY seconds; never a setup, a drop or a raise.

var board: StackBoard
var pilot: Autopilot


func before_each() -> void:
	board = StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	pilot = Autopilot.new()


func after_each() -> void:
	board.reset(1)


func test_it_waits_its_turn_then_makes_a_matching_swap() -> void:
	BoardBuilder.setup(board, ["001023"])
	assert_false(pilot.step(Skills.AUTOPILOT_EVERY - 0.1, board), "not yet")
	assert_true(pilot.step(0.2, board), "now")
	var row: Array = board.grid[StackBoard.ROWS - 1]
	assert_eq([row[2].color, row[3].color], [0, 1])
	assert_eq(pilot.timer, 0.0, "the wait starts over")


func test_it_puts_the_cursor_back() -> void:
	BoardBuilder.setup(board, ["001023"])
	board.cursor = Vector2i(4, 3)
	pilot.step(Skills.AUTOPILOT_EVERY, board)
	assert_eq(board.cursor, Vector2i(4, 3))


func test_no_swap_without_an_immediate_match() -> void:
	BoardBuilder.setup(board, ["012340", "123401"])
	assert_eq(Autopilot.find_swap(board), StackBoard.NO_CELL)
	var before := board.snapshot()
	assert_false(pilot.step(Skills.AUTOPILOT_EVERY, board))
	assert_eq(board.snapshot(), before, "nothing moved")


func test_it_never_drops_a_tile_into_a_gap() -> void:
	# Moving the 0 at x=3 into the gap would land it beside the other two
	# after a fall: a setup, not an immediate match.
	BoardBuilder.setup(board, ["...0..", "00.123"])
	assert_eq(Autopilot.find_swap(board), StackBoard.NO_CELL)


func test_it_finds_vertical_matches_too() -> void:
	BoardBuilder.setup(board, ["1.....", "1.....", "01...."])
	assert_eq(Autopilot.find_swap(board), Vector2i(0, StackBoard.ROWS - 1))


func test_it_never_raises() -> void:
	# Review F6: this test never stepped the board, so it could not fail.
	BoardBuilder.setup(board, ["012340"])
	var risen := board.rows_risen
	var offset := board.rise_offset
	for i in 10:
		pilot.step(Skills.AUTOPILOT_EVERY, board)
		BoardBuilder.run(board, 30)  # Rising is frozen; only a raise would move it.
	assert_false(board.raise_held)
	assert_eq([board.rows_risen, board.rise_offset], [risen, offset], "no manual raise")
