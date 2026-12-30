# gdlint: disable=max-public-methods
extends GutTest
## Touch and controller input through the real viewport (GUI routing, the
## Settings device tracker and _unhandled_input), on the full game scene.

const MAIN := preload("res://game/main.tscn")
const TEST_RUN := "user://test_run_touch.save"
const TEST_SAVE := "user://test_quest_touch.save"
const TEST_SETTINGS := "user://test_settings_touch.cfg"

var game: Node2D
var board: StackBoard
var battle: Battle
var _real_settings_path: String


## GUT's own results panel sits over the game and would take the taps.
func before_all() -> void:
	_set_gut_layer_visible(false)


func after_all() -> void:
	_set_gut_layer_visible(true)


func _set_gut_layer_visible(on: bool) -> void:
	var layer := get_tree().root.get_node_or_null("GutRunner/GutLayer") as CanvasLayer
	if layer != null:
		layer.visible = on


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = TEST_SETTINGS
	Settings.reset_to_defaults()
	Settings.last_device = Settings.Device.KEYBOARD
	game = MAIN.instantiate()
	game.save_path = TEST_SAVE
	game.run_path = TEST_RUN
	game.profile_path = "user://test_profile_touch.save"
	add_child_autofree(game)
	board = game.board
	battle = game.battle
	board.set_process(false)
	battle.set_process(false)
	await wait_process_frames(1)  # Let containers lay out, as a real frame would.
	game._lock = 0.0


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	board.reset(1)
	Settings.last_device = Settings.Device.KEYBOARD
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [TEST_SAVE, TEST_RUN, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## A tap as a touch screen delivers it to Controls: an emulated left click.
func tap(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		get_tree().root.push_input(ev, true)


func tap_control(c: Control) -> void:
	assert_true(c.is_visible_in_tree(), "%s is on screen" % c.name)
	await wait_process_frames(1)  # Layout after the last screen change.
	tap(c.get_global_rect().get_center())


func touch(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.position = pos
	ev.pressed = pressed
	get_tree().root.push_input(ev, true)


func drag(pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.position = pos
	get_tree().root.push_input(ev, true)


func pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		get_tree().root.push_input(ev, true)


func board_point(x: int, y: int) -> Vector2:
	var local := Vector2((x + 0.5) * StackBoard.CELL, (y + 0.5) * StackBoard.CELL)
	return board.global_position + local - Vector2(0, board.rise_offset)


func clear_stage() -> void:
	for i in 4000:
		if battle.phase == Battle.Phase.FIGHT or battle.phase == Battle.Phase.WALK:
			battle._hit_enemy(99999, Color.WHITE)
		battle.step(1.0 / 60.0)
		if game.screen != game.Screen.PLAY:
			return


# --- Touch ---------------------------------------------------------------------


func test_tapping_new_run_starts_a_stage() -> void:
	await tap_control(game.get_node("HUD/Menu/Start"))
	assert_eq(game.screen, game.Screen.CLASS_SELECT)
	await tap_card(Classes.KNIGHT)
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "now the right board's hero")
	await tap_card(Classes.HEALER)
	assert_eq(game.screen, game.Screen.PLAY)
	assert_eq(Settings.last_device, Settings.Device.TOUCH)


## Taps `role`'s card on class select, past its open lock.
func tap_card(role: StringName) -> void:
	game.class_select._lock = 0.0
	await tap_control(game.class_select._cards[Classes.ROSTER.find(role)]["root"])


func test_tapping_a_locked_card_only_shows_how_to_unlock_it() -> void:
	await tap_control(game.get_node("HUD/Menu/Start"))
	await tap_card(Classes.ROGUE)
	assert_eq(game.screen, game.Screen.CLASS_SELECT)
	assert_eq(game.class_select.focused(), Classes.ROGUE)
	assert_string_contains(game.class_select.get_node("Detail").text, "Beat the mid-boss")
	await tap_control(game.class_select.get_node("BackButton"))
	assert_eq(game.screen, game.Screen.MENU, "the on-screen Back button")


func test_class_cards_and_back_are_big_enough_to_tap() -> void:
	await tap_control(game.get_node("HUD/Menu/Start"))
	for card: Dictionary in game.class_select._cards:
		var r: Rect2 = (card["root"] as Control).get_global_rect()
		assert_gte(minf(r.size.x, r.size.y), 44.0)
	var back: Rect2 = game.class_select.get_node("BackButton").get_global_rect()
	assert_gte(minf(back.size.x, back.size.y), 44.0)


func test_tapping_new_run_over_a_save_asks_first() -> void:
	game.start_run()
	game.show_menu()
	var start: Button = game.get_node("HUD/Menu/Start")
	await tap_control(start)
	assert_eq(game.screen, game.Screen.MENU)
	assert_string_contains(start.text, "Tap again")
	await tap_control(start)
	await tap_card(Classes.KNIGHT)
	await tap_card(Classes.HEALER)
	assert_eq(game.screen, game.Screen.PLAY)


func test_tapping_options_opens_them_and_rows_respond() -> void:
	await tap_control(game.get_node("HUD/Menu/Options"))
	assert_eq(game.screen, game.Screen.OPTIONS)
	var rows: VBoxContainer = game.options_menu.get_node("Rows")
	await tap_control(rows.get_child(0))
	assert_true(Settings.reduce_flashing, "the first row toggles")
	var music: Control = rows.get_child(4)
	var before := Settings.music_volume
	tap(music.get_global_rect().position + Vector2(10, music.size.y / 2))
	assert_lt(Settings.music_volume, before, "left half lowers the volume")
	var back: Control = rows.get_child(rows.get_child_count() - 1)
	await tap_control(back)
	assert_eq(game.screen, game.Screen.MENU)


func test_touch_hides_key_rebinding_rows() -> void:
	game.open_options()
	tap(Vector2(5, 5))
	var rows: VBoxContainer = game.options_menu.get_node("Rows")
	var bind_rows := 0
	for i in rows.get_child_count():
		if game.options_menu.rows[i]["kind"] == "bind":
			bind_rows += 1
			assert_false(rows.get_child(i).visible)
	assert_gt(bind_rows, 0)


func test_touching_the_board_aims_and_dragging_swaps() -> void:
	game.start_run()
	BoardBuilder.setup(board, ["0123.."])
	board.active = true
	touch(board_point(0, 11), true)
	assert_eq(board.cursor, Vector2i(0, 11), "no HUD control swallowed the touch")
	drag(board_point(1, 11))
	assert_eq(board.grid[11][1].color, 0, "the tile moved right")
	touch(board_point(1, 11), false)


func test_tapping_the_stage_clear_banner_continues() -> void:
	game.start_run()
	clear_stage()
	game._lock = 0.0
	await tap_control(game.get_node("HUD/Banner"))
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 2])


func test_tapping_skills_selects_then_learns_and_continue_continues() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	game._lock = 0.0
	await tap_control(game.get_node("HUD/Banner"))
	assert_eq(game.screen, game.Screen.SKILLS)
	var tree: SkillTree = game.skill_tree
	tree._lock = 0.0
	var shield: Control = tree._cells[1][0]["name"].get_parent().get_parent()
	await tap_control(shield)
	assert_eq(tree.selected(), &"shield_wall", "first tap selects")
	assert_false(game.hero.has_skill(&"shield_wall"))
	await tap_control(shield)
	assert_true(game.hero.has_skill(&"shield_wall"), "second tap learns")
	await tap_control(tree.get_node("Continue"))
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 2])


func test_touch_prompts_and_buttons() -> void:
	game.start_run()
	tap(Vector2(5, 5))
	game._process(0.0)
	assert_true(game.raise_button.visible, "Raise shows on touch")
	assert_true(game.menu_button.visible)
	assert_string_contains(game.dual_help, "Drag tiles")
	clear_stage()
	var banner: String = game.get_node("HUD/Banner").text
	assert_string_contains(banner, "Tap  continue")
	assert_false(banner.contains("Esc"), "no keyboard keys on touch")
	game._process(0.0)
	assert_false(game.raise_button.visible, "Raise is for play only")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SHIFT
	key.pressed = true
	get_tree().root.push_input(key)
	game._process(0.0)
	assert_false(game.menu_button.visible, "a key press hides the touch buttons")
	assert_string_contains(game.get_node("HUD/Banner").text, "Esc  menu")


func test_touch_targets_are_at_least_44_px() -> void:
	var size: Vector2 = TouchButton.NORMAL.get_size() * TouchButton.SCALE
	assert_gte(minf(size.x, size.y), 44.0, "Raise and Menu")
	for path in ["HUD/Menu/Start", "HUD/Menu/Options"]:
		assert_gte(game.get_node(path).size.y, 44.0, path)
	var tree: SkillTree = game.skill_tree
	tree.open(Hero.new())
	var cell: Control = tree._cells[0][0]["name"].get_parent().get_parent()
	assert_gte(cell.size.y, 44.0, "skill cells")


# --- Controller ----------------------------------------------------------------


func test_pad_a_on_the_menu_starts_and_b_returns() -> void:
	pad(JOY_BUTTON_A)
	assert_eq(game.screen, game.Screen.CLASS_SELECT)
	pad(JOY_BUTTON_B)
	assert_eq(game.screen, game.Screen.MENU, "B backs out of class select")
	pad(JOY_BUTTON_A)
	game.class_select._lock = 0.0
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(game.class_select.focused(), Classes.MAGE, "the D-pad moves between cards")
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_A)  # The Knight on the left board,
	pad(JOY_BUTTON_DPAD_RIGHT)  # past the locked Mage,
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_A)  # the Healer on the right.
	assert_eq(game.screen, game.Screen.PLAY)
	assert_eq(Settings.last_device, Settings.Device.PAD)
	pad(JOY_BUTTON_B)
	assert_eq(game.screen, game.Screen.PAUSED, "B pauses; it never leaves the stage")
	pad(JOY_BUTTON_START)
	assert_eq(game.screen, game.Screen.PLAY, "Start resumes")
	pad(JOY_BUTTON_START)
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_A)
	assert_eq(game.screen, game.Screen.MENU, "Quit, confirmed")


# Ideas (Dec 27): on touch, Menu opens the pause menu, whose rows are tapped.
func test_touch_menu_button_pauses_and_quit_takes_two_taps() -> void:
	await tap_control(game.get_node("HUD/Menu/Start"))
	await tap_card(Classes.KNIGHT)
	await tap_card(Classes.HEALER)
	await wait_process_frames(1)
	assert_true(game.menu_button.visible)
	Input.action_press(&"back")
	var ev := InputEventAction.new()
	ev.action = &"back"
	ev.pressed = true
	get_tree().root.push_input(ev, true)  # What the Menu button sends.
	Input.action_release(&"back")
	assert_eq(game.screen, game.Screen.PAUSED)
	await wait_process_frames(1)
	assert_false(game.menu_button.visible, "no Menu button over the pause menu")
	assert_string_contains(game.pause_menu._note.text, "Tap a row")
	var quit: Button = game.pause_menu._buttons[2]
	for b: Button in game.pause_menu._buttons:
		assert_gte(b.size.y, 44.0, "%s is a 44 px target" % b.text)
	await tap_control(quit)
	assert_eq(game.screen, game.Screen.PAUSED, "the first tap only asks")
	assert_string_contains(game.pause_menu._note.text, "Tap Quit again to confirm")
	await tap_control(quit)
	assert_eq(game.screen, game.Screen.MENU)


func test_tapping_resume_on_the_pause_menu_plays_on() -> void:
	game.start_run()
	game.pause()
	await tap_control(game.pause_menu._buttons[0])
	assert_eq(game.screen, game.Screen.PLAY)


func test_pad_drives_the_board() -> void:
	game.start_run()
	var c: Vector2i = board.cursor
	pad(JOY_BUTTON_DPAD_LEFT)
	assert_eq(board.cursor, c + Vector2i.LEFT)
	watch_signals(board)
	BoardBuilder.setup(board, ["01...."])
	board.active = true
	board.cursor = Vector2i(0, 11)
	pad(JOY_BUTTON_A)
	assert_signal_emitted(board, "swapped")


func test_pad_works_the_skill_tree_and_banners() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	game._lock = 0.0
	pad(JOY_BUTTON_A)
	assert_eq(game.screen, game.Screen.SKILLS)
	game.skill_tree._lock = 0.0
	pad(JOY_BUTTON_A)
	assert_true(game.hero.has_skill(&"taunt"))
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 2])
	game._end_stage(game.Screen.FAILED, game._failed_text("test"))
	game._lock = 0.0
	assert_string_contains(game.get_node("HUD/Banner").text, "Y  retry stage")
	pad(JOY_BUTTON_Y)
	assert_eq(game.screen, game.Screen.PLAY, "Y retries")


func test_pad_rebinding_in_options() -> void:
	game.open_options()
	var menu: OptionsMenu = game.options_menu
	menu.index = menu.rows.find_custom(func(r: Dictionary) -> bool: return r.get("key") == &"swap")
	menu._activate()
	assert_true(menu.waiting_for_key)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_false(menu.waiting_for_key)
	assert_eq(Settings.pad_buttons_of(&"swap")[0], JOY_BUTTON_RIGHT_SHOULDER)
	menu._activate()
	pad(JOY_BUTTON_B)
	assert_false(menu.waiting_for_key, "B cancels")
	assert_eq(Settings.pad_buttons_of(&"swap")[0], JOY_BUTTON_RIGHT_SHOULDER, "unchanged")


# --- Real touch screens and multi-touch ------------------------------------------


## A finger on a real touch screen: Godot sends the emulated click to the
## Controls first, then the ScreenTouch, for the press and for the lift.
func finger_tap(pos: Vector2, index: int = 0) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = pos
		click.global_position = pos
		get_tree().root.push_input(click, true)
		var ev := InputEventScreenTouch.new()
		ev.index = index
		ev.position = pos
		ev.pressed = pressed
		get_tree().root.push_input(ev, true)


# In portrait the banner lies over the boards (in landscape it sits between).
func test_a_finger_on_the_retry_banner_does_not_aim_the_board() -> void:
	game.force_portrait = true
	game.start_run()
	game._end_stage(game.Screen.FAILED, "FAILED")
	game._lock = 0.0
	board.cursor = Vector2i(2, 8)
	await wait_process_frames(1)
	var rect: Rect2 = game.get_node("HUD/Banner").get_global_rect()
	var spot := Vector2(rect.position.x + 20, rect.get_center().y)
	assert_ne(board.cell_at(board.to_local(spot)), StackBoard.NO_CELL, "banner is over the well")
	finger_tap(spot)
	assert_eq(game.screen, game.Screen.PLAY, "the tap retried")
	assert_eq(board.cursor, Vector2i(2, 8), "and did not also aim the fresh board")
	game.force_portrait = false


func test_holding_raise_with_a_second_finger_keeps_the_drag() -> void:
	game.start_run()
	BoardBuilder.setup(board, ["0123.."])
	board.active = true
	var first: Object = board.grid[11][0]
	touch(board_point(0, 11), true)
	var thumb: Vector2 = game.raise_button.global_position + Vector2(40, 40)
	var ev := InputEventScreenTouch.new()
	ev.index = 1
	ev.position = thumb
	ev.pressed = true
	get_tree().root.push_input(ev, true)
	var wiggle := InputEventScreenDrag.new()
	wiggle.index = 1
	wiggle.position = thumb + Vector2(2, 1)
	get_tree().root.push_input(wiggle, true)
	assert_same(board.grid[11][0], first, "the thumb's wiggle moved nothing")
	ev = ev.duplicate()
	ev.pressed = false
	get_tree().root.push_input(ev, true)
	drag(board_point(1, 11))
	assert_same(board.grid[11][1], first, "the first finger still drags after the thumb lifts")
	touch(board_point(1, 11), false)


func test_a_drag_does_not_continue_after_a_pause() -> void:
	game.start_run()
	BoardBuilder.setup(board, ["0123.."])
	board.active = true
	board.set_process(true)
	touch(board_point(0, 11), true)
	drag(board_point(3, 11))
	game.pause()
	touch(board_point(3, 11), false)  # Lifted while paused: the board ignores it.
	game.resume()
	await wait_process_frames(30)
	var row: Array = []
	for x in StackBoard.COLS:
		var t: StackBoard.Tile = board.grid[11][x]
		row.append(t.color if t != null else -1)
	assert_eq(row, [1, 0, 2, 3, -1, -1], "no swaps after the pause")


func test_a_tap_while_options_wait_for_a_key_cancels_the_wait() -> void:
	game.open_options()
	var options: OptionsMenu = game.options_menu
	options.index = options.rows.find_custom(
		func(r: Dictionary) -> bool: return r["kind"] == "bind"
	)
	options._activate()
	assert_true(options.waiting_for_key)
	tap(Vector2(5, 5))
	assert_false(options.waiting_for_key, "touch can't press a key, so stop waiting")


func test_touch_buttons_do_not_cover_tappable_controls() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	game._lock = 0.0
	game._banner_action()
	assert_eq(game.screen, game.Screen.SKILLS)
	Settings.last_device = Settings.Device.TOUCH
	game._process(0.0)
	await wait_process_frames(1)
	for b: TouchScreenButton in [game.menu_button, game.raise_button]:
		var r := Rect2(b.global_position, b.texture_normal.get_size() * b.global_scale)
		for c in _tappable_controls(game.skill_tree):
			assert_false(r.intersects(c.get_global_rect()), "%s covers %s" % [b.name, c.name])


func _tappable_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		var full_screen := c.size.x >= 900.0  # A backdrop that blocks the game below.
		if (
			c.is_visible_in_tree()
			and c.mouse_filter == Control.MOUSE_FILTER_STOP
			and not full_screen
		):
			out.append(c)
	return out


func test_touch_help_follows_the_raise_mode() -> void:
	game.start_run()
	Settings.last_device = Settings.Device.TOUCH
	assert_string_contains(game.dual_help, "Hold Raise")
	Settings.set_option("raise_toggle", true)
	assert_false(game.dual_help.contains("Hold Raise"))
	assert_string_contains(game.dual_help, "Tap Raise")


func test_options_hint_follows_rebound_pad_directions() -> void:
	Settings.rebind_pad(&"cursor_up", JOY_BUTTON_LEFT_SHOULDER)
	Settings.last_device = Settings.Device.PAD
	game.open_options()
	var hint: String = game.options_menu._hint.text
	assert_string_contains(hint, "LB")
	assert_false(hint.begins_with("D-pad choose"), hint)
	Settings.reset_to_defaults()
	Settings.rebind_pad(&"cursor_left", JOY_BUTTON_LEFT_SHOULDER)
	game.options_menu._on_device_changed()
	hint = game.options_menu._hint.text
	assert_string_contains(hint, "LB", "left/right change values, so they are named too")


# The help under the party panel names four pad buttons; long names, and the
# touch lines, must still fit its column (HudView._draw_dual_column: 320 px at 14 px).
func test_help_lines_fit_with_rebound_pad_buttons() -> void:
	game.start_run()
	Settings.last_device = Settings.Device.PAD
	var actions: Array[StringName] = [&"switch_board", &"back", &"swap", &"raise"]
	for buttons: Array in [
		[JOY_BUTTON_BACK, JOY_BUTTON_GUIDE, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK],
		[JOY_BUTTON_MISC1, JOY_BUTTON_PADDLE1, JOY_BUTTON_PADDLE2, JOY_BUTTON_TOUCHPAD],
	]:
		for i in 4:
			Settings.rebind_pad(actions[i], buttons[i] as JoyButton)
		await wait_process_frames(1)
		_assert_help_fits()
	Settings.last_device = Settings.Device.TOUCH
	for toggle in [false, true]:
		Settings.set_option("raise_toggle", toggle)
		_assert_help_fits()


func _assert_help_fits() -> void:
	var font := ThemeDB.fallback_font
	for line in game.dual_help.split("\n"):
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		assert_lte(w, 320.0, "'%s' fits its column" % line)


# The banner's lock swallows mashed input at a stage's end; a press made
# during it must not count when the finger lifts after it.
func test_a_banner_press_during_the_lock_does_nothing_on_release() -> void:
	game.start_run()
	game._end_stage(game.Screen.FAILED, "FAILED")
	await wait_process_frames(1)
	var spot: Vector2 = game.get_node("HUD/Banner").get_global_rect().get_center()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = spot
	ev.global_position = spot
	ev.pressed = true
	get_tree().root.push_input(ev, true)
	game._lock = 0.0
	ev = ev.duplicate()
	ev.pressed = false
	get_tree().root.push_input(ev, true)
	assert_eq(game.screen, game.Screen.FAILED, "the locked press was ignored")
	tap(spot)
	assert_eq(game.screen, game.Screen.PLAY, "a fresh tap still works")


# Review 1b F1: the touch buttons covered the combat panel's feed.
func test_touch_buttons_cover_no_panel_the_board_or_the_fighters() -> void:
	game.start_run()
	var art: Vector2 = TouchButton.NORMAL.get_size() * TouchButton.SCALE
	var keep_clear: Dictionary = {
		"combat panel": game.combat_panel.get_global_rect(),
		"well": Rect2(board.global_position, Vector2(StackBoard.COLS, StackBoard.ROWS) * 40.0),
		"hero": Rect2(game.battle.position + Vector2(Battle.HERO_X - 60, 20), Vector2(120, 160)),
		"foe": Rect2(game.battle.position + Vector2(Battle.ENEMY_X - 60, 20), Vector2(200, 160)),
	}
	for path in ["Cards/Run", "Cards/Legend", "Cards/Help"]:
		keep_clear[path] = (game.get_node(path) as Control).get_global_rect()
	for button: TouchScreenButton in [game.raise_button, game.menu_button]:
		var r := Rect2(button.position, art)
		assert_true(Rect2(0, 0, 960, 720).encloses(r), "%s on screen" % button.action)
		for what: String in keep_clear:
			assert_false(
				r.intersects(keep_clear[what]), "%s clear of the %s" % [button.action, what]
			)
