class_name ClassSelect
extends Control
## Class select: a card per class in Classes.ROSTER. Unlocked cards show the
## class's look, role, stats and skill trees; locked ones show a dark
## silhouette, the word LOCKED and how to unlock it. Left/Right move, Swap
## picks, Back goes back (or un-picks the first of two). A tap on a card picks
## it. Dual mode picks two (left board first). Every state is in words.

signal chosen(roles: Array[StringName])
signal back

const CARD_SIZE := Vector2(172, 352)
const CARD_GAP: float = 12.0
const CARD_TOP: float = 112.0
## On a portrait phone the cards go in rows of this many, from this top.
const PORTRAIT_PER_ROW: int = 3
const PORTRAIT_CARD_TOP: float = 140.0
## Where its nodes go on a portrait phone (PortraitRects).
const PORTRAIT_RECTS: Dictionary = {
	".": Rect2(0, 0, 720, 1280),
	"Backdrop": Rect2(0, 0, 720, 1280),
	"Title": Rect2(60, 40, 600, 48),
	"Sub": Rect2(60, 90, 600, 28),
	"Detail": Rect2(30, 880, 660, 160),
	"Hint": Rect2(184, 1150, 516, 60),
	"BackButton": Rect2(24, 1150, 140, 60),
}
const SPRITE_SIZE: float = 96.0
const NAME_FONT_SIZE: int = 22
const TEXT_FONT_SIZE: int = 16
const SMALL_FONT_SIZE: int = 15
const SELECTED_COLOR := Color(1, 0.87, 0.23)
const NORMAL_COLOR := Color(0.88, 0.88, 0.92)
const DIM_COLOR := Color(0.7, 0.7, 0.76)
const LOCKED_COLOR := Color(1, 0.62, 0.55)
const CARD_COLOR := Color(0.13, 0.14, 0.18)
const OUTLINE_COLOR := Color(0.75, 0.75, 0.82)
## Swap and taps are ignored this long after opening, so the key that opened
## it can't also pick.
const OPEN_LOCK: float = 0.3

## The unlocks to show; set by open().
var profile: Profile = Profile.new()
## How many classes to pick: 1 for Normal, 2 for Dual.
var picks: int = 1
var index: int = 0
var picked: Array[StringName] = []

var _cards: Array[Dictionary] = []
var _lock: float = 0.0

@onready var _title: Label = $Title
@onready var _sub: Label = $Sub
@onready var _detail: Label = $Detail
@onready var _hint: Label = $Hint
@onready var _back_button: Button = $BackButton


func _ready() -> void:
	for i in Classes.ROSTER.size():
		var card := _make_card(Classes.ROSTER[i])
		(card["root"] as Control).gui_input.connect(_on_card_input.bind(i))
		_cards.append(card)
	_place_cards(false)
	_back_button.pressed.connect(_on_back_pressed)
	Settings.changed.connect(_refresh)
	Settings.device_changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	_lock = maxf(0.0, _lock - delta)


## Lays class select out for a portrait phone (the cards in two rows), or
## back for landscape (one row).
func set_portrait(on: bool) -> void:
	PortraitRects.apply(self, PORTRAIT_RECTS, on)
	_place_cards(on)


## Shows the cards for `who`'s unlocks, picking `count` classes.
func open(who: Profile, count: int = 1) -> void:
	profile = who
	picks = count
	picked = []
	index = clampi(index, 0, Classes.ROSTER.size() - 1)
	if not can_pick(Classes.ROSTER[index]):
		index = 0  # The Knight: always open, and nothing is picked yet.
	visible = true
	_lock = OPEN_LOCK
	_refresh()


func focused() -> StringName:
	return Classes.ROSTER[index]


## True if `role` can be picked now: unlocked, not picked already, and (in
## Dual Mode) not a Normal-only class.
func can_pick(role: StringName) -> bool:
	return profile.playable(role) and role not in picked and not _normal_only(role)


## Picks the focused class if it can be picked. With all picks made, emits
## chosen. Returns true if it was picked.
func pick() -> bool:
	var role := focused()
	if not can_pick(role):
		Sound.play(&"garbage_warn")
		_refresh()
		return false
	picked.append(role)
	Sound.play(&"menu_select")
	if picked.size() >= picks:
		visible = false
		chosen.emit(picked.duplicate())
	_refresh()
	return true


## Back: un-picks the last pick, or leaves.
func go_back() -> void:
	Sound.play(&"menu_back")
	if not picked.is_empty():
		picked.pop_back()
		_refresh()
		return
	visible = false
	back.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var handled := true
	if event.is_action_pressed("cursor_left", true) or event.is_action_pressed("cursor_up", true):
		index = posmod(index - 1, Classes.ROSTER.size())
		Sound.play(&"menu_move")
	elif (
		event.is_action_pressed("cursor_right", true)
		or event.is_action_pressed("cursor_down", true)
	):
		index = posmod(index + 1, Classes.ROSTER.size())
		Sound.play(&"menu_move")
	elif event.is_action_pressed("swap"):
		if _lock <= 0.0:
			pick()
	elif event.is_action_pressed("back"):
		go_back()
	else:
		handled = false
	if handled:
		_refresh()
		get_viewport().set_input_as_handled()


## A tap picks the card (a locked one is only focused, to show how to open it).
func _on_card_input(event: InputEvent, i: int) -> void:
	if not visible or not Settings.is_tap(event):
		return
	accept_event()
	index = i
	if _lock <= 0.0 and can_pick(focused()):
		pick()
	else:
		Sound.play(&"menu_move")
		_refresh()


func _on_back_pressed() -> void:
	if visible:
		go_back()


## "Ready", "LOCKED", "PICKED: left board" or "Normal Mode only", for one
## card.
func state_text(role: StringName) -> String:
	var at := picked.find(role)
	if at >= 0:
		return "PICKED: %s" % ("left board" if at == 0 else "right board")
	if not profile.unlocked(role):
		return "LOCKED"
	if _normal_only(role):
		return "Normal Mode only"
	return "Ready"


## One row of cards across landscape; rows of PORTRAIT_PER_ROW in portrait,
## each row centred.
func _place_cards(portrait: bool) -> void:
	var n := Classes.ROSTER.size()
	var per := PORTRAIT_PER_ROW if portrait else n
	var top := PORTRAIT_CARD_TOP if portrait else CARD_TOP
	for i in n:
		var row := floori(float(i) / per)
		var in_row := mini(per, n - row * per)
		var x0 := (size.x - (CARD_SIZE.x * in_row + CARD_GAP * (in_row - 1))) / 2.0
		var col := i % per
		var at := Vector2(x0 + col * (CARD_SIZE.x + CARD_GAP), top + row * (CARD_SIZE.y + CARD_GAP))
		(_cards[i]["root"] as Control).position = at


## In a Dual pick, the class's party role and, for the second pick, the
## pair's combo (Synergy): "" otherwise.
func dual_text(role: StringName) -> String:
	if picks < 2 or not Classes.DUAL_ROLE.has(role):
		return ""
	var out := " Dual role: %s." % Classes.DUAL_ROLE[role]
	if picked.size() == 1:
		var c := Synergy.combo(picked[0], role)
		if not c.is_empty():
			out += (
				"\nWith the %s: %s. %s." % [Classes.display_name(picked[0]), c["name"], c["text"]]
			)
	return out


## A card's role and trees: its Dual role and trees in a Dual pick.
func _card_mode_text(card: Dictionary, role: StringName) -> void:
	var dual := picks > 1 and Classes.DUAL_ROLE.has(role)
	var info := Classes.info(role)
	var role_label: Label = card["role"]
	var trees_label: Label = card["trees"]
	role_label.text = Classes.DUAL_ROLE[role] if dual else info["role"]
	var trees: Array = info["dual_trees"] if dual else info["trees"]
	trees_label.text = "Skills: %s" % " · ".join(trees)


## True if `role` plays Normal Mode only and this is a Dual Mode pick.
func _normal_only(role: StringName) -> bool:
	return picks > 1 and role in Classes.NORMAL_ONLY


func _make_card(role: StringName) -> Dictionary:
	var d := Classes.info(role)
	var root := Panel.new()
	root.size = CARD_SIZE
	root.mouse_filter = Control.MOUSE_FILTER_STOP  # The whole card is one tap target.
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_COLOR
	style.set_border_width_all(2)
	style.border_color = DIM_COLOR
	style.set_corner_radius_all(6)
	root.add_theme_stylebox_override("panel", style)
	add_child(root)
	var art := Control.new()
	art.position = Vector2((CARD_SIZE.x - SPRITE_SIZE) / 2.0, 14)
	art.size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	root.add_child(art)
	var outline: Array[TextureRect] = []
	var sprite: TextureRect = null
	var plate: Label = null
	if d["sprite"] != "":
		for off: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			var o := _sprite_rect(Battle.SPRITES[d["sprite"]], off)
			o.modulate = OUTLINE_COLOR
			art.add_child(o)
			outline.append(o)
		sprite = _sprite_rect(Battle.SPRITES[d["sprite"]], Vector2.ZERO)
		art.add_child(sprite)
	else:  # No art yet: an outlined plate with a question mark.
		plate = _label("?", 56, OUTLINE_COLOR)
		plate.size = art.size
		plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.4)
		box.set_border_width_all(2)
		box.border_color = OUTLINE_COLOR
		plate.add_theme_stylebox_override("normal", box)
		art.add_child(plate)
	var text := VBoxContainer.new()
	text.position = Vector2(8, SPRITE_SIZE + 24)
	text.size = Vector2(CARD_SIZE.x - 16, CARD_SIZE.y - SPRITE_SIZE - 32)
	text.add_theme_constant_override("separation", 2)
	root.add_child(text)
	var card := {
		"root": root,
		"style": style,
		"outline": outline,
		"sprite": sprite,
		"tint": d["tint"],
		"name": _label("", NAME_FONT_SIZE, NORMAL_COLOR),
		"role": _label(d["role"], TEXT_FONT_SIZE, DIM_COLOR),
		"stats": _label("", SMALL_FONT_SIZE, NORMAL_COLOR),
		"trees": _label("", SMALL_FONT_SIZE, NORMAL_COLOR),
		"state": _label("", TEXT_FONT_SIZE, NORMAL_COLOR),
	}
	var s := Classes.stats(role, 1)
	card["stats"].text = "HP %d  ATK %d  MAG %d" % [s["hp"], s["atk"], s["mag"]]
	card["trees"].text = "Skills: %s" % " · ".join(d["trees"])
	for key: String in ["name", "role", "stats", "trees", "state"]:
		text.add_child(card[key])
	for c: Control in [art, text] + text.get_children() + art.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func _sprite_rect(tex: Texture2D, off: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.position = off
	r.size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return r


func _label(words: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = words
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _refresh() -> void:
	if _cards.is_empty():
		return
	for i in _cards.size():
		var card_role := Classes.ROSTER[i]
		var card := _cards[i]
		var unlocked := profile.unlocked(card_role)
		var selected := i == index
		var state := state_text(card_role)
		var name_label: Label = card["name"]
		name_label.text = (
			("» " if selected else "") + (Classes.display_name(card_role) if unlocked else "???")
		)
		name_label.add_theme_color_override(
			"font_color", SELECTED_COLOR if selected else NORMAL_COLOR
		)
		var state_label: Label = card["state"]
		state_label.text = state
		state_label.add_theme_color_override(
			"font_color",
			LOCKED_COLOR if not unlocked or _normal_only(card_role) else SELECTED_COLOR
		)
		_card_mode_text(card, card_role)
		for key: String in ["role", "stats", "trees"]:
			(card[key] as Label).visible = unlocked
		var style: StyleBoxFlat = card["style"]
		style.border_color = SELECTED_COLOR if selected else DIM_COLOR
		style.set_border_width_all(4 if selected else 2)
		if card["sprite"] != null:  # Locked: a black shape with a light outline.
			(card["sprite"] as TextureRect).modulate = card["tint"] if unlocked else Color.BLACK
			for o: TextureRect in card["outline"]:
				o.visible = not unlocked
	var role := focused()
	if not profile.unlocked(role):
		_detail.text = "%s is locked. %s" % ["This class", Profile.unlock_text(role)]
	elif role in picked:
		_detail.text = (
			"The %s is on the %s already. Pick a different class."
			% [
				Classes.display_name(role),
				"left board" if picked.find(role) == 0 else "right board"
			]
		)
	elif _normal_only(role):
		_detail.text = (
			"The %s plays Normal Mode only. Pick another class for Dual."
			% [Classes.display_name(role)]
		)
	else:
		_detail.text = "%s: %s" % [Classes.display_name(role), Classes.info(role)["text"]]
		_detail.text += dual_text(role)
	if picks > 1:
		_title.text = "CHOOSE TWO HEROES"
		_sub.text = (
			"Dual Mode: the left board's hero"
			if picked.is_empty()
			else "Dual Mode: now the right board's hero"
		)
	else:
		_title.text = "CHOOSE YOUR HERO"
		_sub.text = "Normal Mode"
	if Settings.last_device == Settings.Device.TOUCH:
		_hint.text = "Tap a hero to choose them"
	else:
		_hint.text = (
			"%s choose   %s pick   %s back"
			% [
				Settings.moves_prompt(),
				Settings.prompt(&"swap"),
				Settings.prompt(&"back"),
			]
		)
	_back_button.text = "Back" if picked.is_empty() else "Undo pick"
