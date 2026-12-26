class_name PadRepeat
extends Node
## Controller directions for every screen. Held keys repeat by themselves
## (key echo), but pad buttons and sticks don't, and stick motion events
## would fire an action on every wiggle. This node turns the left stick into
## clean cursor presses and repeats a held D-pad or stick direction by sending
## the cursor action again, so the board and all menus need no pad code.

## Seconds before a held direction starts repeating, then between repeats.
const DELAY: float = 0.25
const RATE: float = 0.07
## At most this many repeats in one frame, so a hitch can't jump the cursor.
const MAX_PER_FRAME: int = 2
## The stick must pass this to count as a direction, and fall under the
## lower value to let go of it (so it doesn't flicker at the edge).
const STICK_ON: float = 0.5
const STICK_OFF: float = 0.3
const DIRECTIONS: Array[StringName] = [
	&"cursor_up", &"cursor_down", &"cursor_left", &"cursor_right"
]

## Direction actions currently held on D-pad buttons.
var _buttons: Dictionary = {}
## Direction the left stick is pushed, or &"".
var _stick: StringName = &""
## Last left-stick position seen in motion events.
var _axes := Vector2.ZERO
var _held: StringName = &""
var _timer: float = 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		for a in DIRECTIONS:
			if event.is_action(a):
				_buttons[a] = event.is_pressed()
	elif event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis == JOY_AXIS_LEFT_X or m.axis == JOY_AXIS_LEFT_Y:
			if Settings.device_of(m) >= 0:
				Settings.last_device = Settings.Device.PAD  # Settings won't see it now.
			get_viewport().set_input_as_handled()
			if m.axis == JOY_AXIS_LEFT_X:
				_axes.x = m.axis_value
			else:
				_axes.y = m.axis_value
			var dir := stick_direction(_axes.x, _axes.y, _stick)
			if dir != _stick:
				_stick = dir
				if dir != &"":
					send(dir)


func _process(delta: float) -> void:
	for i in step(held_direction(), delta):
		send(_held)


## The direction to repeat: the stick wins, then any held D-pad button.
func held_direction() -> StringName:
	if _stick != &"":
		return _stick
	for a in DIRECTIONS:
		if _buttons.get(a, false):
			return a
	return &""


## Advances the repeat timer for `held` and returns how many repeats are due.
## A new direction waits DELAY first (its first press was the real event).
func step(held: StringName, delta: float) -> int:
	if held != _held:
		_held = held
		_timer = DELAY
		return 0
	if held == &"":
		return 0
	_timer -= delta
	var n := 0
	while _timer <= 0.0:
		n += 1
		_timer += RATE
	return mini(n, MAX_PER_FRAME)


## Which way a stick at (x, y) points, with hysteresis around `current`.
static func stick_direction(x: float, y: float, current: StringName) -> StringName:
	var limit := STICK_OFF if current != &"" else STICK_ON
	if maxf(absf(x), absf(y)) < limit:
		return &""
	if absf(x) > absf(y):
		return &"cursor_right" if x > 0.0 else &"cursor_left"
	return &"cursor_down" if y > 0.0 else &"cursor_up"


## Presses and releases `action` once, through the normal input path.
static func send(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
