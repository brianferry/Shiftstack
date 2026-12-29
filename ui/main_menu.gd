class_name MainMenu
extends VBoxContainer
## The main menu's rows and the tip bar along the bottom: what each row says,
## which one is selected, and the pointer on them. The game owns the logic
## (which rows show, what Swap does) and calls refresh(); a tap or hover on a
## row signals up.

## A row was tapped or clicked.
signal row_pressed(id: StringName)
## The pointer moved onto a row.
signal row_hovered(id: StringName)

## Row id -> its label. The Continue rows only show while that mode has a
## saved run; "dual" reads "? Mode  (locked)" until Profile.dual_unlocked().
const LABELS: Dictionary = {
	&"continue": "Continue Normal",
	&"continue_dual": "Continue Dual",
	&"new": "Normal Mode",
	&"dual": "Dual Mode",
	&"options": "Options",
}
## Row id -> the tip along the bottom while it is selected.
const TIPS: Dictionary = {
	&"continue": "Pick up your saved Normal run where it left off.",
	&"continue_dual": "Pick up your saved Dual run where it left off.",
	&"new": "One hero, one board. Choose your class and fight through four areas.",
	&"dual": "Two heroes, two boards, a longer road: you play one board, a partner AI the other.",
	&"options": "Sound, controls, accessibility and difficulty.",
}

## Main menu blurb; the last line names the current keys.
const MENU_HINT: String = (
	"Swap tiles to make lines of 3+. Every cleared tile\n"
	+ "flies down to your hero: red strikes, pink heals,\n"
	+ "blue guards, yellow is your special, stars give EXP.\n"
	+ "Beat four areas of foes. Every 5 levels, learn a skill.\n"
	+ "%s"
)
## With this many menu rows or more (both Continue rows), the hint keeps only
## its controls line, so the menu stays above the battle strip.
const MENU_ROWS_FOR_SHORT_HINT: int = 5
## Row sizes in landscape and on a portrait phone (taller, for thumbs).
const ROW_SIZE := Vector2(380, 48)
const PORTRAIT_ROW_SIZE := Vector2(560, 64)

## The tip bar's text; set by the game (the bar sits outside the menu).
var tip_label: Label

## True on a portrait phone, where the whole blurb always fits.
var portrait: bool = false

var _choose: String = ""

## Row buttons, in LABELS order.
@onready var buttons: Array[Button] = [
	$Continue,
	$ContinueDual,
	$Start,
	$Dual,
	$Options,
]


func _ready() -> void:
	var ids := LABELS.keys()
	for i in buttons.size():
		buttons[i].pressed.connect(func() -> void: row_pressed.emit(ids[i]))
		buttons[i].mouse_entered.connect(func() -> void: row_hovered.emit(ids[i]))


## Sets the blurb's last line, the keys to choose and select ("Up/Down
## choose, Space select"), for a menu of `rows` rows.
func set_hint(choose: String, rows: int) -> void:
	_choose = choose
	_show_hint(rows)


## Shows `items` (in order) with the one at `index` selected. `texts` gives a
## row's words in place of its plain label (a saved run's details, the lock,
## the replace question); `tip_text` is the bar's text.
func refresh(items: Array[StringName], index: int, texts: Dictionary, tip_text: String) -> void:
	var ids := LABELS.keys()
	for i in buttons.size():
		var id: StringName = ids[i]
		var b := buttons[i]
		b.visible = id in items
		var selected := items.find(id) == index
		b.text = ("»  " if selected else "    ") + texts.get(id, LABELS[id])
		b.theme_type_variation = &"SelectedButton" if selected else &""
	if tip_label != null:
		tip_label.text = tip_text
	_show_hint(items.size())


func _show_hint(rows: int) -> void:
	var short := rows >= MENU_ROWS_FOR_SHORT_HINT and not portrait
	($MenuHint as Label).text = _choose if short else MENU_HINT % _choose


## Lays the menu out for a portrait phone (bigger rows), or back.
func set_portrait(on: bool) -> void:
	portrait = on
	for b in buttons:
		b.custom_minimum_size = PORTRAIT_ROW_SIZE if on else ROW_SIZE


## The button for row `id`.
func button(id: StringName) -> Button:
	return buttons[LABELS.keys().find(id)]


## The rows' texts that differ from LABELS: each Continue row names its
## saved run (`load_run(mode)` reads it), a locked Dual Mode reads "? Mode",
## and the `selected` row asks before replacing a run while `confirm` is set.
static func row_texts(
	items: Array[StringName],
	load_run: Callable,
	dual_unlocked: bool,
	selected: StringName,
	confirm: bool
) -> Dictionary:
	var texts := {}
	for id: StringName in [&"continue", &"continue_dual"]:
		if id in items:
			var mode := Saves.DUAL if id == &"continue_dual" else Saves.NORMAL
			texts[id] = continue_text(id, load_run.call(mode))
	if not dual_unlocked:
		texts[&"dual"] = "? Mode  (locked)"
	if confirm and selected in [&"new", &"dual"]:
		texts[selected] = confirm_text()
	return texts


## A row's tip; a locked Dual Mode's says how to unlock it.
static func tip(id: StringName, dual_unlocked: bool) -> String:
	if id == &"dual" and not dual_unlocked:
		return "Locked: %s" % Profile.dual_unlock_text()
	return TIPS[id]


## The row text while it asks before replacing a saved run, in the last
## device's prompts.
static func confirm_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Replace saved run?  Tap again"
	return (
		"Replace saved run?  %s yes   %s no" % [Settings.prompt(&"swap"), Settings.prompt(&"back")]
	)


## "Continue Normal  (Knight, stage 3)" or "Continue Dual  (Knight + Mage,
## stage 2)", for a saved run {stage, heroes}.
static func continue_text(id: StringName, run: Dictionary) -> String:
	var names: PackedStringArray = []
	for h: Hero in run["heroes"]:
		names.append(Classes.display_name(h.role))
	return "%s  (%s, stage %d)" % [LABELS[id], " + ".join(names), run["stage"]]
