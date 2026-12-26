extends Node
## Test-only autoplay bot (the old VS-mode CPU opponent). Drives a StackBoard
## through its public API like a player: picks a swap by simulating every
## legal one on a snapshot, walks the cursor there one step at a time, then
## swaps. Used by the balance tests in tests/slow/.

enum Difficulty { EASY, NORMAL, HARD }

const STEP_INTERVAL: Array[float] = [0.28, 0.15, 0.07]  ## Seconds per cursor step.
const THINK_PAUSE: Array[float] = [0.5, 0.25, 0.1]  ## Pause after each swap.
const BLUNDER_CHANCE: Array[float] = [0.35, 0.1, 0.0]  ## Chance to play a random legal swap.
const COMBO_BONUS: Array[float] = [0.0, 4.0, 8.0]
const RAISE_BELOW_HEIGHT: int = 5
const RAISE_TIME: float = 0.4
const FLATTEN_MIN_DROP: int = 2

const ROWS: int = StackBoard.ROWS
const COLS: int = StackBoard.COLS

var board: StackBoard
var difficulty: Difficulty = Difficulty.NORMAL
var enabled: bool = false

var _target := Vector2i(-1, -1)
var _target_value: float = 0.0
var _target_rows_risen: int = 0
var _timer: float = 0.0
var _raise_timer: float = 0.0


## Forgets any plan; call when a new match starts.
func reset() -> void:
	_target = Vector2i(-1, -1)
	_target_value = 0.0
	_target_rows_risen = 0
	_timer = 0.0
	_raise_timer = 0.0


func _process(delta: float) -> void:
	if board == null:
		return
	if not enabled or not board.active:
		board.raise_held = false
		return
	_raise_timer -= delta
	board.raise_held = _raise_timer > 0.0
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = STEP_INTERVAL[difficulty]

	if _target.x >= 0 and board.rows_risen != _target_rows_risen:
		# The stack rose since we planned: the target moved up with it.
		_target.y -= board.rows_risen - _target_rows_risen
		_target_rows_risen = board.rows_risen
		if _target.y < 0 or _target.y >= ROWS:
			_target = Vector2i(-1, -1)
	if _target.x < 0:
		_plan()
		if _target.x < 0:
			_timer = THINK_PAUSE[difficulty]
		return

	var c := board.cursor
	if c != _target:
		if c.x != _target.x:
			board.move_cursor(Vector2i(signi(_target.x - c.x), 0))
		else:
			board.move_cursor(Vector2i(0, signi(_target.y - c.y)))
		return

	# Arrived. Swap if it still looks as good as planned; otherwise re-plan.
	if board.can_swap(_target) and _evaluate(board.snapshot(), _target) >= _target_value - 0.01:
		board.try_swap()
	_target = Vector2i(-1, -1)
	_timer = THINK_PAUSE[difficulty]


func _plan() -> void:
	_target = _choose_target()
	_target_rows_risen = board.rows_risen
	_target_value = _evaluate(board.snapshot(), _target) if _target.x >= 0 else 0.0


## Picks the cursor position to swap at, or (-1, -1) if nothing is worth doing.
func _choose_target() -> Vector2i:
	var snap := board.snapshot()
	var heights := _column_heights(snap)
	var max_height: int = heights.max()
	var valid: Array[Vector2i] = []
	var best := Vector2i(-1, -1)
	var best_score := 0.0
	for y in ROWS:
		for x in COLS - 1:
			var p := Vector2i(x, y)
			if not board.can_swap(p):
				continue
			valid.append(p)
			var matched := _evaluate(snap, p)
			if matched <= 0.0:
				continue
			var s := matched + (COMBO_BONUS[difficulty] if matched >= 4.0 else 0.0)
			s -= 0.05 * (absi(p.x - board.cursor.x) + absi(p.y - board.cursor.y))
			if max_height >= 8:
				s += 0.1 * (ROWS - y)
			if s > best_score:
				best_score = s
				best = p

	if best.x >= 0:
		if randf() < BLUNDER_CHANCE[difficulty] and not valid.is_empty():
			return valid.pick_random()
		return best

	# No match available: drop a tile from a tall column into a lower neighbor.
	var flatten := Vector2i(-1, -1)
	var best_drop := FLATTEN_MIN_DROP - 1
	for p in valid:
		var left := snap[p.y][p.x]
		var right := snap[p.y][p.x + 1]
		var drop := 0
		if left >= 0 and right == -1:
			drop = heights[p.x] - heights[p.x + 1]
		elif right >= 0 and left == -1:
			drop = heights[p.x + 1] - heights[p.x]
		if drop > best_drop:
			best_drop = drop
			flatten = p
	if flatten.x >= 0:
		return flatten

	if max_height < RAISE_BELOW_HEIGHT:
		_raise_timer = RAISE_TIME
	return Vector2i(-1, -1)


## How many tiles a swap at p would clear once everything settles.
func _evaluate(snap: Array[PackedInt32Array], p: Vector2i) -> float:
	var rows: Array[PackedInt32Array] = []
	for r in snap:
		rows.append(r.duplicate())
	var a := rows[p.y][p.x]
	rows[p.y][p.x] = rows[p.y][p.x + 1]
	rows[p.y][p.x + 1] = a
	_settle(rows)
	return float(_count_matches(rows))


## Drops tiles (>= 0) down onto anything below them; blocked cells (-2) stay put.
func _settle(rows: Array[PackedInt32Array]) -> void:
	for x in COLS:
		var write := ROWS - 1
		for y in range(ROWS - 1, -1, -1):
			var v := rows[y][x]
			if v == -2:
				write = y - 1
			elif v >= 0:
				if write != y:
					rows[write][x] = v
					rows[y][x] = -1
				write -= 1


func _count_matches(rows: Array[PackedInt32Array]) -> int:
	var matched: Dictionary[Vector2i, bool] = {}
	for y in ROWS:
		var run := 1
		for x in range(1, COLS + 1):
			if x < COLS and rows[y][x] >= 0 and rows[y][x] == rows[y][x - 1]:
				run += 1
				continue
			if run >= 3:
				for i in run:
					matched[Vector2i(x - 1 - i, y)] = true
			run = 1
	for x in COLS:
		var run := 1
		for y in range(1, ROWS + 1):
			if y < ROWS and rows[y][x] >= 0 and rows[y][x] == rows[y - 1][x]:
				run += 1
				continue
			if run >= 3:
				for i in run:
					matched[Vector2i(x, y - 1 - i)] = true
			run = 1
	return matched.size()


func _column_heights(snap: Array[PackedInt32Array]) -> Array[int]:
	var heights: Array[int] = []
	for x in COLS:
		var h := 0
		for y in ROWS:
			if snap[y][x] != -1:
				h = ROWS - y
				break
		heights.append(h)
	return heights
