# gdlint: disable=max-public-methods
extends GutTest
## Accessibility checks, based on the Game Accessibility Guidelines basic tier
## and WCAG 2.x. See docs/accessibility.md for the full checklist.
##   - Text contrast >= 4.5:1, symbol (non-text) contrast >= 3:1
##   - Tile kinds stay distinguishable for color-blind players (unique symbols,
##     and a report of colors that become close under simulation)
##   - Nothing flashes more than 3 times a second; reduce-flashing removes it
##   - Text is at least 14 px
##   - Every gameplay action can be rebound; menus work with the keyboard alone

const MAIN := preload("res://game/main.tscn")
const MIN_TEXT_CONTRAST: float = 4.5
const MIN_SYMBOL_CONTRAST: float = 3.0
const MIN_FONT_SIZE: int = 14
const MAX_FLASH_HZ: float = 3.0
## Under simulated color blindness, palette colors closer than this (sRGB
## distance) are reported. Symbols are what keep them apart.
const CVD_CLOSE: float = 0.12

## Machado, Oliveira & Fernandes (2009), severity 1.0, applied in linear RGB.
const CVD: Dictionary = {
	"protanopia":
	[
		Vector3(0.152286, 1.052583, -0.204868),
		Vector3(0.114503, 0.786281, 0.099216),
		Vector3(-0.003882, -0.048116, 1.051998)
	],
	"deuteranopia":
	[
		Vector3(0.367322, 0.860646, -0.227968),
		Vector3(0.280085, 0.672501, 0.047413),
		Vector3(-0.011820, 0.042940, 0.968881)
	],
	"tritanopia":
	[
		Vector3(1.255528, -0.076749, -0.178779),
		Vector3(-0.078411, 0.930809, 0.147602),
		Vector3(0.004733, 0.691367, 0.303900)
	],
}

var game: Node2D


func before_each() -> void:
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_a11y.save"
	game.run_path = "user://test_run_a11y.save"
	game.profile_path = "user://test_profile_a11y.save"
	add_child_autofree(game)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	game.board.reset(1)
	for p in ["user://test_quest_a11y.save", "user://test_run_a11y.save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# --- Helpers ----------------------------------------------------------------


static func luminance(c: Color) -> float:
	var lin := c.srgb_to_linear()
	return 0.2126 * lin.r + 0.7152 * lin.g + 0.0722 * lin.b


static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## The mean color of the square of `sheet` within `r` px of `at`.
static func average(sheet: Image, at: Vector2, r: int) -> Color:
	var sum := Color(0, 0, 0, 0)
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			sum += sheet.get_pixelv(at + Vector2(x, y))
	return sum / pow(2 * r + 1, 2)


## The color behind text on a clay stylebox.
static func box_color(sb: StyleBox) -> Color:
	var box := sb as ClayBox
	return clay_color(box.picture, 44) * box.tint


## A clay picture behind text, `edge` px in from its sides: as bright as all
## but its lightest hundredth.
static func clay_color(art: Texture2D, edge: int = 0, dark: bool = false) -> Color:
	var img := art.get_image()
	img.decompress()
	var all: Array[Color] = []
	for y in range(edge, img.get_height() - edge, 4):
		for x in range(edge, img.get_width() - edge, 4):
			all.append(img.get_pixel(x, y))
	all.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return all[all.size() / 100] if dark else all[all.size() * 99 / 100]


static func simulate_cvd(c: Color, m: Array) -> Color:
	var lin := c.srgb_to_linear()
	var v := Vector3(lin.r, lin.g, lin.b)
	var out := Color(
		clampf(m[0].dot(v), 0, 1), clampf(m[1].dot(v), 0, 1), clampf(m[2].dot(v), 0, 1)
	)
	return out.linear_to_srgb()


static func distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func all_labels(root: Node) -> Array[Label]:
	var out: Array[Label] = []
	for n in root.find_children("*", "Label", true, false):
		out.append(n as Label)
	return out


## Font sizes passed as number literals to draw_string calls in a script.
## Font size of every text-drawing call in `src`, read by argument position.
## Named sizes resolve through `constants` (a script's constant map). A size
## that can't be resolved is reported as -1, so the check fails instead of
## skipping it. Omitted sizes use the engine default of 16.
static func font_sizes_in(src: String, constants: Dictionary) -> Array[int]:
	var size_arg := {
		"draw_string": 5,
		"draw_string_outline": 5,
		"draw_multiline_string": 5,
		"draw_multiline_string_outline": 5,
		"draw_char": 3,
		"draw_char_outline": 3,
	}
	var re := RegEx.new()
	re.compile("(?<![\\w.])(draw_(?:multiline_)?string(?:_outline)?|draw_char(?:_outline)?)\\(")
	var sizes: Array[int] = []
	for m in re.search_all(src):
		var args := call_args(src, m.get_end())
		var at: int = size_arg[m.get_string(1)]
		if args.size() <= at:
			sizes.append(16)
			continue
		sizes.append(resolve_int(args[at], constants))
	return sizes


## Top-level arguments of the call whose "(" ends just before `from`.
static func call_args(src: String, from: int) -> PackedStringArray:
	var args: PackedStringArray = []
	var depth := 0
	var quote := ""
	var arg_start := from
	var i := from
	while i < src.length():
		var ch := src[i]
		if quote != "":
			if ch == "\\":
				i += 1
			elif ch == quote:
				quote = ""
		elif ch == '"' or ch == "'":
			quote = ch
		elif ch in "([{":
			depth += 1
		elif ch in ")]}":
			if depth == 0:
				args.append(src.substr(arg_start, i - arg_start).strip_edges())
				return args
			depth -= 1
		elif ch == "," and depth == 0:
			args.append(src.substr(arg_start, i - arg_start).strip_edges())
			arg_start = i + 1
		i += 1
	return args


static func resolve_int(token: String, constants: Dictionary) -> int:
	# maxi(FLOOR, anything) is at least FLOOR: a size kept from going below it.
	var floor_call := RegEx.create_from_string("^maxi\\(\\s*([A-Z_0-9]+)\\s*,")
	var m := floor_call.search(token.strip_edges())
	if m != null:
		token = m.get_string(1)
	var names: PackedStringArray = []
	var values := []
	for key: String in constants:
		if typeof(constants[key]) in [TYPE_INT, TYPE_FLOAT]:
			names.append(key)
			values.append(constants[key])
	var expr := Expression.new()
	if expr.parse(token, names) != OK:
		return -1
	var value: Variant = expr.execute(values, null, false)
	if expr.has_execute_failed() or not typeof(value) in [TYPE_INT, TYPE_FLOAT]:
		return -1
	return int(value)


func drawn_font_sizes(path: String) -> Array[int]:
	var script: Script = load(path)
	# Helpers like ThreatLine draw on a canvas they are given: canvas.draw_*.
	var src := FileAccess.get_file_as_string(path).replace("canvas.draw_", "draw_")
	return font_sizes_in(src, script.get_script_constant_map())


## Source with line breaks and indentation collapsed to single spaces, so
## checks don't depend on how the formatter wrapped a call.
static func squash(src: String) -> String:
	var re := RegEx.new()
	re.compile("\\(\\s+")
	src = re.sub(src, "(", true)
	re.compile("\\s+\\)")
	src = re.sub(src, ")", true)
	re.compile("\\s+")
	return re.sub(src, " ", true)


func desk_color() -> Color:
	return clay_color(Desk.PICTURE)


# --- Contrast ---------------------------------------------------------------


func test_hud_label_text_contrast() -> void:
	var desk := desk_color()
	for label in all_labels(game.get_node("HUD/Side")) + all_labels(game.get_node("HUD/Menu")):
		var c := label.get_theme_color("font_color") * label.modulate
		var ratio := contrast(c, desk)
		assert_gte(ratio, MIN_TEXT_CONTRAST, "%s: %.2f:1" % [label.name, ratio])


func test_menu_buttons_readable_selected_or_not() -> void:
	var b: Button = game.main_menu.button(&"new")
	for variation: StringName in [&"", &"SelectedButton"]:
		b.theme_type_variation = variation
		for state in ["normal", "hover", "pressed"]:
			var bg := box_color(b.get_theme_stylebox(state))
			var ratio := contrast(b.get_theme_color("font_color"), bg)
			assert_gte(ratio, MIN_TEXT_CONTRAST, "%s %s: %.2f:1" % [variation, state, ratio])
	game._update_menu()


func test_touch_button_labels_readable() -> void:
	var label: Label = game.raise_button.get_child(0)
	var bg := clay_color(TouchButton.NORMAL, 44, true)
	var ratio := contrast(label.get_theme_color("font_color"), bg)
	assert_gte(ratio, MIN_TEXT_CONTRAST, "touch button: %.2f:1" % ratio)


func test_options_text_contrast() -> void:
	var menu: OptionsMenu = game.options_menu
	var hint: Color = menu.get_node("Hint").get_theme_color("font_color")
	var lit := clay_color(ClayUi.BUTTON_LIT, 44, true)
	for pair: Array in [
		[OptionsMenu.SELECTED_COLOR, lit],
		[OptionsMenu.NORMAL_COLOR, clay_color(ClayUi.PLAQUE, 44)],
		[hint, desk_color()],
	]:
		var ratio := contrast(pair[0], pair[1])
		assert_gte(ratio, MIN_TEXT_CONTRAST, "options text %s: %.2f:1" % [pair[0], ratio])


func test_skill_tree_text_contrast() -> void:
	var tree: SkillTree = game.skill_tree
	var bg := clay_color(ClayUi.PLAQUE_LIT, 44)  # Lighter than the table.
	for c: Color in [
		SkillTree.SELECTED_COLOR,
		SkillTree.NORMAL_COLOR,
		SkillTree.LEARNED_COLOR,
		SkillTree.DIM_COLOR,
		tree.get_node("Points").get_theme_color("font_color"),
		tree.get_node("Detail").get_theme_color("font_color"),
		tree.get_node("Hint").get_theme_color("font_color"),
	]:
		assert_gte(
			contrast(c, bg), MIN_TEXT_CONTRAST, "skill tree text %s: %.2f:1" % [c, contrast(c, bg)]
		)


func test_banner_text_contrast() -> void:
	var banner: Label = game.get_node("HUD/Banner")
	var box := banner.get_theme_stylebox("normal")
	assert_true(box is ClayBox, "banner has its own backdrop")
	var ratio := contrast(banner.get_theme_color("font_color"), box_color(box))
	assert_gte(ratio, MIN_TEXT_CONTRAST, "banner: %.2f:1" % ratio)


# Ideas (Dec 27): the pause menu sits over the board, like the banner.
func test_pause_menu_text_contrast_and_words() -> void:
	game.start_run()
	game.pause()
	var menu: PauseMenu = game.pause_menu
	var box := menu.get_theme_stylebox("panel")
	assert_true(box is ClayBox, "the menu has its own backdrop")
	var bg := box_color(box)
	for c: Color in [PauseMenu.TITLE_COLOR, PauseMenu.NOTE_COLOR]:
		assert_gte(
			contrast(c, bg), MIN_TEXT_CONTRAST, "pause text %s: %.2f:1" % [c, contrast(c, bg)]
		)
	assert_string_contains(menu._buttons[0].text, "»", "the selected row is marked in words")
	menu.activate(&"quit")
	assert_string_contains(menu._buttons[2].text, "Quit? Choose again", "the ask is in words")
	assert_string_contains(menu._note.text, "restarts stage 1", "it says what quitting drops")


func test_text_on_the_clay_table_contrast() -> void:
	var desk := desk_color()
	for c: Color in [ClayUi.TEXT, ClayUi.SOFT, ClayUi.GOLD]:
		assert_gte(contrast(c, desk), MIN_TEXT_CONTRAST, "%s: %.2f:1" % [c, contrast(c, desk)])


func test_plaque_text_contrast() -> void:
	# Every color words are written in, on every plaque they are written on.
	var colors: Array = PartyPanel.COLORS.values()
	colors.append_array([ClayUi.GOOD, ClassSelect.LOCKED_COLOR])
	for art: Texture2D in [ClayUi.PLAQUE, ClayUi.PLAQUE_FOE, ClayUi.CARD, ClayUi.CARD_LIT]:
		var bg := clay_color(art, 44)
		for c: Color in colors:
			var ratio := contrast(c, bg)
			var at := "%s on %s: %.2f:1" % [c, art.resource_path.get_file(), ratio]
			assert_gte(ratio, MIN_TEXT_CONTRAST, at)


func test_battle_numbers_contrast_with_their_outline() -> void:
	# Floating numbers and card text are drawn with a black outline.
	var colors: Array[Color] = [
		Battle.HP_GOOD,
		Battle.HP_LOW,
		Color.WHITE,
		Color("#ffe066"),
		Color("#9be36b"),
		StackBoard.PALETTE[StackBoard.Kind.STAR].lightened(0.3)
	]
	for k in StackBoard.COLOR_COUNT:
		colors.append(StackBoard.PALETTE[k])
	for c in colors:
		assert_gte(
			contrast(c, Color.BLACK),
			MIN_TEXT_CONTRAST,
			"%s on outline: %.2f:1" % [c, contrast(c, Color.BLACK)]
		)


func test_tile_symbols_contrast_with_their_tile() -> void:
	for k in StackBoard.COLOR_COUNT:
		var ratio := contrast(StackBoard.PALETTE[k], TileArt.glyph_color(k))
		assert_gte(ratio, MIN_SYMBOL_CONTRAST, "kind %d symbol: %.2f:1" % [k, ratio])


## The clay tiles as rendered, not just the palette they were made from.
func test_clay_tiles_are_their_kinds_color_and_their_symbols_stand_out() -> void:
	var sheet := TileArt.CLAY.get_image()
	var sets: Array = [TileArt.GENERIC]
	for role: StringName in Classes.ROSTER:
		sets.append(Classes.glyphs(role))
	for glyphs: Array in sets:
		for k in StackBoard.COLOR_COUNT:
			var column := TileArt.CLAY_COLUMNS.find(glyphs[k])
			assert_gte(column, 0, "%s has a clay tile" % glyphs[k])
			for look in TileArt.CLAY_LOOKS:
				var center := (Vector2(column, look) + Vector2.ONE * 0.5) * TileArt.CLAY_SQUARE
				# Every symbol covers its tile's middle; none reaches the face's lower right.
				var symbol := average(sheet, center, 3)
				var face := average(sheet, center + Vector2(27, 27), 4)
				var nearest := 0
				for other in StackBoard.COLOR_COUNT:
					var gap := distance(face, StackBoard.PALETTE[other])
					if gap < distance(face, StackBoard.PALETTE[nearest]):
						nearest = other
				assert_eq(nearest, k, "%s look %d is its kind's color" % [glyphs[k], look])
				var ratio := contrast(face, symbol)
				assert_gte(
					ratio, MIN_SYMBOL_CONTRAST, "%s look %d: %.2f:1" % [glyphs[k], look, ratio]
				)


func test_every_garbage_width_has_a_clay_slab_and_flash() -> void:
	var sheet := TileArt.CLAY.get_image()
	assert_eq(TileArt.CLAY_SLABS.size(), StackBoard.COLS)
	for w in range(1, StackBoard.COLS + 1):
		for at: Vector2 in [Vector2.ZERO, TileArt.CLAY_SLAB_FLASH]:
			var from: Vector2 = TileArt.CLAY_SLABS[w - 1] + at
			var end := from + Vector2(w * TileArt.CLAY_CELL + 23, 60)
			var middle := Vector2(from.x + w * TileArt.CLAY_CELL / 2.0 + 12, from.y + 60)
			assert_eq(sheet.get_pixelv(middle).a, 1.0, "slab %d is there" % w)
			assert_eq(sheet.get_pixelv(from + Vector2(0, 60)).a, 0.0, "slab %d starts clear" % w)
			assert_eq(sheet.get_pixelv(end).a, 0.0, "slab %d ends clear" % w)


# --- Color blindness --------------------------------------------------------


func test_every_tile_kind_has_its_own_symbol() -> void:
	var src := FileAccess.get_file_as_string("res://board/tile_art.gd")
	var body := src.substr(src.find("static func draw_glyph"))
	body = body.substr(0, body.find("\nstatic func ", 1))
	for glyph: StringName in TileArt.ALL:
		assert_string_contains(body, '&"%s":' % glyph, "draw_glyph draws %s" % glyph)
	assert_eq(StackBoard.Kind.size(), StackBoard.COLOR_COUNT, "one symbol per tile color")
	var sets: Array = [TileArt.GENERIC]
	for role: StringName in Classes.ROSTER:
		sets.append(Classes.glyphs(role))
	for glyphs: Array in sets:
		assert_eq(glyphs.size(), StackBoard.COLOR_COUNT)
		var seen := {}
		for g: StringName in glyphs:
			assert_has(TileArt.ALL, g)
			seen[g] = true
		assert_eq(
			seen.size(), glyphs.size(), "a class's five tiles have five shapes: %s" % [glyphs]
		)


func test_report_colors_that_converge_under_color_blindness() -> void:
	var close := []
	for name: String in CVD:
		for a in StackBoard.COLOR_COUNT:
			for b in range(a + 1, StackBoard.COLOR_COUNT):
				var d := distance(
					simulate_cvd(StackBoard.PALETTE[a], CVD[name]),
					simulate_cvd(StackBoard.PALETTE[b], CVD[name])
				)
				if d < CVD_CLOSE:
					close.append(
						(
							"%s: %s vs %s (%.3f)"
							% [name, StackBoard.Kind.keys()[a], StackBoard.Kind.keys()[b], d]
						)
					)
	if close.is_empty():
		gut.p("No palette pairs converge under simulated color blindness.")
	else:
		gut.p("Pairs that look alike without their symbols: %s" % ", ".join(close))
	# Symbols are the safeguard; this guards against a palette change making
	# two kinds literally identical.
	for name: String in CVD:
		for a in StackBoard.COLOR_COUNT:
			for b in range(a + 1, StackBoard.COLOR_COUNT):
				var d := distance(
					simulate_cvd(StackBoard.PALETTE[a], CVD[name]),
					simulate_cvd(StackBoard.PALETTE[b], CVD[name])
				)
				assert_gt(d, 0.03, "%s: kinds %d and %d indistinguishable" % [name, a, b])


func test_heavy_attack_warning_is_not_color_alone() -> void:
	# The hero's board says it in words over its red bar.
	assert_eq(ThreatLine.label_for({"heavy": true}), "! HEAVY")


# --- Flashing ---------------------------------------------------------------


func test_flash_rates_within_three_per_second() -> void:
	assert_lte(StackBoard.FLASH_HZ, MAX_FLASH_HZ)
	assert_lte(StackBoard.DANGER_PULSE_HZ, MAX_FLASH_HZ)
	assert_gte(Battle.FLASH_COOLDOWN, 1.0 / MAX_FLASH_HZ, "hit flashes are spaced out")


# Review F1: the flash ran on the sped-up board clock (3.125 Hz at 125%).
func test_garbage_flash_stays_under_three_hz_at_the_game_speed() -> void:
	const B := preload("res://tests/helpers/board_builder.gd")
	var board := StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	B.setup(board, ["001023"])
	board.receive_garbage(B.ints([6]))
	B.run(board, 200)  # The slab lands on the row.
	board.speed = Campaign.GAME_SPEED
	board.cursor = Vector2i(2, StackBoard.ROWS - 1)
	board.try_swap()  # Lines up three 0s under the slab, which then flashes.
	var peaks: Array[int] = []
	var armed := true
	for frame in 600:
		board.step(1.0 / 60.0)
		for g in board.garbages:
			if g.state != StackBoard.State.MATCH:
				continue
			var f := board.flash_amount(g.elapsed)
			if armed and f > 0.9:
				peaks.append(frame)
				armed = false
			elif f < 0.1:
				armed = true
	assert_gt(peaks.size(), 2, "the slab flashed")
	for i in peaks.size():
		var in_window := peaks.filter(
			func(p: int) -> bool: return p >= peaks[i] and p < peaks[i] + 60
		)
		assert_lte(
			in_window.size(), int(MAX_FLASH_HZ), "flashes in one second from frame %d" % peaks[i]
		)
	board.reset(1)


func test_no_fast_blink_left_in_drawing_code() -> void:
	# The old 6.4 Hz blink was sin(t * 40); any large raw multiplier on a time
	# value inside sin/cos is suspicious.
	for path in [
		"res://board/board.gd",
		"res://board/board_view.gd",
		"res://battle/battle_view.gd",
		"res://game/game.gd",
	]:
		var src := FileAccess.get_file_as_string(path)
		assert_false(src.contains("elapsed * 40"), "%s has no 40 rad/s blink" % path)


func test_reduce_flashing_stops_tile_blink() -> void:
	game.board.reduce_flashing = true
	var a: float = game.board.flash_amount(0.0)
	var b: float = game.board.flash_amount(0.2)
	assert_eq(a, b)


# --- Text size --------------------------------------------------------------


func test_every_label_is_at_least_min_size() -> void:
	for label in all_labels(game):
		var size := label.get_theme_font_size("font_size")
		assert_gte(size, MIN_FONT_SIZE, "%s is %d px" % [label.get_path(), size])


func test_drawn_text_is_at_least_min_size() -> void:
	for path in [
		"res://board/board_view.gd",
		"res://board/threat_line.gd",
		"res://battle/battle_view.gd",
		"res://game/hud_view.gd",
		"res://ui/party_panel.gd",
	]:
		var src := FileAccess.get_file_as_string(path).replace("canvas.draw_", "draw_")
		var calls := RegEx.create_from_string("(?<![\\w.])draw_\\w*(string|char)\\w*\\(")
		var sizes := drawn_font_sizes(path)
		assert_eq(sizes.size(), calls.search_all(src).size(), "%s: every text call checked" % path)
		assert_gt(sizes.size(), 0, "%s draws text" % path)
		for size in sizes:
			assert_gte(
				size, MIN_FONT_SIZE, "%s draws %d px text (-1 = unreadable size)" % [path, size]
			)


# Review F5: the old regex missed variable widths, other fonts and other calls.
func test_font_size_parser_handles_every_call_shape() -> void:
	var src := """
		draw_string(font, p, "a, (b)", HORIZONTAL_ALIGNMENT_LEFT, w, 10, c)
		draw_string(font, p, "b", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)
		draw_string(ThemeDB.fallback_font, p, "c", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c)
		draw_multiline_string(font, p, "d", HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
		draw_string_outline(
			font, Vector2(x, y), "e", HORIZONTAL_ALIGNMENT_LEFT, -1, BIG - 2, 4, Color.BLACK
		)
		draw_char(font, p, "f", SMALL)
		draw_string(font, p, "g")
		draw_string(font, p, "h", HORIZONTAL_ALIGNMENT_LEFT, -1, size_var)
		draw_string(font, p, "i", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(SMALL, size_var))
	"""
	var sizes := font_sizes_in(src, {"BIG": 20, "SMALL": 12})
	assert_eq(sizes, [10, 16, 8, 9, 18, 12, 16, -1, 12] as Array[int])


# --- Controls ---------------------------------------------------------------


func test_every_gameplay_action_is_remappable() -> void:
	for action in [
		&"cursor_up",
		&"cursor_down",
		&"cursor_left",
		&"cursor_right",
		&"swap",
		&"raise",
		&"restart",
		&"switch_board",
	]:
		assert_has(Settings.REMAPPABLE, action)


func test_switch_board_works_on_every_device() -> void:
	var keys := InputMap.action_get_events(&"switch_board")
	assert_true(keys.any(func(e: InputEvent) -> bool: return e is InputEventKey), "a key")
	assert_true(
		keys.any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton), "a pad button"
	)
	assert_true(Settings.TOUCH_PROMPTS.has(&"switch_board"), "touch: tap the other board")


func test_dual_mode_shows_focus_by_shape_and_keeps_touch_buttons_clear() -> void:
	game.start_run(Classes.KNIGHT, Classes.MAGE)
	assert_true(game.boards[0].player_controlled, "its cursor is bright, inside the frame")
	assert_false(game.boards[1].player_controlled, "the other's is faint, with no frame")
	assert_true(game.party_panel.visible)
	var art: Vector2 = TouchButton.NORMAL.get_size() * TouchButton.SCALE
	assert_gte(art.x, 44.0, "touch targets")
	var panel := Rect2(game.party_panel.position, game.party_panel.size)
	for button: TouchScreenButton in [game.raise_button, game.menu_button]:
		var r := Rect2(button.position, art)
		assert_false(r.intersects(panel), "%s clear of the panel" % button.action)
		for b: StackBoard in game.boards:
			var well := Rect2(b.position, Vector2(StackBoard.COLS, StackBoard.ROWS) * 40.0)
			assert_false(r.intersects(well), "%s clear of the boards" % button.action)
		for m: PartyMember in game.battle.party:
			var feet := Vector2(m.x, game.battle.position.y + Battle.GROUND_Y)
			assert_false(r.grow(20).has_point(feet), "%s clear of the heroes" % button.action)
	for b: StackBoard in game.boards:
		b.reset(1)


func test_pair_select_says_why_a_card_cant_be_picked() -> void:
	var select: ClassSelect = game.class_select
	var who := Profile.new()
	select.open(who)
	assert_eq(select.state_text(Classes.MECHA), "LOCKED", "in words")
	select.index = Classes.ROSTER.find(Classes.MECHA)
	select._refresh()
	assert_string_contains(select._detail.text, "Win a run", "and how to open it")
	select.index = Classes.ROSTER.find(Classes.KNIGHT)
	select.pick()
	assert_eq(select.state_text(Classes.KNIGHT), "PICKED: left board")
	assert_false(select.can_pick(Classes.KNIGHT), "no repeats")
	select._refresh()
	assert_string_contains(select._detail.text, "Pick a different class")
	select.visible = false


## The tile key under pair select: each tile of the focused class in words
## beside its glyph (D-026: the play screen's legend went with Normal Mode),
## none for a locked class, and every class's words fit a portrait cell.
func test_pair_select_names_each_tile_of_the_focused_class() -> void:
	var select: ClassSelect = game.class_select
	var all_open := Profile.new()
	all_open.best_stage = Campaign.stage_count()
	select.open(all_open)
	var font := select.get_theme_default_font()
	var cell := ClassSelect.PORTRAIT_RECTS["TileKey"].size.x / ClassSelect.KEY_COLUMNS
	var room: float = cell - ClassSelect.KEY_TILE - 14
	for i in Classes.ROSTER.size():
		select.index = i
		var words := select.key_words()
		assert_eq(
			words.size(), StackBoard.COLOR_COUNT, "%s: a word for each tile" % select.focused()
		)
		for w in words:
			var width := font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			assert_lte(width, room, "'%s' fits a portrait cell" % w)
	select.open(Profile.new())
	select.index = Classes.ROSTER.find(Classes.MECHA)
	assert_eq(select.key_words().size(), 0, "a locked class keeps its tiles hidden")
	assert_gte(ClassSelect.TEXT_FONT_SIZE - 1, MIN_FONT_SIZE)
	select.visible = false


# Re-review F1: a 4-line combo text (Healer, then the Knight) ran into the
# key in landscape. Every first pick against every second focus, both shapes,
# with the Label's line spacing (round 2) and a few px to spare.
func test_pair_select_detail_never_reaches_the_tile_key() -> void:
	const MARGIN := 4.0
	var select: ClassSelect = game.class_select
	var all_open := Profile.new()
	all_open.best_stage = Campaign.stage_count()
	var spacing: int = select._detail.get_theme_constant("line_spacing")
	for portrait: bool in [false, true]:
		select.set_portrait(portrait)
		var key: Control = select.get_node("TileKey")
		var detail: Label = select._detail
		for first in Classes.ROSTER:
			for second in Classes.ROSTER:
				select.open(all_open)
				select.index = Classes.ROSTER.find(first)
				select.pick()
				select.index = Classes.ROSTER.find(second)
				select._refresh()
				# The Label's own height: its lines and the spacing between them.
				var n := detail.get_line_count()
				var tall := n * detail.get_line_height() + (n - 1) * spacing
				var bottom := detail.position.y + tall + MARGIN
				var what := "%s then %s, portrait %s" % [first, second, portrait]
				assert_lte(bottom, key.position.y, what)
				var back: Control = select._back_button
				assert_lte(key.position.y + key.size.y, back.position.y, "key above Back")
	select.set_portrait(false)
	select.visible = false


func test_class_select_is_in_words_and_reachable_by_keyboard() -> void:
	var select: ClassSelect = game.class_select
	select.open(Profile.new())
	for label in all_labels(select):
		var size := label.get_theme_font_size("font_size")
		assert_gte(size, MIN_FONT_SIZE, "%s is %d px" % [label.get_path(), size])
	var right := InputEventAction.new()
	right.action = &"cursor_right"
	right.pressed = true
	var seen := {}
	for i in Classes.ROSTER.size() + 1:
		seen[select.focused()] = true
		select._unhandled_input(right)
	assert_eq(seen.size(), Classes.ROSTER.size(), "Right visits every card and wraps")
	for role in Classes.ROSTER:
		if role not in [Classes.KNIGHT, Classes.HEALER]:
			assert_eq(select.state_text(role), "LOCKED", "%s: locked is said, not just dark" % role)
	assert_eq(select.state_text(Classes.KNIGHT), "Ready")
	assert_eq(select.state_text(Classes.HEALER), "Ready")
	var name: Label = select._cards[1]["name"]
	assert_false(name.text.contains("Mage"), "a locked card doesn't name the class")
	select.visible = false


func test_menu_tip_is_readable_and_says_what_a_row_does() -> void:
	var tip: Label = game.get_node("HUD/MenuTip/Text")
	assert_gte(tip.get_theme_font_size("font_size"), 16)
	var fg: Color = tip.get_theme_color("font_color")
	var bg := box_color((game.get_node("HUD/MenuTip") as Panel).get_theme_stylebox("panel"))
	assert_gte(contrast(fg, bg), MIN_TEXT_CONTRAST)
	game._on_menu_row_hovered(&"new")
	assert_string_contains(tip.text, "Pick two heroes")


func test_options_menu_rows_all_reachable_by_keyboard() -> void:
	var menu: OptionsMenu = game.options_menu
	menu.open()
	var seen := {}
	var down := InputEventAction.new()
	down.action = &"cursor_down"
	down.pressed = true
	for i in menu.rows.size() + 1:
		seen[menu.index] = true
		menu._unhandled_input(down)
	assert_eq(seen.size(), menu.rows.size(), "Down visits every row and wraps")
	menu.close()


func test_raise_has_a_no_hold_option() -> void:
	assert_true("raise_toggle" in Settings, "hold-to-raise can be switched to a toggle")


func _press(node: Node, action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	node._unhandled_input(ev)


func test_every_skill_is_reachable_and_learnable_by_keyboard() -> void:
	var tree: SkillTree = game.skill_tree
	var hero := Hero.new()
	hero.skill_points = 1
	tree.open(hero)
	var seen := {}
	for b in Skills.TREES.size():
		for t in tree.continue_row():
			seen[tree.selected()] = true
			_press(tree, &"cursor_down")
		_press(tree, &"cursor_right")
	assert_true(seen.has(&""), "the Continue row is reachable")
	seen.erase(&"")
	assert_eq(seen.size(), Skills.TREES.size() * Skills.TIERS, "arrows visit all skills")
	for id: StringName in seen:
		assert_true(Skills.belongs(hero.role, id), "%s is the hero's" % id)
	var first := Skills.at(hero.role, 0, 1)
	assert_eq(tree.selected(), first, "and wrap around")
	tree._lock = 0.0  # Past the just-opened guard.
	_press(tree, &"swap")
	assert_true(hero.has_skill(first), "Swap learns")
	watch_signals(tree)
	_press(tree, &"cursor_up")
	_press(tree, &"swap")
	assert_signal_emitted(tree, "closed", "Swap on Continue continues")
	tree.open(hero)
	tree._lock = 0.0
	_press(tree, &"back")
	assert_false(tree.visible, "Back leaves")
	assert_signal_emitted(tree, "quit", "to the menu")


func test_skill_states_are_spelled_out_not_just_colored() -> void:
	var tree: SkillTree = game.skill_tree
	var hero := Hero.new()
	hero.skills[&"taunt"] = true
	tree.open(hero)
	var states := {
		"learned": tree.state_text(&"taunt"),
		"needs point": tree.state_text(&"intervene"),
		"locked": tree.state_text(&"bastion"),
	}
	hero.skill_points = 1
	states["available"] = tree.state_text(&"intervene")
	assert_eq(states.values().size(), 4)
	var unique := {}
	for v: String in states.values():
		unique[v] = true
	assert_eq(unique.size(), 4, "each state reads differently: %s" % states)
	assert_string_contains(states["locked"], "Intervene", "says what to learn first")
	tree._refresh()
	var shown := ""
	for label in all_labels(tree):
		shown += label.text + "\n"
	assert_string_contains(shown, "Learned")
	assert_string_contains(shown, "Locked:")
	tree.close()


# Review round 2 F2: with nothing to learn the tree opens on Continue, and the
# just-opened guard covers that row too.
func test_skill_tree_opens_on_continue_when_nothing_is_learnable() -> void:
	var tree: SkillTree = game.skill_tree
	var hero := Hero.new()
	tree.open(hero, "Stage 2")
	assert_eq(tree.selected(), &"", "starts on the Continue row")
	watch_signals(tree)
	_press(tree, &"swap")
	_press(tree, &"back")
	assert_signal_not_emitted(tree, "closed", "Swap is ignored right after opening")
	assert_signal_not_emitted(tree, "quit")
	tree._lock = 0.0
	_press(tree, &"swap")
	assert_signal_emitted(tree, "closed")


# Web builds have no system fonts to fall back on, so every character the UI
# prints must be in the bundled default font ("▶" showed as a box on the web).
func test_every_ui_character_is_in_the_bundled_font() -> void:
	var font: Font = load("res://assets/fonts/Fredoka.ttf")
	assert_eq(ThemeDB.fallback_font.resource_path, "res://assets/fonts/fredoka.tres")
	var missing := {}
	for dir in ["res://game", "res://ui", "res://battle", "res://board", "res://autoload"]:
		for file in DirAccess.get_files_at(dir):
			if not (file.ends_with(".gd") or file.ends_with(".tscn")):
				continue
			var text := FileAccess.get_file_as_string(dir.path_join(file))
			for line in text.split("\n"):
				if line.strip_edges().begins_with("#"):
					continue  # Comments are never shown.
				for i in line.length():
					var c := line.unicode_at(i)
					if c > 127 and not font.has_char(c):
						missing[String.chr(c)] = file
	assert_eq(missing, {}, "characters the web build can't draw")


func test_threat_line_pulse_is_slow_and_states_have_words() -> void:
	assert_lte(ThreatLine.THREAT_PULSE_HZ, MAX_FLASH_HZ, "the counter pulse")
	var src := FileAccess.get_file_as_string("res://board/threat_line.gd")
	for word in ['"COUNTER"', '"! HEAVY"', '"BREAK"']:
		assert_string_contains(src, word, "a state that is not color alone")


# Review F6: the class-select hint names every direction ("Up/Down/Left/Right
# choose"), so every direction has to move between the cards.
func test_every_direction_the_class_select_hint_names_moves() -> void:
	var select: ClassSelect = game.class_select
	select.open(Profile.new())
	for a: StringName in [&"cursor_down", &"cursor_right"]:
		select.index = 0
		var ev := InputEventAction.new()
		ev.action = a
		ev.pressed = true
		select._unhandled_input(ev)
		assert_eq(select.index, 1, "%s moves to the next card" % a)
	for a: StringName in [&"cursor_up", &"cursor_left"]:
		select.index = 1
		var ev := InputEventAction.new()
		ev.action = a
		ev.pressed = true
		select._unhandled_input(ev)
		assert_eq(select.index, 0, "%s moves to the previous card" % a)
	select.visible = false


# The foe's state is on the boards only, so ThreatLine has to say it.
func test_the_threat_line_says_the_foes_state_in_words() -> void:
	assert_eq(ThreatLine.label_for({"heavy": true}), "! HEAVY")
	assert_eq(ThreatLine.label_for({"heavy": true, "counterable": true}), "COUNTER")
	assert_eq(ThreatLine.label_for({"staggered": true}), "STAGGER")
	assert_eq(ThreatLine.label_for({"frozen": true}), "FROZEN", "not by its blue alone")
	# Clay review F1: STOP took the place of the warning's words.
	assert_eq(ThreatLine.words({"heavy": true}, 2.0), "! HEAVY  ·  STOP 2.0")
	assert_eq(ThreatLine.words({"counterable": true}, 0.0), "COUNTER")
	assert_eq(ThreatLine.words({}, 1.5), "STOP 1.5")
	assert_false(
		FileAccess.get_file_as_string("res://ui/party_panel.gd").contains("sin("),
		"nothing in the panel pulses or flashes"
	)
