class_name TileArt
extends RefCounted
## How tiles, garbage slabs and tile symbols look. Static drawing helpers, so
## the board, the battle strip and the panels draw the same art.

## How much darker a tile's symbol is than the tile, for contrast.
const GLYPH_DARKEN: float = 0.6
## Each tile kind's symbol when no class is given (StackBoard.Kind order).
## A class draws its own: Classes.glyphs().
const GENERIC: Array[StringName] = [&"sword", &"heart", &"shield", &"diamond", &"star"]
## Every symbol draw_glyph knows.
const ALL: Array[StringName] = [
	&"sword",
	&"staff",
	&"dagger",
	&"wand",
	&"shell",
	&"heart",
	&"shield",
	&"cross",
	&"shuriken",
	&"potion",
	&"plate",
	&"diamond",
	&"star",
]

## The clay tiles and slabs, rendered in Blender as one sheet of CLAY_SQUARE px
## squares, each with a CLAY_CELL px cell in its middle (see CREDITS.md).
## Whatever draws from it needs CLAY_FILTER: it is far bigger than on screen.
const CLAY: Texture2D = preload("res://assets/sprites/original/clay/blocks.png")
const TRAY: Texture2D = preload("res://assets/sprites/original/clay/board.png")
## The tray of the board being played: its frame is yellow clay.
const TRAY_LIT: Texture2D = preload("res://assets/sprites/original/clay/board_lit.png")
const BALLS: Texture2D = preload("res://assets/sprites/original/clay/balls.png")
const CLAY_FILTER := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const CLAY_SQUARE: float = 120.0
const CLAY_CELL: float = 96.0
## A tile's shadow on the tray: how dark, and how far off, in tile sizes.
const SHADOW := Color(0.02, 0.02, 0.06, 0.45)
const SHADOW_OFFSET := Vector2(0.06, 0.08)
## Copies of each tile, one a row, so neighbors don't share every fingerprint.
const CLAY_LOOKS: int = 3
## The symbol on each column of tiles.
const CLAY_COLUMNS: Array[StringName] = [
	&"sword",
	&"wand",
	&"staff",
	&"dagger",
	&"shell",
	&"heart",
	&"shield",
	&"potion",
	&"cross",
	&"shuriken",
	&"plate",
	&"diamond",
	&"star",
]
## Where the slab that is 1, 2, ... 6 cells wide starts on the sheet, in px.
const CLAY_SLABS: Array[Vector2] = [
	Vector2(624, 480),
	Vector2(408, 480),
	Vector2(1104, 360),
	Vector2(0, 480),
	Vector2(600, 360),
	Vector2(0, 360),
]
## The tiles' outlines in plain white, one a look, and how far below each slab
## its own is. Drawn over the clay to flash it.
const CLAY_FLASH := Vector2(840, 480)
const CLAY_SLAB_FLASH := Vector2(0, 240)
## The tray and its frame: TRAY_CELL px a cell, with a margin of half a cell
## round the well for the frame.
const TRAY_CELL: float = 80.0
const TRAY_MARGIN: float = 0.5
## What a cleared tile is rolled into, and what flies to the hero: as big as
## this on the battle strip.
const BALL_RADIUS: float = 13.0
const BALL_PX: float = 96.0
const BALL_FILL: float = 1.14  ## Its picture has this much more room than the ball.
const BALL_GLYPH: float = 22.0  ## The ball's radius that suits a full-size symbol.
## Each polygon symbol's points, built once so drawing makes no arrays. The
## math matches what was done per draw, so the vertices are bit-identical.
static var _sword_pts := PackedVector2Array(
	[Vector2(-2.5, 4), Vector2(-2.5, -8), Vector2(0, -12), Vector2(2.5, -8), Vector2(2.5, 4)]
)
static var _staff_l_pts := PackedVector2Array([Vector2(-7, -9), Vector2(-4, -12), Vector2(-3, -5)])
static var _staff_r_pts := PackedVector2Array([Vector2(7, -9), Vector2(4, -12), Vector2(3, -5)])
static var _dagger_pts := PackedVector2Array([Vector2(-4.5, 2), Vector2(0, -12), Vector2(4.5, 2)])
static var _shell_pts := PackedVector2Array(
	[Vector2(-6, -1), Vector2(0, -12), Vector2(6, -1), Vector2(6, 7), Vector2(-6, 7)]
)
static var _heart_pts := PackedVector2Array(
	[Vector2(-10.4, -1), Vector2(10.4, -1), Vector2(0, 10.5)]
)
static var _shield_pts := PackedVector2Array(
	[Vector2(-9, -11), Vector2(9, -11), Vector2(9, 0), Vector2(0, 11), Vector2(-9, 0)]
)
static var _diamond_pts := PackedVector2Array(
	[Vector2(0, -12), Vector2(10, -2), Vector2(0, 12), Vector2(-10, -2)]
)
static var _blades: Array[PackedVector2Array] = _make_blades()
static var _hex: PackedVector2Array = _make_hex()
static var _wand_star: PackedVector2Array = _make_star(4, 8.5, 3.0)
static var _big_star: PackedVector2Array = _make_star(5, 12.0, 5.0)


## One clay tile, `size` px square at `pos`, with symbol `glyph` (which also
## picks its color: each symbol belongs to one tile kind). `look` picks one of
## its hand-made copies, `shade` darkens it, `flash` (0 to 1) whitens it.
static func draw_tile(
	ci: CanvasItem,
	pos: Vector2,
	size: float,
	glyph: StringName,
	look: int = 0,
	shade: Color = Color.WHITE,
	flash: float = 0.0,
	stretch: Vector2 = Vector2.ONE,
	shown: float = 1.0
) -> void:
	var row := look % CLAY_LOOKS
	var from := Vector2(CLAY_COLUMNS.find(glyph), row) * CLAY_SQUARE
	_draw_clay(ci, pos, size, 1, from, shade, stretch, shown)
	if flash > 0.0:
		var at := CLAY_FLASH + Vector2(row * CLAY_SQUARE, 0)
		_draw_clay(ci, pos, size, 1, at, Color(1, 1, 1, flash), stretch)


## The soft-edged dark shape a tile `size` px wide throws on the tray.
static func draw_shadow(ci: CanvasItem, pos: Vector2, size: float, w: int, look: int) -> void:
	var at := CLAY_FLASH + Vector2(look % CLAY_LOOKS * CLAY_SQUARE, 0)
	if w > 1:
		at = CLAY_SLABS[w - 1] + CLAY_SLAB_FLASH
	_draw_clay(ci, pos + SHADOW_OFFSET * size, size, w, at, SHADOW)


## A ball of clay in tile kind `kind`'s color, with its symbol on it.
static func draw_ball(
	ci: CanvasItem, c: Vector2, radius: float, kind: int, glyph: StringName, alpha: float = 1.0
) -> void:
	var from := Rect2(kind * BALL_PX, 0, BALL_PX, BALL_PX)
	var r := Vector2.ONE * radius * BALL_FILL
	ci.draw_texture_rect_region(BALLS, Rect2(c - r, r * 2), from, Color(1, 1, 1, alpha))
	var ink := Color(StackBoard.PALETTE[kind].darkened(GLYPH_DARKEN), alpha)
	draw_glyph(ci, glyph, c, radius / BALL_GLYPH, ink)


## The empty tray and its frame around `well`, yellow if `lit`.
static func draw_tray(ci: CanvasItem, well: Rect2, cell: float, lit: bool) -> void:
	ci.draw_texture_rect(TRAY_LIT if lit else TRAY, well.grow(cell * TRAY_MARGIN), false)


## The frame's sides and foot again, over whatever pokes past them. The top is
## left open, so a high stack shows.
static func draw_frame(ci: CanvasItem, well: Rect2, cell: float, lit: bool) -> void:
	var edge := cell * TRAY_MARGIN
	var outer := well.grow(edge)
	for part: Rect2 in [
		Rect2(outer.position.x, well.position.y, edge, well.size.y),
		Rect2(well.end.x, well.position.y, edge, well.size.y),
		Rect2(outer.position.x, well.end.y, outer.size.x, edge),
	]:
		var s := TRAY_CELL / cell
		var from := Rect2((part.position - outer.position) * s, part.size * s)
		ci.draw_texture_rect_region(TRAY_LIT if lit else TRAY, part, from)


## A garbage slab `w` cells wide, scored with diagonal lines.
static func draw_slab(
	ci: CanvasItem, pos: Vector2, size: float, w: int, flash: float, stretch: Vector2 = Vector2.ONE
) -> void:
	var at := CLAY_SLABS[w - 1]
	_draw_clay(ci, pos, size, w, at, Color.WHITE, stretch)
	if flash > 0.0:
		_draw_clay(ci, pos, size, w, at + CLAY_SLAB_FLASH, Color(1, 1, 1, flash), stretch)


## Draws `w` cells of the clay sheet from `at` (px), its first cell filling
## `size` px at `pos`. The empty space around it is drawn too, since the clay
## bulges a little past its cell. `stretch` squashes it, resting on its foot;
## `shown` under 1 cuts off its lower part.
static func _draw_clay(
	ci: CanvasItem,
	pos: Vector2,
	size: float,
	w: int,
	at: Vector2,
	color: Color,
	stretch: Vector2 = Vector2.ONE,
	shown: float = 1.0
) -> void:
	var from := Rect2(at, Vector2((w - 1) * CLAY_CELL + CLAY_SQUARE, CLAY_SQUARE))
	var s := size / CLAY_CELL
	var gap := (CLAY_SQUARE - CLAY_CELL) / 2.0
	if shown < 1.0:
		from.size.y = gap + CLAY_CELL * shown
	var foot := pos + Vector2(w * size / 2.0, size)
	var to := Rect2(pos - Vector2.ONE * gap * s, from.size * s)
	to.position = foot + (to.position - foot) * stretch
	to.size *= stretch
	ci.draw_texture_rect_region(CLAY, to, from, color)


## The symbol color for a tile kind at rest.
static func glyph_color(kind: int) -> Color:
	return StackBoard.PALETTE[kind].darkened(GLYPH_DARKEN)


## Draws symbol `glyph` (a name from GENERIC or a class's glyph list)
## centered at c, about 24 px across at scale 1. Every symbol is a different
## shape, so no tile relies on color. Shared by the board, the battle strip,
## the panels and the legend.
static func draw_glyph(
	ci: CanvasItem, glyph: StringName, c: Vector2, s: float, color: Color
) -> void:
	match glyph:
		&"sword":
			_poly(ci, c, s, color, _sword_pts)
			ci.draw_rect(Rect2(c + Vector2(-8, 4) * s, Vector2(16, 3.5) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-2, 7) * s, Vector2(4, 6) * s), color)
		&"staff":
			ci.draw_rect(Rect2(c + Vector2(-1.5, -4) * s, Vector2(3, 16) * s), color)
			ci.draw_circle(c + Vector2(0, -7) * s, 5.0 * s, color)
			_poly(ci, c, s, color, _staff_l_pts)
			_poly(ci, c, s, color, _staff_r_pts)
		&"dagger":
			_poly(ci, c, s, color, _dagger_pts)  # Short, wide blade.
			ci.draw_rect(Rect2(c + Vector2(-7, 2) * s, Vector2(14, 3) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-1.5, 5) * s, Vector2(3, 4) * s), color)
			ci.draw_circle(c + Vector2(0, 10.5) * s, 2.5 * s, color)
		&"wand":
			ci.draw_line(c + Vector2(-10, 10) * s, c + Vector2(2, -2) * s, color, 4.5 * s)
			_poly(ci, c + Vector2(4, -4) * s, s, color, _wand_star)
		&"shell":
			_poly(ci, c, s, color, _shell_pts)
			ci.draw_rect(Rect2(c + Vector2(-8, 8) * s, Vector2(16, 4) * s), color)
		&"heart":
			ci.draw_circle(c + Vector2(-5, -3) * s, 5.6 * s, color)
			ci.draw_circle(c + Vector2(5, -3) * s, 5.6 * s, color)
			_poly(ci, c, s, color, _heart_pts)
		&"shield":
			_poly(ci, c, s, color, _shield_pts)
		&"cross":
			ci.draw_rect(Rect2(c + Vector2(-3, -11) * s, Vector2(6, 22) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-10, -5) * s, Vector2(20, 6) * s), color)
		&"shuriken":
			for blade in _blades:  # A pinwheel: four hooked blades round a hub.
				_poly(ci, c, s, color, blade)
			ci.draw_circle(c, 4.5 * s, color)
		&"potion":
			ci.draw_circle(c + Vector2(0, 4) * s, 7.5 * s, color)
			ci.draw_rect(Rect2(c + Vector2(-2.5, -8) * s, Vector2(5, 8) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-4.5, -11) * s, Vector2(9, 3.5) * s), color)
		&"plate":
			_poly(ci, c, s, color, _hex)
		&"diamond":
			_poly(ci, c, s, color, _diamond_pts)
		&"star":
			_poly(ci, c, s, color, _big_star)


## A filled polygon: `pts` (around 0, 0) scaled by s and moved to c.
static func _poly(
	ci: CanvasItem, c: Vector2, s: float, color: Color, pts: PackedVector2Array
) -> void:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = c + pts[i] * s
	ci.draw_colored_polygon(out, color)


static func _make_blades() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i in 4:
		var turn := i * PI / 2.0
		out.append(
			PackedVector2Array(
				[
					Vector2(-4, 0).rotated(turn),
					Vector2(4, -12).rotated(turn),
					Vector2(4, 0).rotated(turn)
				]
			)
		)
	return out


static func _make_hex() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 6:
		out.append(Vector2.from_angle(i * PI / 3.0) * 11.0)
	return out


## A star of `points` points, radii `outer` and `inner`, around 0, 0.
static func _make_star(
	points: int, outer: float, inner: float, turn: float = 0.0
) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var r := outer if i % 2 == 0 else inner
		pts.append(Vector2.from_angle(-PI / 2.0 + turn + i * PI / points) * r)
	return pts
