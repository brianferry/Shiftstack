class_name ClayScene
extends RefCounted
## The clay pictures one stage needs, loaded as the stage begins so a fight
## never waits for one: the area's sky, hills and ground, and a sheet for
## everyone in it. Battle keeps the current one; the rest stay on disk.

const DIR := "res://assets/sprites/original/clay/areas/"
## Image px per game px.
const DETAIL: float = 1.5
## The hills' foot is hidden behind the ground's edge by this much.
const HILL_SINK: float = 6.0
const HILL_SPEED: float = 0.3  ## Of the walk's.
## The sky and hills are drawn a little dimmer than they were lit, so foes of
## the same clay stand out from them.
const FAR := Color(0.84, 0.84, 0.88)

var area: String
var sky: Texture2D
var hills: Texture2D
var ground: Texture2D
var _sheets: Dictionary = {}


func _init(area_id: String, cast: Array[String]) -> void:
	area = area_id
	sky = load(DIR + area + "_sky.png")
	hills = load(DIR + area + "_hills.png")
	ground = load(DIR + area + "_ground.png")
	for id in cast:
		sheet(id)


## Character `id`'s sheet, loaded now if the stage didn't expect it.
func sheet(id: String) -> Texture2D:
	if not _sheets.has(id):
		_sheets[id] = ClayCast.sheet(id)
	return _sheets[id]


## The sky stays put; the hills and the ground go by at their own speeds.
## `shake` moves only what is near.
func draw(canvas: CanvasItem, width: float, walk: float, shake: Vector2) -> void:
	var view := Vector2(width, Battle.HEIGHT) * DETAIL
	var from := Rect2(Vector2((sky.get_width() - view.x) / 2.0, 0), view)
	canvas.draw_texture_rect_region(sky, Rect2(0, 0, width, Battle.HEIGHT), from, FAR)
	_draw_row(canvas, hills, width, walk * HILL_SPEED, Battle.GROUND_Y + HILL_SINK, shake, FAR)
	_draw_row(canvas, ground, width, walk, Battle.HEIGHT, shake, Color.WHITE)


## `tex` side by side across the strip, moved `walk` px, its foot at `bottom`.
func _draw_row(
	canvas: CanvasItem,
	tex: Texture2D,
	width: float,
	walk: float,
	bottom: float,
	shake: Vector2,
	tint: Color
) -> void:
	var size := tex.get_size() / DETAIL
	var x := -fmod(walk, size.x) - (size.x if shake.x > 0.0 else 0.0)
	while x + shake.x < width:
		var at := Vector2(x, bottom - size.y) + shake
		canvas.draw_texture_rect(tex, Rect2(at, size), false, tint)
		x += size.x
