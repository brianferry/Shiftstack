class_name BoardView
extends RefCounted
## Draws a StackBoard onto itself: the well, tiles and garbage, the incoming
## row, the cursor, the border, the garbage queue, the threat line, STOP and
## the clear popups, in that order. It only reads the board: every rule stays
## in board.gd.

## The row waiting below the well, and a matched tile between flash and pop.
const INCOMING_SHADE := Color(0.4, 0.4, 0.4)
const POPPING_SHADE := Color(0.65, 0.65, 0.65)
## How white a match flashes at most, so its symbol still shows through.
const FLASH_WHITE: float = 0.6
const FRAME: float = 14.0  ## How far the clay frame reaches past the well.
const UNDER_FRAME: float = 8.0  ## The incoming row pokes this far under it.
## The clay's give: how far a landing flattens a tile and a slab, how far a
## swap stretches it, and how long before it pops a tile is rolled up.
const TILE_SQUASH: float = 0.14
const SLAB_SQUASH: float = 0.18
const SWAP_STRETCH: float = 0.10
const ROLL_TIME: float = 0.1


static func draw(canvas: StackBoard) -> void:
	var cell := StackBoard.CELL
	var well := Rect2(0, 0, StackBoard.COLS * cell, StackBoard.ROWS * cell)
	TileArt.draw_tray(canvas, well, cell, canvas.player_controlled)
	var loose := _loose_cells(canvas)
	_draw_shadows(canvas, loose)
	for c in loose:
		_draw_tile(canvas, canvas.grid[c.y][c.x], canvas._cell_pos(c))
	for g in canvas.garbages:
		_draw_garbage(canvas, g)
	for x in StackBoard.COLS:
		var kind: int = canvas.incoming[x]
		var at := canvas._cell_pos(Vector2i(x, StackBoard.ROWS))
		var shown := minf(1.0, (canvas.rise_offset + UNDER_FRAME) / cell)  # The rest is under the frame.
		var glyph := canvas.glyphs[kind]
		TileArt.draw_tile(canvas, at, cell, glyph, x, INCOMING_SHADE, 0.0, Vector2.ONE, shown)
	TileArt.draw_frame(canvas, well, cell, canvas.player_controlled)

	if canvas.active:
		_draw_cursor(canvas)

	if canvas.active and canvas._near_top():
		var pulse := (
			0.5
			if canvas.reduce_flashing
			else (
				0.5 + 0.5 * sin(TAU * StackBoard.DANGER_PULSE_HZ * Time.get_ticks_msec() / 1000.0)
			)
		)
		var red := Color(StackBoard.DANGER_COLOR, 0.35 + 0.65 * pulse)
		canvas.draw_rect(well.grow(FRAME / 2.0), red, false, 5.0)

	_draw_pending(canvas)

	var font := ThemeDB.fallback_font
	var threat := {}
	if canvas.threat.get("active", false) and not canvas.dimmed:
		threat = canvas.threat
		ThreatLine.draw(canvas, well, threat, canvas.reduce_flashing)
	var said := ThreatLine.words(threat, canvas.stop_timer if canvas.active else 0.0)
	if said != "":
		ThreatLine.draw_words(canvas, font, said, well.size.x)
	_draw_popups(canvas, font)

	if canvas.dimmed:
		canvas.draw_rect(well.grow(cell * TileArt.TRAY_MARGIN), Color(0, 0, 0, 0.7))


## The garbage on its way: small slabs lying on the frame's top, bigger once
## they are about to fall.
static func _draw_pending(canvas: StackBoard) -> void:
	var x := 0.0
	for p in canvas.pending:
		var size := 8.0 if p["t"] > StackBoard.PENDING_WARN else 12.0
		TileArt.draw_slab(canvas, Vector2(x, -7.0 - size / 2.0), size, p["w"], 0.0)
		x += p["w"] * size + 5.0


## The cursor, a rolled ring round its two cells (faint on the idle board,
## where the partner AI moves it) and, for a tapped tile, a ring until its
## partner is tapped.
static func _draw_cursor(canvas: StackBoard) -> void:
	var cell := StackBoard.CELL
	var a := 1.0 if canvas.player_controlled else 0.4
	ClayUi.ring(canvas, canvas._cell_pos(canvas.cursor), cell, Color(1, 1, 1, a))
	if canvas.picked() != StackBoard.NO_CELL and canvas.player_controlled:
		# A ring is a shape, not a color.
		var pc := canvas._cell_pos(canvas._picked) + Vector2(cell, cell) / 2.0
		canvas.draw_arc(pc, cell * 0.5, 0.0, TAU, 32, Color.BLACK, 6.0)
		canvas.draw_arc(pc, cell * 0.5, 0.0, TAU, 32, Color.WHITE, 3.0)


## The clear popups ("COUNTER!", points), rising and fading.
static func _draw_popups(canvas: StackBoard, font: Font) -> void:
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	for p in canvas._popups:
		var a: float = clampf(p["t"] / 0.3, 0.0, 1.0)
		var pos: Vector2 = p["pos"] - Vector2(70, (1.0 - p["t"] / StackBoard.POPUP_TIME) * 40.0)
		var lines: PackedStringArray = p["text"].split("\n")
		for i in lines.size():
			var lp := pos + Vector2(0, i * 24)
			canvas.draw_string_outline(font, lp, lines[i], mid, 140, 22, 6, Color(0, 0, 0, a))
			canvas.draw_string(font, lp, lines[i], mid, 140, 22, Color(1, 0.9, 0.3, a))


## The cells holding a tile that is not part of a slab.
static func _loose_cells(canvas: StackBoard) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in StackBoard.ROWS:
		for x in StackBoard.COLS:
			var t: StackBoard.Tile = canvas.grid[y][x]
			if t != null and t.garbage == null:
				cells.append(Vector2i(x, y))
	return cells


## Every resting shape's shadow on the tray, under all the clay.
static func _draw_shadows(canvas: StackBoard, loose: Array[Vector2i]) -> void:
	for c in loose:
		var t: StackBoard.Tile = canvas.grid[c.y][c.x]
		if t.state != StackBoard.State.MATCH:
			var pos := _slid(t, canvas._cell_pos(c))
			TileArt.draw_shadow(canvas, pos, StackBoard.CELL, 1, t.look)
	for g in canvas.garbages:
		var at := canvas._cell_pos(Vector2i(g.x, g.y))
		TileArt.draw_shadow(canvas, at, StackBoard.CELL, g.w, 0)


## `pos`, or on its way there while `t` is swapping.
static func _slid(t: StackBoard.Tile, pos: Vector2) -> Vector2:
	if t.state == StackBoard.State.SWAP:
		pos.x += t.swap_from * (t.timer / StackBoard.SWAP_TIME)
	return pos


## The shape of clay pressed flat by `depth`, `left` s before it has settled:
## flattest at first, then a touch too tall, then itself. Wider as it is
## flatter, since the clay has to go somewhere.
static func squash(left: float, depth: float) -> Vector2:
	var k := clampf(left / StackBoard.SQUASH_TIME, 0.0, 1.0)
	var flat := depth * k * cos((1.0 - k) * PI)
	return Vector2(1.0 + flat * 0.5, 1.0 - flat)


## Tile `t`'s shape now: squashed by a landing or stretched by a swap, or
## always its own when `still` (Reduce motion).
static func clay_shape(t: StackBoard.Tile, still: bool) -> Vector2:
	if still:
		return Vector2.ONE
	if t.state == StackBoard.State.SWAP:
		var pull := SWAP_STRETCH * sin(PI * clampf(t.timer / StackBoard.SWAP_TIME, 0.0, 1.0))
		return Vector2(1.0 + pull, 1.0 - pull * 0.6)
	return squash(t.squash, TILE_SQUASH * t.press) if t.squash > 0.0 else Vector2.ONE


## How far a matched tile is rolled into its ball: 0 not yet (or never, when
## `still`), 1 as it pops.
static func rolled(t: StackBoard.Tile, still: bool) -> float:
	return 0.0 if still else clampf(1.0 - (t.pop_at - t.elapsed) / ROLL_TIME, 0.0, 1.0)


static func _draw_tile(canvas: StackBoard, t: StackBoard.Tile, pos: Vector2) -> void:
	pos = _slid(t, pos)
	var cell: float = StackBoard.CELL
	var glyph := canvas.glyphs[t.color]
	if t.state != StackBoard.State.MATCH:
		var shape := clay_shape(t, canvas.reduce_motion)
		TileArt.draw_tile(canvas, pos, cell, glyph, t.look, Color.WHITE, 0.0, shape)
		return
	if t.elapsed >= t.pop_at:
		return
	if t.elapsed < StackBoard.FLASH_TIME:
		var flash := canvas.flash_amount(t.elapsed) * FLASH_WHITE
		TileArt.draw_tile(canvas, pos, cell, glyph, t.look, Color.WHITE, flash)
		return
	var k := rolled(t, canvas.reduce_motion)
	if k <= 0.0:
		TileArt.draw_tile(canvas, pos, cell, glyph, t.look, POPPING_SHADE)
		return
	# Pinched in from every side; the ball it becomes is the orb that flies off.
	var ball := TileArt.BALL_RADIUS / canvas.scale.x
	var small := cell * lerpf(1.0, ball * 1.7 / cell, k)
	var c := pos + Vector2(cell, cell) / 2.0
	var shade := POPPING_SHADE.lerp(Color.WHITE, k)
	shade.a = 1.0 - k * k
	TileArt.draw_tile(canvas, c - Vector2(small, small) / 2.0, small, glyph, t.look, shade)
	TileArt.draw_ball(canvas, c, lerpf(cell * 0.45, ball, k), t.color, glyph, k)


static func _draw_garbage(canvas: StackBoard, g: StackBoard.Garbage) -> void:
	var pos := canvas._cell_pos(Vector2i(g.x, g.y))
	var flash := 0.0
	if g.state == StackBoard.State.MATCH:
		flash = canvas.flash_amount(g.elapsed) * FLASH_WHITE
	var shape := Vector2.ONE
	if g.squash > 0.0 and not canvas.reduce_motion:
		shape = squash(g.squash, SLAB_SQUASH)
		shape.x = 1.0 + (shape.x - 1.0) / g.w  # Wide clay spreads by no more than narrow.
	TileArt.draw_slab(canvas, pos, StackBoard.CELL, g.w, flash, shape)
