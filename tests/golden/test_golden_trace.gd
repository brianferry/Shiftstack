# gdlint: disable=max-public-methods
extends GutTest
## Golden trace for tools/golden.sh (not in tools/test.sh's suites). The
## autoplay bot plays the first two stages as each class on fixed seeds; every
## half second the board's grid, the battle (foe, heroes, buffs, orbs) and the
## score fold into a running hash, printed once per stage:
##   TRACE <class> seed <n> stage <n> screen <n> frames <n> hash <hex>
## Two trees that print the same lines played the same game, frame by frame.
## A Dual pair plays too, with its Team skills learned (Taunt, Frostbind).
## It drives the game as the balance sim does, so it runs on older commits too.

const MAIN := preload("res://game/main.tscn")
const BOT := preload("res://tests/helpers/autoplay_bot.gd")
const DUO_BOT := preload("res://tests/helpers/duo_bot.gd")
const DT: float = 1.0 / 60.0
const SEEDS: Array[int] = [3003, 11]
const STAGES: int = 2
const STAGE_FRAMES: int = 60 * 150
const SAMPLE_EVERY: int = 30

var game: Node2D
var bot: Node
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_golden.cfg"
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_golden.save"
	game.run_path = "user://test_run_golden.save"
	game.dual_run_path = "user://test_run_dual_golden.save"
	game.profile_path = "user://test_profile_golden.save"
	add_child_autofree(game)
	for n: Node in [game.board, game.battle, game]:
		n.set_process(false)
	bot = BOT.new()
	bot.board = game.board
	bot.set_process(false)
	add_child_autofree(bot)


func after_each() -> void:
	Sound.stop_all()
	game.board.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_golden.cfg",
		"user://test_quest_golden.save",
		"user://test_run_golden.save",
		"user://test_run_dual_golden.save",
		"user://test_profile_golden.save",
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Everything a player could see or that decides what comes next, as text.
func state() -> String:
	var b: Battle = game.battle
	var parts: Array[String] = [str(game.board.snapshot()), str(game.score), str(b.phase)]
	if b.enemy != null:
		var e := b.enemy
		parts.append(
			"%d/%d %.4f %.4f %d %d" % [e.hp, e.max_hp, e.clock, e.frost, e.attacks, e.target]
		)
		parts.append(str(e.buffs.ids()))
	for m: PartyMember in b.party:
		var h := m.hero
		parts.append("%d/%d %d %d %d" % [h.hp, h.max_hp, h.lv, h.xp, m.charge])
		parts.append(str(m.buffs.ids()))
	parts.append(str(b.orbs_in_flight()))
	return "|".join(parts)


func spend_points() -> void:
	var role: StringName = game.hero.role
	while game.hero.skill_points > 0:
		var picked := false
		for t in range(1, Skills.TIERS + 1):
			for br in Skills.branches(role):
				if not picked and Skills.learn(game.hero, Skills.at(role, br, t)):
					picked = true
		if not picked:
			break
	game.skill_tree.close()


func play(role: StringName, run_seed: int) -> void:
	seed(run_seed)
	bot.enabled = true
	bot.difficulty = 1
	game.start_run(role)
	for n in range(1, STAGES + 1):
		bot.reset()
		var h := hash("")
		var f := 0
		while f < STAGE_FRAMES and game.screen == game.Screen.PLAY:
			f += 1
			bot._process(DT)
			if game.board.active:
				game.board.step(DT)
			if game.battle.active:
				game.battle.step(DT)
			if f % SAMPLE_EVERY == 0:
				h = hash(str(h) + state())
		gut.p(
			(
				"TRACE %s seed %d stage %d screen %d frames %d hash %x"
				% [role, run_seed, n, game.screen, f, h]
			)
		)
		if game.screen != game.Screen.STAGE_CLEAR:
			return
		game.stage += 1  # As tests/slow/test_balance_slow.gd moves on.
		game._advance()
		if game.screen == game.Screen.SKILLS:
			spend_points()


## Plays stage 1 of a Dual run as Knight + Mage with Taunt and Frostbind,
## the duo bot switching boards, hashing both boards and the battle.
func play_dual(run_seed: int) -> void:
	seed(run_seed)
	bot.enabled = false
	game.start_run(Classes.KNIGHT, Classes.MAGE)
	game.heroes[0].skills[&"taunt"] = true
	game.heroes[1].skills[&"frostbind"] = true
	var duo: Node = DUO_BOT.new()
	add_child_autofree(duo)
	duo.setup(game, 1)
	var h := hash("")
	var f := 0
	while f < STAGE_FRAMES and game.screen == game.Screen.PLAY:
		f += 1
		duo.step(DT)
		for b: StackBoard in game.boards:
			if b.active:
				b.step(DT)
		if game.battle.active:
			game.battle.step(DT)
		game._process(DT)
		if f % SAMPLE_EVERY == 0:
			h = hash(str(h) + str(game.boards[1].snapshot()) + state())
	gut.p("TRACE dual seed %d stage 1 screen %d frames %d hash %x" % [run_seed, game.screen, f, h])
	for b: StackBoard in game.boards:
		b.reset(1)


func test_trace_every_class() -> void:
	for role: StringName in Classes.ROSTER:
		for s in SEEDS:
			play(role, s)
	pass_test("traced")


func test_trace_a_dual_pair() -> void:
	for s in SEEDS:
		play_dual(s)
	pass_test("traced")
