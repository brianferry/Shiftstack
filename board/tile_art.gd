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
