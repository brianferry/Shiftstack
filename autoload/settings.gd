extends Node
## Player options, saved to user://settings.cfg. An autoload because the game,
## the options menu and the audio all read and change the same values. Board
## and battle never read it directly: the game pushes values down to them.

signal changed
## The player switched between keyboard, controller and touch.
signal device_changed

## What the player last used, so prompts can name the right control.
enum Device { KEYBOARD, PAD, TOUCH }

const DEFAULT_PATH: String = "user://settings.cfg"
## Actions the player may rebind, in the order the options menu lists them.
const REMAPPABLE: Array[StringName] = [
	&"cursor_up",
	&"cursor_down",
	&"cursor_left",
	&"cursor_right",
	&"swap",
	&"raise",
	&"restart",
	&"switch_board",
]
const ACTION_NAMES: Dictionary = {
	&"cursor_up": "Move up",
	&"cursor_down": "Move down",
	&"cursor_left": "Move left",
	&"cursor_right": "Move right",
	&"swap": "Swap",
	&"raise": "Raise stack",
	&"restart": "Retry stage",
	&"switch_board": "Switch board",
}
## Actions added after saves existed, that have another way in (Switch board:
## a tap). A save without one may leave it unbound if its defaults are taken,
## instead of resetting the player's remaps.
const ADDED_LATER: Array[StringName] = [&"switch_board"]
## Keys the player can't bind, because menus need them.
const RESERVED_KEYS: Array[Key] = [KEY_ESCAPE]
## Pad buttons the player can't bind: they are Back.
const RESERVED_BUTTONS: Array[JoyButton] = [JOY_BUTTON_B, JOY_BUTTON_START]
## Short pad button names for prompts, in the common A/B/X/Y layout.
const PAD_NAMES: Dictionary = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Select",
	JOY_BUTTON_GUIDE: "Home",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up",
	JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share",
	JOY_BUTTON_PADDLE1: "P1",
	JOY_BUTTON_PADDLE2: "P2",
	JOY_BUTTON_PADDLE3: "P3",
	JOY_BUTTON_PADDLE4: "P4",
	JOY_BUTTON_TOUCHPAD: "Pad",
}
## What to call an action when the player is using touch.
const TOUCH_PROMPTS: Dictionary = {
	&"cursor_up": "Drag",
	&"cursor_down": "Drag",
	&"cursor_left": "Drag",
	&"cursor_right": "Drag",
	&"swap": "Tap",
	&"raise": "Raise button",
	&"restart": "Tap",
	&"switch_board": "Tap a board",
	&"back": "Menu button",
}
const EASY_RISE_MULT: float = 1.5
const EASY_DAMAGE_MULT: float = 0.6
const VOLUME_STEP: float = 0.1
## Options saved to the "options" section, in order.
const OPTION_KEYS: Array[String] = [
	"reduce_flashing",
	"reduce_motion",
	"easy_mode",
	"raise_toggle",
	"music_volume",
	"sfx_volume",
]

## Where settings are saved. Tests point this at a throwaway file.
var save_path: String = DEFAULT_PATH
var reduce_flashing: bool = false
var reduce_motion: bool = false
var easy_mode: bool = false
var raise_toggle: bool = false
var music_volume: float = 0.7
var sfx_volume: float = 0.8
## Setting it to a new value emits device_changed.
var last_device: Device = Device.KEYBOARD:
	set(value):
		if value != last_device:
			last_device = value
			device_changed.emit()

## The project's own bindings, captured at startup: action -> Array[InputEvent].
var _default_events: Dictionary = {}


func _ready() -> void:
	for action in REMAPPABLE:
		_default_events[action] = InputMap.action_get_events(action)
	load_settings()


func _input(event: InputEvent) -> void:
	var d := device_of(event)
	if d >= 0:
		last_device = d as Device


## Which kind of device sent `event`, or -1 for events that say nothing
## (releases, small stick drift, mouse motion, synthetic actions).
static func device_of(event: InputEvent) -> int:
	if event is InputEventKey and event.is_pressed():
		return Device.KEYBOARD
	if event is InputEventJoypadButton and event.is_pressed():
		return Device.PAD
	if event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		return Device.PAD
	if event is InputEventScreenTouch and event.is_pressed():
		return Device.TOUCH
	if event is InputEventMouseButton and event.is_pressed():
		return Device.TOUCH
	return -1


## Restores every option and binding to its default and saves.
func reset_to_defaults() -> void:
	reduce_flashing = false
	reduce_motion = false
	easy_mode = false
	raise_toggle = false
	music_volume = 0.7
	sfx_volume = 0.8
	for action in REMAPPABLE:
		InputMap.action_erase_events(action)
		for ev: InputEvent in _default_events[action]:
			InputMap.action_add_event(action, ev)
	_apply_and_save()


## Sets one option by name (e.g. "easy_mode") and saves.
func set_option(key: String, value: Variant) -> void:
	set(key, value)
	if key.ends_with("_volume"):
		set(key, clampf(value, 0.0, 1.0))
	_apply_and_save()


## Makes `keycode` the primary key for `action`, keeping its other keys.
## A key another action holds is taken from it; if it was that action's only
## key, the two trade (it gets this action's old primary key). Refuses
## (returns false) only reserved keys.
func rebind(action: StringName, keycode: Key) -> bool:
	if keycode in RESERVED_KEYS or keycode == KEY_NONE:
		return false
	var own := _keys_of(action)
	var old_primary: Key = own[0] if not own.is_empty() else KEY_NONE
	var holder := holder_of(keycode)
	if holder != &"" and holder != action:
		var left := _keys_of(holder)
		left.erase(keycode)
		if left.is_empty():
			if old_primary == KEY_NONE:
				return false
			left.append(old_primary)
		_set_keys(holder, left)
	var keys: Array[Key] = [keycode]
	for k: Key in own.slice(1):
		if k != keycode:
			keys.append(k)
	_set_keys(action, keys)
	_apply_and_save()
	return true


## The remappable action bound to `keycode`, or &"" if none.
func holder_of(keycode: Key) -> StringName:
	for action in REMAPPABLE:
		if keycode in _keys_of(action):
			return action
	return &""


## Name of an action's first key, for short prompts like "R  retry".
func key_name(action: StringName) -> String:
	var keys := _keys_of(action)
	return OS.get_keycode_string(keys[0]) if not keys.is_empty() else "?"


## Short name for an action on the device the player last used: a key name,
## a pad button ("A") or a touch gesture ("Tap"). Use this for prompts.
func prompt(action: StringName) -> String:
	match last_device:
		Device.PAD:
			return pad_name(action)
		Device.TOUCH:
			return TOUCH_PROMPTS.get(action, "Tap")
	if action == &"back":
		return "Esc"
	return key_name(action)


## How to move a selection on the current device: "Up/Down/Left/Right"
## (the bound keys or pad buttons), "D-pad" or "Tap". `vertical` names only up and down.
func moves_prompt(vertical: bool = false) -> String:
	if last_device == Device.TOUCH:
		return "Tap"
	var actions: Array[StringName] = [&"cursor_up", &"cursor_down"]
	if not vertical:
		actions.append_array([&"cursor_left", &"cursor_right"] as Array[StringName])
	var names: PackedStringArray = []
	var on_dpad := true
	for a in actions:
		if last_device == Device.PAD:
			names.append(pad_short_name(a))
			on_dpad = on_dpad and pad_buttons_of(a) == _default_buttons(a)
		else:
			names.append(key_name(a))
	if last_device == Device.PAD and on_dpad:
		return "D-pad"  # The default directions: one word, not four.
	return "/".join(names)


## True for a press of the primary pointer: a mouse click, or a tap (touch
## screens send it as an emulated click to Controls).
static func is_tap(event: InputEvent) -> bool:
	return (
		event is InputEventMouseButton
		and event.is_pressed()
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	)


## Name of an action's first pad button, e.g. "A" or "D-pad up".
func pad_name(action: StringName) -> String:
	var buttons := pad_buttons_of(action)
	if buttons.is_empty():
		return "?"
	return PAD_NAMES.get(buttons[0], "Button %d" % buttons[0])


## pad_name without "D-pad ", for lists of directions: "LB/Down/Left/Right".
func pad_short_name(action: StringName) -> String:
	var pad := pad_name(action)
	if pad.begins_with("D-pad "):
		return pad.trim_prefix("D-pad ").capitalize()
	return pad


## Readable names of the pad buttons bound to an action, e.g. "X / RB".
func pad_names(action: StringName) -> String:
	var names: PackedStringArray = []
	for b in pad_buttons_of(action):
		names.append(PAD_NAMES.get(b, "Button %d" % b))
	return " / ".join(names) if not names.is_empty() else "none"


## Makes `button` the primary pad button for `action`, trading with whichever
## action held it, like rebind(). Refuses reserved buttons.
func rebind_pad(action: StringName, button: JoyButton) -> bool:
	if button in RESERVED_BUTTONS or button < 0:
		return false
	var own := pad_buttons_of(action)
	var old_primary: int = own[0] if not own.is_empty() else -1
	var holder := pad_holder_of(button)
	if holder != &"" and holder != action:
		var left := pad_buttons_of(holder)
		left.erase(button)
		if left.is_empty():
			if old_primary < 0:
				return false
			left.append(old_primary as JoyButton)
		_set_pad(holder, left)
	var buttons: Array[JoyButton] = [button]
	for b: JoyButton in own.slice(1):
		if b != button:
			buttons.append(b)
	_set_pad(action, buttons)
	_apply_and_save()
	return true


## The remappable action bound to pad `button`, or &"" if none.
func pad_holder_of(button: JoyButton) -> StringName:
	for action in REMAPPABLE:
		if button in pad_buttons_of(action):
			return action
	return &""


func pad_buttons_of(action: StringName) -> Array[JoyButton]:
	var buttons: Array[JoyButton] = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			buttons.append((ev as InputEventJoypadButton).button_index)
	return buttons


## Readable names of the keys bound to an action, e.g. "Space / Z".
func key_names(action: StringName) -> String:
	var names: PackedStringArray = []
	for keycode in _keys_of(action):
		names.append(OS.get_keycode_string(keycode))
	return " / ".join(names)


func damage_mult() -> float:
	return EASY_DAMAGE_MULT if easy_mode else 1.0


func rise_mult() -> float:
	return EASY_RISE_MULT if easy_mode else 1.0


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in OPTION_KEYS:
		cfg.set_value("options", key, get(key))
	for action in REMAPPABLE:
		cfg.set_value("controls", action, _keys_of(action))
		cfg.set_value("pad", action, pad_buttons_of(action))
	cfg.save(save_path)


## Loads saved options and bindings. Values of the wrong type, reserved keys
## and keys already bound to another action are ignored; an action left with
## no valid key gets its defaults. An ADDED_LATER action the file doesn't
## have gets whichever of its defaults are still free, even none.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) == OK:
		for key in OPTION_KEYS:
			var value: Variant = cfg.get_value("options", key, get(key))
			if typeof(value) == typeof(get(key)):
				set(key, value)
		music_volume = clampf(music_volume, 0.0, 1.0)
		sfx_volume = clampf(sfx_volume, 0.0, 1.0)
		var used: Array[Key] = []
		var bindings: Dictionary = {}
		for action in REMAPPABLE:
			var raw: Variant = []
			if cfg.has_section_key("controls", action):
				raw = cfg.get_value("controls", action)
			var keys := _valid_keys(raw, used)
			if keys.is_empty():
				keys = _valid_keys(_default_keys(action), used)
			used.append_array(keys)
			bindings[action] = keys
			if keys.is_empty() and _added_later(cfg, "controls", action):
				bindings.erase(action)  # New action, defaults taken: leave it unbound.
				_set_keys(action, [] as Array[Key])
		if bindings.values().any(func(keys: Array[Key]) -> bool: return keys.is_empty()):
			push_warning("Settings: saved key bindings conflict; using the defaults")
			for action in REMAPPABLE:
				bindings[action] = _default_keys(action)
		for action: StringName in bindings:
			_set_keys(action, bindings[action])
		_load_pad(cfg)
	_apply_audio()
	changed.emit()


## Pad bindings: same rules as keys. Bad values are skipped; an action left
## with none gets its defaults; a conflict resets every pad binding.
func _load_pad(cfg: ConfigFile) -> void:
	var used: Array[JoyButton] = []
	var bindings: Dictionary = {}
	for action in REMAPPABLE:
		var raw: Variant = cfg.get_value("pad", action, []) if cfg.has_section("pad") else []
		var buttons := _valid_buttons(raw, used)
		if buttons.is_empty():
			buttons = _valid_buttons(_default_buttons(action), used)
		used.append_array(buttons)
		bindings[action] = buttons
		if buttons.is_empty() and _added_later(cfg, "pad", action):
			bindings.erase(action)  # New action, defaults taken: leave it unbound.
			_set_pad(action, [] as Array[JoyButton])
	if bindings.values().any(func(b: Array[JoyButton]) -> bool: return b.is_empty()):
		push_warning("Settings: saved pad bindings conflict; using the defaults")
		for action in REMAPPABLE:
			bindings[action] = _default_buttons(action)
	for action: StringName in bindings:
		_set_pad(action, bindings[action])


## True for an ADDED_LATER action that a saved file's `section` lacks.
static func _added_later(cfg: ConfigFile, section: String, action: StringName) -> bool:
	return action in ADDED_LATER and not cfg.has_section_key(section, action)


func _valid_buttons(raw: Variant, used: Array[JoyButton]) -> Array[JoyButton]:
	var buttons: Array[JoyButton] = []
	if not raw is Array:
		return buttons
	for value: Variant in raw:
		if typeof(value) != TYPE_INT or value < 0 or value >= JOY_BUTTON_SDL_MAX:
			continue
		var b := int(value) as JoyButton
		if b in RESERVED_BUTTONS or b in used or b in buttons:
			continue
		buttons.append(b)
	return buttons


func _default_buttons(action: StringName) -> Array[JoyButton]:
	var buttons: Array[JoyButton] = []
	for ev: InputEvent in _default_events[action]:
		if ev is InputEventJoypadButton:
			buttons.append((ev as InputEventJoypadButton).button_index)
	return buttons


## Replaces an action's pad buttons, keeping its keys.
func _set_pad(action: StringName, buttons: Array[JoyButton]) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			InputMap.action_erase_event(action, ev)
	for b in buttons:
		var ev := InputEventJoypadButton.new()
		ev.device = -1  # Any controller, like the project's own bindings.
		ev.button_index = b
		InputMap.action_add_event(action, ev)


func _valid_keys(raw: Variant, used: Array[Key]) -> Array[Key]:
	var keys: Array[Key] = []
	if not raw is Array:
		return keys
	for value: Variant in raw:
		if typeof(value) != TYPE_INT:
			continue
		var k := int(value) as Key
		if k == KEY_NONE or k in RESERVED_KEYS or k in used or k in keys:
			continue
		keys.append(k)
	return keys


func _default_keys(action: StringName) -> Array[Key]:
	var keys: Array[Key] = []
	for ev: InputEvent in _default_events[action]:
		if ev is InputEventKey:
			var k := ev as InputEventKey
			keys.append(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	return keys


## Replaces an action's keys, keeping its pad buttons.
func _set_keys(action: StringName, keys: Array[Key]) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _keys_of(action: StringName) -> Array[Key]:
	var keys: Array[Key] = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			keys.append(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	return keys


func _apply_and_save() -> void:
	_apply_audio()
	save_settings()
	changed.emit()


func _apply_audio() -> void:
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)


func _set_bus_volume(bus: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
