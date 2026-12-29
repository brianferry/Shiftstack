# gdlint: disable=max-public-methods
extends GutTest
## Dual Mode inside the real game: pair select from the menu, the two-board
## stage (switching by key and touch, garbage routing, the idle board rising),
## failing and retrying, the skill trees in turn, the Dual save and Continue,
## the win that unlocks the Rogue, and the partner AI on the idle board.

const MAIN := preload("res://game/main.tscn")
const DUO_BOT := preload("res://tests/helpers/duo_bot.gd")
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
	assert_eq(
		tree._grid.columns, Skills.branches(game.heroes[0].role, true).size(), "its Dual trees"
	)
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


func test_dual_goes_on_past_normal_s_last_stage() -> void:
	open_dual()
	game.stage = Campaign.stage_count()
	game._start_stage()
	assert_eq(game.battle.stage_info()["area_name"], "Ember Peak")
	clear_stage()
	assert_eq(game.screen, game.Screen.STAGE_CLEAR, "Ember Peak is not the end in Dual")
	assert_eq(game.profile.dual_wins, 0)


func test_clearing_ember_peak_goes_on_into_frostfell() -> void:
	open_dual()
	game.stage = Campaign.stage_count()
	game._start_stage()
	clear_stage()
	game._lock = 0.0
	game._banner_action()
	while game.screen == game.Screen.SKILLS:
		game.skill_tree.close()
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, Campaign.stage_count() + 1])
	assert_eq(battle.stage_name, "Frostfell I")
	assert_eq(battle.enemy.name, "Frost Slime")
	assert_eq(game.boards[0].level, Campaign.DUAL_STAGES[Campaign.stage_count()]["level"])
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	game._update_hud()
	var foe_text: String = game.get_node("HUD/Side/Foe").text
	assert_string_contains(foe_text, "(elite)", "Frostfell I ends with an elite")
	assert_string_contains(game.get_node("HUD/Side/Stage").text, "Stage 5  ·  Frostfell I")


func test_beating_the_mid_boss_unlocks_the_rogue() -> void:
	open_dual()
	game.stage = Campaign.midboss_stage(true) - 1
	game._start_stage()
	clear_stage()
	assert_false(game.profile.dual_midboss, "the stage before: not yet")
	game.stage = Campaign.midboss_stage(true)
	game._start_stage()
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	game._update_hud()
	assert_string_contains(game.get_node("HUD/Side/Foe").text, "(mid-boss)")
	assert_eq(battle.enemy.name, "Frost Colossus")
	assert_true(battle.enemy.boss, "drawn large")
	clear_stage()
	assert_eq(game.screen, game.Screen.STAGE_CLEAR, "the road goes on")
	assert_true(game.profile.dual_midboss)
	assert_string_contains(banner(), "MID-BOSS DEFEATED!")
	assert_string_contains(banner(), "Unlocked: Rogue")
	assert_true(Profile.load_from(game.profile_path).dual_midboss, "saved at once")
	assert_true(game.profile.unlocked(Classes.ROGUE))


func test_normal_mode_has_no_mid_boss() -> void:
	game.start_run(Classes.KNIGHT)
	game.stage = 2
	game._start_stage()
	clear_stage()
	assert_false(game.profile.dual_midboss)
	assert_false(banner().contains("MID-BOSS"))


func test_a_dual_save_past_normal_s_end_continues() -> void:
	open_dual()
	game.stage = 7
	game.save_run()
	game.show_menu()
	game._lock = 0.0
	game.menu_index = game.menu_items().find(&"continue_dual")
	press(&"swap")
	while game.screen == game.Screen.SKILLS:
		game.skill_tree.close()
	assert_eq([game.screen, game.stage, game.dual], [game.Screen.PLAY, 7, true])
	assert_eq(battle.stage_info()["area_name"], "Gloomwood")


func test_a_level_up_names_a_point_only_if_it_can_be_spent() -> void:
	open_dual()
	var h: Hero = game.heroes[1]
	h.skill_points = 1
	game._on_leveled_up(5, 1, 1)
	assert_string_contains(game.get_node("HUD/Side/Message").text, "Skill point earned")
	h.skill_points = 7
	for t in range(1, Skills.tiers(h.role, true) + 1):
		for b in Skills.branches(h.role, true):
			Skills.learn(h, Skills.at(h.role, b, t))
	game._on_leveled_up(25, 1, 1)
	assert_false(
		game.get_node("HUD/Side/Message").text.contains("Skill point"),
		"every skill learned: the point waits unused"
	)


func test_spare_points_with_every_skill_learned_skip_the_tree() -> void:
	open_dual()
	for h: Hero in game.heroes:
		h.skill_points = 7
		for t in range(1, Skills.tiers(h.role, true) + 1):
			for b in Skills.branches(h.role, true):
				Skills.learn(h, Skills.at(h.role, b, t))
	clear_stage()
	assert_eq(game.screen, game.Screen.STAGE_CLEAR)
	assert_false(banner().contains("Skill point"), "no point to spend, so none is offered")
	game._lock = 0.0
	game._banner_action()
	assert_eq(game.screen, game.Screen.PLAY, "straight on to the next stage")
	assert_eq(game.stage, 2)


func test_dual_runs_leave_normal_best_progress_alone() -> void:
	open_dual()
	clear_stage()
	assert_eq(game.best["stage"], 0)


func test_winning_dual_records_it_and_unlocks_the_rogue() -> void:
	open_dual()
	game.stage = Campaign.stage_count(true)
	game._start_stage()
	clear_stage()
	assert_eq(game.screen, game.Screen.VICTORY)
	var saved := Profile.load_from(game.profile_path)
	assert_eq(saved.dual_wins, 1)
	assert_true(saved.unlocked(Classes.ROGUE))
	assert_string_contains(banner(), "Unlocked: Rogue")
	assert_true(game.load_run(Saves.DUAL).is_empty(), "the finished run's save is gone")


## Steps only the partner AI, in `dt` steps for up to `seconds`, until row
## `y` of board `b` changes. Returns the bottom row's colors.
func run_partner(b: StackBoard, seconds: float, step_fn: Callable) -> Array:
	for p: PartnerAI in game._partners:
		p.difficulty = PartnerAI.Difficulty.HARD  # No blunders: the test needs its match.
	var before := bottom_colors(b)
	var t := 0.0
	while t < seconds and bottom_colors(b) == before:
		step_fn.call(0.05)
		t += 0.05
	return bottom_colors(b)


func bottom_colors(b: StackBoard) -> Array:
	var row: Array = b.grid[StackBoard.ROWS - 1]
	return row.map(func(t: StackBoard.Tile) -> int: return -1 if t == null else t.color)


func test_the_partner_plays_the_idle_board_only() -> void:
	open_dual()
	var b: StackBoard = game.boards[1]
	BoardBuilder.setup(b, ["001023"])
	var row := run_partner(b, 5.0, game._step_partner)
	assert_eq([row[2], row[3]], [0, 1], "the idle board made the match itself")
	assert_false(b.player_controlled)
	game.set_focus(1)
	BoardBuilder.setup(b, ["001023"])
	row = run_partner(b, 5.0, game._step_partner)
	assert_eq([row[2], row[3]], [1, 0], "never on the board in play")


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


# The partner test above calls _step_partner itself, past the guards in
# _process (PLAY only) and in PartnerAI.step (an active board).
func test_the_partner_rests_off_the_play_screen_or_failed() -> void:
	open_dual()
	var b: StackBoard = game.boards[1]
	BoardBuilder.setup(b, ["001023"])
	# Off the PLAY screen with the board left running, so only the PLAY guard
	# in _process stands in the way (pausing would also stop the board).
	game.screen = game.Screen.STAGE_CLEAR
	assert_true(b.active)
	var row := run_partner(b, 3.0, game._process)
	assert_eq([row[2], row[3]], [1, 0], "only on the PLAY screen")
	game.screen = game.Screen.PLAY
	game.boards[0].topped_out.emit()
	assert_eq(game.screen, game.Screen.FAILED)
	row = run_partner(b, 3.0, game._step_partner)
	assert_eq([row[2], row[3]], [1, 0], "not on a stopped board")
	assert_false(b.raise_held, "nor holding Raise on it")


func test_each_partner_rolls_on_its_own_stream_seeded_by_the_stage() -> void:
	seed(5)
	open_dual()
	var seeds: Array[int] = [
		game._partners[0].rng.seed, game._partners[1].rng.seed, battle.dice.rng.seed
	]
	assert_ne(seeds[0], seeds[2], "not the battle's dice")
	assert_ne(seeds[0], seeds[1], "not each other's")
	seed(5)
	game.start_run(Classes.KNIGHT, Classes.MAGE)
	assert_eq(game._partners[0].rng.seed, seeds[0], "a replay repeats it")


# Review F2: the sims' idle-board bot dropped Raise every frame before the
# board stepped, so the partner never raised there though it does in play.
func test_in_the_sims_order_the_partner_still_raises() -> void:
	open_dual()
	var duo: Node = DUO_BOT.new()
	add_child_autofree(duo)
	duo.setup(game, 1)
	duo.switching = false
	var b: StackBoard = game.boards[1]
	BoardBuilder.setup(b, ["012345"])  # Low, with nothing to match: it raises.
	var held := 0
	for f in 60:
		duo.step(1.0 / 60.0)
		held += 1 if b.raise_held else 0  # What the board sees when it steps.
		b.step(1.0 / 60.0)
		game._process(1.0 / 60.0)
	assert_gt(held, 0, "the board saw the partner's Raise")


func test_the_partner_takes_over_a_board_the_player_leaves() -> void:
	open_dual()
	game.set_focus(1)
	var b: StackBoard = game.boards[0]
	BoardBuilder.setup(b, ["001023"])
	var row := run_partner(b, 5.0, game._step_partner)
	assert_eq([row[2], row[3]], [0, 1], "the left board, once the player is on the right")


# Phase 4 review F4: pair select names each card's Dual role and trees, and
# the combo the second pick makes with the first; Normal select doesn't.
func test_pair_select_shows_dual_roles_trees_and_the_pairs_combo() -> void:
	var who := Profile.new()
	who.normal_wins = 2
	who.dual_wins = 1
	who.wins_by_class = {Classes.KNIGHT: 1, Classes.MAGE: 1, Classes.HEALER: 1}
	var select: ClassSelect = game.class_select
	var knight: Dictionary = select._cards[Classes.ROSTER.find(Classes.KNIGHT)]
	var mecha: Dictionary = select._cards[Classes.ROSTER.find(Classes.MECHA)]
	select.open(who, 1)
	assert_eq((knight["role"] as Label).text, Classes.info(Classes.KNIGHT)["role"])
	assert_eq(select.dual_text(Classes.KNIGHT), "", "Normal: no Dual words")
	select.open(who, 2)
	assert_eq((knight["role"] as Label).text, "Tank")
	assert_string_contains((knight["trees"] as Label).text, "Bulwark")
	assert_string_contains((mecha["trees"] as Label).text, "Systems", "the Mecha keeps its own")
	assert_eq(select.dual_text(Classes.KNIGHT), " Dual role: Tank.", "no combo before a pick")
	select.picked = [Classes.KNIGHT] as Array[StringName]
	assert_string_contains(select.dual_text(Classes.ROGUE), "With the Knight: Opening.")
	select.index = Classes.ROSTER.find(Classes.ROGUE)
	select._refresh()
	assert_string_contains(select._detail.text, "With the Knight: Opening.", "on screen")
	select.visible = false


func test_the_party_panel_names_the_pairs_combo() -> void:
	open_dual(Classes.KNIGHT, Classes.MAGE)
	assert_eq(PartyPanel.combo_text(battle), "COMBO: IRON FROST")


func test_every_dual_boss_name_fits_the_party_panel_uncut() -> void:
	open_dual(Classes.KNIGHT, Classes.MAGE)
	var panel: PartyPanel = game.party_panel
	var w := panel.size.x - 2 * CombatPanel.PAD
	var name_w := w - 100 - (CombatPanel.ICON + 4)  # Two "Weak to" icons, the widest.
	for n in Campaign.stage_count(true):
		var info := Campaign.stage_info(n + 1, true)
		if not info.has("boss"):
			continue
		var line: Array = panel.foe_line(info["boss"], name_w)
		assert_string_contains(line[0], info["boss"], "%s is whole" % info["boss"])
		assert_gte(line[1], PartyPanel.FOE_NAME_MIN)
	var cut: Array = panel.foe_line("A Name Far Too Long To Ever Fit Here", name_w)
	assert_string_ends_with(cut[0], "...", "only a name that can't fit is cut")
