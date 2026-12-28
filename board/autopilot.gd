class_name Autopilot
extends RefCounted
## The Team tree's Autopilot: while the player is on the other board, this
## one makes a swap by itself every Skills.AUTOPILOT_EVERY seconds, but only a
## swap that matches at once (no setups, no drops) and it never raises. No
## scene of its own: the game steps it for the idle board of a hero who has
## the skill, and it moves that board's cursor and swaps its tiles.

var timer: float = 0.0


## Advances by `delta` (board time); when due, makes one matching swap on
## `board` and returns true. The board's cursor is put back where it was.
func step(delta: float, board: StackBoard) -> bool:
	timer += delta
	if timer < Skills.AUTOPILOT_EVERY:
		return false
	timer = 0.0
	var p := find_swap(board)
	if p == StackBoard.NO_CELL:
		return false
	var keep := board.cursor
	board.cursor = p
	var swapped := board.try_swap()
	board.cursor = keep
	return swapped


## The lowest swap of two settled tiles that makes a line of 3+ at once, or
## StackBoard.NO_CELL if there is none.
static func find_swap(board: StackBoard) -> Vector2i:
	var snap := board.snapshot()
	for y in range(StackBoard.ROWS - 1, -1, -1):
		for x in StackBoard.COLS - 1:
			var a := snap[y][x]
			var b := snap[y][x + 1]
			if a < 0 or b < 0 or a == b or not board.can_swap(Vector2i(x, y)):
				continue
			snap[y][x] = b
			snap[y][x + 1] = a
			var hit := _in_line(snap, x, y) or _in_line(snap, x + 1, y)
			snap[y][x] = a
			snap[y][x + 1] = b
			if hit:
				return Vector2i(x, y)
	return StackBoard.NO_CELL


## True if the tile at (x, y) is in a row or column of 3+ of its color.
static func _in_line(snap: Array[PackedInt32Array], x: int, y: int) -> bool:
	var c := snap[y][x]
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var n := 1 + _run(snap, x, y, d, c) + _run(snap, x, y, -d, c)
		if n >= 3:
			return true
	return false


static func _run(snap: Array[PackedInt32Array], x: int, y: int, d: Vector2i, c: int) -> int:
	var n := 0
	var p := Vector2i(x, y) + d
	while p.x >= 0 and p.x < StackBoard.COLS and p.y >= 0 and p.y < StackBoard.ROWS:
		if snap[p.y][p.x] != c:
			break
		n += 1
		p += d
	return n
