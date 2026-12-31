class_name ClayUi
extends RefCounted
## The interface's clay (rendered in Blender, D-030): plaques, the bars that
## are rolls of clay lying in a groove, pips, the selection ring and icons;
## and the few colors its words are written in. Drawing helpers only.

const DIR := "res://assets/sprites/original/clay/"
const PLAQUE: Texture2D = preload(DIR + "ui/plaque.png")
const PLAQUE_LIT: Texture2D = preload(DIR + "ui/plaque_lit.png")
const PLAQUE_FOE: Texture2D = preload(DIR + "ui/plaque_foe.png")
const CARD: Texture2D = preload(DIR + "ui/card.png")
const CARD_LIT: Texture2D = preload(DIR + "ui/card_lit.png")
const BUTTON: Texture2D = preload(DIR + "ui/button.png")
const BUTTON_LIT: Texture2D = preload(DIR + "ui/button_lit.png")
const GROOVE: Texture2D = preload(DIR + "ui/groove.png")
const RING: Texture2D = preload(DIR + "ui/ring.png")
const PIP: Texture2D = preload(DIR + "ui/pip.png")
const HOLE: Texture2D = preload(DIR + "ui/hole.png")
const GREEN: Texture2D = preload(DIR + "ui/roll_green.png")
const RED: Texture2D = preload(DIR + "ui/roll_red.png")
const AMBER: Texture2D = preload(DIR + "ui/roll_amber.png")
const BLUE: Texture2D = preload(DIR + "ui/roll_blue.png")
const YELLOW: Texture2D = preload(DIR + "ui/roll_yellow.png")

## What is written on slate clay, and on the yellow of a selected button.
const TEXT := Color("#fff6e2")
const SOFT := Color("#d3daf4")
const GOLD := Color("#ffd640")
const GOOD := Color("#8ce896")
const BAD := Color("#ffaa96")
const CALM := Color("#9fd8ff")
const INK := Color("#2a1c10")

const BAR_ROOM: float = 8.0  ## Picture px round a groove or a roll.
const LIP: float = 0.17  ## The groove's rim, in groove heights.


## A plaque of `art` filling `rect`.
static func plaque(ci: CanvasItem, art: Texture2D, rect: Rect2) -> void:
	ci.draw_style_box(ClayBox.of(art), rect)


## A bar `frac` full: a roll of clay, `roll`, lying in a groove filling `rect`.
static func bar(ci: CanvasItem, rect: Rect2, frac: float, roll: Texture2D) -> void:
	_strip(ci, GROOVE, rect)
	var inner := rect.grow(-rect.size.y * LIP)
	inner.size.x *= clampf(frac, 0.0, 1.0)
	if inner.size.x >= 1.0:
		_strip(ci, roll, inner)


## `count` holes from `at`, `step` px apart, the first `filled` with a ball
## in them.
static func pips(ci: CanvasItem, at: Vector2, step: float, count: int, filled: int) -> void:
	var d := minf(step, 24.0)
	for i in count:
		var r := Rect2(at + Vector2(i * step, 0), Vector2(d, d))
		ci.draw_texture_rect(HOLE, r, false)
		if i < filled:
			ci.draw_texture_rect(PIP, r.grow(-d * 0.06), false)


## The rolled ring round two cells `cell` px wide, the first at `at`.
static func ring(ci: CanvasItem, at: Vector2, cell: float, color: Color) -> void:
	var size := RING.get_size() / ClayBox.PX * (cell / 40.0)
	ci.draw_texture_rect(
		RING, Rect2(at + Vector2(cell, cell / 2.0) - size / 2.0, size), false, color
	)


## The path of skill or buff `id`'s icon.
static func icon_path(id: StringName) -> String:
	return DIR + "icons/%s.png" % id


## A long rounded picture, filling `rect` with its ends kept round.
static func _strip(ci: CanvasItem, art: Texture2D, rect: Rect2) -> void:
	var px := art.get_size()
	var s := rect.size.y / (px.y - 2.0 * BAR_ROOM)
	var outer := rect.grow(BAR_ROOM * s)
	var cap := px.y * 0.6
	var end := minf(cap * s, outer.size.x / 2.0)
	var middle := outer.size.x - 2.0 * end
	var shown := minf(px.x - 2.0 * cap, middle / s)
	var h := outer.size.y
	var at := outer.position
	ci.draw_texture_rect_region(art, Rect2(at, Vector2(end, h)), Rect2(0, 0, cap, px.y))
	if middle > 0.0:
		var to := Rect2(at + Vector2(end, 0), Vector2(middle, h))
		ci.draw_texture_rect_region(art, to, Rect2(cap, 0, shown, px.y))
	var last := Rect2(at + Vector2(end + middle, 0), Vector2(end, h))
	ci.draw_texture_rect_region(art, last, Rect2(px.x - cap, 0, cap, px.y))
