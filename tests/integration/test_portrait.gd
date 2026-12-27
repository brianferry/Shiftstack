extends GutTest
## The portrait phone layout (Layout): what moves where, that it all fits on a
## 720×1280 screen without overlaps, that touch still hits the right cell on
## a scaled board, and that the window is left as it was found.

const MAIN := preload("res://game/main.tscn")
const SCREEN := Rect2(Vector2.ZERO, Vector2(Layout.PORTRAIT_SIZE))

var game: Node2D


func before_each() -> void:
	Settings.last_device = Settings.Device.KEYBOARD
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_portrait.save"
	game.run_path = "user://test_run_portrait.save"
	game.dual_run_path = "user://test_run_dual_portrait.save"
	game.profile_path = "user://test_profile_portrait.save"
	game.force_portrait = true
	add_child_autofree(game)
	game.board.set_process(false)
	game.battle.set_process(false)
	await wait_process_frames(1)  # Let containers lay out.


func after_each() -> void:
	Sound.stop_all()
	Settings.last_device = Settings.Device.KEYBOARD
	for p in [game.save_path, game.run_path, game.dual_run_path, game.profile_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func on_screen(r: Rect2) -> bool:
	return SCREEN.encloses(r)


func test_a_portrait_window_gets_the_portrait_layout() -> void:
	assert_true(Layout.is_portrait(Vector2(390, 844)), "a phone held upright")
	assert_false(Layout.is_portrait(Vector2(844, 390)), "held sideways")
	assert_true(game.portrait)
	assert_eq(get_tree().root.content_scale_size, Layout.PORTRAIT_SIZE)


func test_normal_mode_in_portrait_has_a_big_board_and_everything_fits() -> void:
	game.start_run()
	var b: StackBoard = game.board
	assert_eq(b.scale, Vector2.ONE * 1.7, "tiles 68 px")
	assert_eq(game.battle.width, 720.0)
	var board := Layout.board_rect(true, false, 0)
	var parts := {
		"board": board,
		"strip": Layout.strip_rect(true),
		"panel": Layout.COMBAT_PANEL[true],
		"menu button": Layout.touch_rect(true, "menu"),
		"raise button": Layout.touch_rect(true, "raise"),
	}
	for k: String in parts:
		assert_true(on_screen(parts[k]), "%s is on screen" % k)
	var names := parts.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a: Rect2 = parts[names[i]]
			assert_false(a.intersects(parts[names[j]]), "%s clear of %s" % [names[i], names[j]])
	assert_true(
		board.position.y - 30 * b.scale.y >= Layout.strip_rect(true).end.y,
		"the threat line fits between the strip and the well"
	)
	assert_false(game.get_node("HUD/Side").visible, "the side cards give way to the header")


func test_dual_mode_in_portrait_places_both_boards_under_the_party_bar() -> void:
	game.start_run(Classes.KNIGHT, Classes.MAGE)
	var left := Layout.board_rect(true, true, 0)
	var right := Layout.board_rect(true, true, 1)
	assert_eq(game.boards[1].position, right.position)
	assert_eq(game.boards[1].scale, Vector2.ONE * 1.3)
	assert_true(game.party_panel.wide)
	var bar: Rect2 = Layout.PARTY_PANEL[true]
	for r: Rect2 in [left, right, bar]:
		assert_true(on_screen(r))
	assert_false(left.intersects(right))
	assert_true(left.position.y - 30 * 1.3 >= bar.end.y, "the threat line clears the bar")
	for which in ["menu", "raise"]:
		var button := Layout.touch_rect(true, which)
		assert_false(button.intersects(left) or button.intersects(right), which)
	assert_eq(game.party_panel.size, bar.size)


func test_a_touch_on_the_scaled_board_hits_that_cell() -> void:
	game.start_run()
	var b: StackBoard = game.board
	b.set_process(true)
	var cell := Vector2i(3, 10)
	var local := Vector2((cell.x + 0.5) * StackBoard.CELL, (cell.y + 0.5) * StackBoard.CELL)
	var ev := InputEventScreenTouch.new()
	ev.position = b.to_global(local - Vector2(0, b.rise_offset))
	ev.pressed = true
	get_tree().root.push_input(ev, true)
	assert_eq(b.cursor, Vector2i(3, 10), "the cell under the finger")
	ev.pressed = false
	get_tree().root.push_input(ev, true)


## A finger down and up on cell `c` of board `b`, as a touch screen sends it.
func tap_cell(b: StackBoard, c: Vector2i) -> void:
	var local := Vector2((c.x + 0.5) * StackBoard.CELL, (c.y + 0.5) * StackBoard.CELL)
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.position = b.to_global(local - Vector2(0, b.rise_offset))
		ev.pressed = pressed
		get_tree().root.push_input(ev, true)


func test_tap_then_tap_beside_it_swaps_on_the_scaled_board() -> void:
	game.start_run()
	var b: StackBoard = game.board
	BoardBuilder.setup(b, ["0123.."])
	b.active = true
	watch_signals(b)
	tap_cell(b, Vector2i(1, 11))
	assert_eq(b.picked(), Vector2i(1, 11))
	tap_cell(b, Vector2i(2, 11))
	assert_signal_emit_count(b, "swapped", 1, "the two tiles swapped")


func test_turning_the_phone_mid_stage_moves_the_fight_along() -> void:
	game.force_portrait = false
	game.start_run()
	var hero_x: float = game.battle.party[0].x
	game.force_portrait = true
	assert_almost_eq(game.battle.party[0].x, hero_x * 0.75, 0.01, "the hero moved with the strip")
	assert_eq(game.board.position, Layout.board_pos(true, false, 0))
	game.force_portrait = false
	assert_almost_eq(game.battle.party[0].x, hero_x, 0.01)
	assert_eq(get_tree().root.content_scale_size, Layout.LANDSCAPE_SIZE)


func test_every_menu_fits_the_portrait_screen_with_thumb_sized_rows() -> void:
	game.show_menu()
	await wait_process_frames(1)
	for b: Button in game.main_menu.buttons:
		if b.visible:
			assert_gte(b.size.y, 64.0, "%s is thumb sized" % b.name)
			assert_true(on_screen(b.get_global_rect()), "%s on screen" % b.name)
	for overlay: Control in [game.options_menu, game.skill_tree, game.class_select]:
		assert_eq(overlay.size, Vector2(720, 1280), "%s fills the screen" % overlay.name)
		for c in overlay.get_children():
			if c is Control:
				assert_true(
					on_screen((c as Control).get_rect()),
					"%s/%s %s" % [overlay.name, c.name, (c as Control).get_rect()]
				)
	game.class_select.open(Profile.new())
	for card: Dictionary in game.class_select._cards:
		var r := (card["root"] as Control).get_rect()
		assert_true(on_screen(r), "every class card is on screen")
		assert_true(r.end.y < game.class_select.get_node("Detail").position.y, "above the detail")
	game.class_select.visible = false
	game.start_run()
	game.pause()
	await wait_process_frames(1)
	for b: Button in game.pause_menu._buttons:
		assert_gte(b.size.y, 64.0)
		assert_true(on_screen(b.get_global_rect()))


func test_leaving_puts_the_window_back_to_landscape() -> void:
	assert_eq(get_tree().root.content_scale_size, Layout.PORTRAIT_SIZE)
	remove_child(game)
	assert_eq(get_tree().root.content_scale_size, Layout.LANDSCAPE_SIZE)
	add_child(game)


func test_a_dual_skill_tree_with_three_full_columns_fits_portrait() -> void:
	game.start_run(Classes.HEALER, Classes.ROGUE)
	game.heroes[0].skill_points = 1
	game.open_skill_tree(0)
	await wait_process_frames(2)
	var grid := game.skill_tree.get_node("Grid") as Control
	assert_true(on_screen(grid.get_global_rect()), "the grid %s" % grid.get_global_rect())
	var below := game.skill_tree.get_node("Continue") as Control
	assert_true(grid.get_global_rect().end.y <= below.get_global_rect().position.y)
