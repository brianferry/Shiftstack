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

## Row id -> its label. Continue only shows while a run is saved.
const LABELS: Dictionary = {
	&"continue": "Continue",
	&"new": "New Run",
	&"options": "Options",
}
## Row id -> the tip along the bottom while it is selected.
const TIPS: Dictionary = {
	&"continue": "Pick up your saved run where it left off.",
	&"new":
	"Pick two heroes and fight through 12 stages: you play one board, a partner AI the other.",
	&"options": "Sound, controls, accessibility and difficulty.",
}

## Main menu blurb; the last line names the current keys.
const MENU_HINT: String = (
	"Swap tiles to make lines of 3+. Every cleared tile\n"
	+ "flies down to its board's hero: red weapons strike, pink\n"
	+ "hearts heal, blue guards, yellow is the special, stars give EXP.\n"
	+ "Two boards, two heroes: play one, a partner AI the other.\n"
	+ "%s"
)
## With this many menu rows or more, the hint keeps only its controls line,
## so the menu stays above the battle strip.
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
@onready var buttons: Array[Button] = [$Continue, $Start, $Options]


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


## The rows' texts that differ from LABELS: Continue names the saved run
## (`run`, from Saves.load_run), and New Run asks before replacing it while
## `confirm` is set.
static func row_texts(items: Array[StringName], run: Dictionary, confirm: bool) -> Dictionary:
	var texts := {}
	if &"continue" in items and not run.is_empty():
		texts[&"continue"] = continue_text(run)
	if confirm:
		texts[&"new"] = confirm_text()
	return texts


## The row text while it asks before replacing a saved run, in the last
## device's prompts.
static func confirm_text() -> String:
	if Settings.last_device == Settings.Device.TOUCH:
		return "Replace saved run?  Tap again"
	return (
		"Replace saved run?  %s yes   %s no" % [Settings.prompt(&"swap"), Settings.prompt(&"back")]
	)


## "Continue  (Knight + Mage, stage 2)", for a saved run {stage, heroes}.
static func continue_text(run: Dictionary) -> String:
	var names: PackedStringArray = []
	for h: Hero in run["heroes"]:
		names.append(Classes.display_name(h.role))
	return "%s  (%s, stage %d)" % [LABELS[&"continue"], " + ".join(names), run["stage"]]
