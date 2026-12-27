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


## One tile face, `size` px square at `pos`, with symbol `glyph`.
static func draw_face(
	ci: CanvasItem, pos: Vector2, size: int, color: Color, glyph: StringName, glyph_alpha: float
) -> void:
	ci.draw_rect(Rect2(pos + Vector2(2, 2), Vector2(size - 4, size - 4)), color)
	ci.draw_rect(Rect2(pos + Vector2(2, 2), Vector2(size - 4, 5)), color.lightened(0.3))
	ci.draw_rect(Rect2(pos + Vector2(2, size - 7), Vector2(size - 4, 5)), color.darkened(0.25))
	var g := color.darkened(GLYPH_DARKEN)
	g.a = glyph_alpha
	draw_glyph(ci, glyph, pos + Vector2(size, size) / 2.0, 1.0, g)


## A garbage slab filling `rect`: bevelled, hatched, outlined.
static func draw_slab(ci: CanvasItem, rect: Rect2, color: Color) -> void:
	ci.draw_rect(rect, color)
	ci.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), color.lightened(0.25))
	ci.draw_rect(
		Rect2(rect.position + Vector2(0, rect.size.y - 6), Vector2(rect.size.x, 6)),
		color.darkened(0.3)
	)
	var hatch := color.darkened(0.25)
	var i := 16.0
	while i < rect.size.x:
		ci.draw_line(
			rect.position + Vector2(i, 9),
			rect.position + Vector2(i - 10, rect.size.y - 9),
			hatch,
			3.0
		)
		i += 14.0
	ci.draw_rect(rect, color.darkened(0.45), false, 2.0)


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
			_poly(ci, c, s, color, [[-2.5, 4], [-2.5, -8], [0, -12], [2.5, -8], [2.5, 4]])
			ci.draw_rect(Rect2(c + Vector2(-8, 4) * s, Vector2(16, 3.5) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-2, 7) * s, Vector2(4, 6) * s), color)
		&"staff":
			ci.draw_rect(Rect2(c + Vector2(-1.5, -4) * s, Vector2(3, 16) * s), color)
			ci.draw_circle(c + Vector2(0, -7) * s, 5.0 * s, color)
			_poly(ci, c, s, color, [[-7, -9], [-4, -12], [-3, -5]])
			_poly(ci, c, s, color, [[7, -9], [4, -12], [3, -5]])
		&"dagger":
			_poly(ci, c, s, color, [[-4.5, 2], [0, -12], [4.5, 2]])  # Short, wide blade.
			ci.draw_rect(Rect2(c + Vector2(-7, 2) * s, Vector2(14, 3) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-1.5, 5) * s, Vector2(3, 4) * s), color)
			ci.draw_circle(c + Vector2(0, 10.5) * s, 2.5 * s, color)
		&"wand":
			ci.draw_line(c + Vector2(-10, 10) * s, c + Vector2(2, -2) * s, color, 4.5 * s)
			_star(ci, c + Vector2(4, -4) * s, s, color, 4, 8.5, 3.0)
		&"shell":
			_poly(ci, c, s, color, [[-6, -1], [0, -12], [6, -1], [6, 7], [-6, 7]])
			ci.draw_rect(Rect2(c + Vector2(-8, 8) * s, Vector2(16, 4) * s), color)
		&"heart":
			ci.draw_circle(c + Vector2(-5, -3) * s, 5.6 * s, color)
			ci.draw_circle(c + Vector2(5, -3) * s, 5.6 * s, color)
			_poly(ci, c, s, color, [[-10.4, -1], [10.4, -1], [0, 10.5]])
		&"shield":
			_poly(ci, c, s, color, [[-9, -11], [9, -11], [9, 0], [0, 11], [-9, 0]])
		&"cross":
			ci.draw_rect(Rect2(c + Vector2(-3, -11) * s, Vector2(6, 22) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-10, -5) * s, Vector2(20, 6) * s), color)
		&"shuriken":
			for i in 4:  # A pinwheel: four hooked blades round a hub.
				_poly(ci, c, s, color, [[-4, 0], [4, -12], [4, 0]], i * PI / 2.0)
			ci.draw_circle(c, 4.5 * s, color)
		&"potion":
			ci.draw_circle(c + Vector2(0, 4) * s, 7.5 * s, color)
			ci.draw_rect(Rect2(c + Vector2(-2.5, -8) * s, Vector2(5, 8) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-4.5, -11) * s, Vector2(9, 3.5) * s), color)
		&"plate":
			var hex: Array = []
			for i in 6:
				var v := Vector2.from_angle(i * PI / 3.0) * 11.0
				hex.append([v.x, v.y])
			_poly(ci, c, s, color, hex)
		&"diamond":
			_poly(ci, c, s, color, [[0, -12], [10, -2], [0, 12], [-10, -2]])
		&"star":
			_star(ci, c, s, color, 5, 12.0, 5.0)


## A filled polygon from [x, y] points around c, scaled by s and turned by `turn`.
static func _poly(
	ci: CanvasItem, c: Vector2, s: float, color: Color, pts: Array, turn: float = 0.0
) -> void:
	var out := PackedVector2Array()
	for p: Array in pts:
		out.append(c + Vector2(p[0], p[1]).rotated(turn) * s)
	ci.draw_colored_polygon(out, color)


## A filled star of `points` points, radii `outer` and `inner`, at c.
static func _star(
	ci: CanvasItem,
	c: Vector2,
	s: float,
	color: Color,
	points: int,
	outer: float,
	inner: float,
	turn: float = 0.0
) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var r := outer if i % 2 == 0 else inner
		pts.append(c + Vector2.from_angle(-PI / 2.0 + turn + i * PI / points) * r * s)
	ci.draw_colored_polygon(pts, color)
