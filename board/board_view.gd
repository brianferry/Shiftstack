class_name BoardView
extends RefCounted
## Draws a StackBoard onto itself: the well, tiles and garbage, the incoming
## row, the cursor, the border, the garbage queue, the threat line, STOP and
## the clear popups, in that order. It only reads the board: every rule stays
## in board.gd.


static func draw(canvas: StackBoard) -> void:
	var cell := StackBoard.CELL
	var well := Rect2(0, 0, StackBoard.COLS * cell, StackBoard.ROWS * cell)
	canvas.draw_rect(well, StackBoard.WELL_COLOR)

	for y in StackBoard.ROWS:
		for x in StackBoard.COLS:
			var t: StackBoard.Tile = canvas.grid[y][x]
			if t != null and t.garbage == null:
				_draw_tile(canvas, t, canvas._cell_pos(Vector2i(x, y)))
	for g in canvas.garbages:
		_draw_garbage(canvas, g)
	for x in StackBoard.COLS:
		var kind: int = canvas.incoming[x]
		var at := canvas._cell_pos(Vector2i(x, StackBoard.ROWS))
		_draw_face(canvas, at, StackBoard.PALETTE[kind].darkened(0.6), kind, 0.25)

	if canvas.active:
		_draw_cursor(canvas)

	# Clip the incoming row below the well; the top stays open so a high stack shows.
	canvas.draw_rect(Rect2(-8, well.end.y + 3, well.size.x + 16, cell), StackBoard.BG_COLOR)

	var border := StackBoard.BORDER_COLOR
	if canvas.active and canvas._near_top():
		var pulse := (
			0.5
			if canvas.reduce_flashing
			else (
				0.5 + 0.5 * sin(TAU * StackBoard.DANGER_PULSE_HZ * Time.get_ticks_msec() / 1000.0)
			)
		)
		border = StackBoard.BORDER_COLOR.lerp(StackBoard.DANGER_COLOR, pulse)
	canvas.draw_rect(well.grow(3), border, false, 3.0)

	# Incoming garbage queue above the well.
	var px := 0.0
	for p in canvas.pending:
		var bar := Rect2(px, -26, p["w"] * 8.0, 10)
		canvas.draw_rect(
			bar,
			(
				StackBoard.GARBAGE_COLOR.lightened(0.2)
				if p["t"] > StackBoard.PENDING_WARN
				else StackBoard.DANGER_COLOR
			)
		)
		px += bar.size.x + 6

	var font := ThemeDB.fallback_font
	var stopped := canvas.stop_timer > 0.0 and canvas.active
	if canvas.threat.get("active", false) and not canvas.dimmed:
		ThreatLine.draw(canvas, well, font, canvas.threat, canvas.reduce_flashing, not stopped)
	if stopped:
		var stop := "STOP %.1f" % canvas.stop_timer
		var at := Vector2(well.size.x - 96, -10)
		canvas.draw_string(font, at, stop, HORIZONTAL_ALIGNMENT_RIGHT, 90, 18, Color(0.4, 0.9, 1))
	_draw_popups(canvas, font)

	if canvas.dimmed:
		canvas.draw_rect(well.grow(3), Color(0, 0, 0, 0.7))


## The cursor (faint on the idle board in the dual mode, which keeps it where
## it was left) and, for a tapped tile, a ring until its partner is tapped.
static func _draw_cursor(canvas: StackBoard) -> void:
	var cell := StackBoard.CELL
	var cp := canvas._cell_pos(canvas.cursor)
	var r := Rect2(cp - Vector2(3, 3), Vector2(cell * 2 + 6, cell + 6))
	var a := 1.0 if canvas.player_controlled else 0.35
	canvas.draw_rect(r, Color(1, 1, 1, a), false, 3.0 if canvas.player_controlled else 2.0)
	canvas.draw_line(
		cp + Vector2(cell, 6), cp + Vector2(cell, cell - 6), Color(1, 1, 1, 0.5 * a), 2.0
	)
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


static func _draw_tile(canvas: StackBoard, t: StackBoard.Tile, pos: Vector2) -> void:
	if t.state == StackBoard.State.SWAP:
		pos.x += t.swap_from * (t.timer / StackBoard.SWAP_TIME)
	var color := StackBoard.PALETTE[t.color]
	if t.state == StackBoard.State.MATCH:
		if t.elapsed >= t.pop_at:
			return
		if t.elapsed < StackBoard.FLASH_TIME:
			color = color.lerp(Color.WHITE, canvas.flash_amount(t.elapsed) * 0.8)
		else:
			color = color.darkened(0.35)
	_draw_face(canvas, pos, color, t.color, 1.0)


static func _draw_garbage(canvas: StackBoard, g: StackBoard.Garbage) -> void:
	var cell := StackBoard.CELL
	var pos := canvas._cell_pos(Vector2i(g.x, g.y))
	var color := StackBoard.GARBAGE_COLOR
	if g.state == StackBoard.State.MATCH:
		color = color.lerp(Color.WHITE, canvas.flash_amount(g.elapsed) * 0.7)
	TileArt.draw_slab(canvas, Rect2(pos + Vector2(2, 2), Vector2(g.w * cell - 4, cell - 4)), color)


static func _draw_face(
	canvas: StackBoard, pos: Vector2, color: Color, kind: int, glyph_alpha: float
) -> void:
	TileArt.draw_face(canvas, pos, StackBoard.CELL, color, canvas.glyphs[kind], glyph_alpha)
