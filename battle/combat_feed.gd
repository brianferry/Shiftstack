class_name CombatFeed
extends RefCounted
## What just happened in the fight, for the combat panel: the last few
## events, newest first. A clear is an entry with its tiles ({kind: count})
## and chain; its orbs credit their damage, healing and EXP to it as they
## land, and the skills it set off tag it with their words ("RAGE ×3"). Other
## events (a counter, a Break) are entries with text. Pure: Battle fills it,
## the panel reads it.

## How many events the panel shows.
const SIZE: int = 4

var _entries: Array[Dictionary] = []
var _next_id: int = 1


## Adds an event: `text` for a named event, or `kinds` and `chain` for a
## clear, whose `orbs` are still to land (see land()). `slot` is the party
## member it belongs to (-1: the fight as a whole). Returns its id, for
## credit(), tag() and land().
func add(
	text: String, kinds: Dictionary = {}, chain: int = 1, orbs: int = 0, slot: int = -1
) -> int:
	var id := _next_id
	_next_id += 1
	(
		_entries
		. push_front(
			{
				"id": id,
				"text": text,
				"kinds": kinds.duplicate(),
				"chain": chain,
				"dmg": 0,
				"heal": 0,
				"exp": 0,
				"charge": 0,
				"words": PackedStringArray(),
				"flying": orbs,
				"slot": slot,
			}
		)
	)
	if _entries.size() > SIZE:
		_entries.resize(SIZE)
	return id


## Adds `amount` of "dmg", "heal", "exp" or "charge" to event `id`, if it is
## still shown.
func credit(id: int, what: String, amount: int) -> void:
	var e := _find(id)
	if not e.is_empty() and amount > 0:
		e[what] += amount


## One of event `id`'s orbs has landed (credited or not).
func land(id: int) -> void:
	var e := _find(id)
	if not e.is_empty():
		e["flying"] = maxi(0, e["flying"] - 1)


## Adds a skill's word to event `id`, if it is still shown.
func tag(id: int, word: String) -> void:
	var e := _find(id)
	if not e.is_empty():
		var words: PackedStringArray = e["words"]
		words.append(word)
		e["words"] = words


## The shown events, newest first. Read-only use.
func entries() -> Array[Dictionary]:
	return _entries


func clear() -> void:
	_entries.clear()


## The words after an event's tiles or text, skill words first so a cut row
## keeps them: "RAGE ×3 · 36 dmg · +9 HP · Chain ×2". A clear with nothing
## yet says "..." while its orbs fly, then "no effect" once they all landed.
static func describe(e: Dictionary) -> String:
	var parts := PackedStringArray(e["words"])
	if e["dmg"] > 0:
		parts.append("%d dmg" % e["dmg"])
	if e["heal"] > 0:
		parts.append("+%d HP" % e["heal"])
	if e["exp"] > 0:
		parts.append("+%d EXP" % e["exp"])
	if e.get("charge", 0) > 0:
		parts.append("+%d charge" % e["charge"])
	if e["chain"] >= 2:
		parts.append("Chain ×%d" % e["chain"])
	if not parts.is_empty():
		return " · ".join(parts)
	if e["text"] != "":
		return ""
	return "..." if e["flying"] > 0 else "no effect"


func _find(id: int) -> Dictionary:
	for e in _entries:
		if e["id"] == id:
			return e
	return {}
