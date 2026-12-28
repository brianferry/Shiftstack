extends GutTest
## PartnerAI: Dual Mode's partner, which plays the board the player isn't on.
## It walks the cursor, swaps for matches, drops tiles off tall columns,
## raises a low stack, and with a seeded rng repeats its moves exactly.

var board: StackBoard
var ai: PartnerAI


func before_each() -> void:
	board = StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	board.active = true
	ai = PartnerAI.new()
	ai.board = board
	ai.difficulty = PartnerAI.Difficulty.HARD  # Never a blunder.


func after_each() -> void:
	board.reset(1)


## Steps the AI in 0.05 s steps until the bottom row changes, up to `seconds`.
func play_until_swap(seconds: float) -> Array:
	var before := bottom()
	var t := 0.0
	while t < seconds and bottom() == before:
		ai.step(0.05)
		t += 0.05
	return bottom()


func bottom() -> Array:
	var row: Array = board.grid[StackBoard.ROWS - 1]
	return row.map(func(t: StackBoard.Tile) -> int: return -1 if t == null else t.color)


func test_it_walks_over_and_makes_the_match() -> void:
	BoardBuilder.setup(board, ["001023"])
	board.cursor = Vector2i(5, 0)
	assert_eq(play_until_swap(5.0), [0, 0, 0, 1, 2, 3])
	assert_eq(board.cursor, Vector2i(2, StackBoard.ROWS - 1), "the cursor went there")


func test_it_takes_a_cursor_step_at_a_time() -> void:
	BoardBuilder.setup(board, ["001023"])
	board.cursor = Vector2i(5, 0)
	ai.step(0.05)  # Plans.
	ai.step(PartnerAI.THINK_PAUSE[PartnerAI.Difficulty.HARD])
	assert_eq(board.cursor, Vector2i(4, 0), "one step, not a jump")


func test_it_raises_a_low_stack_with_nothing_to_match() -> void:
	BoardBuilder.setup(board, ["012345"])
	ai.step(0.05)
	ai.step(0.05)
	assert_true(board.raise_held)


func test_it_never_plays_a_stopped_board() -> void:
	BoardBuilder.setup(board, ["001023"])
	board.active = false
	board.raise_held = true
	assert_eq(play_until_swap(3.0), [0, 0, 1, 0, 2, 3])
	assert_false(board.raise_held)


## Plays 40 s as the EASY partner (a blunder in a third of its picks) on a
## seeded rng; returns its cursor every frame.
func play_seeded(rng_seed: int) -> Array[Vector2i]:
	board.reset(42, 1)
	board.active = true
	var p := PartnerAI.new()
	p.board = board
	p.difficulty = PartnerAI.Difficulty.EASY
	p.rng = RandomNumberGenerator.new()
	p.rng.seed = rng_seed
	var moves: Array[Vector2i] = []
	for f in 2400:
		p.step(1.0 / 60.0)
		board.step(1.0 / 60.0)
		moves.append(board.cursor)
	return moves


func test_the_same_seed_plays_the_same_moves() -> void:
	var clears: Array[int] = [0]
	board.cleared.connect(func(_info: Dictionary) -> void: clears[0] += 1)
	seed(1)
	var first := play_seeded(7)
	seed(2)  # A different global rng: the partner must not use it.
	assert_eq(play_seeded(7), first, "the same moves")
	assert_ne(play_seeded(8), first, "another seed blunders elsewhere")
	assert_gt(clears[0], 0, "it made clears")


func test_a_seeded_partner_leaves_the_global_rng_alone() -> void:
	seed(5)
	var expected := randf()
	seed(5)
	play_seeded(7)
	assert_eq(randf(), expected)
