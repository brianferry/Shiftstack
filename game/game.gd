extends Node2D
## Shiftstack puzzle adventure: the board feeds a hero who fights through a
## short campaign (see Campaign). Wires board clears into the battle,
## enemy attacks back into garbage, pushes player settings down to both, and
## runs the menu, class select, options, skill tree, stage clear, failure,
## best progress, the run save and the profile (wins and unlocks). Normal
## Mode is one class on one board; Dual Mode (DuoGame, game/duo.tscn) opens
## after the first Normal win.

enum Screen { MENU, PLAY, STAGE_CLEAR, FAILED, VICTORY, OPTIONS, SKILLS, PAUSED, DUO, CLASS_SELECT }

const ENEMY_BONUS: int = 100  ## Score per enemy, times the stage number.
const MESSAGE_TIME: float = 1.6
const INPUT_LOCK: float = 0.8  ## Ignore menu keys briefly after a stage ends.
const DEFAULT_SAVE_PATH: String = "user://quest.save"
const DEFAULT_RUN_PATH: String = "user://run.save"
const DEFAULT_PROFILE_PATH: String = "user://profile.save"
## The run save's format. Older saves (one hero, no class) are ignored.
const RUN_VERSION: int = 2
const DUO_SCENE: PackedScene = preload("res://game/duo.tscn")
const BG_COLOR := Color("#14161c")
const TOUCH_BUTTON_NORMAL: Texture2D = preload(
	"res://assets/ui/kenney_ui_pack/grey_button_round_depth_flat.png"
)
const TOUCH_BUTTON_PRESSED: Texture2D = preload(
	"res://assets/ui/kenney_ui_pack/grey_button_round_flat.png"
)
## On-screen buttons are this many times the 64 px art (80 px targets).
const TOUCH_BUTTON_SCALE: float = 1.25
const DIM_TEXT := Color(0.6, 0.6, 0.65)
## Screens drawn over the play field: no side panel or legend under them.
const OVERLAY_SCREENS: Array[Screen] = [
	Screen.MENU, Screen.OPTIONS, Screen.SKILLS, Screen.DUO, Screen.CLASS_SELECT
]
const PANEL_TEXT := Color(0.85, 0.85, 0.9)
## Menu item id -> label. "continue" only shows when a run is saved; "dual"
## reads "? Mode  (locked)" until Profile.dual_unlocked().
const MENU_LABELS: Dictionary = {
	&"continue": "Continue",
	&"new": "Normal Mode",
	&"dual": "Dual Mode",
	&"options": "Options",
}
## Menu item id -> the tip along the bottom while it is selected.
const MENU_TIPS: Dictionary = {
	&"continue": "Pick up your saved run where it left off.",
	&"new": "One hero, one board. Choose your class and fight through four areas.",
	&"dual": "Two heroes, two boards at once: switch between them to keep both alive.",
	&"options": "Sound, controls, accessibility and difficulty.",
}
## Where the touch buttons sit: beside the board, or in the dual mode's
## centre column (the right board fills the usual spot).
const TOUCH_RAISE_POS := Vector2(872, 632)
const TOUCH_MENU_POS := Vector2(8, 632)
const DUO_RAISE_POS := Vector2(548, 430)
const DUO_MENU_POS := Vector2(332, 430)
const LEGEND: Array[String] = ["Strike (ATK)", "Heal", "Frost: stalls foe", "Thorn: poison", "EXP"]
## Side-panel help after the controls line, which _refresh_prompts() writes
## for the device in use.
const HELP_TEXT: String = (
	"Match 3+ to feed your hero. Chain or clear\n" + "4+ to break foes and counter heavy hits."
)
## Main menu blurb; the last line names the current keys.
const MENU_HINT: String = (
	"Swap tiles to make lines of 3+. Every cleared tile\n"
	+ "flies down to your hero: swords strike, hearts heal,\n"
	+ "frost and thorn cast spells, stars give EXP.\n"
	+ "Beat four areas of foes. Every 5 levels, learn a skill.\n"
	+ "%s"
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
## True while New run is asking to replace a saved run (Swap again confirms).
var confirm_new: bool = false
var stage: int = 1
var score: int = 0
var hero: Hero = Hero.new()
## Wins and unlocks, saved at profile_path.
var profile: Profile = Profile.new()
## Best progress: {"stage": highest stage cleared, "score": best score}
var best: Dictionary = {"stage": 0, "score": 0}
## Where best progress is saved. Tests point this at a throwaway file.
var save_path: String = DEFAULT_SAVE_PATH
## Where the run in progress is saved between stages. Tests point this at a
## throwaway file (before the scene enters the tree).
var run_path: String = DEFAULT_RUN_PATH
## Where the profile is saved. Tests point this at a throwaway file (before
## the scene enters the tree).
var profile_path: String = DEFAULT_PROFILE_PATH
## On-screen touch buttons, shown only while the player is using touch.
var raise_button: TouchScreenButton
var menu_button: TouchScreenButton
## The dual-board mode while it is open, else null.
var duo: DuoGame = null

## The banner's headline; its key prompts are added by _refresh_banner().
var _banner_head: String = ""
var _stage_hero: Hero
var _stage_score: int = 0
var _message_timer: float = 0.0
var _lock: float = 0.0
## "COUNTER!" or "BREAK!" lines for the popup of the clear being handled.
var _clear_action: String = ""
## True while a tap that began after the banner's lock is still down.
var _banner_pressed: bool = false

@onready var board: StackBoard = $Board
@onready var battle: Battle = $Battle
@onready var options_menu: OptionsMenu = $HUD/OptionsMenu
@onready var skill_tree: SkillTree = $HUD/SkillTree
@onready var class_select: ClassSelect = $HUD/ClassSelect
@onready var combat_panel: CombatPanel = $Cards/Combat
@onready var _side: Control = $HUD/Side
@onready var _cards: CanvasLayer = $Cards
@onready var _stage_label: Label = $HUD/Side/Stage
@onready var _foe_label: Label = $HUD/Side/Foe
@onready var _score_label: Label = $HUD/Side/Score
@onready var _message_label: Label = $HUD/Side/Message
@onready var _banner: Label = $HUD/Banner
@onready var _menu: Control = $HUD/Menu
## Menu buttons in MENU_LABELS order.
@onready var _menu_labels: Array[Button] = [
	$HUD/Menu/Continue,
	$HUD/Menu/Start,
	$HUD/Menu/Dual,
	$HUD/Menu/Options,
]
@onready var _best_label: Label = $HUD/Menu/Best
@onready var _help_label: Label = $HUD/Side/Help
@onready var _menu_hint: Label = $HUD/Menu/MenuHint
@onready var _menu_tip: Control = $HUD/MenuTip
@onready var _menu_tip_text: Label = $HUD/MenuTip/Text


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	load_best()
	profile = Profile.load_from(profile_path)
	board.cleared.connect(_on_board_cleared)
	board.row_pushed.connect(_on_board_row_pushed)
	board.topped_out.connect(_on_board_topped_out)
	board.swapped.connect(Sound.play.bind(&"swap"))
	board.garbage_landed.connect(Sound.play.bind(&"garbage_land"))
	battle.garbage_attack.connect(_on_garbage_attack)
	battle.hero_defeated.connect(_on_hero_defeated)
	battle.hero_hurt.connect(_on_hero_hurt)
	battle.stage_cleared.connect(_on_stage_cleared)
	battle.leveled_up.connect(_on_leveled_up)
	battle.enemy_defeated.connect(_on_enemy_defeated)
	battle.orb_landed.connect(_on_orb_landed)
	battle.countered.connect(_on_countered)
	battle.broke.connect(_on_broke)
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
	var ids := MENU_LABELS.keys()
	for i in _menu_labels.size():
		_menu_labels[i].pressed.connect(_on_menu_row_pressed.bind(ids[i]))
		_menu_labels[i].mouse_entered.connect(_on_menu_row_hovered.bind(ids[i]))
	raise_button = _make_touch_button(&"raise", "RAISE", TOUCH_RAISE_POS)
	menu_button = _make_touch_button(&"back", "MENU", TOUCH_MENU_POS)
	apply_settings()
	_refresh_prompts()
	board.reset(0)
	show_menu()


func _process(delta: float) -> void:
	_lock -= delta
	var touch := Settings.last_device == Settings.Device.TOUCH
	raise_button.visible = touch and (screen == Screen.PLAY or screen == Screen.DUO)
	_cards.visible = screen not in OVERLAY_SCREENS
	menu_button.visible = touch and screen not in [Screen.MENU, Screen.OPTIONS, Screen.CLASS_SELECT]
	_menu_tip.visible = screen == Screen.MENU
	if _message_timer > 0.0:
		_message_timer -= delta
		_message_label.modulate.a = clampf(_message_timer / 0.4, 0.0, 1.0)
	board.threat = battle.threat()
	combat_panel.hero = hero
	combat_panel.battle = battle
	combat_panel.fighting = screen == Screen.PLAY
	combat_panel.easy = Settings.easy_mode
	combat_panel.queue_redraw()
	_update_hud()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if screen in [Screen.OPTIONS, Screen.SKILLS, Screen.CLASS_SELECT]:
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
		Screen.STAGE_CLEAR, Screen.PAUSED:
			if event.is_action_pressed("swap"):
				_banner_action()
		Screen.FAILED, Screen.VICTORY:
			if event.is_action_pressed("restart"):
				_banner_action()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		pause()
		if duo != null:
			duo.pause()


func _draw() -> void:
	if screen in OVERLAY_SCREENS:
		return
	var font := ThemeDB.fallback_font
	# Tile legend, left panel.
	for k in StackBoard.COLOR_COUNT:
		var c := Vector2(44, 262.0 + k * 36.0)
		draw_rect(Rect2(c - Vector2(15, 15), Vector2(30, 30)), StackBoard.PALETTE[k])
		StackBoard.draw_glyph(self, k, c, 0.8, StackBoard.glyph_color(k))
		draw_string(
			font, c + Vector2(26, 6), LEGEND[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PANEL_TEXT
		)


# --- Flow ------------------------------------------------------------------


## Freezes a stage in place (the window or browser tab lost focus).
func pause() -> void:
	if screen != Screen.PLAY:
		return
	screen = Screen.PAUSED
	board.active = false
	board.raise_held = false
	battle.active = false
	_banner_head = "PAUSED"
	_refresh_banner()
	_banner.visible = true


func resume() -> void:
	if screen != Screen.PAUSED:
		return
	screen = Screen.PLAY
	board.active = true
	battle.active = true
	_banner.visible = false


## Starts a Normal run as `role`.
func start_run(role: StringName = Classes.KNIGHT) -> void:
	hero = Hero.create(role)
	stage = 1
	score = 0
	_start_stage()


## Resumes the saved run. Returns false (and stays put) if there is none.
func continue_run() -> bool:
	var run := load_run()
	if run.is_empty():
		return false
	stage = run["stage"]
	score = run["score"]
	hero = run["hero"]
	_advance()
	return true


## The menu's items, in order: Continue (if a run is saved), Normal Mode,
## Dual Mode (shown locked until it opens), Options.
func menu_items() -> Array[StringName]:
	var items: Array[StringName] = [&"new", &"dual", &"options"]
	if not load_run().is_empty():
		items.push_front(&"continue")
	return items


## Runs a menu item, from Swap or a tap. Normal Mode asks first if it would
## replace a saved run, then opens class select. A locked Dual Mode only
## repeats how to unlock it.
func activate_menu(id: StringName) -> void:
	if id == &"dual" and not profile.dual_unlocked():
		Sound.play(&"garbage_warn")
		_update_menu()
		return
	Sound.play(&"menu_select")
	match id:
		&"continue":
			continue_run()
		&"new":
			if confirm_new or load_run().is_empty():
				confirm_new = false
				open_class_select()
			else:
				confirm_new = true  # A saved run would be lost: ask first.
				_update_menu()
		&"dual":
			profile.dual_played = true
			profile.save_to(profile_path)
			start_duo()
		&"options":
			open_options()


## Opens class select for a Normal run.
func open_class_select() -> void:
	screen = Screen.CLASS_SELECT
	_menu.visible = false
	class_select.open(profile, 1)


## Opens the dual-board test mode over the hidden campaign screens.
func start_duo() -> void:
	screen = Screen.DUO
	_menu.visible = false
	_side.visible = false
	board.active = false
	board.visible = false
	battle.active = false
	battle.visible = false
	raise_button.position = DUO_RAISE_POS
	menu_button.position = DUO_MENU_POS
	duo = DUO_SCENE.instantiate()
	duo.won.connect(_on_duo_won)
	add_child(duo)


func _on_duo_won() -> void:
	var before := profile.copy()
	profile.dual_wins += 1
	profile.save_to(profile_path)
	var opened := profile.newly_unlocked(before)
	if not opened.is_empty():
		duo.add_banner_line("Unlocked: %s!" % ", ".join(opened))


func _close_duo() -> void:
	if duo != null:
		duo.free()  # At once, so nothing of it runs another frame.
		duo = null
	battle.visible = true
	raise_button.position = TOUCH_RAISE_POS
	menu_button.position = TOUCH_MENU_POS


func open_skill_tree() -> void:
	screen = Screen.SKILLS
	_banner.visible = false
	_menu.visible = false
	skill_tree.open(hero, "Stage %d  ·  %s" % [stage, Campaign.stage_info(stage)["name"]])


func retry_stage() -> void:
	hero = _stage_hero.copy()
	score = _stage_score
	_start_stage()


func show_menu() -> void:
	_close_duo()
	screen = Screen.MENU
	board.active = false
	board.visible = false
	battle.show_idle()
	options_menu.visible = false
	skill_tree.visible = false
	class_select.visible = false
	_side.visible = false
	_banner.visible = false
	_menu.visible = true
	_lock = 0.0  # Esc skips a banner's lock; it must not carry over to the menu.
	confirm_new = false
	menu_index = clampi(menu_index, 0, menu_items().size() - 1)
	_update_menu()
	Sound.play_music(&"title")
	var progress := "not started"
	if best["stage"] >= Campaign.stage_count():
		progress = "all stages clear!"
	elif best["stage"] > 0:
		progress = "cleared stage %d of %d" % [best["stage"], Campaign.stage_count()]
	_best_label.text = "Best: %s   ·   score %d" % [progress, best["score"]]


func open_options() -> void:
	screen = Screen.OPTIONS
	_menu.visible = false
	options_menu.open()


## Pushes the player's settings down to the board and battle.
func apply_settings() -> void:
	board.reduce_flashing = Settings.reduce_flashing
	board.raise_toggle = Settings.raise_toggle
	board.rise_mult = Settings.rise_mult()
	board.speed = Campaign.GAME_SPEED
	battle.reduce_flashing = Settings.reduce_flashing
	battle.reduce_motion = Settings.reduce_motion
	battle.damage_mult = Settings.damage_mult()
	battle.speed = Campaign.GAME_SPEED


func _start_stage() -> void:
	_stage_hero = hero.copy()
	_stage_score = score
	apply_settings()
	board.reset(randi(), Campaign.stage_info(stage)["level"])
	board.active = true
	board.visible = true
	battle.start_stage(stage, hero)
	battle.active = true
	screen = Screen.PLAY
	_menu.visible = false
	_side.visible = true
	_banner.visible = false
	Sound.play(&"stage_start")
	Sound.play_music(battle.stage_info()["music"])
	_show_message("Stage %d: %s" % [stage, battle.stage_info()["name"]])
	save_run()


## Goes on to `stage`: through the skill tree first if a point is waiting.
func _advance() -> void:
	if hero.skill_points > 0:
		open_skill_tree()
	else:
		_start_stage()


## The banner's main action: next stage, retry, new run, or resume.
func _banner_action() -> void:
	match screen:
		Screen.PAUSED:
			resume()
		Screen.STAGE_CLEAR:
			stage += 1
			_advance()
		Screen.FAILED:
			retry_stage()
		Screen.VICTORY:  # A new run: pick again, with what the win unlocked.
			show_menu()
			class_select.index = Classes.ROSTER.find(hero.role)
			open_class_select()


func _end_stage(new_screen: Screen, text: String) -> void:
	screen = new_screen
	board.active = false
	board.raise_held = false
	board.dimmed = true
	battle.active = false
	_lock = INPUT_LOCK
	_banner_head = text
	_refresh_banner()
	_banner.visible = true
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
			save_run(stage + 1)
		Screen.VICTORY:
			Sound.play_music(&"victory")
			clear_run()


# --- Signals ---------------------------------------------------------------


func _on_board_cleared(info: Dictionary) -> void:
	var size: int = info["size"]
	var chain: int = info["chain"]
	var points := Scoring.points(size, chain)
	score += points
	Sound.play(&"pop", 1.0 + 0.1 * (chain - 1))

	# Chains and combos hit the foe's Break gauge (and counter) at once;
	# _on_countered and _on_broke tag this clear's popup.
	_clear_action = ""
	battle.on_clear(size, chain)
	var tiles: Array = []
	for t: Dictionary in info["tiles"]:
		tiles.append({"color": t["color"], "pos": board.to_global(t["pos"]), "delay": t["delay"]})
	battle.feed(tiles, chain)

	var title := ""
	if chain >= 2:
		title = "CHAIN x%d\n" % chain
	elif size >= 4:
		title = "x%d\n" % size
	board.add_popup(title + _clear_action + "+%d" % points, info["pos"])


func _on_board_row_pushed(by_player: bool) -> void:
	if by_player:
		score += 1


func _on_board_topped_out() -> void:
	if screen == Screen.PLAY:
		_end_stage(Screen.FAILED, _failed_text("The stack topped out"))


func _on_hero_defeated() -> void:
	if screen == Screen.PLAY:
		_end_stage(Screen.FAILED, _failed_text("The hero fell"))


func _failed_text(reason: String) -> String:
	return "STAGE FAILED\n%s" % reason


## Banner = headline + what to press, named for the device in use. On touch
## the banner itself is the button, and the Menu button is on screen.
func _refresh_banner() -> void:
	var p := Settings.prompt
	var lines: PackedStringArray = []
	match screen:
		Screen.STAGE_CLEAR:
			if hero.skill_points > 0:
				lines.append("Skill point ready!")
				lines.append("%s  choose skill" % p.call(&"swap"))
			else:
				lines.append("%s  continue" % p.call(&"swap"))
		Screen.FAILED:
			lines.append("%s  retry stage" % p.call(&"restart"))
		Screen.VICTORY:
			lines.append("%s  new run" % p.call(&"restart"))
		Screen.PAUSED:
			lines.append("%s  resume" % p.call(&"swap"))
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
		_:
			var move := Settings.moves_prompt()
			if Settings.last_device == Settings.Device.PAD:
				move += " or stick"
			controls = (
				"%s  move\n%s  swap   %s  raise   %s  menu"
				% [move, p.call(&"swap"), p.call(&"raise"), p.call(&"back")]
			)
			choose = "%s choose, %s select" % [Settings.moves_prompt(true), p.call(&"swap")]
	_help_label.text = controls + "\n" + HELP_TEXT
	_menu_hint.text = MENU_HINT % choose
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
		profile.record_normal_win(hero.role)
		profile.save_to(profile_path)
		var text := "VICTORY!\nScore %d  ·  LV %d" % [score, hero.lv]
		var opened := profile.newly_unlocked(before)
		if not opened.is_empty():
			text += "\nUnlocked: %s!" % ", ".join(opened)
		_end_stage(Screen.VICTORY, text)
	else:
		_end_stage(
			Screen.STAGE_CLEAR, "STAGE %d CLEAR!\nScore %d  ·  LV %d" % [stage, score, hero.lv]
		)


func _on_garbage_attack(width: int, _slot: int) -> void:
	if screen != Screen.PLAY:
		return
	var widths: Array[int] = [width]
	board.receive_garbage(widths)
	Sound.play(&"garbage_warn")
	_show_message("Incoming garbage!")


func _on_leveled_up(lv: int, points: int) -> void:
	Sound.play(&"level_up")
	if points > 0:
		_show_message("LEVEL UP!  LV %d\nSkill point earned" % lv)
	else:
		_show_message("LEVEL UP!  LV %d" % lv)


func _on_enemy_defeated(index: int) -> void:
	if index == battle.foe_count() - 1:
		# The stage is won: stop the stack while the last orbs land.
		board.rise_paused = true
		board.cancel_pending(board.pending.size())
	score += ENEMY_BONUS * stage
	Sound.play(&"enemy_down")
	_show_message("%s defeated!" % battle.enemy.name)


func _on_orb_landed(kind: int) -> void:
	Sound.play(ORB_SOUNDS[kind])


func _on_options_closed() -> void:
	show_menu()
	menu_index = menu_items().find(&"options")
	_update_menu()


func _on_skill_tree_closed() -> void:
	_start_stage()


## Saves at once, so leaving the tree for the menu keeps what was learned.
## `stage` is already the next stage here.
func _on_skill_learned(_id: StringName) -> void:
	save_run()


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
	start_run(roles[0])


func _on_class_select_back() -> void:
	show_menu()
	menu_index = menu_items().find(&"new")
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
	if screen in [Screen.STAGE_CLEAR, Screen.FAILED, Screen.VICTORY, Screen.PAUSED]:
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
	var ids := MENU_LABELS.keys()
	for i in _menu_labels.size():
		var id: StringName = ids[i]
		var label := _menu_labels[i]
		label.visible = id in items
		var selected := items.find(id) == menu_index
		var text: String = MENU_LABELS[id]
		if id == &"continue" and label.visible:
			var run := load_run()
			text = (
				"Continue  (%s, stage %d)" % [Classes.display_name(run["hero"].role), run["stage"]]
			)
		elif id == &"dual" and not profile.dual_unlocked():
			text = "? Mode  (locked)"
		elif id == &"new" and selected and confirm_new:
			text = _confirm_text()
		label.text = ("»  " if selected else "    ") + text
		label.theme_type_variation = &"SelectedButton" if selected else &""
	var tip_id: StringName = items[clampi(menu_index, 0, items.size() - 1)]
	_menu_tip_text.text = MENU_TIPS[tip_id]
	if tip_id == &"dual" and not profile.dual_unlocked():
		_menu_tip_text.text = "Locked: %s" % Profile.dual_unlock_text()


func _confirm_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Replace saved run?  Tap again"
	return (
		"Replace saved run?  %s yes   %s no" % [Settings.prompt(&"swap"), Settings.prompt(&"back")]
	)


## A multi-touch button that sends `action` like a key would (so Raise can be
## held with one finger while the other drags tiles).
func _make_touch_button(action: StringName, text: String, pos: Vector2) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.texture_normal = TOUCH_BUTTON_NORMAL
	b.texture_pressed = TOUCH_BUTTON_PRESSED
	b.action = action
	b.position = pos
	b.scale = Vector2.ONE * TOUCH_BUTTON_SCALE
	b.visible = false
	var label := Label.new()
	label.text = text
	label.size = TOUCH_BUTTON_NORMAL.get_size()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color("#1c1f26"))
	b.add_child(label)
	$HUD.add_child(b)
	return b


func load_best() -> void:
	best = {"stage": 0, "score": 0}
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	var data: Variant = f.get_var()
	if data is Dictionary:
		best.merge(data, true)


func save_best() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_var(best)


## Saves the run so Continue resumes at the start of `at_stage` (default: the
## current stage) with the current hero and score.
func save_run(at_stage: int = -1) -> void:
	var f := FileAccess.open(run_path, FileAccess.WRITE)
	if f == null:
		return
	(
		f
		. store_var(
			{
				"version": RUN_VERSION,
				"mode": "normal",
				"stage": stage if at_stage < 0 else at_stage,
				"score": score,
				"heroes": [hero.to_dict()],
			}
		)
	)


## The saved run as {stage, score, hero: Hero}, or {} if there is none, it is
## damaged, or it is from before classes (RUN_VERSION).
func load_run() -> Dictionary:
	if not FileAccess.file_exists(run_path):
		return {}
	var f := FileAccess.open(run_path, FileAccess.READ)
	var data: Variant = f.get_var() if f != null else null
	if not data is Dictionary or not is_same(data.get("version"), RUN_VERSION):
		return {}  # Damaged, or from before classes (a text "2" is damaged too).
	var at: Variant = data.get("stage")
	var pts: Variant = data.get("score")
	var heroes: Variant = data.get("heroes")
	if typeof(at) != TYPE_INT or typeof(pts) != TYPE_INT or not heroes is Array:
		return {}
	var h: Variant = heroes[0] if not heroes.is_empty() else null
	if not h is Dictionary:
		return {}
	if at < 1 or at > Campaign.stage_count():
		return {}
	return {"stage": at, "score": maxi(0, pts), "hero": Hero.from_dict(h)}


func clear_run() -> void:
	if FileAccess.file_exists(run_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(run_path))
