extends SceneTree
## Builds ui/theme.tres, the project theme, from the Kenney UI Pack art (CC0).
## The pack's buttons are light grey; they are tinted dark here so they fit
## the game. Selected items use the yellow button with dark text.
##
##   ~/Applications/Godot/GodotStable.app --headless --path . -s tools/build_theme.gd
##
## Rerun after changing a color below, and commit the new theme.tres.

const ART := "res://assets/ui/kenney_ui_pack/"
const OUT := "res://ui/theme.tres"

## Tints multiply the light grey art (about #dcdfe8).
const BUTTON_TINT := Color("#3c4456")
const BUTTON_HOVER_TINT := Color("#4d5770")
const BUTTON_PRESSED_TINT := Color("#30374a")
const CARD_TINT := Color("#1e2230")
const BANNER_TINT := Color(0.09, 0.1, 0.14, 0.95)
const TEXT := Color(0.92, 0.92, 0.95)
const DARK_TEXT := Color("#1c1f26")
## Pixels of the 192x64 art kept unstretched at each edge (rounded corners,
## and the 4 px "depth" lip at the bottom of the depth buttons).
const EDGE := 10


func _init() -> void:
	var t := Theme.new()
	t.default_font_size = 18

	t.set_color("font_color", "Label", TEXT)

	var normal := _box("grey_button_rectangle_depth_flat.png", BUTTON_TINT)
	var hover := _box("grey_button_rectangle_depth_flat.png", BUTTON_HOVER_TINT)
	var pressed := _box("grey_button_rectangle_flat.png", BUTTON_PRESSED_TINT)
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_font_size("font_size", "Button", 24)

	# The keyboard/pad selection: yellow button, dark text.
	t.set_type_variation("SelectedButton", "Button")
	var sel := _box("yellow_button_rectangle_depth_flat.png", Color.WHITE)
	var sel_pressed := _box("yellow_button_rectangle_flat.png", Color.WHITE)
	for state in ["normal", "hover", "disabled"]:
		t.set_stylebox(state, "SelectedButton", sel)
	t.set_stylebox("pressed", "SelectedButton", sel_pressed)
	t.set_stylebox("hover_pressed", "SelectedButton", sel_pressed)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "SelectedButton", DARK_TEXT)

	# Cards behind the side panels, and the stage-end banner.
	var card := _box("grey_button_rectangle_flat.png", CARD_TINT)
	t.set_stylebox("panel", "Panel", card)
	t.set_stylebox("panel", "PanelContainer", card)
	t.set_type_variation("BannerLabel", "Label")
	var banner := _box("grey_button_rectangle_flat.png", BANNER_TINT)
	banner.content_margin_left = 16
	banner.content_margin_right = 16
	t.set_stylebox("normal", "BannerLabel", banner)

	var err := ResourceSaver.save(t, OUT)
	print("build_theme: saved %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)


func _box(file: String, tint: Color) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(ART + file)
	s.modulate_color = tint
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_texture_margin(side, EDGE)
		s.set_content_margin(side, EDGE + 4)
	return s
