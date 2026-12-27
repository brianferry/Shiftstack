class_name StackBoard
extends Node2D

## The well: a rising stack of tiles. A 2-wide cursor swaps neighbors; 3+ in a
## line clear. Each tile runs its own little state machine, so the player can
## keep swapping while other tiles flash, pop, hang and fall. Garbage slabs
## from enemy attacks drop in from the top and convert into tiles when a match
## touches them.

## Emitted when a set of tiles matches: {size, chain, pos (local), colors
## {color: count}, tiles [{color, pos (local center), delay (seconds until it pops)}]}.
signal cleared(info: Dictionary)
## Emitted when a new row enters from below.
signal row_pushed(by_player: bool)
## Emitted when the stack stays at the ceiling past the grace period.
signal topped_out
## Emitted when the player swaps two cells.
signal swapped
## Emitted when a falling garbage slab lands.
signal garbage_landed

enum State { IDLE, SWAP, HANG, FALL, MATCH }
## Tile kinds, which are also the resources they give the hero.
enum Kind { SWORD, HEART, FROST, LEAF, STAR }

const COLS: int = 6
const ROWS: int = 12
const CELL: int = 40
const NO_CELL := Vector2i(-1, -1)
## Touch: a drag swaps once the finger is this far (of a cell) past the
## tile's column, so a shaky tap never swaps.
const DRAG_DEADZONE: float = 0.3
const COLOR_COUNT: int = 5
const START_MIN_HEIGHT: int = 3
const START_MAX_HEIGHT: int = 6

const SWAP_TIME: float = 0.07
const HANG_TIME: float = 0.2
const FALL_STEP: float = 0.03  ## Seconds per row while falling.
const FLASH_TIME: float = 0.6
const POP_STEP: float = 0.1

const RISE_START: float = 6.0  ## Seconds per row at level 1.
const RISE_FACTOR: float = 0.88
const RISE_MIN: float = 0.6
const ROWS_PER_LEVEL: int = 12
const RAISE_MULT: float = 10.0
const GRACE_TIME: float = 2.0
const POPUP_TIME: float = 1.0
const GARBAGE_DELAY: float = 1.5
## Blink rate of matched tiles and clearing garbage. Kept at or under 3 Hz,
## the photosensitivity limit (WCAG 2.3.1).
const FLASH_HZ: float = 2.5
const DANGER_PULSE_HZ: float = 1.75

const PALETTE: Array[Color] = [
	Color("#e5484d"),
	Color("#f283b6"),
	Color("#3fa7f5"),
	Color("#5cc97a"),
	Color("#a46ff0"),
]
const BG_COLOR := Color("#14161c")
const WELL_COLOR := Color("#1e2129")
const BORDER_COLOR := Color("#3a4050")
const DANGER_COLOR := Color("#ff3b3b")
const GARBAGE_COLOR := Color("#626a7c")


## A 1-row slab of garbage. Its cells are Tiles that point back here and
## mirror its state, so tile logic treats them as solid or airborne correctly.
class Garbage:
	extends RefCounted
	var x: int
	var y: int
	var w: int
	var state: int = 0  # StackBoard.State
	var timer: float = 0.0
	var elapsed: float = 0.0
	var clear_at: float = 0.0
	var cells: Array = []


class Tile:
	extends RefCounted
	var color: int
	var state: int = 0  # StackBoard.State
	var timer: float = 0.0
	var chain: bool = false
	var swap_from: float = 0.0
	var elapsed: float = 0.0
	var pop_at: float = 0.0
	var clear_at: float = 0.0
	var garbage: Garbage = null

	func _init(c: int) -> void:
		color = c


var grid: Array[Array] = []
var incoming := PackedInt32Array()
var garbages: Array[Garbage] = []
## Garbage on its way: [{w, t}], oldest first.
var pending: Array[Dictionary] = []
var cursor := Vector2i(2, 8)
var rise_offset: float = 0.0
var rise_time: float = RISE_START
var stop_timer: float = 0.0
var grace_timer: float = 0.0
var chain_level: int = 1
var rows_risen: int = 0
var level: int = 1
var active: bool = false:
	set(value):
		active = value
		if not active:
			_drop_drag()  # The finger's lift may never reach a stopped board.
			_picked = NO_CELL
## When true the stack stops rising and can't top out, but matches still
## resolve. The game sets it once the stage is won.
var rise_paused: bool = false
## False while input goes elsewhere (the other board in the dual mode). Turning
## it off drops a held or latched Raise and any drag.
var player_controlled: bool = true:
	set(value):
		player_controlled = value
		if not value:
			raise_held = false
			_raise_latched = false
			_drop_drag()
			_picked = NO_CELL
var raise_held: bool = false
var dimmed: bool = false
var rng := RandomNumberGenerator.new()
## Accessibility and difficulty settings, pushed down by the game.
var reduce_flashing: bool = false
var raise_toggle: bool = false  ## Raise latches on a press instead of needing a hold.
var rise_mult: float = 1.0  ## Multiplies seconds per row; above 1 is slower.
## Game speed: puzzle timers run this many times faster; input and popups don't.
var speed: float = 1.0
## The coming enemy hit, pushed down by the game for the threat line over the
## well: {active, frac, heavy, counterable, staggered, frozen}. Drawing only.
var threat: Dictionary = {}

var _raise_latched: bool = false
## Touch: the cell of the tile under the finger, or NO_CELL; and the column
## the finger is over, which the tile is swapped toward.
var _drag_cell: Vector2i = NO_CELL
var _drag_target: int = -1
var _drag_tile: Tile = null
var _drag_finger: int = -1
## True once this touch swapped or dragged past the deadzone: its lift is no tap.
var _not_a_tap: bool = false
## Touch: the cell and tile picked by a tap (see picked()). Tapping a tile
## beside it swaps the two (tap-to-swap, for when dragging is fiddly).
var _picked: Vector2i = NO_CELL
var _picked_tile: Tile = null
## The cell and finger of the touch now down, to tell a tap on lift.
var _tap_cell: Vector2i = NO_CELL
var _tap_finger: int = -1

var _popups: Array[Dictionary] = []
var _drop_left: bool = true


func _process(delta: float) -> void:
	if active:
		if player_controlled:
			if raise_toggle:
				if _raise_latched and (_row_occupied(0) or _row_occupied(1)):
					_raise_latched = false  # Let go near the top so a latch can't top you out.
				raise_held = _raise_latched
			else:
				raise_held = Input.is_action_pressed("raise")
		step(delta)
		if _drag_tile != null:
			_follow_drag()  # Finish a fast drag once the tile is free to move.
	for p in _popups:
		p["t"] -= delta
	_popups = _popups.filter(func(p: Dictionary) -> bool: return p["t"] > 0.0)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or not player_controlled:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var local := make_input_local(event) as InputEventFromWindow
		var finger: int = event.index
		var used := _drag_tile != null and finger == _drag_finger
		if event is InputEventScreenDrag:
			touch_drag(local.position, finger)
		elif (event as InputEventScreenTouch).pressed:
			used = touch_down(local.position, finger)
		else:
			touch_up(finger)
		if used:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cursor_left", true):
		move_cursor(Vector2i.LEFT)
	elif event.is_action_pressed("cursor_right", true):
		move_cursor(Vector2i.RIGHT)
	elif event.is_action_pressed("cursor_up", true):
		move_cursor(Vector2i.UP)
	elif event.is_action_pressed("cursor_down", true):
		move_cursor(Vector2i.DOWN)
	elif event.is_action_pressed("swap"):
		if try_swap():
			swapped.emit()
	elif event.is_action_pressed("raise") and raise_toggle:
		_raise_latched = not _raise_latched


func _draw() -> void:
	var well := Rect2(0, 0, COLS * CELL, ROWS * CELL)
	draw_rect(well, WELL_COLOR)

	for y in ROWS:
		for x in COLS:
			var t: Tile = grid[y][x]
			if t != null and t.garbage == null:
				_draw_tile(t, _cell_pos(Vector2i(x, y)))
	for g in garbages:
		_draw_garbage(g)
	for x in COLS:
		_draw_face(
			_cell_pos(Vector2i(x, ROWS)), PALETTE[incoming[x]].darkened(0.6), incoming[x], 0.25
		)

	if active:
		# The idle board in the dual mode keeps a faint cursor where it was left.
		var cp := _cell_pos(cursor)
		var r := Rect2(cp - Vector2(3, 3), Vector2(CELL * 2 + 6, CELL + 6))
		var a := 1.0 if player_controlled else 0.35
		draw_rect(r, Color(1, 1, 1, a), false, 3.0 if player_controlled else 2.0)
		draw_line(cp + Vector2(CELL, 6), cp + Vector2(CELL, CELL - 6), Color(1, 1, 1, 0.5 * a), 2.0)
		if picked() != NO_CELL and player_controlled:
			# A tapped tile: a ring (a shape, not a color) until its partner is tapped.
			var pc := _cell_pos(_picked) + Vector2(CELL, CELL) / 2.0
			draw_arc(pc, CELL * 0.5, 0.0, TAU, 32, Color.BLACK, 6.0)
			draw_arc(pc, CELL * 0.5, 0.0, TAU, 32, Color.WHITE, 3.0)

	# Clip the incoming row below the well; the top stays open so a high stack shows.
	draw_rect(Rect2(-8, well.end.y + 3, well.size.x + 16, CELL), BG_COLOR)

	var border := BORDER_COLOR
	if active and (_row_occupied(0) or _row_occupied(1)):
		var pulse := (
			0.5
			if reduce_flashing
			else 0.5 + 0.5 * sin(TAU * DANGER_PULSE_HZ * Time.get_ticks_msec() / 1000.0)
		)
		border = BORDER_COLOR.lerp(DANGER_COLOR, pulse)
	draw_rect(well.grow(3), border, false, 3.0)

	# Incoming garbage queue above the well.
	var px := 0.0
	for p in pending:
		var bar := Rect2(px, -26, p["w"] * 8.0, 10)
		draw_rect(bar, GARBAGE_COLOR.lightened(0.2) if p["t"] > 0.4 else DANGER_COLOR)
		px += bar.size.x + 6

	var font := ThemeDB.fallback_font
	if threat.get("active", false) and not dimmed:
		ThreatLine.draw(
			self, well, font, threat, reduce_flashing, not (stop_timer > 0.0 and active)
		)
	if stop_timer > 0.0 and active:
		var stop := "STOP %.1f" % stop_timer
		var at := Vector2(well.size.x - 96, -10)
		draw_string(font, at, stop, HORIZONTAL_ALIGNMENT_RIGHT, 90, 18, Color(0.4, 0.9, 1))
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	for p in _popups:
		var a: float = clampf(p["t"] / 0.3, 0.0, 1.0)
		var pos: Vector2 = p["pos"] - Vector2(70, (1.0 - p["t"] / POPUP_TIME) * 40.0)
		var lines: PackedStringArray = p["text"].split("\n")
		for i in lines.size():
			var lp := pos + Vector2(0, i * 24)
			draw_string_outline(font, lp, lines[i], mid, 140, 22, 6, Color(0, 0, 0, a))
			draw_string(font, lp, lines[i], mid, 140, 22, Color(1, 0.9, 0.3, a))

	if dimmed:
		draw_rect(well.grow(3), Color(0, 0, 0, 0.7))


# --- Public ----------------------------------------------------------------


func reset(seed_value: int, start_level: int = 1) -> void:
	_drop_drag()
	_picked = NO_CELL
	rng.seed = seed_value
	grid.clear()
	for y in ROWS:
		var row: Array = []
		row.resize(COLS)
		grid.append(row)
	for x in COLS:
		var h := rng.randi_range(START_MIN_HEIGHT, START_MAX_HEIGHT)
		for y in range(ROWS - h, ROWS):
			grid[y][x] = Tile.new(rng.randi() % COLOR_COUNT)
	for y in ROWS:
		for x in COLS:
			_reroll_until_clear(x, y)
	incoming = _make_incoming()
	for g in garbages:
		g.cells.clear()  # Break the Tile <-> Garbage reference cycle.
	garbages.clear()
	pending.clear()
	cursor = Vector2i(2, ROWS - 4)
	rise_offset = 0.0
	stop_timer = 0.0
	grace_timer = 0.0
	rise_paused = false
	chain_level = 1
	rows_risen = (start_level - 1) * ROWS_PER_LEVEL
	level = start_level
	rise_time = _rise_time_for(level)
	_raise_latched = false
	raise_held = false
	dimmed = false
	_drop_left = true
	_popups.clear()


## The grid cell at a point in the board's own coordinates, or NO_CELL.
func cell_at(local: Vector2) -> Vector2i:
	var c := Vector2i(floori(local.x / CELL), floori((local.y + rise_offset) / CELL))
	if c.x < 0 or c.x >= COLS or c.y < 0 or c.y >= ROWS:
		return NO_CELL
	return c


## A finger went down at `local`. Grabs the tile there and moves the cursor
## onto it. Returns false if the touch is outside the well, or if another
## finger is already dragging (a thumb resting on Raise, say).
func touch_down(local: Vector2, finger: int = 0) -> bool:
	var c := cell_at(local)
	if c == NO_CELL or (_drag_tile != null and finger != _drag_finger):
		return false
	cursor = Vector2i(mini(c.x, COLS - 2), c.y)
	var t: Tile = grid[c.y][c.x]
	_not_a_tap = false
	_tap_cell = c
	_tap_finger = finger
	if t != null and t.garbage == null:
		_drag_cell = c  # Only a real tile can be dragged; a tap elsewhere just aims.
		_drag_target = c.x
		_drag_tile = t
		_drag_finger = finger
	return true


## The finger moved to `local`. Once it is over another column, the grabbed
## tile is swapped toward it, one column at a time, so a long drag carries a
## tile across (the rest follow each frame as the tile lands). Returns the
## number of swaps made now.
func touch_drag(local: Vector2, finger: int = 0) -> int:
	if _drag_tile == null or finger != _drag_finger:
		return 0
	var col := local.x / CELL
	var at := float(_drag_cell.x)
	if col >= at + 1.0 + DRAG_DEADZONE:
		_drag_target = floori(col - DRAG_DEADZONE)
	elif col < at - DRAG_DEADZONE:
		_drag_target = floori(col + DRAG_DEADZONE)
	_drag_target = clampi(_drag_target, 0, COLS - 1)
	if _drag_target != _drag_cell.x:
		_not_a_tap = true  # Past the deadzone: a drag, even if a swap is blocked.
	return _follow_drag()


## A finger lifted. Only the dragging finger's lift lets go of the tile. A
## touch that made no swap is a tap: it picks its tile, or swaps the picked
## tile with it when the two are side by side.
func touch_up(finger: int = 0) -> void:
	if finger == _tap_finger and not _not_a_tap and _tap_cell != NO_CELL:
		tap(_tap_cell)
	if finger == _tap_finger:
		_tap_cell = NO_CELL
	if finger == _drag_finger:
		_drop_drag()


## A tap on cell `c`: next to the picked tile in its row, swaps the two (one
## may be empty); otherwise picks the tile at `c` (or nothing, on an empty
## cell or garbage). Returns true if it swapped.
func tap(c: Vector2i) -> bool:
	var p := picked()
	_picked = NO_CELL
	if p != NO_CELL and p.y == c.y and absi(p.x - c.x) == 1:
		var at := Vector2i(mini(p.x, c.x), c.y)
		if can_swap(at):
			cursor = at
			try_swap()
			swapped.emit()
			return true
	var t: Tile = grid[c.y][c.x]
	if t != null and t.garbage == null and t.state == State.IDLE:
		_picked = c
		_picked_tile = t
	return false


## The cell of the tile picked by a tap (tap-to-swap), or NO_CELL. The pick
## belongs to the tile: once it falls, clears or is swapped, it is dropped.
func picked() -> Vector2i:
	if _picked != NO_CELL and grid[_picked.y][_picked.x] != _picked_tile:
		_picked = NO_CELL
	return _picked


func move_cursor(dir: Vector2i) -> void:
	cursor.x = clampi(cursor.x + dir.x, 0, COLS - 2)
	cursor.y = clampi(cursor.y + dir.y, 0, ROWS - 1)


## True if the two cells at pos and pos + RIGHT may be swapped right now.
func can_swap(pos: Vector2i) -> bool:
	var a: Tile = grid[pos.y][pos.x]
	var b: Tile = grid[pos.y][pos.x + 1]
	if a == null and b == null:
		return false
	for t: Tile in [a, b]:
		if t != null and (t.state != State.IDLE or t.garbage != null):
			return false
	if pos.y > 0:
		if a == null and _is_airborne(grid[pos.y - 1][pos.x]):
			return false
		if b == null and _is_airborne(grid[pos.y - 1][pos.x + 1]):
			return false
	return true


## Swaps the two tiles under the cursor. Returns false if the swap isn't allowed.
func try_swap() -> bool:
	if not can_swap(cursor):
		return false
	var a: Tile = grid[cursor.y][cursor.x]
	var b: Tile = grid[cursor.y][cursor.x + 1]
	grid[cursor.y][cursor.x] = b
	grid[cursor.y][cursor.x + 1] = a
	if b != null:
		_start_swap(b, CELL)
	if a != null:
		_start_swap(a, -CELL)
	return true


## Queues garbage slabs of the given widths; each drops after GARBAGE_DELAY.
func receive_garbage(widths: Array[int]) -> void:
	for w in widths:
		pending.append({"w": w, "t": GARBAGE_DELAY})


## Removes up to n queued slabs, oldest first. Returns how many were removed.
func cancel_pending(n: int) -> int:
	var removed := mini(n, pending.size())
	for i in removed:
		pending.pop_front()
	return removed


## Breaks the lowest settled garbage slab, as a match touching it would (it
## flashes, then turns into tiles); with none settled, cancels the oldest
## slab still on its way. Returns true if it broke or cancelled one.
func break_garbage() -> bool:
	var lowest: Garbage = null
	for g in garbages:
		if g.state == State.IDLE and (lowest == null or g.y > lowest.y):
			lowest = g
	if lowest == null:
		return cancel_pending(1) > 0
	_set_garbage_state(lowest, State.MATCH, 0.0)
	lowest.elapsed = 0.0
	lowest.clear_at = FLASH_TIME + lowest.w * POP_STEP + 0.05
	return true


## The board as numbers for the CPU: -1 empty, -2 blocked (garbage or busy), else color.
func snapshot() -> Array[PackedInt32Array]:
	var rows: Array[PackedInt32Array] = []
	for y in ROWS:
		var row := PackedInt32Array()
		row.resize(COLS)
		for x in COLS:
			var t: Tile = grid[y][x]
			if t == null:
				row[x] = -1
			elif t.garbage != null or t.state != State.IDLE:
				row[x] = -2
			else:
				row[x] = t.color
		rows.append(row)
	return rows


## How bright a flashing tile is, 0..1, `t` board seconds into its flash. In
## wall time (t / speed), so FLASH_HZ holds at any speed. Steady with reduce_flashing.
func flash_amount(t: float) -> float:
	if reduce_flashing:
		return 0.6
	return 0.5 + 0.5 * cos(TAU * FLASH_HZ * t / speed)


func add_popup(text: String, pos: Vector2) -> void:
	_popups.append({"text": text, "pos": pos, "t": POPUP_TIME})


## Advances the simulation by delta seconds (times `speed`). Called from
## _process, or by tests.
func step(delta: float) -> void:
	delta *= speed
	_update_pending(delta)
	_update_timers(delta)
	_update_garbage(delta)
	_update_falling(delta)
	_apply_support()
	_detect_matches()
	_settle_chain_flags()
	_rise(delta)


# --- Simulation: tiles -----------------------------------------------------


func _update_timers(delta: float) -> void:
	var removed: Array[Vector2i] = []
	for y in ROWS:
		for x in COLS:
			var t: Tile = grid[y][x]
			if t == null or t.garbage != null:
				continue
			match t.state:
				State.SWAP:
					t.timer -= delta
					if t.timer <= 0.0:
						t.state = State.IDLE
				State.HANG:
					t.timer -= delta
					if t.timer <= 0.0:
						t.state = State.FALL
						t.timer = 0.0
				State.MATCH:
					t.elapsed += delta
					if t.elapsed >= t.clear_at:
						removed.append(Vector2i(x, y))
	for c in removed:
		grid[c.y][c.x] = null
	# Tiles resting on a cleared cell hang, then fall carrying a chain flag.
	for c in removed:
		var y := c.y - 1
		while y >= 0:
			var t: Tile = grid[y][c.x]
			if t == null or t.state != State.IDLE or t.garbage != null:
				break
			t.chain = true
			t.state = State.HANG
			t.timer = HANG_TIME
			y -= 1


func _update_falling(delta: float) -> void:
	for y in range(ROWS - 1, -1, -1):
		for x in COLS:
			var t: Tile = grid[y][x]
			if t == null or t.garbage != null or t.state != State.FALL:
				continue
			var below: Tile = grid[y + 1][x] if y < ROWS - 1 else null
			if y == ROWS - 1 or (below != null and not _is_airborne(below)):
				t.state = State.IDLE
			elif below == null:
				t.timer -= delta
				if t.timer <= 0.0:
					grid[y + 1][x] = t
					grid[y][x] = null
					t.timer += FALL_STEP


## Idle tiles with nothing solid underneath start hanging (or join the stack below).
func _apply_support() -> void:
	for y in range(ROWS - 2, -1, -1):
		for x in COLS:
			var t: Tile = grid[y][x]
			if t == null or t.garbage != null or t.state != State.IDLE:
				continue
			var below: Tile = grid[y + 1][x]
			if below == null:
				t.state = State.HANG
				t.timer = HANG_TIME
			elif below.state == State.HANG or below.state == State.FALL:
				t.state = below.state
				t.timer = below.timer


func _detect_matches() -> void:
	var matched: Dictionary[Vector2i, bool] = {}
	for y in ROWS:
		_scan_line(Vector2i(0, y), Vector2i.RIGHT, COLS, matched)
	for x in COLS:
		_scan_line(Vector2i(x, 0), Vector2i.DOWN, ROWS, matched)
	if matched.is_empty():
		return

	var cells: Array[Vector2i] = []
	cells.assign(matched.keys())
	cells.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	var is_chain := false
	var center := Vector2.ZERO
	for c in cells:
		var t: Tile = grid[c.y][c.x]
		is_chain = is_chain or t.chain
		center += _cell_pos(c) + Vector2(CELL, CELL) / 2.0
	if is_chain:
		chain_level += 1
	var size := cells.size()
	var colors: Dictionary[int, int] = {}
	var tiles: Array[Dictionary] = []
	for i in size:
		var t: Tile = grid[cells[i].y][cells[i].x]
		colors[t.color] = colors.get(t.color, 0) + 1
		(
			tiles
			. append(
				{
					"color": t.color,
					"pos": _cell_pos(cells[i]) + Vector2(CELL, CELL) / 2.0,
					"delay": FLASH_TIME + (i + 1) * POP_STEP,
				}
			)
		)
		t.state = State.MATCH
		t.chain = false
		t.elapsed = 0.0
		t.pop_at = FLASH_TIME + (i + 1) * POP_STEP
		t.clear_at = FLASH_TIME + size * POP_STEP + 0.05

	# Garbage touching the match starts clearing too.
	for c in cells:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if n.x < 0 or n.x >= COLS or n.y < 0 or n.y >= ROWS:
				continue
			var t: Tile = grid[n.y][n.x]
			if t != null and t.garbage != null and t.garbage.state == State.IDLE:
				var g := t.garbage
				_set_garbage_state(g, State.MATCH, 0.0)
				g.elapsed = 0.0
				g.clear_at = FLASH_TIME + (size + g.w) * POP_STEP + 0.05

	var chain := chain_level if is_chain else 1
	if size >= 4:
		stop_timer = maxf(stop_timer, 0.5 + 0.1 * size)
	if chain >= 2:
		stop_timer = maxf(stop_timer, 1.0 * chain)
	cleared.emit(
		{"size": size, "chain": chain, "pos": center / size, "colors": colors, "tiles": tiles}
	)


## Marks runs of 3+ idle same-color tiles along one row or column.
func _scan_line(start: Vector2i, dir: Vector2i, length: int, matched: Dictionary) -> void:
	var run: Array[Vector2i] = []
	var run_color := -1
	for i in length + 1:
		var c := start + dir * i
		var t: Tile = grid[c.y][c.x] if i < length else null
		var color := t.color if t != null and t.state == State.IDLE else -1
		if color >= 0 and color == run_color:
			run.append(c)
			continue
		if run.size() >= 3:
			for r in run:
				matched[r] = true
		run = [c]
		run_color = color


func _settle_chain_flags() -> void:
	var any_flag := false
	var any_match := false
	for y in ROWS:
		for x in COLS:
			var t: Tile = grid[y][x]
			if t == null:
				continue
			if t.state == State.IDLE:
				t.chain = false  # Landed without matching.
			any_flag = any_flag or t.chain
			any_match = any_match or t.state == State.MATCH
	if not any_flag and not any_match:
		chain_level = 1


func _rise(delta: float) -> void:
	if rise_paused:
		grace_timer = 0.0
		return
	if raise_held:
		stop_timer = 0.0
	if _any_state(State.MATCH):
		return
	if stop_timer > 0.0:
		stop_timer -= delta
		return
	if rise_offset < CELL:
		var speed := CELL / rise_time * (RAISE_MULT if raise_held else 1.0)
		rise_offset = minf(rise_offset + speed * delta, CELL)
	if rise_offset < CELL:
		grace_timer = 0.0
		return
	if _row_occupied(0):
		grace_timer += delta
		if grace_timer >= GRACE_TIME:
			active = false
			topped_out.emit()
		return
	grace_timer = 0.0
	rise_offset -= CELL
	_push_row()
	row_pushed.emit(raise_held)


func _push_row() -> void:
	for y in ROWS - 1:
		grid[y] = grid[y + 1]
	var row: Array = []
	for x in COLS:
		row.append(Tile.new(incoming[x]))
	grid[ROWS - 1] = row
	for x in COLS:
		_reroll_until_clear(x, ROWS - 1)
	for g in garbages:
		g.y -= 1
	incoming = _make_incoming()
	cursor.y = maxi(0, cursor.y - 1)
	if _drag_cell != NO_CELL:
		_drag_cell.y -= 1  # The grabbed tile rose with the stack.
	if _picked != NO_CELL:
		_picked = _picked - Vector2i(0, 1) if _picked.y > 0 else NO_CELL
	if _tap_cell != NO_CELL:
		_tap_cell = _tap_cell - Vector2i(0, 1) if _tap_cell.y > 0 else NO_CELL
	rows_risen += 1
	level = 1 + floori(float(rows_risen) / ROWS_PER_LEVEL)
	rise_time = _rise_time_for(level)


# --- Simulation: garbage ---------------------------------------------------


func _update_pending(delta: float) -> void:
	for p in pending:
		p["t"] -= delta
	while not pending.is_empty() and pending[0]["t"] <= 0.0:
		var w: int = pending[0]["w"]
		var x := 0 if _drop_left else COLS - w
		for i in w:
			if grid[0][x + i] != null:
				return  # No room yet; try again next frame.
		pending.pop_front()
		_drop_left = not _drop_left
		var g := Garbage.new()
		g.x = x
		g.y = 0
		g.w = w
		for i in w:
			var t := Tile.new(-1)
			t.garbage = g
			g.cells.append(t)
		garbages.append(g)
		_place_garbage(g)
		_set_garbage_state(g, State.FALL, 0.0)


func _update_garbage(delta: float) -> void:
	var ordered := garbages.duplicate()
	ordered.sort_custom(func(a: Garbage, b: Garbage) -> bool: return a.y > b.y)
	var finished: Array[Garbage] = []
	for g: Garbage in ordered:
		match g.state:
			State.IDLE:
				if not _garbage_supported(g):
					_set_garbage_state(g, State.HANG, HANG_TIME)
			State.HANG:
				_set_garbage_state(g, State.HANG, g.timer - delta)
				if g.timer <= 0.0:
					_set_garbage_state(g, State.FALL, 0.0)
			State.FALL:
				if _garbage_supported(g):
					_set_garbage_state(g, State.IDLE, 0.0)
					garbage_landed.emit()
				elif _garbage_below_empty(g):
					g.timer -= delta
					if g.timer <= 0.0:
						_lift_garbage(g)
						g.y += 1
						_place_garbage(g)
						_set_garbage_state(g, State.FALL, g.timer + FALL_STEP)
			State.MATCH:
				g.elapsed += delta
				if g.elapsed >= g.clear_at:
					finished.append(g)
	for g in finished:
		_convert_garbage(g)


## Turns a cleared slab into ordinary tiles. They hang with a chain flag, so a
## match they make when they settle counts as a chain.
func _convert_garbage(g: Garbage) -> void:
	garbages.erase(g)
	g.cells.clear()  # Break the Tile <-> Garbage reference cycle.
	for i in g.w:
		grid[g.y][g.x + i] = Tile.new(rng.randi() % COLOR_COUNT)
	for i in g.w:
		_reroll_until_clear(g.x + i, g.y)
		var t: Tile = grid[g.y][g.x + i]
		t.state = State.HANG
		t.timer = HANG_TIME
		t.chain = true


func _garbage_supported(g: Garbage) -> bool:
	if g.y >= ROWS - 1:
		return true
	for i in g.w:
		var t: Tile = grid[g.y + 1][g.x + i]
		if t != null and not _is_airborne(t):
			return true
	return false


func _garbage_below_empty(g: Garbage) -> bool:
	if g.y >= ROWS - 1:
		return false
	for i in g.w:
		if grid[g.y + 1][g.x + i] != null:
			return false
	return true


func _place_garbage(g: Garbage) -> void:
	for i in g.w:
		grid[g.y][g.x + i] = g.cells[i]


func _lift_garbage(g: Garbage) -> void:
	for i in g.w:
		grid[g.y][g.x + i] = null


func _set_garbage_state(g: Garbage, state: int, timer: float) -> void:
	g.state = state
	g.timer = timer
	for t: Tile in g.cells:
		t.state = state
		t.timer = timer


# --- Helpers ---------------------------------------------------------------


## Swaps the grabbed tile toward the finger's column as far as the rules
## allow right now (a tile still sliding from the last swap must finish).
func _follow_drag() -> int:
	if not _find_drag_tile() or _drag_target == _drag_cell.x:
		return 0
	var dir := signi(_drag_target - _drag_cell.x)
	var at := Vector2i(mini(_drag_cell.x, _drag_cell.x + dir), _drag_cell.y)
	if not can_swap(at):
		return 0
	cursor = at
	try_swap()
	swapped.emit()
	_drag_cell.x += dir
	_not_a_tap = true
	_picked = NO_CELL
	return 1  # One swap per call: the moved tile is sliding until it lands.


## Keeps _drag_cell on the grabbed tile if it fell, and lets go if it is
## gone (cleared) or no longer a plain tile. Returns true if still holding.
func _find_drag_tile() -> bool:
	if _drag_tile == null:
		return false
	var c := _drag_cell
	if c.y < 0 or grid[c.y][c.x] != _drag_tile:
		c = NO_CELL
		for y in ROWS:
			if grid[y][_drag_cell.x] == _drag_tile:
				c = Vector2i(_drag_cell.x, y)
	if c == NO_CELL or _drag_tile.state == State.MATCH:
		_drop_drag()
		return false
	_drag_cell = c
	return true


func _drop_drag() -> void:
	_drag_cell = NO_CELL
	_drag_target = -1
	_drag_tile = null
	_drag_finger = -1


func _start_swap(t: Tile, from_offset: float) -> void:
	t.state = State.SWAP
	t.timer = SWAP_TIME
	t.swap_from = from_offset


func _is_airborne(t: Tile) -> bool:
	return t != null and (t.state == State.HANG or t.state == State.FALL)


func _any_state(state: int) -> bool:
	for row in grid:
		for t: Tile in row:
			if t != null and t.state == state:
				return true
	return false


func _row_occupied(y: int) -> bool:
	for t: Tile in grid[y]:
		if t != null:
			return true
	return false


func _make_incoming() -> PackedInt32Array:
	var row := PackedInt32Array()
	row.resize(COLS)
	for x in COLS:
		var c := rng.randi() % COLOR_COUNT
		while x >= 2 and c == row[x - 1] and c == row[x - 2]:
			c = rng.randi() % COLOR_COUNT
		row[x] = c
	return row


## Re-rolls the tile at (x, y) until it isn't part of a 3-line, so new stacks never self-clear.
func _reroll_until_clear(x: int, y: int) -> void:
	var t: Tile = grid[y][x]
	if t == null or t.garbage != null:
		return
	for _i in 20:
		if _run_length(x, y, Vector2i.RIGHT) < 3 and _run_length(x, y, Vector2i.DOWN) < 3:
			return
		t.color = rng.randi() % COLOR_COUNT


func _run_length(x: int, y: int, dir: Vector2i) -> int:
	var color: int = grid[y][x].color
	var count := 1
	for sign_dir: int in [1, -1]:
		var c := Vector2i(x, y) + dir * sign_dir
		while c.x >= 0 and c.x < COLS and c.y >= 0 and c.y < ROWS:
			var t: Tile = grid[c.y][c.x]
			if t == null or t.color != color:
				break
			count += 1
			c += dir * sign_dir
	return count


func _rise_time_for(lv: int) -> float:
	return maxf(RISE_MIN, RISE_START * pow(RISE_FACTOR, lv - 1)) * rise_mult


func _cell_pos(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL, c.y * CELL - rise_offset)


func _draw_tile(t: Tile, pos: Vector2) -> void:
	if t.state == State.SWAP:
		pos.x += t.swap_from * (t.timer / SWAP_TIME)
	var color := PALETTE[t.color]
	if t.state == State.MATCH:
		if t.elapsed >= t.pop_at:
			return
		if t.elapsed < FLASH_TIME:
			color = color.lerp(Color.WHITE, flash_amount(t.elapsed) * 0.8)
		else:
			color = color.darkened(0.35)
	_draw_face(pos, color, t.color, 1.0)


func _draw_garbage(g: Garbage) -> void:
	var pos := _cell_pos(Vector2i(g.x, g.y))
	var color := GARBAGE_COLOR
	if g.state == State.MATCH:
		color = color.lerp(Color.WHITE, flash_amount(g.elapsed) * 0.7)
	TileArt.draw_slab(self, Rect2(pos + Vector2(2, 2), Vector2(g.w * CELL - 4, CELL - 4)), color)


func _draw_face(pos: Vector2, color: Color, kind: int, glyph_alpha: float) -> void:
	TileArt.draw_face(self, pos, CELL, color, kind, glyph_alpha)
