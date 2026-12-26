# gdlint: disable=max-public-methods
extends GutTest
## Controller and touch input: which device is in use, prompts that name it,
## pad bindings, held-direction repeat, and the board's drag-to-swap rules.

const B := preload("res://tests/helpers/board_builder.gd")
const TEST_PATH := "user://test_settings_devices.cfg"
const DT := 1.0 / 60.0

var board: StackBoard
var swaps: int = 0
var _real_path: String


func before_each() -> void:
	_real_path = Settings.save_path
	Settings.save_path = TEST_PATH
	Settings.reset_to_defaults()
	Settings.last_device = Settings.Device.KEYBOARD
	board = StackBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	swaps = 0
	board.swapped.connect(func() -> void: swaps += 1)


func after_each() -> void:
	board.reset(1)
	Settings.last_device = Settings.Device.KEYBOARD
	Settings.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Settings.save_path = _real_path


func pad_button(button: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	return ev


func center(x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) * StackBoard.CELL, (y + 0.5) * StackBoard.CELL - board.rise_offset)


func colors(y: int) -> Array:
	var out := []
	for x in StackBoard.COLS:
		var t: StackBoard.Tile = board.grid[y][x]
		out.append(t.color if t != null else -1)
	return out


func run_frames(n: int) -> void:
	for i in n:
		board._process(DT)


# --- Which device -------------------------------------------------------------


func test_device_is_read_from_the_event() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.9
	var drift := InputEventJoypadMotion.new()
	drift.axis_value = 0.2
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	var click := InputEventMouseButton.new()
	click.pressed = true
	assert_eq(Settings.device_of(key), Settings.Device.KEYBOARD)
	assert_eq(Settings.device_of(pad_button(JOY_BUTTON_A)), Settings.Device.PAD)
	assert_eq(Settings.device_of(stick), Settings.Device.PAD)
	assert_eq(Settings.device_of(touch), Settings.Device.TOUCH)
	assert_eq(Settings.device_of(click), Settings.Device.TOUCH)
	assert_eq(Settings.device_of(drift), -1, "stick drift says nothing")
	assert_eq(Settings.device_of(pad_button(JOY_BUTTON_A, false)), -1, "releases say nothing")
	assert_eq(Settings.device_of(InputEventAction.new()), -1, "synthetic actions say nothing")


func test_switching_device_signals_once() -> void:
	watch_signals(Settings)
	Settings._input(pad_button(JOY_BUTTON_A))
	Settings._input(pad_button(JOY_BUTTON_X))
	assert_eq(Settings.last_device, Settings.Device.PAD)
	assert_signal_emit_count(Settings, "device_changed", 1)


func test_prompts_name_the_device_in_use() -> void:
	assert_eq([Settings.prompt(&"swap"), Settings.prompt(&"back")], ["Space", "Esc"])
	assert_eq(Settings.moves_prompt(true), "Up/Down")
	Settings.last_device = Settings.Device.PAD
	assert_eq([Settings.prompt(&"swap"), Settings.prompt(&"back")], ["A", "B"])
	assert_eq(Settings.prompt(&"raise"), "X")
	assert_eq(Settings.prompt(&"cursor_left"), "D-pad left")
	assert_eq(Settings.moves_prompt(), "D-pad")
	Settings.last_device = Settings.Device.TOUCH
	assert_eq(Settings.prompt(&"swap"), "Tap")
	assert_eq(Settings.prompt(&"raise"), "Raise button")


# --- Pad bindings -------------------------------------------------------------


func test_default_pad_buttons() -> void:
	assert_eq(Settings.pad_buttons_of(&"swap"), [JOY_BUTTON_A] as Array[JoyButton])
	assert_eq(Settings.pad_names(&"raise"), "X / RB")
	assert_eq(
		Settings.pad_buttons_of(&"back"), [JOY_BUTTON_B, JOY_BUTTON_START] as Array[JoyButton]
	)


func test_rebinding_a_pad_button_trades_with_its_holder() -> void:
	assert_true(Settings.rebind_pad(&"swap", JOY_BUTTON_Y))
	assert_eq(Settings.pad_buttons_of(&"swap")[0], JOY_BUTTON_Y)
	assert_eq(
		Settings.pad_buttons_of(&"restart"), [JOY_BUTTON_A] as Array[JoyButton], "restart got A"
	)


func test_reserved_pad_buttons_are_refused() -> void:
	assert_false(Settings.rebind_pad(&"swap", JOY_BUTTON_B))
	assert_false(Settings.rebind_pad(&"swap", JOY_BUTTON_START))
	assert_eq(Settings.pad_buttons_of(&"swap"), [JOY_BUTTON_A] as Array[JoyButton])


func test_key_and_pad_bindings_do_not_erase_each_other() -> void:
	Settings.rebind(&"swap", KEY_J)
	assert_eq(Settings.pad_buttons_of(&"swap"), [JOY_BUTTON_A] as Array[JoyButton], "key kept pad")
	Settings.rebind_pad(&"swap", JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(Settings.key_name(&"swap"), "J", "pad kept key")


func test_pad_bindings_survive_save_and_load() -> void:
	Settings.rebind_pad(&"raise", JOY_BUTTON_LEFT_SHOULDER)  # Saves.
	Settings._set_pad(&"raise", Settings._default_buttons(&"raise"))  # Forget it, unsaved.
	Settings.load_settings()
	assert_eq(Settings.pad_buttons_of(&"raise")[0], JOY_BUTTON_LEFT_SHOULDER)


func test_damaged_pad_bindings_fall_back_to_defaults() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("pad", &"swap", ["A", -3, 999, JOY_BUTTON_B])
	cfg.set_value("pad", &"raise", "junk")
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_eq(Settings.pad_buttons_of(&"swap"), [JOY_BUTTON_A] as Array[JoyButton])
	assert_eq(Settings.pad_names(&"raise"), "X / RB")


# --- Held-direction repeat ----------------------------------------------------


func test_a_held_direction_repeats_after_a_delay() -> void:
	var r := PadRepeat.new()
	autofree(r)
	assert_eq(r.step(&"cursor_left", DT), 0, "the real press already moved once")
	var fired := 0
	var t := 0.0
	while t < PadRepeat.DELAY - DT:
		fired += r.step(&"cursor_left", DT)
		t += DT
	assert_eq(fired, 0, "nothing during the delay")
	for i in 30:
		fired += r.step(&"cursor_left", DT)
	assert_almost_eq(float(fired), 30.0 * DT / PadRepeat.RATE, 1.5, "then about every RATE")
	assert_eq(r.step(&"", DT), 0)
	assert_eq(r.step(&"cursor_left", 10.0), 0, "a new hold starts over")
	assert_eq(r.step(&"cursor_left", 10.0), PadRepeat.MAX_PER_FRAME, "and a hitch is capped")


func test_stick_direction_has_hysteresis() -> void:
	assert_eq(PadRepeat.stick_direction(0.4, 0.0, &""), &"", "under STICK_ON")
	assert_eq(PadRepeat.stick_direction(0.6, 0.1, &""), &"cursor_right")
	assert_eq(PadRepeat.stick_direction(0.4, 0.0, &"cursor_right"), &"cursor_right", "held")
	assert_eq(PadRepeat.stick_direction(0.2, 0.0, &"cursor_right"), &"", "let go")
	assert_eq(PadRepeat.stick_direction(-0.1, -0.8, &""), &"cursor_up")


func test_dpad_buttons_and_stick_set_the_held_direction() -> void:
	var r := PadRepeat.new()
	add_child_autofree(r)
	r.set_process(false)
	r._input(pad_button(JOY_BUTTON_DPAD_DOWN))
	assert_eq(r.held_direction(), &"cursor_down")
	r._input(pad_button(JOY_BUTTON_DPAD_DOWN, false))
	assert_eq(r.held_direction(), &"")
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_LEFT_X
	m.axis_value = -0.9
	r._input(m)
	assert_eq(r.held_direction(), &"cursor_left")


# --- Board touch --------------------------------------------------------------


func test_cell_at_maps_points_to_cells_and_follows_the_rise() -> void:
	B.setup(board, [])
	assert_eq(board.cell_at(center(2, 5)), Vector2i(2, 5))
	assert_eq(board.cell_at(Vector2(-5, 100)), StackBoard.NO_CELL)
	assert_eq(
		board.cell_at(Vector2(100, StackBoard.ROWS * StackBoard.CELL + 5)), StackBoard.NO_CELL
	)
	board.rise_offset = 30.0
	assert_eq(board.cell_at(Vector2(100, 15)), Vector2i(2, 1), "the stack is 30 px higher")


func test_a_tap_aims_the_cursor_without_swapping() -> void:
	B.setup(board, ["012340"])
	board.active = true
	assert_true(board.touch_down(center(5, 11)))
	assert_eq(board.cursor, Vector2i(4, 11), "the cursor stays inside the well")
	board.touch_up()
	assert_eq(swaps, 0)
	assert_false(board.touch_down(Vector2(-20, 20)), "outside the well")


func test_dragging_a_tile_carries_it_across() -> void:
	B.setup(board, ["0123.."])
	board.active = true
	var tile: StackBoard.Tile = board.grid[11][0]
	board.touch_down(center(0, 11))
	assert_eq(board.touch_drag(center(0, 11) + Vector2(15, 0)), 0, "under half a cell: nothing")
	assert_eq(board.touch_drag(center(3, 11)), 1, "one swap at once")
	run_frames(60)
	assert_eq(colors(11), [1, 2, 3, 0, -1, -1])
	assert_same(board.grid[11][3], tile)
	assert_eq(swaps, 3)
	board.touch_drag(center(0, 11))
	run_frames(60)
	assert_eq(colors(11), [0, 1, 2, 3, -1, -1], "and back")


func test_a_dragged_tile_that_falls_is_still_held() -> void:
	B.setup(board, ["0.....", "1.2341"])
	board.active = true
	var tile: StackBoard.Tile = board.grid[10][0]
	board.touch_down(center(0, 10))
	board.touch_drag(center(2, 10))
	run_frames(90)
	assert_same(board.grid[11][2], tile, "fell into the gap, then kept moving")
	assert_eq(colors(11), [1, 2, 0, 3, 4, 1])


func test_letting_go_stops_the_drag() -> void:
	B.setup(board, ["0123.."])
	board.active = true
	board.touch_down(center(0, 11))
	board.touch_drag(center(3, 11))
	board.touch_up()
	run_frames(60)
	assert_eq(colors(11), [1, 0, 2, 3, -1, -1], "only the first swap happened")


func test_garbage_and_empty_cells_cannot_be_dragged() -> void:
	B.setup(board, ["0....."])
	board.active = true
	board.touch_down(center(3, 11))
	assert_eq(board.touch_drag(center(4, 11)), 0, "empty cell")
	board.receive_garbage(B.ints([6]))
	B.run(board, 400)
	var y := -1
	for row in StackBoard.ROWS:
		var t: StackBoard.Tile = board.grid[row][2]
		if t != null and t.garbage != null:
			y = row
	assert_gt(y, -1, "garbage landed")
	board.touch_down(center(2, y))
	assert_eq(board.touch_drag(center(3, y)), 0, "garbage")


# --- Review fixes ---------------------------------------------------------------


# Pad bindings loaded from a settings file must match every controller, not
# just joypad 0 (a second pad, a reconnected one, a browser's slot 1).
func test_loaded_pad_bindings_work_on_any_controller() -> void:
	Settings.rebind_pad(&"raise", JOY_BUTTON_LEFT_SHOULDER)
	Settings.load_settings()
	for action: StringName in [&"swap", &"raise", &"cursor_up"]:
		var button: JoyButton = Settings.pad_buttons_of(action)[0]
		var ev := pad_button(button)
		ev.device = 1
		assert_true(ev.is_action_pressed(action), "%s on pad 1" % action)


func test_moving_only_the_stick_switches_prompts_to_the_pad() -> void:
	var repeat := PadRepeat.new()
	add_child_autofree(repeat)
	Settings.last_device = Settings.Device.TOUCH
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.axis_value = 0.9
	get_tree().root.push_input(stick)
	assert_eq(Settings.last_device, Settings.Device.PAD)


func test_pad_prompts_follow_rebound_directions() -> void:
	Settings.last_device = Settings.Device.PAD
	assert_eq(Settings.moves_prompt(), "D-pad", "defaults read as the D-pad")
	Settings.rebind_pad(&"cursor_up", JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(Settings.prompt(&"cursor_up"), "LB")
	assert_string_contains(Settings.moves_prompt(), "LB")


# A thumb resting on Raise sends its own drags and lifts; they belong to
# another finger and must not move or drop the dragged tile.
func test_a_second_finger_leaves_the_drag_alone() -> void:
	B.setup(board, ["0123.."])
	board.active = true
	var tile: StackBoard.Tile = board.grid[11][0]
	board.touch_down(center(0, 11), 0)
	assert_eq(board.touch_drag(Vector2(540, 300), 1), 0, "finger 1 drags elsewhere")
	board.touch_up(1)
	run_frames(30)
	assert_same(board.grid[11][0], tile, "the tile stayed put")
	board.touch_drag(center(1, 11), 0)
	assert_same(board.grid[11][1], tile, "finger 0 still holds it")
	assert_false(board.touch_down(center(4, 11), 1), "a second finger can't steal it")
	assert_eq(board.cursor, Vector2i(0, 11), "nor move the cursor")


# A pause or a stage end stops the board mid-drag. The finger's lift then
# never arrives, so the tile must not keep sliding once play resumes.
func test_stopping_the_board_drops_the_drag() -> void:
	B.setup(board, ["0123.."])
	board.active = true
	board.touch_down(center(0, 11))
	board.touch_drag(center(3, 11))
	board.active = false
	board.active = true
	run_frames(60)
	assert_eq(colors(11), [1, 0, 2, 3, -1, -1], "only the swap made before the pause")


func test_every_standard_pad_button_has_a_short_name() -> void:
	for b in range(JOY_BUTTON_TOUCHPAD + 1):  # The standard SDL buttons.
		assert_true(Settings.PAD_NAMES.has(b), "button %d is named" % b)
		assert_lte(
			String(Settings.PAD_NAMES.get(b, "")).length(), 11, "button %d name is short" % b
		)
