class_name ClayBox
extends StyleBox
## A plaque or button of clay (rendered in Blender, D-030) as a StyleBox. Its
## corners keep their size and its middle is cropped or repeated to fit. The
## pictures hold PX px a game px, which StyleBoxTexture can't draw smaller.

const PX: float = 2.0
## Picture px round the clay itself: its wobble and its shadow.
const ROOM: float = 16.0

@export var picture: Texture2D
@export var tint: Color = Color.WHITE
## Picture px in from the clay's edge that are never stretched.
@export var corner: float = 28.0


## A box of `art`, with `pad` px between its edge and what is on it.
static func of(art: Texture2D, pad: Vector2 = Vector2(14, 10), color := Color.WHITE) -> StyleBox:
	# Not by its class name, which a fresh checkout's first import can't know yet.
	var box := new()
	box.picture = art
	box.tint = color
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y
	box.content_margin_bottom = pad.y
	return box


func _draw(item: RID, rect: Rect2) -> void:
	var size := picture.get_size()
	var outer := rect.grow(ROOM / PX)
	var edge := ROOM + corner
	var side := minf(edge / PX, minf(outer.size.x, outer.size.y) / 2.0)
	for down in _parts(size.y, edge, outer.size.y, side):
		for across in _parts(size.x, edge, outer.size.x, side):
			var to := Rect2(across.x, down.x, across.y, down.y)
			to.position += outer.position
			var from := Rect2(across.z, down.z, absf(across.w), absf(down.w))
			if across.w < 0.0:  # A negative size draws it mirrored.
				to.size.x = -to.size.x
			if down.w < 0.0:
				to.size.y = -to.size.y
			RenderingServer.canvas_item_add_texture_rect_region(
				item, to, picture.get_rid(), from, tint
			)


## How a picture `length` px long covers `room` game px, one way: each part as
## (where it goes, how long, where from, how much). The two ends are `side`
## long and hold `edge` px. The middle is cropped to fit, or if it is too
## short it is laid end to end, every second one mirrored (a negative amount)
## so the marks meet; stretched clay looks like wood.
static func _parts(length: float, edge: float, room: float, side: float) -> Array[Vector4]:
	var middle := length - 2.0 * edge
	var gap := room - 2.0 * side
	var out: Array[Vector4] = [
		Vector4(0, side, 0, edge), Vector4(room - side, side, length - edge, edge)
	]
	if gap <= 0.0:
		return out
	var n := ceili(gap * PX / middle)
	var each := gap / n
	var shown := minf(middle, each * PX)
	var from := (length - shown) / 2.0
	for i in n:
		out.append(Vector4(side + i * each, each, from, shown if i % 2 == 0 else -shown))
	return out
