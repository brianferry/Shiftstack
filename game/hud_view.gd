class_name HudView
extends RefCounted
## The words and frames the game draws itself on the play screens: the tile
## legend beside a landscape Normal board, Dual Mode's centre column, and in
## portrait the header (stage, foe, score, the last message) and the controls
## under the boards. Drawing only: the texts come from the game's HUD labels.
## It also builds the HUD's prompt texts (banner keys, controls, menu hints),
## named for the device last used, for the game to put in its labels.

const PANEL_TEXT := Color(0.85, 0.85, 0.9)
const DIM_TEXT := Color(0.6, 0.6, 0.65)
const ACTIVE_COLOR := Color(1, 0.87, 0.23)
const MID := HORIZONTAL_ALIGNMENT_CENTER
## Portrait: the header's lines and the controls under the boards.
const HEADER_Y: Array[float] = [28.0, 52.0, 76.0]
const HELP_Y: float = 1252.0
const HELP_ROW: float = 20.0
## Where the controls go between the portrait touch buttons.
const HELP_SPAN := Vector2(120, 480)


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


## How to play the board, for the help text.
static func controls_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return (
			"Drag a tile sideways, or tap two, to swap.\n"
			+ (
				"Tap Raise to start or stop lifting."
				if Settings.raise_toggle
				else "Hold Raise to lift the stack."
			)
		)
	var p := Settings.prompt
	var move := Settings.moves_prompt()
	if Settings.last_device == Settings.Device.PAD:
		move += " or stick"
	return (
		"%s  move\n%s  swap   %s  raise   %s  pause"
		% [move, p.call(&"swap"), p.call(&"raise"), p.call(&"back")]
	)


## How to choose a menu row.
static func choose_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Tap an item to choose it"
	return "%s choose, %s select" % [Settings.moves_prompt(true), Settings.prompt(&"swap")]


## Dual Mode's controls, for its centre column.
static func dual_help_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Tap the other board to play it.\nDrag tiles to swap."
	var p := Settings.prompt
	return (
		"%s  switch board   %s  pause\n%s  swap   %s  raise"
		% [p.call(&"switch_board"), p.call(&"back"), p.call(&"swap"), p.call(&"raise")]
	)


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
		_draw_portrait_help(canvas, font)
	elif canvas.dual:
		_draw_dual_column(canvas, font)
	else:
		_draw_legend(canvas, font)
	if canvas.dual and canvas.screen in [canvas.Screen.PLAY, canvas.Screen.PAUSED]:
		var b: StackBoard = canvas.boards[canvas.focused]
		var well := Vector2(StackBoard.COLS, StackBoard.ROWS) * StackBoard.CELL * b.scale
		var top := 34.0 * b.scale.y
		var frame := Rect2(b.position + Vector2(-7, -top), well + Vector2(14, top + 7))
		canvas.draw_rect(frame, ACTIVE_COLOR, false, 3.0)


## The texts the HUD labels hold: stage, foe, score, message.
static func _text(canvas: Game, label: String) -> String:
	return (canvas.get_node("HUD/Side/" + label) as Label).text


## The last message, its lines joined, and how faded it is (0 once gone).
static func _message(canvas: Game) -> Array:
	var alpha := clampf(canvas.message_timer / Game.MESSAGE_FADE, 0.0, 1.0)
	return [_text(canvas, "Message").split("\n"), alpha]


static func _draw_legend(canvas: Game, font: Font) -> void:
	var role := canvas.heroes[0].role if not canvas.heroes.is_empty() else Classes.KNIGHT
	for k in StackBoard.COLOR_COUNT:
		var c := Vector2(44, 262.0 + k * 36.0)
		canvas.draw_rect(Rect2(c - Vector2(15, 15), Vector2(30, 30)), StackBoard.PALETTE[k])
		TileArt.draw_glyph(canvas, Classes.glyphs(role)[k], c, 0.8, TileArt.glyph_color(k))
		var words := Classes.tile_word(role, k, true)
		canvas.draw_string(
			font, c + Vector2(26, 6), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PANEL_TEXT
		)


## Dual Mode's centre column around the panel: the stage line, the message,
## the controls.
static func _draw_dual_column(canvas: Game, font: Font) -> void:
	canvas.draw_string(font, Vector2(320, 22), _text(canvas, "Stage"), MID, 320, 18, Color.WHITE)
	var sub := "%s   ·   %s" % [_text(canvas, "Foe"), _text(canvas, "Score")]
	canvas.draw_string(font, Vector2(320, 42), sub, MID, 320, 15, PANEL_TEXT)
	var msg := _message(canvas)
	if msg[1] > 0.0:
		var lines: PackedStringArray = msg[0]
		for i in mini(lines.size(), 2):
			var c := Color(ACTIVE_COLOR, msg[1])
			canvas.draw_string(font, Vector2(320, 470 + i * 18), lines[i], MID, 320, 16, c)
	var help: PackedStringArray = canvas.dual_help.split("\n")
	for i in help.size():
		canvas.draw_string(font, Vector2(320, 504 + i * 15), help[i], MID, 320, 14, DIM_TEXT)


## Portrait: the stage, then foe and score, then the last message, across the
## top above the battle strip.
static func _draw_header(canvas: Game, font: Font) -> void:
	var w: float = Layout.PORTRAIT_SIZE.x
	canvas.draw_string(
		font, Vector2(0, HEADER_Y[0]), _text(canvas, "Stage"), MID, w, 20, Color.WHITE
	)
	var sub := "%s   ·   %s" % [_text(canvas, "Foe"), _text(canvas, "Score")]
	canvas.draw_string(font, Vector2(0, HEADER_Y[1]), sub, MID, w, 16, PANEL_TEXT)
	var msg := _message(canvas)
	if msg[1] > 0.0:
		var line := "  ·  ".join(msg[0])
		var c := Color(ACTIVE_COLOR, msg[1])
		canvas.draw_string(font, Vector2(0, HEADER_Y[2]), line, MID, w, 16, c)


## Portrait: the controls for the device in use, under the boards and between
## the touch buttons.
static func _draw_portrait_help(canvas: Game, font: Font) -> void:
	var help: PackedStringArray = (
		canvas.dual_help.split("\n")
		if canvas.dual
		else _text(canvas, "Help").split("\n").slice(0, 2)
	)
	for i in help.size():
		var at := Vector2(HELP_SPAN.x, HELP_Y + i * HELP_ROW)
		canvas.draw_string(font, at, help[i], MID, HELP_SPAN.y, 15, DIM_TEXT)
