extends Node2D
## Shiftstack puzzle adventure: boards feed heroes who fight through a short
## campaign (see Campaign). Wires board clears into the battle, enemy attacks
## back into garbage, pushes player settings down to both, and runs the menu,
## class select, options, skill tree, stage clear, failure, best progress, the
## run saves (Saves) and the profile (wins and unlocks). Normal Mode is one
## class on one board. Dual Mode, open after the first Normal win, is two
## classes on two boards at once: the player controls one board at a time
## (`focused`) while the other keeps rising.

enum Screen { MENU, PLAY, STAGE_CLEAR, FAILED, VICTORY, OPTIONS, SKILLS, PAUSED, CLASS_SELECT }

const ENEMY_BONUS: int = 100  ## Score per enemy, times the stage number.
const MESSAGE_TIME: float = 1.6
const INPUT_LOCK: float = 0.8  ## Ignore menu keys briefly after a stage ends.
const DEFAULT_SAVE_PATH: String = "user://quest.save"
const DEFAULT_RUN_PATH: String = "user://run.save"
const DEFAULT_DUAL_RUN_PATH: String = "user://run_dual.save"
const DEFAULT_PROFILE_PATH: String = "user://profile.save"
const BG_COLOR := Color("#14161c")
const DIM_TEXT := Color(0.6, 0.6, 0.65)
const ACTIVE_COLOR := Color(1, 0.87, 0.23)
## Screens drawn over the play field: no side panel or legend under them.
const OVERLAY_SCREENS: Array[Screen] = [
	Screen.MENU, Screen.OPTIONS, Screen.SKILLS, Screen.CLASS_SELECT
]
const PANEL_TEXT := Color(0.85, 0.85, 0.9)
## The touch buttons sit in the battle strip's bottom corners, clear of the
## heroes in both modes.
const TOUCH_RAISE_POS := Vector2(872, 632)
const TOUCH_MENU_POS := Vector2(8, 632)
## Where the boards sit: one beside the side cards, or two either side of
## Dual Mode's centre column.
const NORMAL_BOARD_POS := Vector2(360, 28)
const DUAL_BOARD_POS: Array[Vector2] = [Vector2(60, 40), Vector2(660, 40)]
## The pause menu's top centre.
const PAUSE_MENU_POS := Vector2(480, 120)
const BOARD_NAMES: Array[String] = ["left board", "right board"]
const LEGEND: Array[String] = ["Strike (ATK)", "Heal", "Frost: stalls foe", "Thorn: poison", "EXP"]
## Side-panel help after the controls line, which _refresh_prompts() writes
## for the device in use.
const HELP_TEXT: String = (
	"Match 3+ to feed your hero. Chain or clear\n" + "4+ to break foes and counter heavy hits."
)
## Tile kind -> sound when its orb reaches the hero.
const ORB_SOUNDS: Dictionary = {
	StackBoard.Kind.SWORD: &"strike",
	StackBoard.Kind.HEART: &"heal",
	StackBoard.Kind.FROST: &"frost",
	StackBoard.Kind.LEAF: &"thorn",
	StackBoard.Kind.STAR: &"exp",
}

var screen: Screen = Screen.MENU
var menu_index: int = 0
## True while Normal or Dual Mode is asking to replace that mode's saved run
## (Swap again confirms).
var confirm_new: bool = false
var stage: int = 1
var score: int = 0
## True while the run is a Dual Mode run (two heroes, two boards).
var dual: bool = false
## The run's heroes, left board first: one in Normal Mode, two in Dual.
var heroes: Array[Hero] = [Hero.new()]
## The first hero (the only one in Normal Mode).
var hero: Hero:
	get:
		return heroes[0]
	set(value):
		heroes[0] = value
## The board (and hero) the player controls in Dual Mode: 0 left, 1 right.
var focused: int = 0
## Wins and unlocks, saved at profile_path.
var profile: Profile = Profile.new()
## Best Normal progress: {"stage": highest stage cleared, "score": best score}
var best: Dictionary = {"stage": 0, "score": 0}
## Where best progress is saved. Tests point this at a throwaway file.
var save_path: String = DEFAULT_SAVE_PATH
## Where the Normal and Dual runs in progress are saved between stages. Tests
## point these at throwaway files (before the scene enters the tree).
var run_path: String = DEFAULT_RUN_PATH
var dual_run_path: String = DEFAULT_DUAL_RUN_PATH
## Where the profile is saved. Tests point this at a throwaway file (before
## the scene enters the tree).
var profile_path: String = DEFAULT_PROFILE_PATH
## On-screen touch buttons, shown only while the player is using touch.
var raise_button: TouchScreenButton
var menu_button: TouchScreenButton
## The pause menu over a stage (Resume, Retry, Quit to menu).
var pause_menu: PauseMenu

## The banner's headline; its key prompts are added by _refresh_banner().
var _banner_head: String = ""
var _stage_heroes: Array[Hero] = []
var _stage_score: int = 0
var _message_timer: float = 0.0
var _lock: float = 0.0
## "COUNTER!" or "BREAK!" lines for the popup of the clear being handled.
var _clear_action: String = ""
## True while a tap that began after the banner's lock is still down.
var _banner_pressed: bool = false
## Whose skill tree is open after a stage (an index into heroes).
var _tree_slot: int = 0
## Each board's Autopilot (the Team skill), stepped while it is idle.
var _autopilots: Array[Autopilot] = [Autopilot.new(), Autopilot.new()]
## Dual Mode's controls line under the centre panel, for the device in use.
var _dual_help: String = ""
## The menu row last chosen, so the menu comes back on it (or on its mode's
## Continue row) even when rows come and go.
var _menu_row: StringName = &""

@onready var board: StackBoard = $Board
@onready var boards: Array[StackBoard] = [$Board, $BoardB]
@onready var battle: Battle = $Battle
@onready var options_menu: OptionsMenu = $HUD/OptionsMenu
@onready var skill_tree: SkillTree = $HUD/SkillTree
@onready var class_select: ClassSelect = $HUD/ClassSelect
@onready var combat_panel: CombatPanel = $Cards/Combat
@onready var party_panel: PartyPanel = $Cards/Party
@onready var main_menu: MainMenu = $HUD/Menu
@onready var _side: Control = $HUD/Side
@onready var _cards: CanvasLayer = $Cards
@onready var _side_cards: Array[Control] = [$Cards/Run, $Cards/Legend, $Cards/Help]
@onready var _stage_label: Label = $HUD/Side/Stage
@onready var _foe_label: Label = $HUD/Side/Foe
@onready var _score_label: Label = $HUD/Side/Score
@onready var _message_label: Label = $HUD/Side/Message
@onready var _banner: Label = $HUD/Banner
@onready var _best_label: Label = $HUD/Menu/Best
@onready var _help_label: Label = $HUD/Side/Help
@onready var _menu_tip: Control = $HUD/MenuTip
@onready var _menu_tip_text: Label = $HUD/MenuTip/Text


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	load_best()
	profile = Profile.load_from(profile_path)
	for i in boards.size():
		var b := boards[i]
		b.cleared.connect(_on_board_cleared.bind(i))
		b.row_pushed.connect(_on_board_row_pushed)
		b.topped_out.connect(_on_board_topped_out.bind(i))
		b.swapped.connect(Sound.play.bind(&"swap"))
		b.garbage_landed.connect(Sound.play.bind(&"garbage_land"))
		b.reset(0)
	battle.garbage_attack.connect(_on_garbage_attack)
	battle.hero_defeated.connect(_on_hero_defeated)
	battle.hero_hurt.connect(_on_hero_hurt)
	battle.stage_cleared.connect(_on_stage_cleared)
	battle.leveled_up.connect(_on_leveled_up)
	battle.enemy_defeated.connect(_on_enemy_defeated)
	battle.orb_landed.connect(_on_orb_landed)
	battle.countered.connect(_on_countered)
	battle.broke.connect(_on_broke)
	battle.swept.connect(_on_swept)
	options_menu.closed.connect(_on_options_closed)
	skill_tree.closed.connect(_on_skill_tree_closed)
	skill_tree.quit.connect(show_menu)
	skill_tree.learned.connect(_on_skill_learned)
	class_select.chosen.connect(_on_class_chosen)
	class_select.back.connect(_on_class_select_back)
	Settings.changed.connect(apply_settings)
	Settings.changed.connect(_refresh_prompts)
	Settings.device_changed.connect(_refresh_prompts)
	add_child(PadRepeat.new())
	_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner.gui_input.connect(_on_banner_input)
	main_menu.row_pressed.connect(_on_menu_row_pressed)
	main_menu.row_hovered.connect(_on_menu_row_hovered)
	main_menu.tip_label = _menu_tip_text
	raise_button = TouchButton.new(&"raise", "RAISE", TOUCH_RAISE_POS)
	menu_button = TouchButton.new(&"back", "MENU", TOUCH_MENU_POS)
	$HUD.add_child(raise_button)
	$HUD.add_child(menu_button)
	pause_menu = PauseMenu.new()
	$HUD.add_child(pause_menu)
	pause_menu.chosen.connect(_on_pause_chosen)
	apply_settings()
	_refresh_prompts()
	show_menu()


func _process(delta: float) -> void:
	_lock -= delta
	var touch := Settings.last_device == Settings.Device.TOUCH
	raise_button.visible = touch and screen == Screen.PLAY
	_cards.visible = screen not in OVERLAY_SCREENS
	menu_button.visible = (
		touch and screen not in [Screen.MENU, Screen.OPTIONS, Screen.CLASS_SELECT, Screen.PAUSED]
	)
	_menu_tip.visible = screen == Screen.MENU
	if _message_timer > 0.0:
		_message_timer -= delta
		_message_label.modulate.a = clampf(_message_timer / 0.4, 0.0, 1.0)
	for i in battle.party.size():
		boards[i].threat = battle.threat(i)
	if dual and screen == Screen.PLAY:
		_step_autopilot(delta)
	var panel: CombatPanel = party_panel if dual else combat_panel
	combat_panel.visible = not dual
	party_panel.visible = dual
	party_panel.focused = focused
	party_panel.switch_prompt = "%s: switch" % Settings.prompt(&"switch_board")
	panel.hero = hero
	panel.battle = battle
	panel.fighting = screen == Screen.PLAY
	panel.easy = Settings.easy_mode
	panel.queue_redraw()
	_update_hud()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not dual or screen != Screen.PLAY:
		return
	if event.is_action_pressed("switch_board"):
		set_focus(1 - focused)
		get_viewport().set_input_as_handled()
		return
	# A finger down on the other board takes control of it first, so the same
	# touch then aims (or grabs a tile) there.
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed:
		var other := boards[1 - focused]
		var local := other.make_input_local(touch) as InputEventScreenTouch
		if other.cell_at(local.position) != StackBoard.NO_CELL:
			set_focus(1 - focused)


func _unhandled_input(event: InputEvent) -> void:
	if screen in [Screen.OPTIONS, Screen.SKILLS, Screen.CLASS_SELECT, Screen.PAUSED]:
		return  # Each has its own menu, which takes its keys.
	if event.is_action_pressed("back") and screen == Screen.PLAY:
		pause()  # Leaving a stage goes through the pause menu, never one press.
		return
	if event.is_action_pressed("back") and screen == Screen.MENU and confirm_new:
		Sound.play(&"menu_back")
		confirm_new = false
		_update_menu()
		return
	if event.is_action_pressed("back") and screen != Screen.MENU:
		Sound.play(&"menu_back")
		show_menu()
		return
	if _lock > 0.0:
		return
	match screen:
		Screen.MENU:
			var step := 0
			if event.is_action_pressed("cursor_up"):
				step = -1
			elif event.is_action_pressed("cursor_down"):
				step = 1
			if step != 0:
				confirm_new = false
				menu_index = posmod(menu_index + step, menu_items().size())
				Sound.play(&"menu_move")
				_update_menu()
			elif event.is_action_pressed("swap"):
				activate_menu(menu_items()[menu_index])
		Screen.STAGE_CLEAR:
			if event.is_action_pressed("swap"):
				_banner_action()
		Screen.FAILED, Screen.VICTORY:
			if event.is_action_pressed("restart"):
				_banner_action()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		pause()


func _draw() -> void:
	if screen in OVERLAY_SCREENS:
		return
	var font := ThemeDB.fallback_font
	if dual:
		_draw_dual(font)
		return
	# Tile legend, left panel.
	for k in StackBoard.COLOR_COUNT:
		var c := Vector2(44, 262.0 + k * 36.0)
		draw_rect(Rect2(c - Vector2(15, 15), Vector2(30, 30)), StackBoard.PALETTE[k])
		TileArt.draw_glyph(self, k, c, 0.8, TileArt.glyph_color(k))
		draw_string(
			font, c + Vector2(26, 6), LEGEND[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PANEL_TEXT
		)


## Dual Mode's centre column around the panel: the stage line, the message,
## the controls; and a bright frame on the board in play (its block in the
## panel also says ACTIVE).
func _draw_dual(font: Font) -> void:
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	draw_string(font, Vector2(320, 22), _stage_label.text, mid, 320, 18, Color.WHITE)
	var sub := "%s   ·   %s" % [_foe_label.text, _score_label.text]
	draw_string(font, Vector2(320, 42), sub, mid, 320, 15, PANEL_TEXT)
	if _message_timer > 0.0:
		var c := Color(ACTIVE_COLOR, clampf(_message_timer / 0.4, 0.0, 1.0))
		var lines := _message_label.text.split("\n")
		for i in mini(lines.size(), 2):
			draw_string(font, Vector2(320, 470 + i * 18), lines[i], mid, 320, 16, c)
	var help := _dual_help.split("\n")
	for i in help.size():
		draw_string(font, Vector2(320, 504 + i * 15), help[i], mid, 320, 14, DIM_TEXT)
	if screen == Screen.PLAY or screen == Screen.PAUSED:
		var size := Vector2(StackBoard.COLS, StackBoard.ROWS) * StackBoard.CELL
		var frame := Rect2(boards[focused].position + Vector2(-7, -34), size + Vector2(14, 41))
		draw_rect(frame, ACTIVE_COLOR, false, 3.0)


# --- Flow ------------------------------------------------------------------


## Freezes a stage in place (the window or browser tab lost focus).
func pause() -> void:
	if screen != Screen.PLAY:
		return
	screen = Screen.PAUSED
	_set_running(false)
	_banner.visible = false
	pause_menu.open("stage %d at %s" % [stage, _levels_text(_stage_heroes)])
	pause_menu.position = PAUSE_MENU_POS - Vector2(pause_menu.size.x / 2.0, 0)


func resume() -> void:
	if screen != Screen.PAUSED:
		return
	screen = Screen.PLAY
	_set_running(true)
	pause_menu.close()


## Leaves the stage for the menu: the heroes and score go back to the stage's
## start, which is what the run save already holds.
func quit_stage() -> void:
	heroes = []
	for h in _stage_heroes:
		heroes.append(h.copy())
	score = _stage_score
	show_menu()


## Starts a run as `role`: a Normal run, or with a `partner` class a Dual
## run (`role` on the left board, `partner` on the right).
func start_run(role: StringName = Classes.KNIGHT, partner: StringName = &"") -> void:
	dual = partner != &""
	heroes = [Hero.create(role)]
	if dual:
		heroes.append(Hero.create(partner))
		profile.dual_played = true
		profile.save_to(profile_path)
	stage = 1
	score = 0
	_start_stage()


## Resumes the saved run of `mode`. Returns false (and stays put) if there is
## none.
func continue_run(mode: String = Saves.NORMAL) -> bool:
	var run := load_run(mode)
	if run.is_empty():
		return false
	dual = mode == Saves.DUAL
	stage = run["stage"]
	score = run["score"]
	heroes = run["heroes"]
	if run["tree"]:
		_advance()  # Saved at a clear: its points are offered first.
	else:
		_start_stage()  # Points left unspent at the stage's start wait.
	return true


## The menu's items, in order: a Continue row for each mode with a saved run,
## Normal Mode, Dual Mode (shown locked until it opens), Options.
func menu_items() -> Array[StringName]:
	var items: Array[StringName] = [&"new", &"dual", &"options"]
	if not load_run(Saves.DUAL).is_empty():
		items.push_front(&"continue_dual")
	if not load_run().is_empty():
		items.push_front(&"continue")
	return items


## Runs a menu item, from Swap or a tap. Normal and Dual Mode ask first if
## they would replace that mode's saved run, then open class select. A
## locked Dual Mode only repeats how to unlock it.
func activate_menu(id: StringName) -> void:
	if id == &"dual" and not profile.dual_unlocked():
		Sound.play(&"garbage_warn")
		_update_menu()
		return
	Sound.play(&"menu_select")
	_menu_row = id
	match id:
		&"continue":
			continue_run()
		&"continue_dual":
			continue_run(Saves.DUAL)
		&"new", &"dual":
			var count := 2 if id == &"dual" else 1
			if confirm_new or load_run(_mode_of(count)).is_empty():
				confirm_new = false
				open_class_select(count)
			else:
				confirm_new = true  # A saved run would be lost: ask first.
				_update_menu()
		&"options":
			open_options()


## Opens class select: one class for Normal Mode, a pair for Dual.
func open_class_select(count: int = 1) -> void:
	screen = Screen.CLASS_SELECT
	main_menu.visible = false
	class_select.open(profile, count)


## Opens the skill tree of the first hero from `from` on with a point to
## spend. Returns false if none has one.
func open_skill_tree(from: int = 0) -> bool:
	for i in range(from, heroes.size()):
		if heroes[i].skill_points <= 0:
			continue
		_tree_slot = i
		screen = Screen.SKILLS
		_banner.visible = false
		main_menu.visible = false
		var next := "Stage %d  ·  %s" % [stage, Campaign.stage_info(stage)["name"]]
		skill_tree.open(heroes[i], next, dual, BOARD_NAMES[i] if dual else "")
		return true
	return false


func retry_stage() -> void:
	heroes = []
	for h in _stage_heroes:
		heroes.append(h.copy())
	score = _stage_score
	_start_stage()


func show_menu() -> void:
	screen = Screen.MENU
	for b in boards:
		b.active = false
		b.visible = false
	battle.show_idle()
	options_menu.visible = false
	skill_tree.visible = false
	class_select.visible = false
	pause_menu.close()
	_side.visible = false
	_banner.visible = false
	main_menu.visible = true
	_lock = 0.0  # Esc skips a banner's lock; it must not carry over to the menu.
	confirm_new = false
	_focus_last_row()
	_update_menu()
	Sound.play_music(&"title")
	var progress := "not started"
	if best["stage"] >= Campaign.stage_count():
		progress = "all stages clear!"
	elif best["stage"] > 0:
		progress = "cleared stage %d of %d" % [best["stage"], Campaign.stage_count()]
	_best_label.text = "Best: %s   ·   score %d" % [progress, best["score"]]


## Puts the menu focus back on the row last chosen, or on that mode's
## Continue row once it has a saved run.
func _focus_last_row() -> void:
	var items := menu_items()
	var row: StringName = {&"new": &"continue", &"dual": &"continue_dual"}.get(_menu_row, _menu_row)
	if row not in items:
		row = _menu_row
	if row in items:
		menu_index = items.find(row)
	menu_index = clampi(menu_index, 0, items.size() - 1)


func open_options() -> void:
	screen = Screen.OPTIONS
	main_menu.visible = false
	options_menu.open()


## Pushes the player's settings (and Dual Mode's scaling) down to the boards
## and battle.
func apply_settings() -> void:
	for b in boards:
		b.reduce_flashing = Settings.reduce_flashing
		b.raise_toggle = Settings.raise_toggle
		b.rise_mult = Settings.rise_mult() * (Campaign.DUAL["rise_mult"] if dual else 1.0)
		b.speed = Campaign.GAME_SPEED
	battle.reduce_flashing = Settings.reduce_flashing
	battle.reduce_motion = Settings.reduce_motion
	battle.damage_mult = Settings.damage_mult()
	battle.speed = Campaign.GAME_SPEED
	battle.foe_mult = {"hp": 1.0, "dmg": 1.0, "every": 1.0}
	if dual:
		for k: String in battle.foe_mult:
			battle.foe_mult[k] = Campaign.DUAL[k]


## Gives the player control of board `i`; in Dual Mode the other keeps
## playing by itself.
func set_focus(i: int) -> void:
	focused = i
	for j in boards.size():
		boards[j].player_controlled = j == i or not dual
	_refresh_prompts()


func _start_stage() -> void:
	_stage_heroes = []
	for h in heroes:
		_stage_heroes.append(h.copy())
	_stage_score = score
	apply_settings()
	var seed_value := randi()
	var level: int = Campaign.stage_info(stage)["level"]
	for i in boards.size():
		var b := boards[i]
		var on := i < heroes.size()
		b.visible = on
		b.active = on
		if on:
			b.reset(seed_value + i * 7919, level)
		b.position = DUAL_BOARD_POS[i] if dual else NORMAL_BOARD_POS
		_autopilots[i].timer = 0.0
	battle.start_stage(stage, heroes[0], heroes[1] if dual else null)
	battle.active = true
	set_focus(0)
	screen = Screen.PLAY
	main_menu.visible = false
	_side.visible = not dual
	for c in _side_cards:
		c.visible = not dual
	combat_panel.visible = not dual
	party_panel.visible = dual
	_banner.visible = false
	pause_menu.close()
	Sound.play(&"stage_start")
	Sound.play_music(battle.stage_info()["music"])
	_show_message("Stage %d: %s" % [stage, battle.stage_info()["name"]])
	save_run()


## Goes on to `stage`: through the skill trees first if a point is waiting.
func _advance() -> void:
	if not open_skill_tree():
		_start_stage()


## The banner's main action: next stage, retry, or a new run.
func _banner_action() -> void:
	match screen:
		Screen.STAGE_CLEAR:
			stage += 1
			_advance()
		Screen.FAILED:
			retry_stage()
		Screen.VICTORY:  # A new run: pick again, with what the win unlocked.
			var count := heroes.size()
			show_menu()
			class_select.index = Classes.ROSTER.find(hero.role)
			open_class_select(count)


func _set_running(on: bool) -> void:
	for i in heroes.size():
		boards[i].active = on
		if not on:
			boards[i].raise_held = false
	battle.active = on


func _end_stage(new_screen: Screen, text: String) -> void:
	screen = new_screen
	_set_running(false)
	for b in boards:
		b.dimmed = true
	_lock = INPUT_LOCK
	_banner_head = text
	_refresh_banner()
	_banner.visible = true
	if not dual:
		var cleared := stage if new_screen != Screen.FAILED else stage - 1
		best["stage"] = maxi(best["stage"], cleared)
		best["score"] = maxi(best["score"], score)
		save_best()
	match new_screen:
		Screen.FAILED:
			Sound.stop_music()
			Sound.play(&"stage_fail")
		Screen.STAGE_CLEAR:
			Sound.play(&"stage_clear")
			save_run(stage + 1, true)
		Screen.VICTORY:
			Sound.play_music(&"victory")
			clear_run()


## Autopilot (Team tier 2) plays the idle board of a hero who has it.
func _step_autopilot(delta: float) -> void:
	var idle := 1 - focused
	if heroes[idle].has_skill(&"autopilot") and boards[idle].active:
		_autopilots[idle].step(delta, boards[idle])


## "Knight", or "the Mage" style names for a slot in messages.
func _who(slot: int) -> String:
	return Classes.display_name(heroes[slot].role)


# --- Signals ---------------------------------------------------------------


func _on_board_cleared(info: Dictionary, slot: int = 0) -> void:
	var size: int = info["size"]
	var chain: int = info["chain"]
	var points := Scoring.points(size, chain)
	score += points
	Sound.play(&"pop", 1.0 + 0.1 * (chain - 1))

	# Chains and combos hit the foe's Break gauge (and counter) at once;
	# _on_countered and _on_broke tag this clear's popup.
	_clear_action = ""
	battle.on_clear(size, chain, slot)
	var b := boards[slot]
	var tiles: Array = []
	for t: Dictionary in info["tiles"]:
		tiles.append({"color": t["color"], "pos": b.to_global(t["pos"]), "delay": t["delay"]})
	battle.feed(tiles, chain, slot)

	var title := ""
	if chain >= 2:
		title = "CHAIN x%d\n" % chain
	elif size >= 4:
		title = "x%d\n" % size
	b.add_popup(title + _clear_action + "+%d" % points, info["pos"])


func _on_board_row_pushed(by_player: bool) -> void:
	if by_player:
		score += 1


func _on_board_topped_out(slot: int = 0) -> void:
	if screen == Screen.PLAY:
		var whose := "The %s's stack" % _who(slot) if dual else "The stack"
		_end_stage(Screen.FAILED, _failed_text("%s topped out" % whose))


func _on_hero_defeated() -> void:
	if screen != Screen.PLAY:
		return
	var who := "The hero"
	if dual:
		for i in heroes.size():
			if heroes[i].hp <= 0:
				who = "The %s" % _who(i)
	_end_stage(Screen.FAILED, _failed_text("%s fell" % who))


func _failed_text(reason: String) -> String:
	return "STAGE FAILED\n%s" % reason


## Banner = headline + what to press, named for the device in use. On touch
## the banner itself is the button, and the Menu button is on screen.
func _refresh_banner() -> void:
	var p := Settings.prompt
	var lines: PackedStringArray = []
	match screen:
		Screen.STAGE_CLEAR:
			if heroes.any(func(h: Hero) -> bool: return h.skill_points > 0):
				lines.append("Skill point ready!")
				lines.append("%s  choose skill" % p.call(&"swap"))
			else:
				lines.append("%s  continue" % p.call(&"swap"))
		Screen.FAILED:
			lines.append("%s  retry stage" % p.call(&"restart"))
		Screen.VICTORY:
			lines.append("%s  new run" % p.call(&"restart"))
	if Settings.last_device != Settings.Device.TOUCH:
		lines.append("%s  menu" % p.call(&"back"))
	_banner.text = _banner_head + "\n\n" + "\n".join(lines)


## Rewrites the on-screen key prompts from the current bindings.
## Called when bindings or the input device change.
func _refresh_prompts() -> void:
	var p := Settings.prompt
	var controls := ""
	var choose := ""
	match Settings.last_device:
		Settings.Device.TOUCH:
			controls = (
				"Drag a tile sideways to swap it.\n"
				+ (
					"Tap Raise to start or stop lifting."
					if Settings.raise_toggle
					else "Hold Raise to lift the stack."
				)
			)
			choose = "Tap an item to choose it"
			_dual_help = "Tap the other board to play it.\nDrag tiles to swap."
		_:
			var move := Settings.moves_prompt()
			if Settings.last_device == Settings.Device.PAD:
				move += " or stick"
			controls = (
				"%s  move\n%s  swap   %s  raise   %s  pause"
				% [move, p.call(&"swap"), p.call(&"raise"), p.call(&"back")]
			)
			choose = "%s choose, %s select" % [Settings.moves_prompt(true), p.call(&"swap")]
			_dual_help = (
				"%s  switch board   %s  pause\n%s  swap   %s  raise"
				% [p.call(&"switch_board"), p.call(&"back"), p.call(&"swap"), p.call(&"raise")]
			)
	_help_label.text = controls + "\n" + HELP_TEXT
	main_menu.set_hint(choose, menu_items().size())
	if _banner.visible:
		_refresh_banner()
	if screen == Screen.MENU:
		_update_menu()


func _on_hero_hurt(_amount: int) -> void:
	Sound.play(&"hurt")


func _on_stage_cleared() -> void:
	if screen != Screen.PLAY:
		return
	if stage >= Campaign.stage_count():
		var before := profile.copy()
		if dual:
			profile.dual_wins += 1
		else:
			profile.record_normal_win(hero.role)
		profile.save_to(profile_path)
		var text := "VICTORY!\nScore %d  ·  %s" % [score, _levels_text(heroes)]
		var opened := profile.newly_unlocked(before)
		if not opened.is_empty():
			text += "\nUnlocked: %s!" % ", ".join(opened)
		_end_stage(Screen.VICTORY, text)
	else:
		_end_stage(
			Screen.STAGE_CLEAR,
			"STAGE %d CLEAR!\nScore %d  ·  %s" % [stage, score, _levels_text(heroes)]
		)


## "LV 7", or in Dual Mode both heroes' levels, "LV 7 / 6", of heroes `of`.
func _levels_text(of: Array[Hero]) -> String:
	var lvs: PackedStringArray = []
	for h in of:
		lvs.append(str(h.lv))
	return "LV " + " / ".join(lvs)


func _on_garbage_attack(width: int, slot: int) -> void:
	if screen != Screen.PLAY:
		return
	var widths: Array[int] = [width]
	boards[slot].receive_garbage(widths)
	Sound.play(&"garbage_warn")
	_show_message("Garbage for the %s!" % _who(slot) if dual else "Incoming garbage!")


## A Sweep breaks garbage on the board of the hero in `slot`.
func _on_swept(slot: int) -> void:
	if screen == Screen.PLAY and boards[slot].break_garbage():
		battle.events.add("SWEEP! garbage broken", {}, 1, 0, 1 - slot)
		_show_message("Sweep broke the %s's garbage!" % _who(slot))


func _on_leveled_up(lv: int, points: int) -> void:
	Sound.play(&"level_up")
	if points > 0:
		_show_message("LEVEL UP!  LV %d\nSkill point earned" % lv)
	else:
		_show_message("LEVEL UP!  LV %d" % lv)


func _on_enemy_defeated(index: int) -> void:
	if index == battle.foe_count() - 1:
		# The stage is won: stop the stacks while the last orbs land.
		for b in boards:
			b.rise_paused = true
			b.cancel_pending(b.pending.size())
	score += ENEMY_BONUS * stage
	Sound.play(&"enemy_down")
	_show_message("%s defeated!" % battle.enemy.name)


func _on_orb_landed(kind: int) -> void:
	Sound.play(ORB_SOUNDS[kind])


func _on_pause_chosen(id: StringName) -> void:
	match id:
		&"resume":
			resume()
		&"retry":
			retry_stage()
		&"quit":
			quit_stage()


func _on_options_closed() -> void:
	show_menu()
	menu_index = menu_items().find(&"options")
	_update_menu()


## The next hero with a point gets the tree; then the stage starts.
func _on_skill_tree_closed() -> void:
	if not open_skill_tree(_tree_slot + 1):
		_start_stage()


## Saves at once, so leaving the tree for the menu keeps what was learned.
## `stage` is already the next stage here.
func _on_skill_learned(_id: StringName) -> void:
	save_run(-1, true)


func _on_countered() -> void:
	_clear_action += "COUNTER!\n"
	Sound.play(&"counter", 1.2)
	_show_message("Countered the heavy hit!")


func _on_broke() -> void:
	_clear_action += "BREAK!\n"
	Sound.play(&"break", 0.7)  # The hurt clang, low and heavy.
	var who: String = battle.enemy.name
	if _clear_action.begins_with("COUNTER"):
		_show_message("Countered, and %s is staggered!" % who)
	else:
		_show_message("%s is staggered!" % who)


## The pointer over a menu row selects it, so its tip shows (a locked row's
## tip says how to unlock it).
func _on_menu_row_hovered(id: StringName) -> void:
	var i := menu_items().find(id)
	if screen != Screen.MENU or i < 0 or i == menu_index:
		return
	confirm_new = false
	menu_index = i
	_update_menu()


func _on_class_chosen(roles: Array[StringName]) -> void:
	start_run(roles[0], roles[1] if roles.size() > 1 else &"")


func _on_class_select_back() -> void:
	var row := &"dual" if class_select.picks == 2 else &"new"
	show_menu()
	menu_index = menu_items().find(row)
	_update_menu()


## A tap or click on a menu row selects it and runs it, like Swap.
func _on_menu_row_pressed(id: StringName) -> void:
	if screen != Screen.MENU or _lock > 0.0:
		return
	var i := menu_items().find(id)
	if i < 0:
		return
	if i != menu_index:
		confirm_new = false
	menu_index = i
	activate_menu(id)
	_update_menu()


## A tap on the stage-end banner does what its main key does. It acts when
## the finger lifts: a touch screen sends the press to the banner first and to
## the board after, so acting on the press would also aim the fresh board.
func _on_banner_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_banner_pressed = _lock <= 0.0  # A press during the lock never counts.
		return
	if not _banner_pressed:
		return
	_banner_pressed = false
	if screen in [Screen.STAGE_CLEAR, Screen.FAILED, Screen.VICTORY]:
		_banner_action()


# --- HUD -------------------------------------------------------------------


func _show_message(text: String) -> void:
	_message_label.text = text
	_message_timer = MESSAGE_TIME


func _update_hud() -> void:
	if screen in OVERLAY_SCREENS:
		return
	_stage_label.text = "Stage %d  ·  %s" % [stage, battle.stage_info()["name"]]
	var foe := mini(battle.foe_index + 1, battle.foe_count())
	var last := ""
	if foe == battle.foe_count():
		last = "  (boss)" if Campaign.is_boss_stage(stage) else "  (elite)"
	_foe_label.text = "Foe %d / %d%s" % [foe, battle.foe_count(), last]
	_score_label.text = "Score  %d" % score


func _update_menu() -> void:
	var items := menu_items()
	var texts := {}
	for id: StringName in [&"continue", &"continue_dual"]:
		if id in items:
			var mode := Saves.DUAL if id == &"continue_dual" else Saves.NORMAL
			texts[id] = MainMenu.continue_text(id, load_run(mode))
	if not profile.dual_unlocked():
		texts[&"dual"] = "? Mode  (locked)"
	var selected: StringName = items[clampi(menu_index, 0, items.size() - 1)]
	if confirm_new and selected in [&"new", &"dual"]:
		texts[selected] = _confirm_text()
	var tip: String = MainMenu.TIPS[selected]
	if selected == &"dual" and not profile.dual_unlocked():
		tip = "Locked: %s" % Profile.dual_unlock_text()
	main_menu.refresh(items, menu_index, texts, tip)


func _confirm_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Replace saved run?  Tap again"
	return (
		"Replace saved run?  %s yes   %s no" % [Settings.prompt(&"swap"), Settings.prompt(&"back")]
	)


# --- Saves -----------------------------------------------------------------


func load_best() -> void:
	best = Saves.load_best(save_path)


func save_best() -> void:
	Saves.save_best(save_path, best)


## Saves the run so Continue resumes at the start of `at_stage` (default: the
## current stage) with the current heroes and score, through the skill tree
## first if `tree` (a save at a stage clear).
func save_run(at_stage: int = -1, tree: bool = false) -> void:
	var at := stage if at_stage < 0 else at_stage
	Saves.save_run(_run_file(_mode()), _mode(), at, score, heroes, tree)


## The saved run of `mode` as {stage, score, heroes}, or {} (Saves.load_run).
func load_run(mode: String = Saves.NORMAL) -> Dictionary:
	return Saves.load_run(_run_file(mode), mode)


## Deletes the current mode's saved run.
func clear_run() -> void:
	Saves.clear_run(_run_file(_mode()))


func _mode() -> String:
	return Saves.DUAL if dual else Saves.NORMAL


func _mode_of(hero_count: int) -> String:
	return Saves.DUAL if hero_count == 2 else Saves.NORMAL


func _run_file(mode: String) -> String:
	return dual_run_path if mode == Saves.DUAL else run_path
