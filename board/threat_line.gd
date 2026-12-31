class_name ThreatLine
extends RefCounted
## Draws the threat line over the board's well: a roll of clay that fills
## toward the foe's next hit. Never color alone: heavy hits say "! HEAVY", the
## counter window says "COUNTER" with a slow pulse, a Break says "BREAK", a
## counter's short stun says "STAGGER" and a frozen foe "FROZEN". The board
## stores the threat data the game pushes down; this only draws it.

## The outline pulses this fast while a counter is possible.
const THREAT_PULSE_HZ: float = 2.0
const THREAT_TEXT_SIZE: int = 16
## Where the bar and its word are, over the well's frame.
const TOP: float = -34.0
const HEIGHT: float = 18.0
const TEXT_Y: float = -19.0
## The foe's states that have a word, the first that holds winning.
const WORDS: Dictionary = {
	"broken": "BREAK",
	"staggered": "STAGGER",
	"frozen": "FROZEN",
	"counterable": "COUNTER",
	"heavy": "! HEAVY",
}


## The word for the coming hit, or none: a full Break, a counter's short stun
## (STAGGER), a frozen foe, an open counter window, a heavy hit.
## With a party (the dual mode), a plain hit aimed at this board says "NEXT".
static func label_for(threat: Dictionary) -> String:
	for state: String in WORDS:
		if threat.get(state, false):
			return WORDS[state]
	return "NEXT" if threat.get("party", 1) > 1 and threat.get("targeted", false) else ""


static func draw(
	canvas: CanvasItem, well: Rect2, threat: Dictionary, reduce_flashing: bool
) -> void:
	var roll := ClayUi.AMBER
	if threat["staggered"] or threat["frozen"]:
		roll = ClayUi.BLUE
	elif threat["heavy"]:
		roll = ClayUi.RED
	var track := Rect2(0, TOP, well.size.x, HEIGHT)
	ClayUi.bar(canvas, track, threat["frac"], roll)
	if threat["counterable"]:
		var pulse := 1.0
		if not reduce_flashing:
			pulse = 0.55 + 0.45 * sin(TAU * THREAT_PULSE_HZ * Time.get_ticks_msec() / 1000.0)
		canvas.draw_rect(track.grow(1), Color(1, 1, 1, pulse), false, 2.0)


## The words over the bar: the coming hit's, and how long the stack has
## stopped rising (`stop` seconds). Neither hides the other.
static func words(threat: Dictionary, stop: float) -> String:
	var parts: PackedStringArray = []
	var label := label_for(threat)
	if label != "":
		parts.append(label)
	if stop > 0.0:
		parts.append("STOP %.1f" % stop)
	return "  ·  ".join(parts)


static func draw_words(canvas: CanvasItem, font: Font, said: String, width: float) -> void:
	var at := Vector2(0, TEXT_Y)
	var mid := HORIZONTAL_ALIGNMENT_CENTER
	canvas.draw_string_outline(font, at, said, mid, width, THREAT_TEXT_SIZE, 6, Color.BLACK)
	canvas.draw_string(font, at, said, mid, width, THREAT_TEXT_SIZE, ClayUi.TEXT)
