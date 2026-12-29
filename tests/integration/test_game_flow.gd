# gdlint: disable=max-public-methods
extends GutTest
## The game shell wired to a real board and battle: menu, stage flow, retry,
## saving, garbage routing and settings. Steps the simulation by hand.

const MAIN := preload("res://game/main.tscn")
const TEST_RUN := "user://test_run.save"
const TEST_SAVE := "user://test_quest.save"
const TEST_SETTINGS := "user://test_settings_flow.cfg"

var game: Node2D
var board: StackBoard
var battle: Battle
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = TEST_SETTINGS
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = TEST_SAVE
	game.run_path = TEST_RUN
	game.dual_run_path = "user://test_run_dual_flow.save"
	game.profile_path = "user://test_profile_flow.save"
	add_child_autofree(game)
	game.best = {"stage": 0, "score": 0}
	board = game.board
	battle = game.battle
	board.set_process(false)
	battle.set_process(false)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	board.reset(1)
	Settings.last_device = Settings.Device.KEYBOARD
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [TEST_SAVE, TEST_RUN, TEST_SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Sends a key press where the game would: to the pause menu while it is up.
func press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	if game.pause_menu.visible:
		game.pause_menu._unhandled_input(ev)
	else:
		game._unhandled_input(ev)


## On the pause menu: Quit to menu, confirmed.
func quit_from_pause() -> void:
	press(&"cursor_up")  # Up from Resume wraps to Quit.
	assert_eq(game.pause_menu.selected(), &"quit")
	press(&"swap")
	assert_eq(game.screen, game.Screen.PAUSED, "the first press only asks")
	press(&"swap")


## On class select: picks `role` there, as Swap would.
func pick_hero(role: StringName = Classes.KNIGHT) -> void:
	assert_eq(game.screen, game.Screen.CLASS_SELECT, "Normal Mode opens class select")
	game.class_select._lock = 0.0
	game.class_select.index = Classes.ROSTER.find(role)
	game.class_select.pick()


func step_battle(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		battle.step(1.0 / 60.0)


## Defeats every remaining foe in the current stage.
func clear_stage() -> void:
	for i in 4000:
		if battle.phase == Battle.Phase.FIGHT or battle.phase == Battle.Phase.WALK:
			battle._hit_enemy(99999, Color.WHITE)
		battle.step(1.0 / 60.0)
		if game.screen != game.Screen.PLAY:
			return


func top_out_board() -> void:
	BoardBuilder.setup(board, [])
	BoardBuilder.fill_no_match(board, 0)
	board.stop_timer = 0.0
	board.rise_offset = StackBoard.CELL - 0.1
	board.active = true
	BoardBuilder.run(board, 200)


# --- Menu -------------------------------------------------------------------


func test_starts_on_the_menu() -> void:
	assert_eq(game.screen, game.Screen.MENU)
	assert_false(board.visible)
	assert_true(game.get_node("HUD/Menu").visible)


func test_space_on_start_begins_stage_one() -> void:
	press(&"swap")
	pick_hero()
	assert_eq(game.screen, game.Screen.PLAY)
	assert_eq(game.stage, 1)
	assert_true(board.active)
	assert_true(battle.active)
	assert_eq(battle.hero, game.hero, "battle uses the game's hero object")


func test_options_open_and_close_back_to_menu() -> void:
	for i in game.menu_items().find(&"options"):  # Down past the playtest rows.
		press(&"cursor_down")
	press(&"swap")
	assert_eq(game.screen, game.Screen.OPTIONS)
	assert_true(game.options_menu.visible)
	game.options_menu.close()
	assert_eq(game.screen, game.Screen.MENU)
	assert_eq(game.menu_items()[game.menu_index], &"options", "cursor stays on Options")


# Ideas (Dec 27): a stage is never left by one press; Esc pauses instead.
func test_escape_during_play_pauses_and_never_leaves() -> void:
	game.start_run()
	press(&"back")
	assert_eq(game.screen, game.Screen.PAUSED)
	assert_true(game.pause_menu.visible)
	assert_false(board.active or battle.active, "everything stops")
	assert_eq(game.pause_menu.selected(), &"resume", "the menu opens on Resume")
	press(&"back")
	assert_eq(game.screen, game.Screen.PLAY, "Esc again resumes, it never quits")
	assert_false(game.pause_menu.visible)
	assert_true(board.active and battle.active)


func test_quit_asks_first_then_returns_to_the_stage_start() -> void:
	game.start_run()
	var start_lv: int = game.hero.lv
	battle._gain_exp(game.hero.exp_to_next() * 3)
	game.score += 500
	assert_gt(game.hero.lv, start_lv)
	press(&"back")
	quit_from_pause()
	assert_eq(game.screen, game.Screen.MENU)
	assert_false(game.pause_menu.visible)
	assert_eq([game.hero.lv, game.score], [start_lv, 0], "back to the stage's start")
	assert_eq(game.menu_items()[game.menu_index], &"continue", "the menu is on Continue")
	assert_true(game.continue_run())
	assert_eq([game.screen, game.stage, game.hero.lv], [game.Screen.PLAY, 1, start_lv])


func test_quit_says_what_it_drops_and_moving_away_cancels_it() -> void:
	game.start_run()
	press(&"back")
	press(&"cursor_up")
	press(&"swap")
	assert_eq(game.pause_menu.confirming, &"quit")
	assert_string_contains(game.pause_menu._note.text, "Quitting restarts stage 1 at LV 1.")
	assert_string_contains(game.pause_menu._buttons[2].text, "Quit? Choose again")
	press(&"cursor_down")
	assert_eq(game.pause_menu.confirming, &"", "moving away cancels")
	assert_eq(game.screen, game.Screen.PAUSED)


func test_retry_from_the_pause_menu_restarts_the_stage() -> void:
	game.start_run()
	game.hero.hp = 1
	press(&"back")
	press(&"cursor_down")
	assert_eq(game.pause_menu.selected(), &"retry")
	press(&"swap")
	assert_eq(game.screen, game.Screen.PAUSED, "the first press only asks")
	assert_string_contains(game.pause_menu._buttons[1].text, "Retry? Choose again")
	assert_string_contains(game.pause_menu._note.text, "Retrying restarts stage 1 at LV 1.")
	press(&"swap")
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 1])
	assert_eq(game.hero.hp, game.hero.max_hp, "the stage's start again")
	assert_false(game.pause_menu.visible)


# Ideas (Dec 27): a point left unspent was saved at the stage start, so going
# back in after quitting opened the skill tree ("the level up screen shows").
func test_continue_goes_straight_into_the_stage_with_a_point_waiting() -> void:
	game.start_run()
	game.hero.skill_points = 1  # The tree was left without spending it.
	game.save_run()
	battle._gain_exp(game.hero.exp_to_next() * 2)  # Levels up mid-stage.
	press(&"back")
	quit_from_pause()
	assert_true(game.continue_run())
	assert_eq(game.screen, game.Screen.PLAY, "straight back into the stage")
	assert_eq(game.hero.skill_points, 1, "the point waits for the next stage clear")


# Review F1: with the tree skipped on Continue, a point from the clear before
# the last stage could never be spent (Victory opens no tree).
func test_a_point_from_the_clear_before_the_last_stage_is_offered_on_continue() -> void:
	game.start_run()
	game.stage = Campaign.stage_count() - 1
	game._start_stage()
	game.hero.skill_points = 1
	clear_stage()
	assert_string_contains(game.get_node("HUD/Banner").text, "Skill point ready!")
	press(&"back")
	assert_eq(game.screen, game.Screen.MENU)
	assert_true(game.continue_run())
	assert_eq(game.screen, game.Screen.SKILLS, "offered before the last stage")


# Re-review G1: the stage-start save must not offer the tree, or the original
# complaint comes back (quit mid-stage, Continue, the tree pops up).
func test_the_stage_start_save_goes_straight_in_after_a_skipped_tree() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	game._lock = 0.0
	press(&"swap")
	assert_eq(game.screen, game.Screen.SKILLS)
	game.skill_tree.close()  # Skipped: the point is left unspent.
	assert_eq(game.screen, game.Screen.PLAY)
	press(&"back")
	quit_from_pause()
	assert_true(game.continue_run())
	assert_eq(game.screen, game.Screen.PLAY, "straight in")
	assert_eq(game.hero.skill_points, 1)


# Re-review G2: a save in the tree keeps offering the points still left.
func test_quitting_the_tree_after_learning_one_offers_the_rest_on_continue() -> void:
	game.start_run()
	game.stage = Campaign.stage_count() - 1
	game._start_stage()
	game.hero.skill_points = 2
	clear_stage()
	game._lock = 0.0
	press(&"swap")
	game.skill_tree._lock = 0.0
	assert_true(game.skill_tree.learn_selected())
	game.skill_tree.quit.emit()
	assert_eq(game.screen, game.Screen.MENU)
	assert_true(game.continue_run())
	assert_eq(game.screen, game.Screen.SKILLS, "the point left is offered")


# Review F2: the note named the hero's level now, not the one quitting restores.
func test_the_quit_note_names_the_level_quitting_restores() -> void:
	game.start_run()
	battle._gain_exp(game.hero.exp_to_next() * 3)
	assert_gt(game.hero.lv, 1)
	game.pause()
	game.pause_menu.activate(&"quit")
	assert_string_contains(game.pause_menu._note.text, "restarts stage 1 at LV 1.")


# Review F3: the note kept the prompts of the device it opened on.
func test_the_pause_note_follows_the_device_in_use() -> void:
	game.start_run()
	game.pause()
	Settings.last_device = Settings.Device.PAD
	Settings.device_changed.emit()
	assert_string_contains(game.pause_menu._note.text, "A select, B resume")
	Settings.last_device = Settings.Device.TOUCH
	Settings.device_changed.emit()
	assert_string_contains(game.pause_menu._note.text, "Tap a row")


# --- Board <-> battle wiring ------------------------------------------------


func test_clear_scores_and_sends_orbs_to_the_hero() -> void:
	game.start_run()
	game._on_board_cleared(
		{
			"size": 3,
			"chain": 1,
			"pos": Vector2(40, 40),
			"colors": {0: 3},
			"tiles":
			[
				{"color": 0, "pos": Vector2(20, 20), "delay": 0.0},
				{"color": 0, "pos": Vector2(60, 20), "delay": 0.0},
				{"color": 0, "pos": Vector2(100, 20), "delay": 0.0}
			]
		}
	)
	assert_eq(game.score, 30)
	assert_eq(battle.orbs_in_flight(), 3)


func test_enemy_heavy_attack_puts_garbage_on_the_board() -> void:
	game.start_run()
	battle.garbage_attack.emit(4, 0)
	assert_eq(board.pending.map(func(p: Dictionary) -> int: return p["w"]), [4])


func test_a_chain_in_a_heavy_windup_counters_it_and_says_so() -> void:
	game.start_run()
	battle.step(Battle.WALK_TIME + 0.05)
	var e := battle.enemy
	e.attacks = e.garbage_every - 1
	e.clock = e.every - 0.2
	game._on_board_cleared({"size": 3, "chain": 2, "pos": Vector2.ZERO, "colors": {}, "tiles": []})
	assert_eq(
		(
			board
			. _popups[-1]["text"]
			. split(
				"
"
			)[1]
		),
		"COUNTER!"
	)
	for i in 60:
		battle.step(1.0 / 60.0)
	assert_eq(board.pending.size(), 0, "the heavy hit never sent garbage")


func test_the_board_shows_the_coming_hit() -> void:
	game.start_run()
	battle.step(Battle.WALK_TIME + 0.05)
	battle.enemy.clock = battle.enemy.every * 0.5
	game._process(0.0)
	assert_true(board.threat["active"])
	assert_almost_eq(board.threat["frac"], 0.5, 0.01)
	game.show_menu()
	game._process(0.0)
	assert_false(board.threat["active"], "no threat line off-stage")


func test_garbage_ignored_when_not_playing() -> void:
	game.start_run()
	top_out_board()
	battle.garbage_attack.emit(4, 0)
	assert_eq(board.pending.size(), 0)


# --- Failing and retrying ---------------------------------------------------


func test_board_top_out_fails_the_stage() -> void:
	game.start_run()
	top_out_board()
	assert_eq(game.screen, game.Screen.FAILED)
	assert_string_contains(game.get_node("HUD/Banner").text, "topped out")
	assert_false(battle.active, "battle stops too")


func test_hero_ko_fails_and_retry_restores_the_snapshot() -> void:
	game.start_run()
	game.score = 0
	step_battle(Battle.WALK_TIME + 0.1)
	battle.hero.add_exp(5)
	game.score = 500
	battle.hero.hp = 1
	battle.enemy.every = 0.05
	step_battle(0.1)
	assert_eq(game.screen, game.Screen.FAILED)
	game._lock = 0.0
	press(&"restart")
	assert_eq(game.screen, game.Screen.PLAY)
	assert_eq([game.hero.hp, game.hero.xp, game.score], [100, 0, 0], "back to stage-start state")
	assert_eq(battle.hero, game.hero)


func test_input_lock_ignores_keys_right_after_a_stage_ends() -> void:
	game.start_run()
	top_out_board()
	press(&"restart")
	assert_eq(game.screen, game.Screen.FAILED, "R ignored during the lock")


# --- Clearing stages ----------------------------------------------------------


func test_stage_clear_then_space_starts_stage_two_faster() -> void:
	game.start_run()
	clear_stage()
	assert_eq(game.screen, game.Screen.STAGE_CLEAR)
	var atk: int = game.hero.atk
	game._lock = 0.0
	game.hero.skill_points = 0
	press(&"swap")
	assert_eq([game.stage, game.screen], [2, game.Screen.PLAY])
	assert_eq(board.level, Campaign.STAGES[1]["level"])
	assert_eq(game.hero.atk, atk, "hero carries over")


func test_enemy_kills_add_score() -> void:
	game.start_run()
	clear_stage()
	assert_eq(game.score, Campaign.STAGES[0]["foes"].size() * game.ENEMY_BONUS)


func test_victory_after_the_last_stage_and_r_starts_a_new_run() -> void:
	game.start_run()
	for s in Campaign.stage_count():
		clear_stage()
		if game.screen == game.Screen.STAGE_CLEAR:
			game._lock = 0.0
			press(&"swap")
		if game.screen == game.Screen.SKILLS:
			game.skill_tree.close()
	assert_eq(game.screen, game.Screen.VICTORY)
	assert_eq(game.stage, Campaign.stage_count())
	game._lock = 0.0
	press(&"restart")
	pick_hero()
	assert_eq([game.screen, game.stage, game.hero.lv], [game.Screen.PLAY, 1, 1])


func test_best_progress_is_saved_and_loaded() -> void:
	game.start_run()
	clear_stage()
	game.best = {}
	game.load_best()
	assert_eq(game.best["stage"], 1)
	assert_eq(game.best["score"], game.score)


# --- Settings ---------------------------------------------------------------


func test_settings_are_pushed_to_board_and_battle() -> void:
	Settings.set_option("easy_mode", true)
	Settings.set_option("reduce_flashing", true)
	Settings.set_option("reduce_motion", true)
	Settings.set_option("raise_toggle", true)
	assert_eq(board.rise_mult, Settings.EASY_RISE_MULT)
	assert_eq(battle.damage_mult, Settings.EASY_DAMAGE_MULT)
	assert_true(board.reduce_flashing)
	assert_true(battle.reduce_flashing)
	assert_true(battle.reduce_motion)
	assert_true(board.raise_toggle)


func test_easy_mode_slows_the_next_stage() -> void:
	Settings.set_option("easy_mode", true)
	game.start_run()
	assert_almost_eq(board.rise_time, StackBoard.RISE_START * Settings.EASY_RISE_MULT, 0.001)


# Review F1: prompts named default keys after a remap.
func test_prompts_follow_remapped_keys() -> void:
	Settings.rebind(&"restart", KEY_T)
	Settings.rebind(&"swap", KEY_F)
	game.start_run()
	game._on_board_topped_out()
	var banner: String = game.get_node("HUD/Banner").text
	assert_string_contains(banner, "T  retry")
	assert_false(banner.contains("R  retry"))
	var help: String = game.get_node("HUD/Side/Help").text
	assert_string_contains(help, "F  swap")
	game.show_menu()
	assert_string_contains(game.get_node("HUD/Menu/MenuHint").text, "F select")
	Settings.rebind(&"cursor_up", KEY_I)
	assert_string_contains(game.get_node("HUD/Menu/MenuHint").text, "I/Down choose")


func test_stage_clear_prompt_follows_remapped_swap() -> void:
	Settings.rebind(&"swap", KEY_F)
	game.start_run()
	clear_stage()
	assert_string_contains(game.get_node("HUD/Banner").text, "F  continue")


# Re-review R1: holding stage_cleared for orbs left the board rising, so the
# stack could top out after the boss was already dead.
func test_stack_cannot_top_out_after_the_last_foe_falls() -> void:
	game.start_run()
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	step_battle(2.0)
	BoardBuilder.setup(board, [])
	BoardBuilder.fill_no_match(board, 0)
	board.stop_timer = 0.0
	board.rise_offset = StackBoard.CELL
	board.grace_timer = 1.0
	var widths: Array[int] = [3]
	board.receive_garbage(widths)
	battle._hit_enemy(999999, Color.WHITE)
	assert_true(board.pending.is_empty(), "queued garbage is cancelled once the stage is won")
	battle.feed([{"color": StackBoard.Kind.HEART, "pos": Vector2(480, 300), "delay": 0.8}], 1)
	for i in 300:
		board.step(1.0 / 60.0)
		battle.step(1.0 / 60.0)
		if game.screen != game.Screen.PLAY:
			break
	assert_eq(game.screen, game.Screen.STAGE_CLEAR)


# --- Campaign: skill points, run save ---------------------------------------


func test_stage_clear_with_a_point_opens_the_skill_tree_first() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	assert_string_contains(game.get_node("HUD/Banner").text, "Skill point ready!")
	game._lock = 0.0
	press(&"swap")
	assert_eq(game.screen, game.Screen.SKILLS)
	assert_true(game.skill_tree.visible)
	assert_same(game.skill_tree.hero, game.hero, "the tree edits the live hero")
	game.skill_tree.branch = 0
	game.skill_tree.tier = 1
	assert_true(game.skill_tree.learn_selected())
	game.skill_tree.close()
	assert_eq([game.stage, game.screen], [2, game.Screen.PLAY])
	assert_true(game.hero.has_skill(&"rage"))
	assert_eq(battle.stage_info()["area_name"], Campaign.AREAS[Campaign.STAGES[1]["area"]]["name"])
	assert_eq(board.level, Campaign.STAGES[1]["level"])


func test_stage_clear_without_points_goes_straight_on() -> void:
	game.start_run()
	clear_stage()
	game.hero.skill_points = 0
	game._lock = 0.0
	press(&"swap")
	assert_eq([game.stage, game.screen], [2, game.Screen.PLAY])


func test_unspent_points_carry_over() -> void:
	game.start_run()
	clear_stage()
	game.hero.skill_points = 2
	game._lock = 0.0
	press(&"swap")
	game.skill_tree.close()
	assert_eq(game.hero.skill_points, 2)
	assert_eq(game.screen, game.Screen.PLAY)


func test_retry_keeps_skills_learned_before_the_stage() -> void:
	game.start_run()
	clear_stage()
	game.hero.skill_points = 1
	game._lock = 0.0
	press(&"swap")
	game.skill_tree.learn_selected()
	game.skill_tree.close()
	var learned: Array = game.hero.skills.keys()
	assert_eq(learned.size(), 1)
	game.hero.skills[&"made_up_mid_stage"] = true
	game._on_hero_defeated()
	game._lock = 0.0
	press(&"restart")
	assert_eq(game.hero.skills.keys(), learned)


func test_level_up_to_a_multiple_of_five_announces_the_point() -> void:
	game.start_run()
	game.hero.skill_points = 1  # The point the level-up earned.
	game._on_leveled_up(5, 1)
	assert_string_contains(game.get_node("HUD/Side/Message").text, "Skill point earned")
	game._on_leveled_up(6, 0)
	assert_false(game.get_node("HUD/Side/Message").text.contains("Skill point"))


func test_run_is_saved_and_continue_resumes_it() -> void:
	assert_eq(game.menu_items(), [&"new", &"dual", &"options"] as Array[StringName], "no save yet")
	game.start_run()
	game.hero.skills[&"fortify"] = true
	game.hero.skill_points = 1
	clear_stage()  # The run is saved here, for the start of stage 2.
	var lv: int = game.hero.lv
	var score: int = game.score
	game.show_menu()
	game._lock = 0.0
	assert_eq(game.menu_items()[0], &"continue")
	assert_string_contains(game.get_node("HUD/Menu/Continue").text, "stage 2")
	assert_true(game.get_node("HUD/Menu/Continue").visible)
	game.hero = Hero.new()
	game.score = 0
	game.menu_index = 0
	press(&"swap")
	assert_eq(game.screen, game.Screen.SKILLS, "a point from the clear is offered first")
	game.skill_tree.close()
	assert_eq([game.stage, game.screen, game.score], [2, game.Screen.PLAY, score])
	assert_eq(game.hero.lv, lv)
	assert_true(game.hero.has_skill(&"fortify"))


func test_victory_deletes_the_run_save() -> void:
	game.start_run()
	assert_false(game.load_run().is_empty())
	game.stage = Campaign.stage_count()
	game._on_stage_cleared()
	assert_eq(game.screen, game.Screen.VICTORY)
	assert_true(game.load_run().is_empty())
	game.show_menu()
	assert_false(game.get_node("HUD/Menu/Continue").visible)


func test_a_damaged_run_save_is_ignored() -> void:
	for data: Variant in ["junk", {"stage": 99, "score": 0, "hero": {}}, {"stage": "2"}]:
		var f := FileAccess.open(TEST_RUN, FileAccess.WRITE)
		f.store_var(data)
		f = null
		assert_true(game.load_run().is_empty(), str(data))
		assert_false(game.continue_run())
	assert_eq(game.menu_items(), [&"new", &"dual", &"options"] as Array[StringName])


func test_options_return_keeps_the_cursor_on_options_with_a_save() -> void:
	game.start_run()
	game.show_menu()
	game.menu_index = game.menu_items().find(&"options")
	press(&"swap")
	assert_eq(game.screen, game.Screen.OPTIONS)
	game.options_menu.close()
	assert_eq(game.menu_items()[game.menu_index], &"options")


# Review F1: the Space that leaves STAGE_CLEAR plus one more spent the point
# on whatever skill the tree opened on.
func test_mashing_space_through_the_clear_does_not_spend_the_point() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	game._lock = 0.0
	press(&"swap")
	assert_eq(game.screen, game.Screen.SKILLS)
	var ev := InputEventAction.new()
	ev.action = &"swap"
	ev.pressed = true
	game.skill_tree._unhandled_input(ev)
	assert_eq(game.hero.skill_points, 1, "a press right after opening is ignored")
	assert_true(game.hero.skills.is_empty())


# Review F2: one EXP gain from LV 4 to LV 6 earned a point but the message
# only checked the final level.
func test_jumping_past_a_fifth_level_still_announces_the_point() -> void:
	game.start_run()
	game.hero.add_exp(Hero._total_for(3))
	assert_eq(game.hero.lv, 4)
	battle._gain_exp(Hero._total_for(5) - game.hero.xp)
	assert_eq([game.hero.lv, game.hero.skill_points], [6, 1])
	assert_string_contains(game.get_node("HUD/Side/Message").text, "Skill point earned")


# User decision (review F4): Esc in the skill tree goes to the menu, and what
# was learned is saved, so Continue resumes with it.
func test_esc_in_the_skill_tree_goes_to_the_menu_and_keeps_learned_skills() -> void:
	game.start_run()
	game.hero.skill_points = 1
	clear_stage()
	game._lock = 0.0
	press(&"swap")
	var tree: SkillTree = game.skill_tree
	tree._lock = 0.0
	assert_eq(tree.selected(), &"rage")
	assert_string_contains(tree.get_node("Continue").text, "Stage 2")
	tree.learn_selected()
	var ev := InputEventAction.new()
	ev.action = &"back"
	ev.pressed = true
	tree._unhandled_input(ev)
	assert_eq(game.screen, game.Screen.MENU)
	assert_false(board.active, "no stage started behind the menu")
	var run: Dictionary = game.load_run()
	assert_eq(run["stage"], 2)
	assert_true((run["heroes"][0] as Hero).has_skill(&"rage"))
	assert_true(game.continue_run())
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 2], "no points left: straight in")
	assert_true(game.hero.has_skill(&"rage"))


# User decision (review F3): New run asks before replacing a saved run.
func test_new_run_asks_before_replacing_a_saved_run() -> void:
	game.start_run()
	clear_stage()
	game.show_menu()
	game._lock = 0.0
	game.menu_index = game.menu_items().find(&"new")
	press(&"swap")
	assert_eq(game.screen, game.Screen.MENU, "first press only asks")
	assert_string_contains(game.get_node("HUD/Menu/Start").text, "Replace saved run?")
	assert_eq(game.load_run()["stage"], 2, "save untouched")
	press(&"back")
	assert_eq(game.screen, game.Screen.MENU, "Esc cancels and stays on the menu")
	assert_false(game.confirm_new)
	press(&"swap")
	press(&"cursor_down")
	assert_false(game.confirm_new, "moving away cancels too")
	press(&"cursor_up")
	press(&"swap")
	press(&"swap")
	pick_hero()
	assert_eq([game.screen, game.stage], [game.Screen.PLAY, 1], "second press confirms")


func test_new_run_without_a_save_starts_at_once() -> void:
	game.clear_run()
	game.show_menu()
	game._lock = 0.0
	game.menu_index = game.menu_items().find(&"new")
	press(&"swap")
	pick_hero()
	assert_eq(game.screen, game.Screen.PLAY)


# Review round 2, pre-existing: Esc from a stage-end banner skipped its lock,
# but the lock kept blocking the menu afterwards.
func test_menu_answers_at_once_after_esc_from_a_stage_banner() -> void:
	game.start_run()
	clear_stage()
	assert_gt(game._lock, 0.0, "the banner is still locked")
	press(&"back")
	assert_eq(game.screen, game.Screen.MENU)
	game.menu_index = game.menu_items().find(&"options")
	press(&"swap")
	assert_eq(game.screen, game.Screen.OPTIONS, "the menu took the press")


# Web: losing focus (tab hidden, click outside the iframe) pauses in place.
func test_losing_focus_pauses_the_stage_and_swap_resumes() -> void:
	game.start_run()
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(game.screen, game.Screen.PAUSED)
	assert_false(board.active, "the stack stops")
	assert_false(battle.active, "the fight stops")
	assert_true(game.pause_menu.visible)
	assert_false(game.get_node("HUD/Banner").visible, "the pause menu, not the banner")
	assert_string_contains(game.pause_menu._buttons[0].text, "Resume")
	assert_string_contains(game.pause_menu._note.text, "Space select, Esc resume")
	press(&"swap")
	assert_eq(game.screen, game.Screen.PLAY)
	assert_true(board.active and battle.active)
	assert_false(game.get_node("HUD/Banner").visible)


func test_pause_only_happens_during_play_and_esc_resumes() -> void:
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(game.screen, game.Screen.MENU, "nothing to pause on the menu")
	assert_false(game.pause_menu.visible)
	game.start_run()
	game.pause()
	press(&"back")
	assert_eq(game.screen, game.Screen.PLAY)


# --- Classes, modes and unlocks ---------------------------------------------


func test_dual_mode_is_locked_until_the_first_win_and_says_how_to_open_it() -> void:
	var dual: Button = game.get_node("HUD/Menu/Dual")
	assert_string_contains(dual.text, "? Mode")
	assert_string_contains(dual.text, "locked", "the lock is in words, not just dimmed")
	game.menu_index = game.menu_items().find(&"dual")
	game._update_menu()
	var tip: Label = game.get_node("HUD/MenuTip/Text")
	assert_true(game.get_node("HUD/MenuTip").visible or game.screen == game.Screen.MENU)
	assert_string_contains(tip.text, "Beat Normal Mode once")
	press(&"swap")
	assert_eq(game.screen, game.Screen.MENU, "a locked mode goes nowhere")
	assert_ne(game.screen, game.Screen.CLASS_SELECT)
	game.profile.record_normal_win(Classes.KNIGHT)
	game._update_menu()
	assert_string_contains(dual.text, "Dual Mode")
	assert_false(tip.text.contains("Beat Normal"), "the tip now describes the mode")


func test_hovering_a_menu_row_selects_it_and_shows_its_tip() -> void:
	game._on_menu_row_hovered(&"dual")
	assert_eq(game.menu_items()[game.menu_index], &"dual")
	assert_string_contains(game.get_node("HUD/MenuTip/Text").text, "Beat Normal Mode once")


func test_tapping_the_locked_row_shows_the_tip_and_stays() -> void:
	game._on_menu_row_pressed(&"dual")
	assert_eq(game.screen, game.Screen.MENU)
	assert_string_contains(game.get_node("HUD/MenuTip/Text").text, "Beat Normal Mode once")


func test_class_select_starts_the_run_as_the_picked_class() -> void:
	game.profile.record_normal_win(Classes.KNIGHT)  # The Mage is open.
	game.menu_index = game.menu_items().find(&"new")
	press(&"swap")
	pick_hero(Classes.MAGE)
	assert_eq(game.screen, game.Screen.PLAY)
	assert_eq(game.hero.role, Classes.MAGE)
	assert_eq(battle.party[0].sprite, Classes.info(Classes.MAGE)["sprite"], "looks the part")
	assert_eq(game.hero.mag, Classes.stats(Classes.MAGE, 1)["mag"])


func test_locked_classes_cannot_be_picked() -> void:
	game.menu_index = game.menu_items().find(&"new")
	press(&"swap")
	var select: ClassSelect = game.class_select
	select._lock = 0.0
	for role in [Classes.MAGE, Classes.HEALER, Classes.ROGUE, Classes.MECHA]:
		select.index = Classes.ROSTER.find(role)
		assert_false(select.pick(), "%s is locked" % role)
		assert_eq(select.state_text(role), "LOCKED")
	assert_eq(game.screen, game.Screen.CLASS_SELECT)
	select.index = Classes.ROSTER.find(Classes.MAGE)
	select._refresh()
	assert_string_contains(select.get_node("Detail").text, "Beat Normal Mode once")


func test_back_from_class_select_returns_to_the_menu() -> void:
	game.menu_index = game.menu_items().find(&"new")
	press(&"swap")
	game.class_select.go_back()
	assert_eq(game.screen, game.Screen.MENU)
	assert_eq(game.menu_items()[game.menu_index], &"new")


func test_winning_records_the_class_and_announces_unlocks() -> void:
	game.start_run(Classes.KNIGHT)
	game.stage = Campaign.stage_count()
	game._on_stage_cleared()
	var banner: String = game.get_node("HUD/Banner").text
	assert_string_contains(banner, "Unlocked: Mage, Dual Mode!")
	var saved := Profile.load_from(game.profile_path)
	assert_eq(saved.normal_wins, 1)
	assert_eq(saved.wins_by_class.get(Classes.KNIGHT, 0), 1)
	assert_true(saved.unlocked(Classes.MAGE))


func test_continue_resumes_the_class() -> void:
	game.profile.dual_played = true  # The Healer is open.
	game.start_run(Classes.HEALER)
	clear_stage()
	game.show_menu()
	assert_string_contains(game.get_node("HUD/Menu/Continue").text, "Healer")
	game.hero = Hero.new()
	assert_true(game.continue_run())
	assert_eq(game.hero.role, Classes.HEALER)


func test_a_save_from_before_classes_is_ignored() -> void:
	var f := FileAccess.open(TEST_RUN, FileAccess.WRITE)
	f.store_var({"stage": 2, "score": 10, "hero": Hero.new().to_dict()})
	f = null
	assert_true(game.load_run().is_empty())
	assert_eq(game.menu_items()[0], &"new", "no Continue")


func test_board_and_battle_run_at_the_game_speed() -> void:
	game.start_run()
	assert_eq(board.speed, Campaign.GAME_SPEED)
	assert_eq(battle.speed, Campaign.GAME_SPEED)


# Review F1: R on the Victory banner restarted as a Knight, whatever class
# had won. A new run goes through class select, with the new unlocks.
func test_new_run_from_victory_opens_class_select() -> void:
	game.profile.record_normal_win(Classes.KNIGHT)
	game.start_run(Classes.MAGE)
	game.stage = Campaign.stage_count()
	game._on_stage_cleared()
	game._lock = 0.0
	press(&"restart")
	assert_eq(game.screen, game.Screen.CLASS_SELECT)
	assert_eq(game.class_select.focused(), Classes.MAGE, "opens on the class that won")
	assert_true(game.profile.unlocked(Classes.HEALER), "two wins: the Healer is open")


# Review F3: a run save whose version is not a number threw a script error
# on every menu refresh instead of being ignored.
func test_a_run_save_with_a_text_version_is_ignored() -> void:
	var f := FileAccess.open(TEST_RUN, FileAccess.WRITE)
	f.store_var({"version": "2", "stage": 2, "score": 1, "heroes": [Hero.new().to_dict()]})
	f = null
	assert_true(game.load_run().is_empty())
	assert_eq(game.menu_items()[0], &"new")


# --- Combat panel -----------------------------------------------------------


func test_the_combat_panel_follows_the_live_fight() -> void:
	game.start_run()
	game._process(0.0)
	var panel: CombatPanel = game.combat_panel
	assert_same(panel.hero, game.hero)
	assert_same(panel.battle, battle)
	assert_true(panel.fighting)
	game.show_menu()
	game._process(0.0)
	assert_false(panel.fighting, "no foe or feed off the stage")


func test_the_combat_panel_sits_beside_the_board_not_over_it() -> void:
	var panel: Rect2 = game.combat_panel.get_global_rect()
	var well := Rect2(board.global_position, Vector2(StackBoard.COLS, StackBoard.ROWS) * 40.0)
	assert_false(panel.intersects(well), "%s clear of the well %s" % [panel, well])
	assert_lte(panel.end.y, battle.position.y, "above the battle strip")
	# Review 1b: the oldest feed row hung below the panel's edge.
	var last := CombatPanel.feed_baseline(CombatFeed.SIZE - 1)
	assert_lte(last + ThemeDB.fallback_font.get_descent(15), panel.size.y, "last feed row inside")
