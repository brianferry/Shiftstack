class_name BoardBuilder
extends RefCounted
## Test helpers for building StackBoard positions from strings.
## Each row string is 6 characters: a digit is a tile kind, "." is empty.
## Rows are placed against the bottom of the well.


## Clears the board and places `rows` at the bottom. Freezes rising (long stop
## time) so a test controls exactly when the stack moves.
static func setup(board: StackBoard, rows: Array) -> void:
	board.reset(1)
	for y in StackBoard.ROWS:
		for x in StackBoard.COLS:
			board.grid[y][x] = null
	var top := StackBoard.ROWS - rows.size()
	for i in rows.size():
		var s: String = rows[i]
		for x in StackBoard.COLS:
			if s[x] != ".":
				board.grid[top + i][x] = StackBoard.Tile.new(int(s[x]))
	board.stop_timer = 1000.0
	board.chain_level = 1


## Fills rows from `from_row` down with a pattern that never matches.
static func fill_no_match(board: StackBoard, from_row: int) -> void:
	for y in range(from_row, StackBoard.ROWS):
		for x in StackBoard.COLS:
			board.grid[y][x] = StackBoard.Tile.new((x + 2 * y) % StackBoard.COLOR_COUNT)


## Steps the board `frames` times at 60 fps.
static func run(board: StackBoard, frames: int) -> void:
	for i in frames:
		board.step(1.0 / 60.0)


static func ints(values: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(values)
	return out
