class_name PauseMenu
extends PanelContainer
## The pause menu over a stage: Resume, Retry stage, Quit to menu. Retry and
## Quit ask first, since both drop the stage in progress. Back resumes, so no
## single press ever leaves a stage. Works by keyboard, pad, pointer and
## touch; the game acts on what is chosen.

## A row was chosen: &"resume", &"retry" or &"quit" (the last two only once
## confirmed).
signal chosen(id: StringName)

const ROWS: Array[StringName] = [&"resume", &"retry", &"quit"]
const LABELS: Dictionary = {
	&"resume": "Resume",
	&"retry": "Retry stage",
	&"quit": "Quit to menu",
}
## The rows that ask before acting -> [the row's words while asking, the verb
## for what it drops].
const ASKS: Dictionary = {
	&"retry": ["Retry? Choose again", "Retrying"],
	&"quit": ["Quit? Choose again", "Quitting"],
}
const ROW_SIZE := Vector2(340, 52)
const FONT_SIZE: int = 24
## Rows on a portrait phone: wider and taller, for thumbs.
const PORTRAIT_ROW_SIZE := Vector2(560, 72)
const PORTRAIT_FONT_SIZE: int = 28
const NOTE_SIZE: int = 16
const TITLE_COLOR := ClayUi.GOLD
const NOTE_COLOR := ClayUi.TEXT

## The selected row, an index into ROWS.
var index: int = 0
## The row asking to be chosen again (in ASKS), or &"" while none is.
var confirming: StringName = &""
## Where Retry and Quit send the run, in words ("stage 2 at LV 6").
var restart_at: String = ""

var _buttons: Array[Button] = []
var _note: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", TITLE_COLOR)
	box.add_child(title)
	for id in ROWS:
		var b := Button.new()
		b.custom_minimum_size = ROW_SIZE
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", FONT_SIZE)
		b.pressed.connect(_on_row_pressed.bind(id))
		b.mouse_entered.connect(_on_row_hovered.bind(id))
		box.add_child(b)
		_buttons.append(b)
	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(ROW_SIZE.x, 0)
	_note.add_theme_font_size_override("font_size", NOTE_SIZE)
	_note.add_theme_color_override("font_color", NOTE_COLOR)
	box.add_child(_note)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var step := 0
	if event.is_action_pressed("cursor_up"):
		step = -1
	elif event.is_action_pressed("cursor_down"):
		step = 1
	if step != 0:
		index = posmod(index + step, ROWS.size())
		confirming = &""
		Sound.play(&"menu_move")
		_refresh()
	elif event.is_action_pressed("swap"):
		activate(selected())
	elif event.is_action_pressed("back"):
		Sound.play(&"menu_back")
		chosen.emit(&"resume")
	else:
		return
	get_viewport().set_input_as_handled()


## Shows the menu on Resume. `at` says where Retry and Quit send the run
## ("stage 2 at LV 6").
func open(at: String) -> void:
	restart_at = at
	index = 0
	confirming = &""
	visible = true
	_refresh()


## Lays the menu out for a portrait phone (bigger rows), or back.
func set_portrait(on: bool) -> void:
	for b in _buttons:
		b.custom_minimum_size = PORTRAIT_ROW_SIZE if on else ROW_SIZE
		b.add_theme_font_size_override("font_size", PORTRAIT_FONT_SIZE if on else FONT_SIZE)
	_note.custom_minimum_size.x = (PORTRAIT_ROW_SIZE if on else ROW_SIZE).x
	reset_size()


func close() -> void:
	visible = false
	confirming = &""


func selected() -> StringName:
	return ROWS[index]


## Chooses row `id` as Swap would: Retry and Quit ask once first.
func activate(id: StringName) -> void:
	index = ROWS.find(id)
	if id in ASKS and confirming != id:
		confirming = id
		Sound.play(&"menu_move")
		_refresh()
		return
	Sound.play(&"menu_select")
	chosen.emit(id)


func _refresh() -> void:
	for i in ROWS.size():
		var id := ROWS[i]
		var on := i == index
		var text: String = LABELS[id]
		if id == confirming:
			text = ASKS[id][0]
		_buttons[i].text = ("»  " if on else "    ") + text
		_buttons[i].theme_type_variation = &"SelectedButton" if on else &""
	_note.visible = confirming != &""
	if _note.visible:  # The row itself says to choose it again.
		_note.text = "%s restarts %s." % [ASKS[confirming][1], restart_at]
	reset_size()


func _on_row_pressed(id: StringName) -> void:
	if not visible:
		return
	if ROWS.find(id) != index:
		confirming = &""
	activate(id)


func _on_row_hovered(id: StringName) -> void:
	if not visible or ROWS.find(id) == index:
		return
	index = ROWS.find(id)
	confirming = &""
	_refresh()
