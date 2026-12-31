extends GutTest
## How the board's clay gives: landings, swaps and tiles rolled into balls.
## It is all drawing, so none of it may change the board.

const DT: float = 1.0 / 60.0

var board: StackBoard


func before_each() -> void:
	board = StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	board.reset(5)
	board.rise_paused = true


func after_each() -> void:
	board.reset(1)  # Frees any slab: it and its cells hold each other.


func run_until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		board.step(DT)
	fail_test("it never happened")


func drop_tile(x: int) -> StackBoard.Tile:
	var t := StackBoard.Tile.new(StackBoard.Kind.STAR)
	t.state = StackBoard.State.FALL
	board.grid[0][x] = t
	run_until(func() -> bool: return t.state != StackBoard.State.FALL)
	return t


func test_a_landing_squashes_the_tile_and_a_little_the_one_below() -> void:
	var t := drop_tile(0)
	var y := 0
	while board.grid[y][0] != t:
		y += 1
	var below: StackBoard.Tile = board.grid[y + 1][0]
	var landed := BoardView.clay_shape(t, false)
	var pressed := BoardView.clay_shape(below, false)
	assert_almost_eq(landed.y, 1.0 - BoardView.TILE_SQUASH, 0.001)
	assert_gt(landed.x, 1.0, "the clay goes somewhere")
	assert_between(pressed.y, landed.y + 0.01, 0.99)


func test_squashed_clay_settles_back_to_its_own_shape() -> void:
	var t := drop_tile(0)
	board._settle_clay(StackBoard.SQUASH_TIME)
	assert_eq(BoardView.clay_shape(t, false), Vector2.ONE)


func test_a_slab_landing_presses_what_it_lands_on() -> void:
	var widths: Array[int] = [6]
	board.receive_garbage(widths)
	run_until(func() -> bool: return board.garbages.size() == 1 and board.garbages[0].squash > 0.0)
	var g := board.garbages[0]
	var pressed := 0
	for x in StackBoard.COLS:
		var t: StackBoard.Tile = board.grid[g.y + 1][x]
		if t != null:
			pressed += 1
			assert_gt(t.squash, 0.0)
	assert_gt(pressed, 0)


func test_a_swap_stretches_the_tile_and_leaves_new_fingerprints() -> void:
	board.cursor = Vector2i(0, StackBoard.ROWS - 1)
	var t: StackBoard.Tile = board.grid[StackBoard.ROWS - 1][0]
	var look := t.look
	assert_true(board.try_swap())
	board.step(StackBoard.SWAP_TIME / 2.0)
	assert_gt(BoardView.clay_shape(t, false).x, 1.0)
	board.step(StackBoard.SWAP_TIME)
	assert_ne(t.look % TileArt.CLAY_LOOKS, look % TileArt.CLAY_LOOKS)


func test_a_matched_tile_is_a_ball_exactly_as_it_pops() -> void:
	var t := StackBoard.Tile.new(0)
	t.pop_at = 0.8
	t.elapsed = t.pop_at - BoardView.ROLL_TIME
	assert_almost_eq(BoardView.rolled(t, false), 0.0, 0.001)
	t.elapsed = t.pop_at
	assert_almost_eq(BoardView.rolled(t, false), 1.0, 0.001)
	assert_lte(BoardView.ROLL_TIME, StackBoard.POP_STEP, "never during the flash")


func test_reduce_motion_keeps_the_clay_still() -> void:
	var t := drop_tile(0)
	assert_eq(BoardView.clay_shape(t, true), Vector2.ONE)
	t.state = StackBoard.State.SWAP
	t.timer = StackBoard.SWAP_TIME / 2.0
	assert_eq(BoardView.clay_shape(t, true), Vector2.ONE)
	t.pop_at = 0.8
	t.elapsed = 0.8
	assert_eq(BoardView.rolled(t, true), 0.0)
