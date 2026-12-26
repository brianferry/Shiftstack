class_name ThreatLine
extends RefCounted
## Draws the threat line over the board's well: it fills toward the foe's
## next hit. Never color alone: heavy hits say "! HEAVY", the counter window
## says "COUNTER" with a slow pulse, a Break says "BREAK" and a counter's
## short stun says "STAGGER". The board stores the threat data the game
## pushes down; this only draws it.

## The outline pulses this fast while a counter is possible.
const THREAT_PULSE_HZ: float = 2.0
const THREAT_COLOR := Color("#ffd166")
const THREAT_HEAVY_COLOR := Color("#ff5b5b")
const THREAT_CALM_COLOR := Color("#9fd8ff")
const THREAT_TEXT_SIZE: int = 14


## The word for the coming hit: "BREAK" (a full Break), "STAGGER" (a
## counter's short stun), "COUNTER" (the window is open), "! HEAVY", or none.
## With a party (the dual mode), a plain hit aimed at this board says "NEXT".
static func label_for(threat: Dictionary) -> String:
	if threat.get("broken", false):
		return "BREAK"
	if threat.get("staggered", false):
		return "STAGGER"
	if threat.get("counterable", false):
		return "COUNTER"
	if threat.get("heavy", false):
		return "! HEAVY"
	if threat.get("party", 1) > 1 and threat.get("targeted", false):
		return "NEXT"
	return ""


static func draw(
	canvas: CanvasItem,
	well: Rect2,
	font: Font,
	threat: Dictionary,
	reduce_flashing: bool,
	with_label: bool
) -> void:
	var track := Rect2(0, -11, well.size.x, 5)
	canvas.draw_rect(track, Color(0, 0, 0, 0.55))
	var label := label_for(threat)
	var color := THREAT_COLOR
	if threat["staggered"] or threat["frozen"]:
		color = THREAT_CALM_COLOR
	elif threat["heavy"]:
		color = THREAT_HEAVY_COLOR
	canvas.draw_rect(
		Rect2(track.position, Vector2(track.size.x * threat["frac"], track.size.y)), color
	)
	if threat["counterable"]:
		var pulse := 1.0
		if not reduce_flashing:
			pulse = 0.55 + 0.45 * sin(TAU * THREAT_PULSE_HZ * Time.get_ticks_msec() / 1000.0)
		canvas.draw_rect(track.grow(2), Color(1, 1, 1, pulse), false, 2.0)
	if with_label and label != "":
		var at := Vector2(well.size.x - 100, -14)
		canvas.draw_string_outline(
			font, at, label, HORIZONTAL_ALIGNMENT_RIGHT, 100, THREAT_TEXT_SIZE, 4, Color.BLACK
		)
		canvas.draw_string(
			font, at, label, HORIZONTAL_ALIGNMENT_RIGHT, 100, THREAT_TEXT_SIZE, color
		)
