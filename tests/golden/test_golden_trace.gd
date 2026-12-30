extends GutTest
## Golden trace for tools/golden.sh (not in tools/test.sh's suites). The duo
## bot plays the first two stages of a run as three pairs (every class at
## least once) on fixed seeds, spending points on the party trees as they
## come; every half second both boards, the battle (foe, heroes, buffs, orbs)
## and the score fold into a running hash, printed once per stage:
##   TRACE <left>+<right> seed <n> stage <n> screen <n> frames <n> hash <hex>
## Two trees that print the same lines played the same game, frame by frame.
## It drives the game as the balance sim does, so it runs on older commits too.

const MAIN := preload("res://game/main.tscn")
const DUO_BOT := preload("res://tests/helpers/duo_bot.gd")
const DT: float = 1.0 / 60.0
const SEEDS: Array[int] = [3003, 11]
const STAGES: int = 2
const STAGE_FRAMES: int = 60 * 150
const SAMPLE_EVERY: int = 30
const PAIRS: Array = [
	[Classes.KNIGHT, Classes.MAGE],
	[Classes.HEALER, Classes.ROGUE],
	[Classes.MECHA, Classes.KNIGHT],
]

var game: Node2D
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_golden.cfg"
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_golden.save"
	game.run_path = "user://test_run_golden.save"
	game.profile_path = "user://test_profile_golden.save"
	add_child_autofree(game)
	game.set_process(false)
	for b: StackBoard in game.boards:
		b.set_process(false)
	game.battle.set_process(false)


func after_each() -> void:
	Sound.stop_all()
	for b: StackBoard in game.boards:
		b.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_golden.cfg",
		"user://test_quest_golden.save",
		"user://test_run_golden.save",
		"user://test_profile_golden.save",
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Everything a player could see or that decides what comes next, as text.
func state() -> String:
	var b: Battle = game.battle
	var parts: Array[String] = [str(game.score), str(b.phase)]
	for board: StackBoard in game.boards:
		parts.append(str(board.snapshot()))
	if b.enemy != null:
		var e := b.enemy
		parts.append(
			(
				"%d/%d %.4f %.4f %d %d %d"
				% [e.hp, e.max_hp, e.clock, e.frost, e.attacks, e.target, e.break_pts]
			)
		)
		parts.append(str(e.buffs.ids()))
	for m: PartyMember in b.party:
		var h := m.hero
		parts.append("%d/%d %d %d %d" % [h.hp, h.max_hp, h.lv, h.xp, m.charge])
		parts.append(str(m.buffs.ids()))
	parts.append(str(b.orbs_in_flight()))
	return "|".join(parts)


## Spends each hero's points on the first skill it can learn, tree by tree as
## the game opens them (as tests/slow/test_dual_slow.gd does). The party trees
## are read by constant name, so the trace runs on trees from before D-026's
## cleanup too (DUAL_TREES and DUAL_TIERS then; TREES and TIERS since).
func spend_points() -> void:
	var consts := (Skills as Script).get_script_constant_map()
	var trees: Array = consts.get("DUAL_TREES", consts.get("TREES"))
	var depth: int = consts.get("DUAL_TIERS", consts.get("TIERS"))
	game._lock = 0.0
	game._banner_action()
	while game.screen == game.Screen.SKILLS:
		var h: Hero = game.skill_tree.hero
		while h.skill_points > 0:
			var picked := false
			for t in range(1, depth + 1):
				for br: int in trees:
					if not picked and Skills.learn(h, Skills.at(h.role, br, t)):
						picked = true
			if not picked:
				break
		game.skill_tree.close()


func play(pair: Array, run_seed: int) -> void:
	seed(run_seed)
	game.start_run(pair[0], pair[1])
	for h: Hero in game.heroes:  # Enough points to learn a skill each stage.
		h.skill_points = 1
	var duo: Node = DUO_BOT.new()
	add_child_autofree(duo)
	for n in range(1, STAGES + 1):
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
				h = hash(str(h) + state())
		gut.p(
			(
				"TRACE %s+%s seed %d stage %d screen %d frames %d hash %x"
				% [pair[0], pair[1], run_seed, n, game.screen, f, h]
			)
		)
		if game.screen != game.Screen.STAGE_CLEAR:
			return
		for hero: Hero in game.heroes:
			hero.skill_points += 1
		spend_points()


func test_trace_pairs() -> void:
	for pair: Array in PAIRS:
		for s in SEEDS:
			play(pair, s)
	pass_test("traced")
