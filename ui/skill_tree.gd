class_name SkillTree
extends Control
## The hero's skill tree, shown after a stage when the hero has skill points.
## Its columns are the hero's class's two trees (Skills.TREES). Arrows move
## between the branches and tiers and a Continue row below them. Swap learns
## the selected skill, or on Continue starts the next stage; Back leaves to the
## menu. Every state is spelled out
## in text ("Learned", "Available", "Locked: ..."), never by color alone.

## The player chose Continue: start the next stage.
signal closed
## The player pressed Back: go to the menu.
signal quit
signal learned(id: StringName)

const NAME_FONT_SIZE: int = 18
const STATE_FONT_SIZE: int = 15
const HEADER_FONT_SIZE: int = 22
const ICON_SIZE: int = 60
const SELECTED_COLOR := ClayUi.GOLD
const NORMAL_COLOR := ClayUi.TEXT
const LEARNED_COLOR := ClayUi.GOOD
const DIM_COLOR := ClayUi.SOFT
## How far a skill's plaque reaches past what is on it.
const PLAQUE_ROOM := Vector2(14, 7)
## Learn and close keys are ignored this long after opening, so the Space
## that dismissed the stage-clear banner (or a mashed one) can't spend a point.
const OPEN_LOCK: float = 0.5
## Where its nodes go on a portrait phone (PortraitRects).
const PORTRAIT_RECTS: Dictionary = {
	".": Rect2(0, 0, 720, 1280),
	"Backdrop": Rect2(0, 0, 720, 1280),
	"Title": Rect2(60, 60, 600, 48),
	"Points": Rect2(60, 112, 600, 28),
	"Grid": Rect2(34, 170, 652, 520),
	"Continue": Rect2(60, 720, 600, 60),
	"Detail": Rect2(40, 800, 640, 200),
	"Hint": Rect2(40, 1120, 640, 120),
}
## A skill's state line wraps at this width or wider.
const STATE_MIN_WIDTH: float = 140.0

## The hero being upgraded; set by open(). Learning changes it directly.
var hero: Hero = Hero.new()
## Column index into the hero's trees (Skills.TREES).
var branch: int = 0
## 1..the trees' depth for a skill, continue_row() for the Continue row.
var tier: int = 1
## Shown on the Continue row, e.g. "Caverns".
var next_stage_name: String = ""
## Whose tree this is ("left board"), for the title, or "".
var board_name: String = ""

## [column][tier - 1] -> {name: Label, state: Label, icon: TextureRect}
var _cells: Array = []
## The branch ids shown, one per column.
var _branches: Array[int] = []
var _lock: float = 0.0

@onready var _grid: GridContainer = $Grid
@onready var _points: Label = $Points
@onready var _detail: Label = $Detail
@onready var _hint: Label = $Hint
@onready var _continue: Label = $Continue
@onready var _title: Label = $Title


func _ready() -> void:
	_build()
	_continue.mouse_filter = Control.MOUSE_FILTER_STOP
	_continue.gui_input.connect(_on_cell_input.bind(0, -1))
	Settings.changed.connect(_refresh)
	Settings.device_changed.connect(_refresh)
	_refresh()


## Shows the tree for `who`, starting on the first skill they can learn (or on
## Continue if there is none). `next_name` labels the Continue row; `board`
## names whose tree it is ("left board").
func open(who: Hero, next_name: String = "", board: String = "") -> void:
	hero = who
	board_name = board
	next_stage_name = next_name
	_build()
	branch = 0
	tier = continue_row()
	var found := false
	for t in range(1, Skills.TIERS + 1):
		for b in _branches.size():
			if not found and Skills.can_learn(hero, skill_at(b, t)):
				branch = b
				tier = t
				found = true
	visible = true
	_lock = OPEN_LOCK
	_refresh()


func _process(delta: float) -> void:
	_lock = maxf(0.0, _lock - delta)


## Continue: hide and start the next stage.
func close() -> void:
	visible = false
	closed.emit()


## Lays the tree out for a portrait phone, or back for landscape.
func set_portrait(on: bool) -> void:
	PortraitRects.apply(self, PORTRAIT_RECTS, on)


## Back: hide and go to the menu.
func leave() -> void:
	visible = false
	quit.emit()


## The selected skill, or &"" on the Continue row.
func selected() -> StringName:
	return skill_at(branch, tier) if tier <= Skills.TIERS else &""


## The Continue row's place, below the trees' last tier.
func continue_row() -> int:
	return Skills.TIERS + 1


## The hero's skill in column `b` at tier `t`.
func skill_at(b: int, t: int) -> StringName:
	return Skills.at(hero.role, _branches[b], t)


## (Re)builds the columns for the hero's class.
func _build() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_cells = []
	_branches = Skills.TREES.duplicate()
	_grid.columns = _branches.size()
	for b in _branches:
		var header := Label.new()
		header.text = Skills.branch_name(hero.role, b)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_theme_font_size_override("font_size", HEADER_FONT_SIZE)
		_grid.add_child(header)
		_cells.append([])
	for t in range(1, Skills.TIERS + 1):
		for b in _branches.size():
			var cell := _make_cell(b, skill_at(b, t))
			cell.gui_input.connect(_on_cell_input.bind(b, t))
			_grid.add_child(cell)


## Learns the selected skill if possible, or continues on the Continue row.
## Returns true if a skill was learned.
func learn_selected() -> bool:
	var id := selected()
	if id == &"":
		Sound.play(&"menu_select")
		close()
		return false
	if not Skills.learn(hero, id):
		Sound.play(&"garbage_warn")
		_refresh()
		return false
	Sound.play(&"level_up")
	learned.emit(id)
	_refresh()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var handled := true
	if event.is_action_pressed("cursor_up", true):
		tier = posmod(tier - 2, continue_row()) + 1
		Sound.play(&"menu_move")
	elif event.is_action_pressed("cursor_down", true):
		tier = posmod(tier, continue_row()) + 1
		Sound.play(&"menu_move")
	elif event.is_action_pressed("cursor_left", true):
		branch = posmod(branch - 1, _branches.size())
		Sound.play(&"menu_move")
	elif event.is_action_pressed("cursor_right", true):
		branch = posmod(branch + 1, _branches.size())
		Sound.play(&"menu_move")
	elif event.is_action_pressed("swap") or event.is_action_pressed("back"):
		if _lock > 0.0:
			pass  # Just opened: ignore, but still swallow the key.
		elif event.is_action_pressed("swap"):
			learn_selected()
		else:
			Sound.play(&"menu_back")
			leave()
	else:
		handled = false
	if handled:
		_refresh()
		get_viewport().set_input_as_handled()


func _make_cell(b: int, id: StringName) -> Control:
	var cell := HBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = load(ClayUi.icon_path(id))
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	var name_label := Label.new()
	name_label.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	var state_label := Label.new()
	state_label.add_theme_font_size_override("font_size", STATE_FONT_SIZE)
	# Wraps in portrait's narrow columns. The minimum width keeps an unlaid
	# label from wrapping per letter and stretching the grid down the screen.
	state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state_label.custom_minimum_size.x = STATE_MIN_WIDTH
	text.add_child(name_label)
	text.add_child(state_label)
	cell.draw.connect(_draw_plaque.bind(cell, b, Skills.SKILLS[id]["tier"]))
	cell.add_child(icon)
	cell.add_child(text)
	cell.mouse_filter = Control.MOUSE_FILTER_STOP  # The whole cell is one tap target.
	for c: Control in [icon, text, name_label, state_label]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_cells[b] as Array).append({"name": name_label, "state": state_label, "icon": icon})
	return cell


## The plaque under a skill, with a yellow rim if it is the one selected.
func _draw_plaque(cell: Control, b: int, t: int) -> void:
	var on := b == branch and t == tier
	var r := Rect2(-PLAQUE_ROOM, cell.size + PLAQUE_ROOM * 2.0)
	ClayUi.plaque(cell, ClayUi.PLAQUE_LIT if on else ClayUi.PLAQUE, r)


## Tap: the first tap on a skill selects it, a tap on the selected skill
## learns it (Swap's job), and a tap on Continue continues.
func _on_cell_input(event: InputEvent, b: int, t: int) -> void:
	if not visible or not Settings.is_tap(event):
		return
	accept_event()
	var row := continue_row() if t < 0 else t  # -1: the Continue row.
	var on_continue := row == continue_row()
	var already := (on_continue and tier == row) or (b == branch and row == tier)
	if not on_continue:
		branch = b
	tier = row
	if on_continue or already:
		if _lock <= 0.0:
			learn_selected()
	else:
		Sound.play(&"menu_move")
	_refresh()


## "Learned", "Available", or "Locked: <reason>" for one skill.
func state_text(id: StringName) -> String:
	if hero.has_skill(id):
		return "Learned"
	var reason := Skills.locked_reason(hero, id)
	if reason.is_empty():
		return "Available"
	if reason == Skills.NO_POINTS:
		return "Needs a skill point"
	return "Locked: %s" % reason


func _refresh() -> void:
	if _cells.is_empty():
		return
	_title.text = "%s SKILLS" % Classes.display_name(hero.role).to_upper()
	if board_name != "":
		_title.text = "%s:  %s" % [board_name.to_upper(), _title.text]
	for b in _branches.size():
		for t in range(1, Skills.TIERS + 1):
			var cell_id := skill_at(b, t)
			var cell: Dictionary = _cells[b][t - 1]
			var is_selected: bool = b == branch and t == tier
			((cell["icon"] as Control).get_parent() as Control).queue_redraw()
			var state := state_text(cell_id)
			(cell["name"] as Label).text = (
				("» " if is_selected else "   ") + String(Skills.SKILLS[cell_id]["name"])
			)
			(cell["state"] as Label).text = "   " + state
			var name_color := NORMAL_COLOR
			var state_color := DIM_COLOR
			if hero.has_skill(cell_id):
				name_color = LEARNED_COLOR
				state_color = LEARNED_COLOR
			if is_selected:
				name_color = SELECTED_COLOR
			(cell["name"] as Label).add_theme_color_override("font_color", name_color)
			(cell["state"] as Label).add_theme_color_override("font_color", state_color)
			(cell["icon"] as TextureRect).modulate = (
				Color.WHITE
				if hero.has_skill(cell_id) or Skills.locked_reason(hero, cell_id).is_empty()
				else Color(1, 1, 1, 0.45)
			)
	var id := selected()
	var on_continue := id == &""
	var goal := next_stage_name if not next_stage_name.is_empty() else "the next stage"
	_continue.text = ("» " if on_continue else "   ") + "Continue to %s" % goal
	_continue.add_theme_color_override("font_color", ClayUi.INK if on_continue else NORMAL_COLOR)
	_continue.add_theme_color_override(
		"font_shadow_color", Color.TRANSPARENT if on_continue else Color(0.03, 0.03, 0.08, 0.7)
	)
	_continue.add_theme_stylebox_override(
		"normal", ClayBox.of(ClayUi.BUTTON_LIT if on_continue else ClayUi.BUTTON)
	)
	_points.text = "Skill points: %d" % hero.skill_points
	if on_continue:
		_detail.text = "Start %s. Unspent points carry over." % goal
	else:
		_detail.text = (
			"%s: %s\n%s" % [Skills.SKILLS[id]["name"], Skills.SKILLS[id]["text"], state_text(id)]
		)
	if Settings.last_device == Settings.Device.TOUCH:
		_hint.text = "Tap a skill, tap again to learn   Menu button: menu"
	else:
		_hint.text = (
			"%s choose   %s learn or continue   %s menu"
			% [Settings.moves_prompt(), Settings.prompt(&"swap"), Settings.prompt(&"back")]
		)
