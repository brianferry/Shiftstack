# gdlint: disable=max-public-methods
extends GutTest
## Dual Mode inside the real game: pair select from the menu, the two-board
## stage (switching by key and touch, garbage routing, the idle board rising),
## failing and retrying, the skill trees in turn, the Dual save and Continue,
## the win that unlocks the Rogue, and the Team skills that reach across.

const MAIN := preload("res://game/main.tscn")
const TEST_RUN := "user://test_dual_run.save"
const TEST_DUAL_RUN := "user://test_dual_run_dual.save"
const TEST_SAVE := "user://test_dual_quest.save"
const TEST_SETTINGS := "user://test_dual_settings.cfg"

var game: Node2D
var battle: Battle
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = TEST_SETTINGS
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = TEST_SAVE
	game.run_path = TEST_RUN
	game.dual_run_path = TEST_DUAL_RUN
	game.profile_path = "user://test_profile_dual.save"
	add_child_autofree(game)
	battle = game.battle
	for b: StackBoard in game.boards:
		b.set_process(false)
	battle.set_process(false)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	for b: StackBoard in game.boards:
		b.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [TEST_SAVE, TEST_RUN, TEST_DUAL_RUN, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func action(name: StringName) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = name
	ev.pressed = true
	return ev


## Sends a key press where the game would: to the pause menu while it is up.
func press(name: StringName) -> void:
	if game.pause_menu.visible:
		game.pause_menu._unhandled_input(action(name))
	else:
		game._unhandled_input(action(name))


## From the menu, with the keys: Dual Mode, then the two classes.
func open_dual(left: StringName = Classes.KNIGHT, right: StringName = Classes.MAGE) -> void:
	game.profile.normal_wins = 2  # Dual opens; the Healer too.
	game.menu_index = game.menu_items().find(&"dual")
	press(&"swap")
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "Dual Mode opens pair select")
	var select: ClassSelect = game.class_select
	assert_eq(select.picks, 2)
	for role in [left, right]:
		select._lock = 0.0
		select.index = Classes.ROSTER.find(role)
		assert_true(select.pick(), "picked %s" % role)
	assert_eq(game.screen, game.Screen.PLAY)


func step(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		for b: StackBoard in game.boards:
			if b.active:
				b.step(1.0 / 60.0)
		if battle.active:
			battle.step(1.0 / 60.0)


## Defeats every remaining foe in the current stage.
func clear_stage() -> void:
	for i in 4000:
		if battle.phase == Battle.Phase.FIGHT or battle.phase == Battle.Phase.WALK:
			battle._hit_enemy(99999, Color.WHITE)
		battle.step(1.0 / 60.0)
		if game.screen != game.Screen.PLAY:
			return


func banner() -> String:
	return (game.get_node("HUD/Banner") as Label).text


# --- Pair select ------------------------------------------------------------


func test_pair_select_starts_a_dual_stage_with_both_classes() -> void:
	open_dual(Classes.HEALER, Classes.KNIGHT)
	assert_true(game.dual)
	assert_eq(game.heroes.size(), 2)
	assert_eq([game.heroes[0].role, game.heroes[1].role], [Classes.HEALER, Classes.KNIGHT])
	assert_eq(battle.party.size(), 2)
	assert_true(game.boards[0].active and game.boards[1].active, "both boards run")
	assert_true(game.boards[1].visible)
	assert_eq(game.boards[0].position, Layout.board_pos(false, true, 0))
	assert_eq(game.boards[1].position, Layout.board_pos(false, true, 1))
	assert_eq(game.focused, 0, "starts on the left board")
	assert_true(game.boards[0].player_controlled)
	assert_false(game.boards[1].player_controlled)
	assert_true(Profile.load_from(game.profile_path).dual_played, "saved: the Healer unlocks")


func test_pair_select_refuses_a_repeat_and_back_unpicks() -> void:
	game.profile.normal_wins = 1
	game.menu_index = game.menu_items().find(&"dual")
	press(&"swap")
	var select: ClassSelect = game.class_select
	select._lock = 0.0
	select.index = 0
	assert_true(select.pick())
	assert_false(select.pick(), "the same class can't take the right board")
	assert_eq(game.screen, game.Screen.CLASS_SELECT)
	select.go_back()
	assert_eq(select.picked.size(), 0, "Back un-picks")
	select.go_back()
	assert_eq(game.screen, game.Screen.MENU)
	assert_eq(game.menu_items()[game.menu_index], &"dual", "back on the Dual row")


func test_the_mecha_cant_be_picked_for_dual() -> void:
	var who := Profile.new()
	who.normal_wins = 2
	who.dual_wins = 1
	who.wins_by_class = {Classes.KNIGHT: 1, Classes.MAGE: 1, Classes.HEALER: 1}
	var select: ClassSelect = game.class_select
	select.open(who, 2)
	select._lock = 0.0
	select.index = Classes.ROSTER.find(Classes.MECHA)
	assert_false(select.pick(), "Normal Mode only")
	select.open(who, 1)
	select._lock = 0.0
	select.index = Classes.ROSTER.find(Classes.MECHA)
	assert_true(select.can_pick(Classes.MECHA), "fine for Normal")
	select.visible = false


# --- Play -------------------------------------------------------------------


func test_switch_board_moves_control() -> void:
	open_dual()
	game._input(action(&"switch_board"))
	assert_eq(game.focused, 1)
	assert_false(game.boards[0].player_controlled)
	assert_true(game.boards[1].player_controlled)
	var a0: Vector2i = game.boards[0].cursor
	var b0: Vector2i = game.boards[1].cursor
	for b: StackBoard in game.boards:
		b._unhandled_input(action(&"cursor_up"))
	assert_eq(game.boards[0].cursor, a0, "the idle board ignores the cursor")
	assert_eq(game.boards[1].cursor, b0 + Vector2i.UP, "the focused board moves")
	game._input(action(&"switch_board"))
	assert_eq(game.focused, 0, "and back")


func test_switch_board_does_nothing_in_normal_mode() -> void:
	game.start_run()
	game._input(action(&"switch_board"))
	assert_eq(game.focused, 0)
	assert_true(game.board.player_controlled)
	assert_false(game.boards[1].visible)


func test_touching_the_other_board_takes_control_of_it() -> void:
	open_dual()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	var target := Vector2i(3, StackBoard.ROWS - 2)
	touch.position = game.boards[1].to_global(
		Vector2(target) * StackBoard.CELL + Vector2.ONE * StackBoard.CELL * 0.5
	)
	game._input(touch)
	assert_eq(game.focused, 1, "the tap switched boards")
	game.boards[1]._unhandled_input(touch)
	assert_eq(game.boards[1].cursor, target, "and the same tap aimed there")


func test_idle_board_keeps_rising() -> void:
	open_dual()
	var b: StackBoard = game.boards[1]
	var risen := b.rise_offset + b.rows_risen * StackBoard.CELL
	b.stop_timer = 0.0
	step(2.0)
	assert_gt(b.rise_offset + b.rows_risen * StackBoard.CELL, risen, "it still rises")


func test_dual_scaling_is_pushed_down() -> void:
	open_dual()
	assert_eq(battle.foe_mult["hp"], Campaign.DUAL["hp"])
	assert_almost_eq(
		game.boards[1].rise_mult, Settings.rise_mult() * Campaign.DUAL["rise_mult"], 0.001
	)
	game.show_menu()
	game.start_run()
	assert_eq(battle.foe_mult["hp"], 1.0, "Normal is unscaled")
	assert_almost_eq(game.board.rise_mult, Settings.rise_mult(), 0.001)


func test_clears_feed_the_hero_of_their_own_board() -> void:
	open_dual()
	step(Battle.WALK_TIME + 0.05)
	game.heroes[0].hp = 10
	game.heroes[1].hp = 10
	var info := {
		"size": 3,
		"chain": 1,
		"pos": Vector2(60, 300),
		"tiles":
		[
			{"color": StackBoard.Kind.HEART, "pos": Vector2(20, 300), "delay": 0.0},
			{"color": StackBoard.Kind.HEART, "pos": Vector2(60, 300), "delay": 0.0},
			{"color": StackBoard.Kind.HEART, "pos": Vector2(100, 300), "delay": 0.0},
		],
	}
	game.boards[1].cleared.emit(info)
	step(0.8)
	assert_eq(game.heroes[0].hp, 10, "the left hero is untouched")
	assert_gt(game.heroes[1].hp, 10, "the right board's hearts heal the right hero")
	assert_eq(battle.events.entries()[0]["slot"], 1, "the feed marks it R")


func test_garbage_goes_to_the_hit_heros_board() -> void:
	open_dual()
	battle.garbage_attack.emit(5, 1)
	assert_eq(game.boards[0].pending.size(), 0)
	assert_eq(game.boards[1].pending.size(), 1, "the right board gets it")


func test_either_stack_topping_out_fails_the_stage() -> void:
	open_dual()
	game.boards[1].topped_out.emit()
	assert_eq(game.screen, game.Screen.FAILED)
	assert_string_contains(banner(), "Mage's stack topped out")
	assert_false(game.boards[0].active, "everything stops")
	assert_false(battle.active)


func test_either_hero_falling_fails_and_retry_restores_both() -> void:
	open_dual()
	var hp1: int = game.heroes[1].hp
	game.heroes[1].hp = 5
	game.heroes[0].hp = 0
	battle.hero_defeated.emit()
	assert_eq(game.screen, game.Screen.FAILED)
	assert_string_contains(banner(), "The Knight fell")
	game._lock = 0.0
	press(&"restart")
	assert_eq(game.screen, game.Screen.PLAY)
	assert_eq(game.heroes[0].hp, game.heroes[0].max_hp, "both as they started the stage")
	assert_eq(game.heroes[1].hp, hp1)
	assert_eq(game.focused, 0)


func test_focus_loss_pauses_both_boards() -> void:
	open_dual()
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(game.screen, game.Screen.PAUSED)
	assert_false(game.boards[1].active, "the idle board stops too")
	press(&"swap")
	assert_eq(game.screen, game.Screen.PLAY)
	assert_true(game.boards[1].active)


# --- Stages, trees and saves ------------------------------------------------


func test_stage_clear_opens_each_heros_tree_in_turn() -> void:
	open_dual()
	game.heroes[0].skill_points = 1
	game.heroes[1].skill_points = 1
	clear_stage()
	assert_eq(game.screen, game.Screen.STAGE_CLEAR)
	game._lock = 0.0
	press(&"swap")
	var tree: SkillTree = game.skill_tree
	assert_eq(game.screen, game.Screen.SKILLS)
	assert_eq(tree.hero, game.heroes[0], "the left board's hero first")
	assert_string_contains(tree.get_node("Title").text, "LEFT BOARD")
	assert_eq(tree._grid.columns, 3, "with the Team tree")
	tree.close()
	assert_eq(game.screen, game.Screen.SKILLS)
	assert_eq(tree.hero, game.heroes[1], "then the right board's")
	tree.close()
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 2])


func test_the_dual_run_saves_apart_and_continues() -> void:
	game.start_run(Classes.ROGUE)  # A Normal run waits too.
	game.show_menu()
	open_dual()
	clear_stage()
	game.show_menu()
	assert_eq(
		game.menu_items(),
		[&"continue", &"continue_dual", &"new", &"dual", &"options"] as Array[StringName]
	)
	var row: Button = game.main_menu.button(&"continue_dual")
	assert_string_contains(row.text, "Continue Dual  (Knight + Mage, stage 2)")
	assert_eq(game.load_run()["heroes"][0].role, Classes.ROGUE, "the Normal save is untouched")
	game.menu_index = game.menu_items().find(&"continue_dual")
	press(&"swap")
	assert_eq([game.screen, game.stage, game.dual], [game.Screen.PLAY, 2, true])
	assert_eq(game.heroes[1].role, Classes.MAGE)


func test_dual_asks_before_replacing_only_its_own_save() -> void:
	open_dual()
	game.show_menu()
	game._lock = 0.0
	game.menu_index = game.menu_items().find(&"dual")
	press(&"swap")
	assert_eq(game.screen, game.Screen.MENU, "first press only asks")
	assert_string_contains(game.main_menu.button(&"dual").text, "Replace saved run?")
	game.menu_index = game.menu_items().find(&"new")
	game.confirm_new = false
	press(&"swap")
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "Normal has no save: no question")


func test_dual_runs_leave_normal_best_progress_alone() -> void:
	open_dual()
	clear_stage()
	assert_eq(game.best["stage"], 0)


func test_winning_dual_records_it_and_unlocks_the_rogue() -> void:
	open_dual()
	game.stage = Campaign.stage_count()
	game._start_stage()
	clear_stage()
	assert_eq(game.screen, game.Screen.VICTORY)
	var saved := Profile.load_from(game.profile_path)
	assert_eq(saved.dual_wins, 1)
	assert_true(saved.unlocked(Classes.ROGUE))
	assert_string_contains(banner(), "Unlocked: Rogue")
	assert_true(game.load_run(Saves.DUAL).is_empty(), "the finished run's save is gone")


# --- Team skills across boards ----------------------------------------------


func test_sweep_breaks_the_partners_garbage() -> void:
	game.profile.dual_wins = 1  # The Rogue unlocks.
	open_dual(Classes.ROGUE, Classes.KNIGHT)
	step(Battle.WALK_TIME + 0.05)
	game.heroes[0].skills[&"sweep"] = true
	game.boards[1].receive_garbage([3] as Array[int])
	battle.on_clear(3, 2, 0)
	assert_eq(game.boards[1].pending.size(), 0, "the slab on its way is gone")
	assert_string_contains(battle.events.entries()[0]["text"], "SWEEP")


func test_autopilot_plays_the_idle_board_only() -> void:
	open_dual()
	game.heroes[1].skills[&"frostbind"] = true
	game.heroes[1].skills[&"autopilot"] = true
	var b: StackBoard = game.boards[1]
	BoardBuilder.setup(b, ["001023"])
	game._step_autopilot(Skills.AUTOPILOT_EVERY + 0.01)
	var row: Array = b.grid[StackBoard.ROWS - 1]
	assert_eq([row[2].color, row[3].color], [0, 1], "the idle board made the match itself")
	game.set_focus(1)
	BoardBuilder.setup(b, ["001023"])
	game._step_autopilot(Skills.AUTOPILOT_EVERY + 0.01)
	row = b.grid[StackBoard.ROWS - 1]
	assert_eq([row[2].color, row[3].color], [1, 0], "never on the board in play")


func test_leaving_a_run_brings_the_menu_back_on_its_continue_row() -> void:
	open_dual()
	press(&"back")
	game.pause_menu.activate(&"quit")
	game.pause_menu.activate(&"quit")
	assert_eq(game.screen, game.Screen.MENU)
	assert_eq(game.menu_items()[game.menu_index], &"continue_dual", "not on a shifted row")
	game.menu_index = game.menu_items().find(&"new")
	press(&"swap")
	game.class_select._lock = 0.0
	game.class_select.pick()
	press(&"back")
	game.pause_menu.activate(&"quit")
	game.pause_menu.activate(&"quit")
	assert_eq(game.menu_items()[game.menu_index], &"continue")


# Review F2: on_clear returned outside FIGHT before the Sweep check, so a
# chain while a foe walked in or died broke nothing, though Sweep acts on the
# partner's board, not the foe ("Each chain breaks...").
func test_sweep_works_while_a_foe_walks_in() -> void:
	game.profile.dual_wins = 1
	open_dual(Classes.ROGUE, Classes.KNIGHT)
	game.heroes[0].skills[&"sweep"] = true
	assert_eq(battle.phase, Battle.Phase.WALK)
	game.boards[1].receive_garbage([3] as Array[int])
	battle.on_clear(3, 2, 0)
	assert_eq(game.boards[1].pending.size(), 0, "the partner's slab is broken")


# Review F4: pair select kept the last focus, so after looking at the Mecha in
# Normal select it opened on a card that can't be picked.
func test_pair_select_never_opens_on_a_card_it_cant_pick() -> void:
	var who := Profile.new()
	who.normal_wins = 2
	who.dual_wins = 1
	who.wins_by_class = {Classes.KNIGHT: 1, Classes.MAGE: 1, Classes.HEALER: 1}
	var select: ClassSelect = game.class_select
	select.open(who, 1)
	select.index = Classes.ROSTER.find(Classes.MECHA)
	select.open(who, 2)
	assert_true(select.can_pick(select.focused()), "opened on %s" % select.focused())
	select.visible = false


# Review F6: the Autopilot test above calls _step_autopilot itself, past the
# guards in _process (PLAY only) and in _step_autopilot (an active board).
func test_autopilot_rests_off_the_play_screen_or_failed() -> void:
	open_dual()
	game.heroes[1].skills[&"frostbind"] = true
	game.heroes[1].skills[&"autopilot"] = true
	var b: StackBoard = game.boards[1]
	BoardBuilder.setup(b, ["001023"])
	# Off the PLAY screen with the board left running, so only the PLAY guard
	# in _process stands in the way (pausing would also stop the board).
	game.screen = game.Screen.STAGE_CLEAR
	assert_true(b.active)
	game._process(Skills.AUTOPILOT_EVERY + 0.01)
	var row: Array = b.grid[StackBoard.ROWS - 1]
	assert_eq([row[2].color, row[3].color], [1, 0], "only on the PLAY screen")
	game.screen = game.Screen.PLAY
	game.boards[0].topped_out.emit()
	assert_eq(game.screen, game.Screen.FAILED)
	game._step_autopilot(Skills.AUTOPILOT_EVERY + 0.01)
	assert_eq([row[2].color, row[3].color], [1, 0], "not on a stopped board")
