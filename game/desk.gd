class_name Desk
extends TextureRect
## The clay table everything lies on, sized by Layout. It is on a layer of its
## own behind the panels (Cards is layer -1).

const PICTURE: Texture2D = preload("res://assets/sprites/original/clay/desk.png")
const LAYER: int = -2


## A table laid behind everything in `parent`.
static func lay(parent: Node) -> Desk:
	var under := CanvasLayer.new()
	under.layer = LAYER
	parent.add_child(under)
	var desk := Desk.new()
	under.add_child(desk)
	return desk


func _init() -> void:
	texture = PICTURE
	stretch_mode = TextureRect.STRETCH_TILE
	texture_filter = TileArt.CLAY_FILTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
