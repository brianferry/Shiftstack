class_name TileArt
extends RefCounted
## How tiles, garbage slabs and tile symbols look. Static drawing helpers, so
## the board, the battle strip and the panels draw the same art.

## How much darker a tile's symbol is than the tile, for contrast.
const GLYPH_DARKEN: float = 0.6


## One tile face, `size` px square at `pos`, with its kind's symbol.
static func draw_face(
	ci: CanvasItem, pos: Vector2, size: int, color: Color, kind: int, glyph_alpha: float
) -> void:
	ci.draw_rect(Rect2(pos + Vector2(2, 2), Vector2(size - 4, size - 4)), color)
	ci.draw_rect(Rect2(pos + Vector2(2, 2), Vector2(size - 4, 5)), color.lightened(0.3))
	ci.draw_rect(Rect2(pos + Vector2(2, size - 7), Vector2(size - 4, 5)), color.darkened(0.25))
	var g := color.darkened(GLYPH_DARKEN)
	g.a = glyph_alpha
	draw_glyph(ci, kind, pos + Vector2(size, size) / 2.0, 1.0, g)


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


## Draws the symbol for a tile kind centered at c, about 24 px across at scale 1.
## Shared by the board, the battle strip, the combat panel and the side legend.
static func draw_glyph(ci: CanvasItem, kind: int, c: Vector2, s: float, color: Color) -> void:
	match kind:
		StackBoard.Kind.SWORD:
			(
				ci
				. draw_colored_polygon(
					PackedVector2Array(
						[
							c + Vector2(-2.5, 4) * s,
							c + Vector2(-2.5, -8) * s,
							c + Vector2(0, -12) * s,
							c + Vector2(2.5, -8) * s,
							c + Vector2(2.5, 4) * s,
						]
					),
					color
				)
			)
			ci.draw_rect(Rect2(c + Vector2(-8, 4) * s, Vector2(16, 3.5) * s), color)
			ci.draw_rect(Rect2(c + Vector2(-2, 7) * s, Vector2(4, 6) * s), color)
		StackBoard.Kind.HEART:
			ci.draw_circle(c + Vector2(-5, -3) * s, 5.6 * s, color)
			ci.draw_circle(c + Vector2(5, -3) * s, 5.6 * s, color)
			(
				ci
				. draw_colored_polygon(
					PackedVector2Array(
						[
							c + Vector2(-10.4, -1) * s,
							c + Vector2(10.4, -1) * s,
							c + Vector2(0, 10.5) * s,
						]
					),
					color
				)
			)
		StackBoard.Kind.FROST:
			for i in 3:
				var d := Vector2.from_angle(PI / 2.0 + i * PI / 3.0) * 11.0 * s
				ci.draw_line(c - d, c + d, color, 3.0 * s)
			ci.draw_circle(c, 3.0 * s, color)
		StackBoard.Kind.LEAF:
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * i / 16.0
				pts.append(c + Vector2(cos(a) * 12.0, sin(a) * 6.0).rotated(-0.7) * s)
			ci.draw_colored_polygon(pts, color)
			ci.draw_line(c + Vector2(-11, 8) * s, c + Vector2(-6, 4) * s, color, 2.5 * s)
		StackBoard.Kind.STAR:
			var pts := PackedVector2Array()
			for i in 10:
				var r := 12.0 if i % 2 == 0 else 5.0
				pts.append(c + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * r * s)
			ci.draw_colored_polygon(pts, color)
