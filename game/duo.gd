class_name DuoGame
extends Node2D
## Dual-board test mode: two boards, each feeding its own party member (a
## Knight on the left, a Mage on the right), against one boss that attacks
## them in turn. The player controls one board at a time and switches with
## Switch board (Tab / LB) or by tapping the other board; the idle board keeps
## rising and taking garbage. Either stack topping out or either hero falling
## fails the fight. It saves nothing itself; a win signals up (won) and the
## main game records it on the profile.
##
## The main game instances this scene from its menu and frees it on Back.
## Like game.gd it wires the boards into the battle (call down, signal up)
## and pushes the player's settings down.

## The boss is down. The main game records it.
signal won

enum State { PLAY, PAUSED, FAILED, VICTORY }

const INPUT_LOCK: float = 0.8  ## Ignore banner keys briefly after the fight ends.
const MESSAGE_TIME: float = 1.6
const PANEL_TEXT := Color(0.85, 0.85, 0.9)
const DIM_TEXT := Color(0.6, 0.6, 0.65)
const ACTIVE_COLOR := Color(1, 0.87, 0.23)
const CARD_COLOR := Color(0.12, 0.13, 0.17, 0.95)
const CARD_TOP: float = 70.0
const CARD_H: float = 146.0
## Tile kind -> sound when its orb reaches a hero (as in game.gd).
const ORB_SOUNDS: Dictionary = {
	StackBoard.Kind.SWORD: &"strike",
	StackBoard.Kind.HEART: &"heal",
	StackBoard.Kind.FROST: &"frost",
	StackBoard.Kind.LEAF: &"thorn",
	StackBoard.Kind.STAR: &"exp",
}

var state: State = State.PLAY
## The board (and party slot) the player controls: 0 left, 1 right.
var focused: int = 0
## Seconds of fighting so far (wall time, paused while not playing).
var fight_time: float = 0.0
var heroes: Array[Hero] = []

var _lock: float = 0.0
var _message_timer: float = 0.0
var _banner_head: String = ""
var _banner_pressed: bool = false
## "COUNTER!" or "BREAK!" lines for the popup of the clear being handled.
var _clear_action: String = ""

@onready var boards: Array[StackBoard] = [$BoardA, $BoardB]
@onready var battle: Battle = $Battle
@onready var _message: Label = $HUD/Message
@onready var _help: Label = $HUD/Help
@onready var _banner: Label = $HUD/Banner


func _ready() -> void:
	for i in boards.size():
		var b := boards[i]
		b.cleared.connect(_on_board_cleared.bind(i))
		b.topped_out.connect(_on_topped_out.bind(i))
		b.swapped.connect(Sound.play.bind(&"swap"))
		b.garbage_landed.connect(Sound.play.bind(&"garbage_land"))
	battle.garbage_attack.connect(_on_garbage_attack)
	battle.hero_defeated.connect(_on_hero_defeated)
	battle.hero_hurt.connect(_on_hero_hurt)
	battle.stage_cleared.connect(_on_won)
	battle.enemy_defeated.connect(_on_enemy_defeated)
	battle.orb_landed.connect(_on_orb_landed)
	battle.countered.connect(_on_countered)
	battle.broke.connect(_on_broke)
	Settings.changed.connect(apply_settings)
	Settings.changed.connect(_refresh_prompts)
	Settings.device_changed.connect(_refresh_prompts)
	_banner.gui_input.connect(_on_banner_input)
	start()


func _exit_tree() -> void:
	for b in boards:
		b.reset(0)  # Breaks garbage's Tile <-> Garbage reference cycles.


func _process(delta: float) -> void:
	_lock -= delta
	if state == State.PLAY:
		fight_time += delta
	if _message_timer > 0.0:
		_message_timer -= delta
		_message.modulate.a = clampf(_message_timer / 0.4, 0.0, 1.0)
	for i in boards.size():
		boards[i].threat = battle.threat(i)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if state != State.PLAY:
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
	if _lock > 0.0:
		return
	match state:
		State.PAUSED:
			if event.is_action_pressed("swap"):
				resume()
		State.FAILED, State.VICTORY:
			if event.is_action_pressed("restart"):
				start()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var mid := 480.0
	draw_string(
		font, Vector2(320, 34), "DUAL BOARDS", HORIZONTAL_ALIGNMENT_CENTER, 320, 24, PANEL_TEXT
	)
	var sub := "one boss  ·  %s" % _time_text()
	draw_string(font, Vector2(320, 56), sub, HORIZONTAL_ALIGNMENT_CENTER, 320, 14, DIM_TEXT)
	for i in heroes.size():
		_draw_card(i, Rect2(mid - 160 + i * 164, CARD_TOP, 156, CARD_H), font)
	# The focused board gets a bright frame around its well and the garbage
	# and threat lines above it (its card also says ACTIVE).
	if state == State.PLAY or state == State.PAUSED:
		var size := Vector2(StackBoard.COLS, StackBoard.ROWS) * StackBoard.CELL
		var frame := Rect2(boards[focused].position + Vector2(-7, -34), size + Vector2(14, 41))
		draw_rect(frame, ACTIVE_COLOR, false, 3.0)


# --- Flow ------------------------------------------------------------------


## Starts (or restarts) the fight with a fresh party and fresh boards.
func start() -> void:
	var duo := Campaign.DUO
	var level: int = duo["level"]
	heroes = []
	var members: Array[Dictionary] = []
	for d: Dictionary in Campaign.DUO_PARTY:
		var h := Campaign.duo_hero(d)
		heroes.append(h)
		var m := d.duplicate()
		m["hero"] = h
		members.append(m)
	apply_settings()
	var seed_value := randi()
	for i in boards.size():
		boards[i].reset(seed_value + i * 7919, level)
		boards[i].active = true
		boards[i].visible = true
	battle.start_fight(duo["stage"], duo["foe"], members, Campaign.DUO_FOE_X)
	battle.active = true
	state = State.PLAY
	fight_time = 0.0
	_banner.visible = false
	set_focus(0)
	_refresh_prompts()
	Sound.play(&"stage_start")
	Sound.play_music(battle.stage_info()["music"])
	_show_message("%s attacks the Knight and the Mage in turn!" % duo["foe"]["name"])


## Gives the player control of board `i`; the other keeps playing by itself.
func set_focus(i: int) -> void:
	focused = i
	for j in boards.size():
		boards[j].player_controlled = j == i
	_refresh_prompts()


## Freezes the fight in place (the window or browser tab lost focus).
func pause() -> void:
	if state != State.PLAY:
		return
	state = State.PAUSED
	_set_running(false)
	_banner_head = "PAUSED"
	_refresh_banner()
	_banner.visible = true


func resume() -> void:
	if state != State.PAUSED:
		return
	state = State.PLAY
	_set_running(true)
	_banner.visible = false


## Pushes the player's settings down to both boards and the battle.
func apply_settings() -> void:
	for b in boards:
		b.reduce_flashing = Settings.reduce_flashing
		b.raise_toggle = Settings.raise_toggle
		b.rise_mult = Settings.rise_mult() * Campaign.DUO["rise_mult"]
		b.speed = Campaign.GAME_SPEED
	battle.reduce_flashing = Settings.reduce_flashing
	battle.reduce_motion = Settings.reduce_motion
	battle.damage_mult = Settings.damage_mult()
	battle.speed = Campaign.GAME_SPEED


func _set_running(on: bool) -> void:
	for b in boards:
		b.active = on
		if not on:
			b.raise_held = false
	battle.active = on


func _end(new_state: State, text: String) -> void:
	state = new_state
	_set_running(false)
	for b in boards:
		b.dimmed = true
	_lock = INPUT_LOCK
	_banner_head = text
	_refresh_banner()
	_banner.visible = true
	if new_state == State.FAILED:
		Sound.stop_music()
		Sound.play(&"stage_fail")
	else:
		Sound.play(&"stage_clear")


# --- Signals ---------------------------------------------------------------


func _on_board_cleared(info: Dictionary, slot: int) -> void:
	var size: int = info["size"]
	var chain: int = info["chain"]
	Sound.play(&"pop", 1.0 + 0.1 * (chain - 1))
	_clear_action = ""
	battle.on_clear(size, chain, slot)
	var board := boards[slot]
	var tiles: Array = []
	for t: Dictionary in info["tiles"]:
		tiles.append({"color": t["color"], "pos": board.to_global(t["pos"]), "delay": t["delay"]})
	battle.feed(tiles, chain, slot)
	var title := ""
	if chain >= 2:
		title = "CHAIN x%d\n" % chain
	elif size >= 4:
		title = "x%d\n" % size
	if title != "" or _clear_action != "":
		board.add_popup(title + _clear_action, info["pos"])


func _on_topped_out(slot: int) -> void:
	if state == State.PLAY:
		var who: String = Campaign.DUO_PARTY[slot]["label"].capitalize()
		_end(State.FAILED, "FIGHT LOST\nThe %s's stack topped out" % who)


func _on_hero_defeated() -> void:
	if state != State.PLAY:
		return
	var who := "A hero"
	for i in heroes.size():
		if heroes[i].hp <= 0:
			who = "The %s" % Campaign.DUO_PARTY[i]["label"].capitalize()
	_end(State.FAILED, "FIGHT LOST\n%s fell" % who)


func _on_won() -> void:
	if state == State.PLAY:
		_end(State.VICTORY, "BOSS DOWN!\nTime %s" % _time_text())
		won.emit()


## Adds a line under the end banner's heading, such as what the win unlocked.
func add_banner_line(text: String) -> void:
	_banner_head += "\n" + text
	_refresh_banner()


func _on_garbage_attack(width: int, slot: int) -> void:
	if state != State.PLAY:
		return
	var widths: Array[int] = [width]
	boards[slot].receive_garbage(widths)
	Sound.play(&"garbage_warn")
	_show_message("Garbage for the %s!" % Campaign.DUO_PARTY[slot]["label"].capitalize())


func _on_enemy_defeated(_index: int) -> void:
	for b in boards:  # Won: stop both stacks while the last orbs land.
		b.rise_paused = true
		b.cancel_pending(b.pending.size())
	Sound.play(&"enemy_down")


func _on_hero_hurt(_amount: int) -> void:
	Sound.play(&"hurt")


func _on_orb_landed(kind: int) -> void:
	Sound.play(ORB_SOUNDS[kind])


func _on_countered() -> void:
	_clear_action += "COUNTER!\n"
	Sound.play(&"counter", 1.2)
	_show_message("Countered the heavy hit!")


func _on_broke() -> void:
	_clear_action += "BREAK!\n"
	Sound.play(&"break", 0.7)
	_show_message("%s is staggered!" % battle.enemy.name)


## A tap on the end banner does what its main key does, on the finger's lift.
func _on_banner_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_banner_pressed = _lock <= 0.0
		return
	if not _banner_pressed:
		return
	_banner_pressed = false
	match state:
		State.PAUSED:
			resume()
		State.FAILED, State.VICTORY:
			start()


# --- HUD -------------------------------------------------------------------


func _show_message(text: String) -> void:
	_message.text = text
	_message_timer = MESSAGE_TIME


func _time_text() -> String:
	var s := floori(fight_time)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


## Rewrites the help and banner prompts for the device in use.
func _refresh_prompts() -> void:
	var p := Settings.prompt
	var lines: PackedStringArray = []
	if Settings.last_device == Settings.Device.TOUCH:
		lines.append("Drag tiles to swap. Tap the other board to switch to it.")
	else:
		lines.append("%s  switch board   %s  menu" % [p.call(&"switch_board"), p.call(&"back")])
		lines.append("%s  move" % Settings.moves_prompt())
		lines.append("%s  swap   %s  raise" % [p.call(&"swap"), p.call(&"raise")])
	lines.append("Both stacks keep rising. Keep both heroes standing to win.")
	_help.text = "\n".join(lines)
	if _banner.visible:
		_refresh_banner()


func _refresh_banner() -> void:
	var p := Settings.prompt
	var lines: PackedStringArray = []
	match state:
		State.PAUSED:
			lines.append("%s  resume" % p.call(&"swap"))
		State.FAILED, State.VICTORY:
			lines.append("%s  fight again" % p.call(&"restart"))
	if Settings.last_device != Settings.Device.TOUCH:
		lines.append("%s  menu" % p.call(&"back"))
	_banner.text = _banner_head + "\n\n" + "\n".join(lines)


## A party member's card in the centre column, beside its board.
func _draw_card(i: int, r: Rect2, font: Font) -> void:
	var h := heroes[i]
	var active := i == focused and state == State.PLAY
	draw_rect(r, CARD_COLOR)
	draw_rect(r, ACTIVE_COLOR if active else StackBoard.BORDER_COLOR, false, 3.0 if active else 2.0)
	var x := r.position.x + 10
	var w := r.size.x - 20
	var y := r.position.y
	var label: String = Campaign.DUO_PARTY[i]["label"]
	draw_string(font, Vector2(x, y + 24), label, HORIZONTAL_ALIGNMENT_LEFT, w, 18, Color.WHITE)
	var lv := "LV %d" % h.lv
	draw_string(font, Vector2(x, y + 24), lv, HORIZONTAL_ALIGNMENT_RIGHT, w, 16, ACTIVE_COLOR)
	# Focus in words, never by color alone.
	var status := "ACTIVE" if active else "%s: switch" % Settings.prompt(&"switch_board")
	var status_color := ACTIVE_COLOR if active else DIM_TEXT
	draw_string(font, Vector2(x, y + 46), status, HORIZONTAL_ALIGNMENT_LEFT, w, 14, status_color)
	var hp := "HP %d / %d" % [h.hp, h.max_hp]
	draw_string(font, Vector2(x, y + 74), hp, HORIZONTAL_ALIGNMENT_LEFT, w, 16, Color.WHITE)
	var frac := float(h.hp) / h.max_hp
	draw_rect(Rect2(x, y + 82, w, 10), Color(0, 0, 0, 0.6))
	draw_rect(
		Rect2(x + 1, y + 83, (w - 2) * clampf(frac, 0.0, 1.0), 8),
		Battle.HP_GOOD if frac > 0.3 else Battle.HP_LOW
	)
	var atk := "ATK %d" % h.atk
	var mag := "MAG %d" % h.mag
	draw_string(font, Vector2(x, y + 118), atk, HORIZONTAL_ALIGNMENT_LEFT, w, 16, PANEL_TEXT)
	draw_string(font, Vector2(x, y + 118), mag, HORIZONTAL_ALIGNMENT_RIGHT, w, 16, PANEL_TEXT)
	var lean := "strikes" if h.atk >= h.mag else "spells"
	draw_string(font, Vector2(x, y + 138), lean, HORIZONTAL_ALIGNMENT_LEFT, w, 14, DIM_TEXT)
