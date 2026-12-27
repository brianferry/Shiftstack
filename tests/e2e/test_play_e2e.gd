# gdlint: disable=max-public-methods
extends GutTest
## End-to-end: the real main scene running frame by frame, driven only through
## Godot's input pipeline (Input.parse_input_event), like a player would.
## Time is sped up so the slow parts (rising stack, orb flights) finish quickly.

const MAIN := preload("res://game/main.tscn")
const TEST_RUN := "user://test_run_e2e.save"
const TEST_SAVE := "user://test_quest_e2e.save"
const TEST_SETTINGS := "user://test_settings_e2e.cfg"
const TIME_SCALE: float = 4.0

var game: Node2D
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = TEST_SETTINGS
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = TEST_SAVE
	game.run_path = TEST_RUN
	game.dual_run_path = "user://test_run_dual_e2e.save"
	game.profile_path = "user://test_profile_e2e.save"
	add_child_autofree(game)
	Engine.time_scale = TIME_SCALE
	await wait_process_frames(2)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	Engine.time_scale = 1.0
	_release_all()
	game.board.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [TEST_SAVE, TEST_RUN, TEST_SETTINGS, game.dual_run_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# --- Input helpers ----------------------------------------------------------


func tap(action: StringName) -> void:
	_send_action(action, true)
	await wait_process_frames(1)
	_send_action(action, false)
	await wait_process_frames(1)


func hold(action: StringName) -> void:
	_send_action(action, true)


func release(action: StringName) -> void:
	_send_action(action, false)


func tap_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		ev.keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_process_frames(1)


func _send_action(action: StringName, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


## On class select (where Normal Mode leads): waits out its open lock, then
## picks the focused class (the Knight) with Swap.
func pick_hero() -> void:
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "Normal Mode opens class select")
	await wait_until(func() -> bool: return game.class_select._lock <= 0.0, 2.0)
	await tap(&"swap")


func _release_all() -> void:
	for action in [
		&"raise", &"swap", &"cursor_up", &"cursor_down", &"cursor_left", &"cursor_right"
	]:
		if Input.is_action_pressed(action):
			release(action)


# --- Scenarios --------------------------------------------------------------


func test_start_match_and_feed_the_hero() -> void:
	await tap(&"swap")
	await pick_hero()
	assert_eq(game.screen, game.Screen.PLAY, "Space on Start begins the run")
	# A known position: swapping (2,11) with (3,11) lines up three swords.
	BoardBuilder.setup(game.board, ["001023"])
	game.board.cursor = Vector2i(2, 8)
	watch_signals(game.battle)
	for i in 3:
		await tap(&"cursor_down")
	assert_eq(game.board.cursor, Vector2i(2, 11), "cursor moved by key presses")
	await tap(&"swap")
	await wait_until(func() -> bool: return game.score > 0, 2.0, "match scores")
	assert_eq(game.score, 30)
	await wait_until(
		func() -> bool: return get_signal_emit_count(game.battle, "orb_landed") >= 3,
		5.0,
		"orbs reach the hero"
	)
	assert_signal_emit_count(game.battle, "orb_landed", 3)


func test_hold_raise_until_failure_then_retry_and_quit_to_menu() -> void:
	await tap(&"swap")
	await pick_hero()
	hold(&"raise")
	await wait_until(
		func() -> bool: return game.screen == game.Screen.FAILED, 15.0, "stack tops out"
	)
	release(&"raise")
	assert_eq(game.screen, game.Screen.FAILED)
	assert_true(game.get_node("HUD/Banner").visible)
	await wait_seconds(game.INPUT_LOCK * TIME_SCALE * 0.4)
	await wait_until(func() -> bool: return game._lock <= 0.0, 2.0)
	await tap(&"restart")
	assert_eq(game.screen, game.Screen.PLAY, "R retries")
	await tap(&"back")
	assert_eq(game.screen, game.Screen.PAUSED, "Esc pauses")
	await tap(&"cursor_up")
	await tap(&"swap")
	assert_eq(game.screen, game.Screen.PAUSED, "Quit asks first")
	await tap(&"swap")
	assert_eq(game.screen, game.Screen.MENU, "then returns to the menu")


func test_options_toggle_reduce_flashing_persists_and_applies() -> void:
	for i in game.menu_items().find(&"options"):  # Down to Options.
		await tap(&"cursor_down")
	await tap(&"swap")
	assert_eq(game.screen, game.Screen.OPTIONS)
	await tap(&"swap")  # First row: Reduce flashing.
	assert_true(Settings.reduce_flashing)
	await tap(&"back")
	assert_eq(game.screen, game.Screen.MENU)
	assert_true(game.board.reduce_flashing, "pushed down to the board")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_SETTINGS), OK, "saved")
	assert_true(cfg.get_value("options", "reduce_flashing", false))


func test_remap_swap_then_use_the_new_key() -> void:
	for i in game.menu_items().find(&"options"):  # Down to Options.
		await tap(&"cursor_down")
	await tap(&"swap")
	var menu: OptionsMenu = game.options_menu
	var row := -1
	for i in menu.rows.size():
		if menu.rows[i].get("key") == &"swap":
			row = i
	for i in row:
		await tap(&"cursor_down")
	assert_eq(menu.index, row)
	await tap(&"swap")
	assert_true(menu.waiting_for_key)
	await tap_key(KEY_F)
	assert_false(menu.waiting_for_key)
	assert_string_starts_with(Settings.key_names(&"swap"), "F")
	await tap(&"back")
	assert_eq(game.screen, game.Screen.MENU)
	game.menu_index = 0
	game._update_menu()
	await tap_key(KEY_F)
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "F now selects")
	await wait_until(func() -> bool: return game.class_select._lock <= 0.0, 2.0)
	await tap_key(KEY_F)
	assert_eq(game.screen, game.Screen.PLAY, "and picks the hero")


func test_options_rebind_moves_a_taken_key() -> void:
	for i in game.menu_items().find(&"options"):  # Down to Options.
		await tap(&"cursor_down")
	await tap(&"swap")
	var menu: OptionsMenu = game.options_menu
	var row := -1
	for i in menu.rows.size():
		if menu.rows[i].get("key") == &"swap":
			row = i
	for i in row:
		await tap(&"cursor_down")
	await tap(&"swap")
	await tap_key(KEY_X)  # Was Raise's key.
	assert_eq(Settings.key_names(&"swap"), "X / Z / Enter")
	assert_eq(Settings.key_names(&"raise"), "Shift")
	assert_string_contains(menu.get_node("Hint").text, "moved from Raise stack")


func test_skill_point_after_a_stage_learned_with_keys() -> void:
	await tap(&"swap")
	await pick_hero()
	assert_eq(game.screen, game.Screen.PLAY)
	game.hero.skill_points = 1
	var battle: Battle = game.battle
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	await wait_until(func() -> bool: return battle.phase == Battle.Phase.FIGHT, 5.0)
	battle._hit_enemy(999999, Color.WHITE)
	await wait_until(func() -> bool: return game.screen == game.Screen.STAGE_CLEAR, 5.0)
	await wait_until(func() -> bool: return game._lock <= 0.0, 3.0)
	await tap(&"swap")
	assert_eq(game.screen, game.Screen.SKILLS)
	var tree: SkillTree = game.skill_tree
	assert_eq(tree.selected(), &"fury", "opens on the first skill that can be learned")
	await tap(&"cursor_right")
	assert_eq(tree.selected(), &"shield_up")
	await wait_until(func() -> bool: return tree._lock <= 0.0, 2.0)
	await tap(&"swap")
	assert_true(game.hero.has_skill(&"shield_up"))
	assert_eq(game.hero.skill_points, 0)
	await tap(&"cursor_up")
	assert_eq(tree.selected(), &"", "up from the top row wraps to Continue")
	await tap(&"swap")
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 2])


func _pad_event(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	await wait_process_frames(1)


# A controller alone: A starts a run, a held stick moves the cursor once and
# then repeats, and letting go stops it (PadRepeat, running in real frames).
func test_controller_alone_starts_and_moves_with_stick_repeat() -> void:
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	await _pad_event(a)
	a = a.duplicate()
	a.pressed = false
	await _pad_event(a)
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "A opens class select")
	await wait_until(func() -> bool: return game.class_select._lock <= 0.0, 2.0)
	for pressed in [true, false]:
		a = a.duplicate()
		a.pressed = pressed
		await _pad_event(a)
	await wait_until(func() -> bool: return game.screen == game.Screen.PLAY, 2.0)
	assert_eq(Settings.last_device, Settings.Device.PAD)
	var board: StackBoard = game.board
	board.cursor = Vector2i(2, StackBoard.ROWS - 2)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = -1.0
	await _pad_event(stick)
	assert_eq(board.cursor.y, StackBoard.ROWS - 3, "one step at once")
	await wait_process_frames(20)
	assert_lte(board.cursor.y, StackBoard.ROWS - 6, "then it repeats while held")
	stick = stick.duplicate()
	stick.axis_value = 0.0
	await _pad_event(stick)
	var y := board.cursor.y
	await wait_process_frames(10)
	assert_eq(board.cursor.y, y, "and stops when let go")


func test_menu_fits_above_the_battle_strip_with_continue_shown() -> void:
	game.start_run()
	game.show_menu()
	await wait_process_frames(2)
	var credits: Control = game.get_node("HUD/Menu/Credits")
	assert_true(game.get_node("HUD/Menu/Continue").visible)
	assert_lt(credits.get_global_rect().end.y, game.battle.position.y, "credits clear the strip")


# Review F1: with both a Normal and a Dual save, the fifth row pushed the hint
# and credits onto the strip's sky, under 4.5:1 contrast.
func test_menu_fits_above_the_battle_strip_with_both_saves() -> void:
	game.start_run(Classes.KNIGHT, Classes.MAGE)
	game.show_menu()
	game.start_run()
	game.show_menu()
	await wait_process_frames(2)
	assert_eq(game.menu_items().size(), 5, "both Continue rows")
	var credits: Control = game.get_node("HUD/Menu/Credits")
	assert_lt(credits.get_global_rect().end.y, game.battle.position.y, "credits clear the strip")
	var hint: Label = game.get_node("HUD/Menu/MenuHint")
	assert_string_contains(hint.text, "select", "the controls line stays")
