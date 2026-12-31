extends SceneTree
## Builds ui/theme.tres, the project theme: the font, and the clay plaques and
## buttons (ClayBox, D-030). Selected items are yellow clay with dark text.
##
##   ~/Applications/Godot/GodotStable.app --headless --path . -s tools/build_theme.gd
##
## Rerun after changing anything below, and commit the new theme.tres.

const OUT := "res://ui/theme.tres"
const FONT: Font = preload("res://assets/fonts/fredoka.tres")
const DOWN := Color(0.84, 0.84, 0.88)  ## A pressed button's tint.
const HOVER := Color(1.12, 1.12, 1.12)


func _init() -> void:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 18
	t.set_color("font_color", "Label", ClayUi.TEXT)
	t.set_color("font_shadow_color", "Label", Color(0.03, 0.03, 0.08, 0.7))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 2)

	_button(t, "Button", ClayUi.BUTTON, ClayUi.TEXT)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font_size("font_size", "Button", 24)
	t.set_type_variation("SelectedButton", "Button")
	_button(t, "SelectedButton", ClayUi.BUTTON_LIT, ClayUi.INK)

	# Behind the pause menu and the options; the stage-end banner.
	var card := ClayBox.of(ClayUi.PLAQUE, Vector2(20, 18))
	t.set_stylebox("panel", "Panel", card)
	t.set_stylebox("panel", "PanelContainer", card)
	t.set_type_variation("BannerLabel", "Label")
	t.set_stylebox("normal", "BannerLabel", card)

	var err := ResourceSaver.save(t, OUT)
	print("build_theme: saved %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)


func _button(t: Theme, kind: String, art: Texture2D, ink: Color) -> void:
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, kind, ClayBox.of(art))
	t.set_stylebox("hover", kind, ClayBox.of(art, Vector2(14, 10), HOVER))
	for state in ["pressed", "hover_pressed"]:
		t.set_stylebox(state, kind, ClayBox.of(art, Vector2(14, 10), DOWN))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, kind, ink)
