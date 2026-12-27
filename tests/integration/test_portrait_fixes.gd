# gdlint: disable=max-public-methods
extends GutTest
## Regression tests for the phase 2 review: the pick follows its tile, a
## blocked drag is not a tap, the pause menu follows a turned phone, and the
## portrait text clears the board and fits its panel.

const MAIN := preload("res://game/main.tscn")
const B := preload("res://tests/helpers/board_builder.gd")

var board: StackBoard
var swaps: int = 0


func center(b: StackBoard, x: int, y: int) -> Vector2:
	return Vector2((x + 0.5) * StackBoard.CELL, (y + 0.5) * StackBoard.CELL - b.rise_offset)


func make_board() -> StackBoard:
	var b := StackBoard.new()
	add_child_autofree(b)
	b.set_process(false)
	b.active = true
	swaps = 0
	b.swapped.connect(func() -> void: swaps += 1)
	return b


func make_game() -> Node2D:
	Settings.last_device = Settings.Device.KEYBOARD
	var g: Node2D = MAIN.instantiate()
	g.save_path = "user://test_review_q.save"
	g.run_path = "user://test_review_run.save"
	g.dual_run_path = "user://test_review_dual.save"
	g.profile_path = "user://test_review_profile.save"
	add_child_autofree(g)
	g.board.set_process(false)
	g.battle.set_process(false)
	return g


# F: a stale pick (a cell, not a tile) moves a tile the player never picked.
func test_pick_follows_the_cell_not_the_tile() -> void:
	board = make_board()
	B.setup(board, ["3.....", "2.....", "000..."])
	var a: StackBoard.Tile = board.grid[10][0]
	board.touch_down(center(board, 0, 10))
	board.touch_up()
	assert_eq(board.picked(), Vector2i(0, 10), "picked tile A (kind 2)")
	B.run(board, 120)  # row 11 clears; A falls to row 11, C (kind 3) to row 10
	assert_eq(board.grid[11][0], a, "A fell a row")
	gut.p("picked after fall: %s; tile there: kind %d" % [board.picked(), board.grid[10][0].color])
	assert_ne(board.picked(), Vector2i(0, 10), "the pick should not stay on a cell A left")
	board.touch_down(center(board, 1, 10))
	board.touch_up()
	gut.p("swaps: %d; A still at (0,11): %s" % [swaps, board.grid[11][0] == a])
	assert_eq(swaps, 0, "tapping beside the old cell must not move tile C, which was never picked")


# F: a drag that is blocked (no swap) becomes a tap on lift and swaps the
# other way with the pick.
func test_blocked_drag_right_swaps_left_with_the_pick() -> void:
	board = make_board()
	B.setup(board, ["......", "0123.."])
	var hang := StackBoard.Tile.new(4)
	hang.state = StackBoard.State.HANG
	hang.timer = 10.0
	board.grid[10][4] = hang  # about to fall into (4,11): (3,11)->(4,11) is blocked
	board.touch_down(center(board, 2, 11))
	board.touch_up()
	assert_eq(board.picked(), Vector2i(2, 11))
	board.touch_down(center(board, 3, 11))
	var n := board.touch_drag(center(board, 5, 11))  # drag tile 3 two columns right
	assert_eq(n, 0, "blocked: no swap yet")
	board.touch_up()
	var row: Array = []
	for x in StackBoard.COLS:
		var t: StackBoard.Tile = board.grid[11][x]
		row.append(t.color if t != null else -1)
	gut.p("row 11 after a rightward drag of tile 3: %s, swaps %d" % [row, swaps])
	assert_eq(swaps, 0, "a drag to the right must never move the tile left")


# F: pause, then turn the phone: the pause menu stays where landscape put it.
func test_pause_menu_after_turning_to_portrait() -> void:
	var g := make_game()
	g.force_portrait = false
	g.start_run()
	g.pause()
	await wait_process_frames(1)
	g.force_portrait = true
	await wait_process_frames(2)
	var r: Rect2 = g.pause_menu.get_global_rect()
	gut.p("pause menu in portrait after turning: %s" % r)
	assert_true(Rect2(Vector2.ZERO, Vector2(720, 1280)).encloses(r), "pause menu on screen")
	assert_almost_eq(r.get_center().x, 360.0, 2.0, "centred")


func test_pause_menu_after_turning_to_landscape() -> void:
	var g := make_game()
	g.force_portrait = true
	g.start_run()
	g.pause()
	await wait_process_frames(1)
	g.force_portrait = false
	await wait_process_frames(2)
	var r: Rect2 = g.pause_menu.get_global_rect()
	gut.p("pause menu in landscape after turning: %s" % r)
	assert_almost_eq(r.get_center().x, 480.0, 2.0, "centred")
	assert_true(r.end.y <= Layout.strip_rect(false).position.y, "clear of the strip")


# F: the board's below-well clip rect overdraws the first help line.
func test_portrait_help_line_not_overdrawn_by_board_clip() -> void:
	var g := make_game()
	g.force_portrait = true
	g.start_run()
	var b: StackBoard = g.board
	var clip_bottom := (
		b.to_global(Vector2(0, StackBoard.ROWS * StackBoard.CELL + 3 + StackBoard.CELL)).y
	)
	var clip_right := b.to_global(Vector2(StackBoard.COLS * StackBoard.CELL + 8, 0)).x
	var font := ThemeDB.fallback_font
	var top := HudView.HELP_Y - font.get_ascent(15)
	var help: String = g.get_node("HUD/Side/Help").text.split("\n")[0]
	var tw := font.get_string_size(help, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var left := HudView.HELP_SPAN.x + (HudView.HELP_SPAN.y - tw) / 2.0
	gut.p(
		(
			"clip bottom %.1f right %.1f; help '%s' top %.1f x %.1f..%.1f"
			% [clip_bottom, clip_right, help, top, left, left + tw]
		)
	)
	assert_true(
		clip_bottom <= top or left >= clip_right, "the board's clip leaves the help line alone"
	)


func test_portrait_combat_panel_header_fits() -> void:
	var font := ThemeDB.fallback_font
	var w: float = Layout.COMBAT_PANEL[true].size.x
	var pad := CombatPanel.PAD
	for role in Classes.ROSTER:
		var h := Hero.create(role)
		h.lv = 99
		h.skill_points = 1
		var who := Classes.display_name(role).to_upper()
		var lv_end := pad + font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 12
		lv_end += font.get_string_size("LV 99", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var room := w - pad - lv_end - CombatPanel.NOTE_GAP
		var note := CombatPanel.header_note(h, false, room)
		var note_w := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		assert_true(note_w <= room, "%s: '%s' fits %d px" % [who, note, room])
		assert_string_contains(note, "oint", "it still says a point is waiting")
	var wide := CombatPanel.header_note(Hero.create(), true, 200.0)
	assert_eq(wide, "Easy mode", "the long form where it fits")


# The browser asks before leaving only while a stage can be lost.
func test_the_leave_guard_is_on_only_while_a_stage_runs() -> void:
	var g := make_game()
	assert_false(g.leave_guarded, "the menu")
	g.start_run()
	assert_true(g.leave_guarded, "playing")
	g.pause()
	assert_true(g.leave_guarded, "paused")
	g.resume()
	g.battle.hero_defeated.emit()
	assert_false(g.leave_guarded, "the stage failed: the save holds its start")
	g.retry_stage()
	assert_true(g.leave_guarded, "playing again")
	g.show_menu()
	assert_false(g.leave_guarded, "back at the menu")
