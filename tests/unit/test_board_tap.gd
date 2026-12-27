extends GutTest
## Touch on the board, phone additions: tap-to-swap (tap a tile, then the
## tile beside it) and the drag deadzone (a drag swaps only once the finger is
## well past the tile's column).

const B := preload("res://tests/helpers/board_builder.gd")
const DT := 1.0 / 60.0

var board: StackBoard
var swaps: int = 0


func before_each() -> void:
	board = StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	board.active = true
	swaps = 0
	board.swapped.connect(func() -> void: swaps += 1)


func after_each() -> void:
	board.reset(1)  # Breaks garbage's Tile/Garbage cycle, or it leaks.


func center(x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) * StackBoard.CELL, (y + 0.5) * StackBoard.CELL - board.rise_offset)


func colors(y: int) -> Array:
	var out := []
	for x in StackBoard.COLS:
		var t: StackBoard.Tile = board.grid[y][x]
		out.append(t.color if t != null else -1)
	return out


func tap_at(x: int, y: int) -> void:
	board.touch_down(center(x, y))
	board.touch_up()


func run_frames(n: int) -> void:
	for i in n:
		board._process(DT)


func test_tapping_a_tile_then_its_neighbour_swaps_them() -> void:
	B.setup(board, ["0123.."])
	tap_at(1, 11)
	assert_eq(board.picked(), Vector2i(1, 11), "the first tap picks")
	assert_eq(swaps, 0)
	tap_at(2, 11)
	assert_eq(swaps, 1, "the second, beside it, swaps")
	assert_eq(board.picked(), StackBoard.NO_CELL)
	run_frames(20)
	assert_eq(colors(11), [0, 2, 1, 3, -1, -1])


func test_tap_to_swap_works_leftward_and_into_a_gap() -> void:
	B.setup(board, ["0123.."])
	tap_at(3, 11)
	tap_at(4, 11)
	run_frames(60)
	assert_eq(colors(11), [0, 1, 2, -1, 3, -1], "into the gap beside it")
	B.setup(board, ["0123.."])
	tap_at(2, 11)
	tap_at(1, 11)
	run_frames(20)
	assert_eq(colors(11), [0, 2, 1, 3, -1, -1])


func test_a_tap_that_is_not_beside_the_pick_picks_again() -> void:
	B.setup(board, ["012340"])
	tap_at(0, 11)
	tap_at(3, 11)
	assert_eq(swaps, 0)
	assert_eq(board.picked(), Vector2i(3, 11), "the new tile is picked instead")
	tap_at(3, 11)
	assert_eq(board.picked(), Vector2i(3, 11), "tapping it again keeps it")
	B.setup(board, ["0.....", "123401"])
	tap_at(0, 10)
	tap_at(1, 11)
	assert_eq(swaps, 0, "not in the same row")


func test_a_tap_on_empty_or_garbage_picks_nothing() -> void:
	B.setup(board, ["0....."])
	tap_at(3, 11)
	assert_eq(board.picked(), StackBoard.NO_CELL)
	board.receive_garbage(B.ints([6]))
	B.run(board, 400)
	var y := -1
	for row in StackBoard.ROWS:
		var t: StackBoard.Tile = board.grid[row][2]
		if t != null and t.garbage != null:
			y = row
	assert_gt(y, -1, "garbage landed")
	tap_at(2, y)
	assert_eq(board.picked(), StackBoard.NO_CELL, "garbage can't be picked")


func test_a_drag_that_swaps_is_not_a_tap() -> void:
	B.setup(board, ["0123.."])
	board.touch_down(center(0, 11))
	board.touch_drag(center(1, 11))
	board.touch_up()
	assert_eq(swaps, 1)
	assert_eq(board.picked(), StackBoard.NO_CELL, "a drag picks nothing")


func test_the_pick_rises_with_the_stack_and_clears_when_the_board_stops() -> void:
	B.setup(board, ["0123.."])
	tap_at(1, 11)
	board._push_row()
	assert_eq(board.picked(), Vector2i(1, 10), "it rose with its tile")
	board.active = false
	assert_eq(board.picked(), StackBoard.NO_CELL)


func test_a_drag_swaps_only_past_the_deadzone() -> void:
	B.setup(board, ["0123.."])
	var c := StackBoard.CELL
	board.touch_down(center(0, 11))
	var edge := Vector2(c * (1.0 + StackBoard.DRAG_DEADZONE) - 2, center(0, 11).y)
	assert_eq(board.touch_drag(edge), 0, "just over the line: no swap yet")
	assert_eq(board.touch_drag(edge + Vector2(4, 0)), 1, "past the deadzone: a swap")
	run_frames(20)
	var back := Vector2(c * (1.0 - StackBoard.DRAG_DEADZONE) + 2, center(0, 11).y)
	assert_eq(board.touch_drag(back), 0, "back over the line: still held where it is")
	assert_eq(board.touch_drag(back - Vector2(4, 0)), 1, "well back: it returns")


# Re-review: a drag that can't move its tile (off the well's edge, or from an
# empty cell) was still a tap on lift, and swapped with the pick the wrong way.
func test_a_drag_off_the_edge_or_from_an_empty_cell_is_never_a_tap() -> void:
	B.setup(board, ["......", "0123.."])
	tap_at(1, 11)
	board.touch_down(center(0, 11))
	board.touch_drag(center(0, 11) + Vector2(-2.0 * StackBoard.CELL, 0))
	board.touch_up()
	assert_eq(swaps, 0, "a leftward drag at the edge doesn't move the tile right")
	B.setup(board, ["......", "012345"])
	tap_at(4, 11)
	board.touch_down(center(5, 11))
	board.touch_drag(center(5, 11) + Vector2(2.0 * StackBoard.CELL, 0))
	board.touch_up()
	assert_eq(swaps, 0, "nor a rightward one left")
	B.setup(board, ["......", "0123.."])
	tap_at(3, 11)
	board.touch_down(center(4, 11))
	board.touch_drag(center(4, 11) + Vector2(2.5 * StackBoard.CELL, 0))
	board.touch_up()
	assert_eq(swaps, 0, "a drag from an empty cell is no tap")
	board.touch_down(center(4, 11))
	board.touch_drag(center(4, 11) + Vector2(0, StackBoard.CELL))
	board.touch_up()
	assert_eq(swaps, 0, "nor a drag straight down")


# Re-review round 2: nothing held the deadzone, so any drag event at all could
# cancel a tap. A finger that jitters a few px still taps.
func test_a_small_jitter_is_still_a_tap() -> void:
	B.setup(board, ["......", "0123.."])
	var nudge := Vector2(1, 1).normalized() * (StackBoard.CELL * StackBoard.DRAG_DEADZONE - 2.0)
	board.touch_down(center(1, 11))
	board.touch_drag(center(1, 11) + nudge)
	board.touch_up()
	assert_eq(board.picked(), Vector2i(1, 11), "a jittery tap picks")
	board.touch_down(center(2, 11))
	board.touch_drag(center(2, 11) - nudge)
	board.touch_up()
	assert_eq(swaps, 1, "and a jittery tap beside the pick swaps")
