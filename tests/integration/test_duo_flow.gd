extends GutTest
## The dual-board test mode inside the real game: opening it from the menu,
## switching boards by key and by touch, garbage routing, losing and winning,
## retry and leaving.

const MAIN := preload("res://game/main.tscn")
const TEST_RUN := "user://test_duo_run.save"
const TEST_SAVE := "user://test_duo_quest.save"
const TEST_SETTINGS := "user://test_duo_settings.cfg"

var game: Node2D
var duo: DuoGame
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = TEST_SETTINGS
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = TEST_SAVE
	game.run_path = TEST_RUN
	game.profile_path = "user://test_profile_duo.save"
	add_child_autofree(game)
	game.board.set_process(false)
	game.battle.set_process(false)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	if game.duo != null:
		for b in game.duo.boards:
			b.reset(1)
	game.board.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [TEST_SAVE, TEST_RUN, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func action(name: StringName) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = name
	ev.pressed = true
	return ev


## Opens the dual mode from the menu with the keys, and stops its own
## processing so the test steps it.
func open_duo() -> void:
	game.profile.normal_wins = 1  # Dual Mode opens with the first Normal win.
	game.menu_index = game.menu_items().find(&"dual")
	game._unhandled_input(action(&"swap"))
	duo = game.duo
	assert_not_null(duo, "the dual mode opened")
	duo.set_process(false)
	duo.battle.set_process(false)
	for b in duo.boards:
		b.set_process(false)


func step(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		for b in duo.boards:
			if b.active:
				b.step(1.0 / 60.0)
		if duo.battle.active:
			duo.battle.step(1.0 / 60.0)


func test_menu_opens_the_dual_mode() -> void:
	open_duo()
	assert_eq(game.screen, game.Screen.DUO)
	assert_false(game.board.visible, "the campaign board is hidden")
	assert_false(game.battle.visible, "the campaign strip is hidden")
	assert_eq(duo.battle.party.size(), 2)
	assert_true(duo.boards[0].active and duo.boards[1].active, "both boards run")
	assert_eq(duo.focused, 0, "starts on the Knight's board")
	assert_true(duo.boards[0].player_controlled)
	assert_false(duo.boards[1].player_controlled)


func test_switch_board_moves_control() -> void:
	open_duo()
	duo._input(action(&"switch_board"))
	assert_eq(duo.focused, 1)
	assert_false(duo.boards[0].player_controlled)
	assert_true(duo.boards[1].player_controlled)
	var a0 := duo.boards[0].cursor
	var b0 := duo.boards[1].cursor
	var up := action(&"cursor_up")
	for b in duo.boards:
		b._unhandled_input(up)
	assert_eq(duo.boards[0].cursor, a0, "the idle board ignores the cursor")
	assert_eq(duo.boards[1].cursor, b0 + Vector2i.UP, "the focused board moves")
	duo._input(action(&"switch_board"))
	assert_eq(duo.focused, 0, "and back")


func test_touching_the_other_board_takes_control_of_it() -> void:
	open_duo()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	var target := Vector2i(3, StackBoard.ROWS - 2)
	touch.position = duo.boards[1].to_global(
		Vector2(target) * StackBoard.CELL + Vector2.ONE * StackBoard.CELL * 0.5
	)
	duo._input(touch)
	assert_eq(duo.focused, 1, "the tap switched boards")
	duo.boards[1]._unhandled_input(touch)
	assert_eq(duo.boards[1].cursor, target, "and the same tap aimed there")


func test_idle_board_keeps_rising() -> void:
	open_duo()
	var risen := duo.boards[1].rise_offset + duo.boards[1].rows_risen * StackBoard.CELL
	duo.boards[1].stop_timer = 0.0
	step(2.0)
	var now := duo.boards[1].rise_offset + duo.boards[1].rows_risen * StackBoard.CELL
	assert_gt(now, risen, "the board you aren't on still rises")


func test_garbage_goes_to_the_hit_members_board() -> void:
	open_duo()
	duo.battle.garbage_attack.emit(5, 1)
	assert_eq(duo.boards[0].pending.size(), 0)
	assert_eq(duo.boards[1].pending.size(), 1, "the Mage's board gets it")


func test_either_stack_topping_out_loses() -> void:
	open_duo()
	duo.boards[1].topped_out.emit()
	assert_eq(duo.state, DuoGame.State.FAILED)
	assert_string_contains(duo.get_node("HUD/Banner").text, "Mage")
	assert_false(duo.boards[0].active, "everything stops")
	assert_false(duo.battle.active)


func test_either_hero_falling_loses() -> void:
	open_duo()
	duo.heroes[0].hp = 0
	duo.battle.hero_defeated.emit()
	assert_eq(duo.state, DuoGame.State.FAILED)
	assert_string_contains(duo.get_node("HUD/Banner").text, "Knight")


func test_retry_after_losing_starts_fresh() -> void:
	open_duo()
	duo.heroes[0].hp = 0
	duo.battle.hero_defeated.emit()
	duo._lock = 0.0
	duo._unhandled_input(action(&"restart"))
	assert_eq(duo.state, DuoGame.State.PLAY)
	assert_eq(duo.heroes[0].hp, duo.heroes[0].max_hp, "a fresh party")
	assert_eq(duo.focused, 0)


func test_beating_the_boss_wins() -> void:
	open_duo()
	step(Battle.WALK_TIME + 0.05)
	duo.battle._hit_enemy(99999, Color.WHITE)
	step(2.0)
	assert_eq(duo.state, DuoGame.State.VICTORY)
	assert_string_contains(duo.get_node("HUD/Banner").text, "BOSS DOWN")


func test_back_returns_to_the_menu_and_frees_the_mode() -> void:
	open_duo()
	game._unhandled_input(action(&"back"))
	assert_eq(game.screen, game.Screen.MENU)
	assert_null(game.duo)
	assert_true(game.battle.visible, "the menu backdrop is back")


func test_focus_loss_pauses_the_dual_mode() -> void:
	open_duo()
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(duo.state, DuoGame.State.PAUSED)
	assert_false(duo.boards[1].active, "the idle board stops too")
	duo._unhandled_input(action(&"swap"))
	assert_eq(duo.state, DuoGame.State.PLAY)


func test_dual_mode_saves_nothing() -> void:
	open_duo()
	step(Battle.WALK_TIME + 0.05)
	duo.battle._hit_enemy(99999, Color.WHITE)
	step(2.0)
	game._unhandled_input(action(&"back"))
	assert_false(FileAccess.file_exists(TEST_RUN), "no run save")
	assert_false(FileAccess.file_exists(TEST_SAVE), "no best progress")


func test_both_boards_and_the_battle_run_at_the_game_speed() -> void:
	open_duo()
	assert_eq(duo.boards[0].speed, Campaign.GAME_SPEED)
	assert_eq(duo.boards[1].speed, Campaign.GAME_SPEED)
	assert_eq(duo.battle.speed, Campaign.GAME_SPEED)


func test_opening_dual_mode_counts_as_playing_it() -> void:
	open_duo()
	assert_true(Profile.load_from(game.profile_path).dual_played, "saved: the Healer unlocks")


# Review F2: nothing recorded a Dual win, so "Rogue: beat Dual Mode" could
# not be earned.
func test_beating_the_dual_boss_is_recorded_and_unlocks_the_rogue() -> void:
	open_duo()
	step(Battle.WALK_TIME + 0.05)
	duo.battle._hit_enemy(99999, Color.WHITE)
	step(2.0)
	assert_eq(duo.state, DuoGame.State.VICTORY)
	var saved := Profile.load_from(game.profile_path)
	assert_eq(saved.dual_wins, 1)
	assert_true(saved.unlocked(Classes.ROGUE))
	assert_string_contains(duo.get_node("HUD/Banner").text, "Unlocked: Rogue")
