class_name Floats
extends RefCounted
## The battle strip's floating text: damage and heal numbers, shouts over the
## foe ("BREAK!"), short tags ("WEAK!") and skill words over a hero. Each is
## {text, pos, t, color, key, n, size}; Battle says where, this keeps the list
## and its merge rules (a burst of orbs reads as one total, a hero's words
## share one line), and BattleView draws it. No scene: tested through Battle.

const SIZE: int = 20  ## A float's text size unless it says otherwise.
const MIN_SIZE: int = 16  ## No float is drawn smaller.
## How far a float rises as it fades (BattleView keeps it in the strip).
const RISE: float = 24.0

var items: Array[Dictionary] = []


## `line` with `text` joined on: a newer count of the same word ("SHIELD 24"
## after "SHIELD 12") takes the older one's place instead of repeating it.
static func join_words(line: String, text: String) -> String:
	var parts := line.split(" · ")
	for part in text.split(" · "):
		var word := part.get_slice(" ", 0)
		var at := -1
		for i in parts.size():
			if parts[i].get_slice(" ", 0) == word:
				at = i
		if at >= 0:
			parts[at] = part
		else:
			parts.append(part)
	return " · ".join(parts)


## 16 px for a scratch up to 32 px for a third of the foe's HP or more.
static func size_for(amount: int, size_ref: int) -> int:
	if size_ref <= 0:
		return SIZE
	return MIN_SIZE + roundi(16.0 * clampf(3.0 * amount / size_ref, 0.0, 1.0))


## Each float fades by `delta`; the gone ones are dropped.
func step(delta: float) -> void:
	for f in items:
		f["t"] -= delta
	items = items.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0)


func clear() -> void:
	items.clear()


## A big word at `pos`, like "BREAK!". A second one from the same clear goes
## below the first.
func shout(text: String, pos: Vector2, color: Color) -> void:
	for f in items:
		if f.get("shout", false) and f["t"] > 0.6:
			pos.y += 34.0
	add(text, pos + Vector2(0, -70), 1.2, color, text, 30)["shout"] = true


## A short word at `pos`, once per burst (e.g. "WEAK!").
func tag(text: String, pos: Vector2, color: Color) -> void:
	for f in items:
		if f["key"] == text and f["t"] > 0.4:
			return
	add(text, pos, 0.9, color, text, 16)


## Skill words on the line `key` at `pos`, like "RAGE ×2": one line, so words
## within 0.3 s of its first join it and later ones replace it.
func say(text: String, key: String, pos: Vector2) -> void:
	for f in items:
		if f["key"] == key:
			if f["t"] > 0.7:  # The window runs from the first word: it doesn't slide.
				f["text"] = join_words(f["text"], text)
			else:
				f["text"] = text
				f["t"] = 1.0
			return
	add(text, pos, 1.0, Color("#ffe066"), key, 18)


## A floating number, merging into a recent one of the same key so a burst of
## orbs reads as one total. With `size_ref` (a foe's max HP) the number grows
## with its share of it.
func number(
	fmt: String, amount: int, pos: Vector2, color: Color, key: String, size_ref: int = 0
) -> void:
	for f in items:
		if f["key"] == key and f["t"] > 0.75:
			f["n"] += amount
			f["text"] = fmt % f["n"]
			f["t"] = 1.0
			f["size"] = size_for(f["n"], size_ref)
			return
	add(fmt % amount, pos, 1.0, color, key, size_for(amount, size_ref))["n"] = amount


## Adds floating text for `t` seconds and returns its entry (to add fields to).
func add(
	text: String, pos: Vector2, t: float, color: Color, key: String, size: int = SIZE
) -> Dictionary:
	var f := {"text": text, "pos": pos, "t": t, "color": color, "key": key, "n": 0, "size": size}
	items.append(f)
	return f
