class_name HudView
extends RefCounted
## The words and frames the game draws itself on the play screens: the centre
## column between the boards in landscape, and in portrait the header (stage,
## foe, the last message). Drawing only: the texts come from the game's
## HUD labels. It also builds the HUD's prompt texts (banner keys, menu
## hints), named for the device last used, for the game to put in its labels.

const MID := HORIZONTAL_ALIGNMENT_CENTER
## Landscape: the stage's plaque.
const HEADER := Rect2(330, 6, 300, 50)
## Portrait: the header's lines.
const HEADER_Y: Array[float] = [28.0, 52.0, 76.0]


## The banner's key lines for `screen` (Game.Screen): what to press next,
## and how to reach the menu (on touch the banner and Menu button do that).
static func banner_lines(screen: int, skill_ready: bool) -> PackedStringArray:
	var p := Settings.prompt
	var lines: PackedStringArray = []
	match screen:
		Game.Screen.STAGE_CLEAR:
			if skill_ready:
				lines.append("Skill point ready!")
				lines.append("%s  choose skill" % p.call(&"swap"))
			else:
				lines.append("%s  continue" % p.call(&"swap"))
		Game.Screen.FAILED:
			lines.append("%s  retry stage" % p.call(&"restart"))
		Game.Screen.VICTORY:
			lines.append("%s  new run" % p.call(&"restart"))
	if Settings.last_device != Settings.Device.TOUCH:
		lines.append("%s  menu" % p.call(&"back"))
	return lines


## How to choose a menu row.
static func choose_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Tap an item to choose it"
	return "%s choose, %s select" % [Settings.moves_prompt(true), Settings.prompt(&"swap")]


## The menu's best-progress line for `best` ({stage, score}).
static func best_text(best: Dictionary) -> String:
	var progress := "not started"
	if best["stage"] >= Campaign.stage_count():
		progress = "all stages clear!"
	elif best["stage"] > 0:
		progress = "cleared stage %d of %d" % [best["stage"], Campaign.stage_count()]
	return "Best: %s   ·   score %d" % [progress, best["score"]]


## Draws onto the game (a Node2D) for its current screen and layout.
static func draw(canvas: Game) -> void:
	var font := ThemeDB.fallback_font
	if canvas.portrait:
		_draw_header(canvas, font)
	else:
		_draw_dual_column(canvas, font)


## The texts the HUD labels hold: stage, foe, score, message.
static func _text(canvas: Game, label: String) -> String:
	return (canvas.get_node("HUD/Side/" + label) as Label).text


## The last message, its lines joined, and how faded it is (0 once gone).
static func _message(canvas: Game) -> Array:
	var alpha := clampf(canvas.message_timer / Game.MESSAGE_FADE, 0.0, 1.0)
	return [_text(canvas, "Message").split("\n"), alpha]


## The centre column round the panel: a plaque with the stage over it, the
## message under it.
static func _draw_dual_column(canvas: Game, font: Font) -> void:
	ClayUi.plaque(canvas, ClayUi.PLAQUE, HEADER)
	var at := HEADER.position
	var w := HEADER.size.x
	canvas.draw_string(font, at + Vector2(0, 24), _text(canvas, "Stage"), MID, w, 20, ClayUi.TEXT)
	canvas.draw_string(font, at + Vector2(0, 42), _text(canvas, "Foe"), MID, w, 15, ClayUi.SOFT)
	var msg := _message(canvas)
	if msg[1] > 0.0:
		var lines: PackedStringArray = msg[0]
		for i in mini(lines.size(), 2):
			var c := Color(ClayUi.GOLD, msg[1])
			canvas.draw_string(font, Vector2(320, 448 + i * 22), lines[i], MID, 320, 18, c)


## Portrait: the stage, then the foe, then the last message, across the top
## above the battle strip.
static func _draw_header(canvas: Game, font: Font) -> void:
	var w: float = Layout.PORTRAIT_SIZE.x
	canvas.draw_string(
		font, Vector2(0, HEADER_Y[0]), _text(canvas, "Stage"), MID, w, 22, ClayUi.TEXT
	)
	canvas.draw_string(font, Vector2(0, HEADER_Y[1]), _text(canvas, "Foe"), MID, w, 16, ClayUi.SOFT)
	var msg := _message(canvas)
	if msg[1] > 0.0:
		var line := "  ·  ".join(msg[0])
		var c := Color(ClayUi.GOLD, msg[1])
		canvas.draw_string(font, Vector2(0, HEADER_Y[2]), line, MID, w, 18, c)
