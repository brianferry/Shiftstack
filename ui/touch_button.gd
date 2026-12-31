class_name TouchButton
extends TouchScreenButton
## An on-screen button for touch play: multi-touch, and it sends its action
## like a key would, so Raise can be held with one finger while another drags
## tiles. Its word is drawn on the art.

const NORMAL: Texture2D = preload("res://assets/sprites/original/clay/ui/round.png")
const PRESSED: Texture2D = preload("res://assets/sprites/original/clay/ui/round_down.png")
## The button is this many times the 160 px art (80 px targets).
const SCALE: float = 0.5
const FONT_SIZE: int = 32  ## Before SCALE.


func _init(send: StringName = &"", text: String = "", at: Vector2 = Vector2.ZERO) -> void:
	texture_normal = NORMAL
	texture_pressed = PRESSED
	action = send
	position = at
	scale = Vector2.ONE * SCALE
	visible = false
	var label := Label.new()
	label.text = text
	label.size = NORMAL.get_size()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", ClayUi.INK)
	add_child(label)
