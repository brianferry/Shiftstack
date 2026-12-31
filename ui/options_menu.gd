class_name OptionsMenu
extends Control
## Options screen for keyboard, controller and touch. Up/Down choose a row,
## Left/Right change it, Swap activates it, Back closes; a tap selects and
## activates a row (volume: tap the left half to lower, the right to raise).
## Every change saves at once through the Settings autoload.

signal closed

const ROW_FONT_SIZE: int = 18
const SELECTED_COLOR := ClayUi.INK  ## On the yellow clay under the row.
const NORMAL_COLOR := ClayUi.TEXT
## How far the plaque under the rows reaches past them.
const PLAQUE_ROOM := Vector2(28, 16)
## Row height on touch, so each row is a comfortable tap target.
const TOUCH_ROW_HEIGHT: int = 46
## Rows on a portrait phone: taller, for thumbs.
const PORTRAIT_ROW_HEIGHT: int = 64
## The same with the key rows showing (no touch screen), so all of them fit.
const PORTRAIT_KEYS_ROW_HEIGHT: int = 50
## Where its nodes go on a portrait phone (PortraitRects).
const PORTRAIT_RECTS: Dictionary = {
	".": Rect2(0, 0, 720, 1280),
	"Backdrop": Rect2(0, 0, 720, 1280),
	"Title": Rect2(60, 60, 600, 48),
	"Rows": Rect2(40, 140, 640, 960),
	"Hint": Rect2(40, 1120, 640, 120),
}

## Row kinds: toggle (bool option), volume (0..1), bind (key for an action),
## reset, back.
var rows: Array[Dictionary] = []
var index: int = 0
var waiting_for_key: bool = false
## True while laid out for a portrait phone (set_portrait).
var portrait: bool = false

## The plaque the rows are written on.
var _plaque: Panel

@onready var _rows_box: VBoxContainer = $Rows
@onready var _hint: Label = $Hint


func _ready() -> void:
	rows = [
		{"kind": "toggle", "key": "reduce_flashing", "label": "Reduce flashing"},
		{"kind": "toggle", "key": "reduce_motion", "label": "Reduce motion"},
		{"kind": "toggle", "key": "easy_mode", "label": "Easy mode (slower stack, softer hits)"},
		{
			"kind": "toggle",
			"key": "raise_toggle",
			"label": "Raise stack",
			"on": "Press to toggle",
			"off": "Hold"
		},
		{"kind": "volume", "key": "music_volume", "label": "Music volume"},
		{"kind": "volume", "key": "sfx_volume", "label": "Effects volume"},
	]
	for action in Settings.REMAPPABLE:
		rows.append({"kind": "bind", "key": action, "label": Settings.ACTION_NAMES[action]})
	rows.append({"kind": "reset", "label": "Reset to defaults"})
	rows.append({"kind": "back", "label": "Back"})
	_plaque = Panel.new()
	_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plaque)
	move_child(_plaque, _rows_box.get_index())
	_rows_box.resized.connect(_fit_plaque)
	for i in rows.size():
		var line := HBoxContainer.new()
		var name_label := Label.new()
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		var value_label := Label.new()
		value_label.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
		line.add_child(name_label)
		line.add_child(value_label)
		line.mouse_filter = Control.MOUSE_FILTER_STOP
		line.gui_input.connect(_on_row_input.bind(i, line))
		line.draw.connect(_draw_line.bind(line, i))
		_rows_box.add_child(line)
	Settings.changed.connect(_refresh)
	Settings.device_changed.connect(_on_device_changed)
	_refresh()


func _fit_plaque() -> void:
	_plaque.position = _rows_box.position - PLAQUE_ROOM
	var used := Vector2(_rows_box.size.x, _rows_box.get_combined_minimum_size().y)
	_plaque.size = used + PLAQUE_ROOM * 2.0


## The yellow clay under the selected row.
func _draw_line(line: Control, i: int) -> void:
	if i == index:
		var r := Rect2(Vector2.ZERO, line.size).grow_individual(12, 2, 12, 2)
		ClayUi.plaque(line, ClayUi.BUTTON_LIT, r)


func open() -> void:
	index = 0
	waiting_for_key = false
	visible = true
	_hint.text = ""
	_refresh()


func close() -> void:
	visible = false
	waiting_for_key = false
	closed.emit()


## Lays the menu out for a portrait phone, or back for landscape.
func set_portrait(on: bool) -> void:
	portrait = on
	PortraitRects.apply(self, PORTRAIT_RECTS, on)
	_fit_plaque()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if waiting_for_key:
		if event is InputEventJoypadButton and event.is_pressed():
			get_viewport().set_input_as_handled()
			_bind_pad((event as InputEventJoypadButton).button_index)
		elif event is InputEventKey and event.is_pressed() and not event.is_echo():
			get_viewport().set_input_as_handled()
			_bind_key(event as InputEventKey)
		return

	var handled := true
	if event.is_action_pressed("cursor_up", true):
		index = posmod(index - 1, rows.size())
		Sound.play(&"menu_move")
	elif event.is_action_pressed("cursor_down", true):
		index = posmod(index + 1, rows.size())
		Sound.play(&"menu_move")
	elif event.is_action_pressed("cursor_left", true):
		_adjust(-1)
	elif event.is_action_pressed("cursor_right", true):
		_adjust(1)
	elif event.is_action_pressed("swap"):
		_activate()
	elif event.is_action_pressed("back"):
		Sound.play(&"menu_back")
		close()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		_refresh()


func _on_device_changed() -> void:
	if waiting_for_key and Settings.last_device == Settings.Device.TOUCH:
		waiting_for_key = false  # A touch screen has no key to press, so stop waiting.
		_hint.text = "Rebinding cancelled."
	elif not waiting_for_key:
		_hint.text = ""  # Let _refresh write the hint for the new device.
	_refresh()


## The key `key` was pressed while waiting to rebind the selected row. Escape
## cancels; a menu key is refused.
func _bind_key(key: InputEventKey) -> void:
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	waiting_for_key = false
	var action: StringName = rows[index]["key"]
	var holder := Settings.holder_of(code)
	var key_label := OS.get_keycode_string(code)
	if code == KEY_ESCAPE:
		_hint.text = "Rebinding cancelled."
	elif Settings.rebind(action, code):
		_hint.text = _bound_text(key_label, holder, action)
		Sound.play(&"menu_select")
	else:
		_hint.text = "%s is reserved for menus." % key_label
		Sound.play(&"garbage_warn")
	_refresh()


## "Bound to X.", naming the action it was taken from, if any.
func _bound_text(label: String, holder: StringName, action: StringName) -> String:
	if holder != &"" and holder != action:
		return "Bound to %s (moved from %s)." % [label, Settings.ACTION_NAMES[holder]]
	return "Bound to %s." % label


func _bind_pad(button: JoyButton) -> void:
	waiting_for_key = false
	var action: StringName = rows[index]["key"]
	var holder := Settings.pad_holder_of(button)
	var label: String = Settings.PAD_NAMES.get(button, "Button %d" % button)
	if button in Settings.RESERVED_BUTTONS:
		_hint.text = "Rebinding cancelled."
	elif Settings.rebind_pad(action, button):
		_hint.text = _bound_text(label, holder, action)
		Sound.play(&"menu_select")
	_refresh()


## A tap selects a row and activates it. On a volume row the left half of
## the row lowers it and the right half raises it.
func _on_row_input(event: InputEvent, i: int, line: Control) -> void:
	if not visible or waiting_for_key or not Settings.is_tap(event):
		return
	accept_event()
	index = i
	if rows[i]["kind"] == "volume":
		var x := (event as InputEventMouseButton).position.x
		_adjust(-1 if x < line.size.x * 0.5 else 1)
	else:
		_activate()
	_refresh()


func _adjust(dir: int) -> void:
	var row := rows[index]
	match row["kind"]:
		"toggle":
			Settings.set_option(row["key"], not Settings.get(row["key"]))
			Sound.play(&"menu_select")
		"volume":
			var v: float = Settings.get(row["key"])
			Settings.set_option(row["key"], snappedf(v + dir * Settings.VOLUME_STEP, 0.01))
			Sound.play(&"menu_move")


func _activate() -> void:
	var row := rows[index]
	match row["kind"]:
		"toggle", "volume":
			_adjust(1)
		"bind":
			waiting_for_key = true
			_hint.text = ("Press a key or pad button for %s (Esc or B cancels)." % row["label"])
			Sound.play(&"menu_select")
		"reset":
			Settings.reset_to_defaults()
			_hint.text = "Options and controls reset."
			Sound.play(&"menu_select")
		"back":
			Sound.play(&"menu_back")
			close()


func _refresh() -> void:
	if _rows_box == null or _rows_box.get_child_count() != rows.size():
		return
	for i in rows.size():
		var row := rows[i]
		var line := _rows_box.get_child(i) as HBoxContainer
		var name_label := line.get_child(0) as Label
		var value_label := line.get_child(1) as Label
		var selected := i == index
		var touch := Settings.last_device == Settings.Device.TOUCH
		# Rebinding needs a keyboard or pad, so touch hides those rows.
		line.visible = not (touch and row["kind"] == "bind")
		var tall := TOUCH_ROW_HEIGHT if touch else 0
		if portrait:
			tall = PORTRAIT_ROW_HEIGHT if touch else PORTRAIT_KEYS_ROW_HEIGHT
		line.custom_minimum_size.y = tall
		name_label.text = ("»  " if selected else "    ") + row["label"]
		value_label.text = _value_text(row, selected)
		var color := SELECTED_COLOR if selected else NORMAL_COLOR
		name_label.add_theme_color_override("font_color", color)
		value_label.add_theme_color_override("font_color", color)
		var shade := Color.TRANSPARENT if selected else Color(0.03, 0.03, 0.08, 0.7)
		name_label.add_theme_color_override("font_shadow_color", shade)
		value_label.add_theme_color_override("font_shadow_color", shade)
		line.queue_redraw()
	_fit_plaque()
	if not waiting_for_key and _hint.text.is_empty():
		_hint.text = _default_hint()


func _default_hint() -> String:
	match Settings.last_device:
		Settings.Device.TOUCH:
			return "Tap a row to change it. Volume: tap left to lower, right to raise."
		Settings.Device.PAD:
			if Settings.moves_prompt() == "D-pad":  # All four keep their defaults.
				return (
					"D-pad choose and change   %s change   %s back"
					% [Settings.prompt(&"swap"), Settings.prompt(&"back")]
				)
			return (
				"%s choose   %s/%s or %s change   %s back"
				% [
					Settings.moves_prompt(true),
					Settings.pad_short_name(&"cursor_left"),
					Settings.pad_short_name(&"cursor_right"),
					Settings.prompt(&"swap"),
					Settings.prompt(&"back"),
				]
			)
	return (
		"%s choose   %s/%s or %s change   Esc back"
		% [
			Settings.moves_prompt(true),
			Settings.key_name(&"cursor_left"),
			Settings.key_name(&"cursor_right"),
			Settings.key_name(&"swap"),
		]
	)


func _value_text(row: Dictionary, selected: bool) -> String:
	match row["kind"]:
		"toggle":
			var on: bool = Settings.get(row["key"])
			return row.get("on", "On") if on else row.get("off", "Off")
		"volume":
			return "%d%%" % roundi(float(Settings.get(row["key"])) * 100.0)
		"bind":
			if waiting_for_key and selected:
				return "press a key or button..."
			return (
				"%s   ·   pad %s" % [Settings.key_names(row["key"]), Settings.pad_names(row["key"])]
			)
	return ""
