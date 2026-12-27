class_name PartyPanel
extends CombatPanel
## Dual Mode's combat panel, in the centre column between the two boards: a
## short block per hero (name, level, which board is in play, HP, buffs), the
## foe (HP, its next attack and whom it hits, the Break gauge) and the last
## clears, each marked L or R for the board it came from. On a portrait phone
## (`wide`) it is a bar over both boards: the heroes side by side, the foe
## under them, no feed. Every state is in words; the game pushes `battle`,
## `fighting`, `focused`, `switch_prompt` and `wide`.

const MEMBER_H: float = 100.0
const FOE_H: float = 112.0
const MEMBER_BUFF_ROWS: int = 2
const FEED_ROWS: int = 3
const SIDE_TAGS: Array[String] = ["L", "R"]

## The board (and hero) the player controls: 0 left, 1 right.
var focused: int = 0
## How to switch boards, for the other hero's block ("Tab: switch").
var switch_prompt: String = ""
## True for the portrait bar: heroes side by side over their boards.
var wide: bool = false


func _draw() -> void:
	draw_style_box(get_theme_stylebox("panel", "Panel"), Rect2(Vector2.ZERO, size))
	if battle == null or battle.party.size() < 2:
		return
	var y := 8.0
	if wide:
		for i in 2:
			_draw_member(i, y, i * size.x / 2.0, size.x / 2.0)
		y += MEMBER_H - 8.0
		_divider(y - 6)
		if fighting and battle.enemy != null:
			_draw_party_foe(battle.enemy, y)
		return
	for i in 2:
		_draw_member(i, y)
		y += MEMBER_H
		_divider(y - 6)
	if fighting and battle.enemy != null:
		_draw_party_foe(battle.enemy, y)
	y += FOE_H
	_divider(y - 6)
	if fighting:
		_draw_tagged_feed(y)


## Where hero `i`'s block starts, in panel coordinates.
static func member_top(i: int) -> float:
	return 8.0 + i * MEMBER_H


## The foe's next attack in words, naming whom it hits.
static func party_attack_text(t: Dictionary, e: Enemy, speed: float, who: String) -> String:
	var words := attack_text(t, e, speed)
	if not t.get("active", true) or t["staggered"] or t["frozen"]:
		return words
	return "%s  ·  on %s" % [words, who]


## Hero `i`'s block at height `y`, `x0` from the left and `block_w` wide
## (the whole panel by default).
func _draw_member(i: int, y: float, x0: float = 0.0, block_w: float = -1.0) -> void:
	var m := battle.party[i]
	var h := m.hero
	var bw := size.x if block_w < 0.0 else block_w
	var left := x0 + PAD
	var right := x0 + bw - PAD
	var w := bw - 2 * PAD
	var who := "%s  %s" % [SIDE_TAGS[i], m.label]
	_text(Vector2(left, y + 18), who, 18, "text")
	var name_w := _font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_text(Vector2(left + name_w + 10, y + 18), "LV %d" % h.lv, 18, "level")
	if i == focused:
		_text_right(Vector2(right, y + 18), "ACTIVE", 15, "level")
	else:
		_text_right(Vector2(right, y + 18), _fit(switch_prompt, 15, w - name_w - 70), 15, "dim")
	_text(Vector2(left, y + 40), "HP  %d / %d" % [h.hp, h.max_hp], 15, "text")
	var low := h.hp <= h.max_hp * 0.3
	_bar(
		Vector2(left + 120, y + 30),
		w - 120,
		float(h.hp) / h.max_hp,
		Battle.HP_LOW if low else Battle.HP_GOOD
	)
	var row := y + 50
	var lines := buff_lines(m)
	for line: Dictionary in lines:
		_text(Vector2(left, row + 15), _fit(line["text"], 15, w - 48), 15, "buff")
		_text_right(Vector2(right, row + 15), "%.1f s" % line["left"], 15, "panel")
		_bar(Vector2(left, row + 18), w, line["fraction"], COLORS["buff"], 3.0)
		row += 22
	if lines.is_empty():
		_text(Vector2(left, row + 15), _fit(_hint(m), 15, w), 15, "dim")


## Member `m`'s buff rows, {text, left, fraction} each: one per buff, but
## with more buffs than MEMBER_BUFF_ROWS the last row names the rest
## ("FORTIFY ×1  ·  TAUNT"), timed by the soonest to run out.
static func buff_lines(m: PartyMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := m.buffs.ids()
	for i in ids.size():
		var id := ids[i]
		var n := m.buffs.stacks(id)
		if ids.size() <= MEMBER_BUFF_ROWS or i < MEMBER_BUFF_ROWS - 1:
			out.append(
				{
					"text": buff_text(id, n, m),
					"left": m.buffs.left(id),
					"fraction": m.buffs.fraction(id)
				}
			)
			continue
		var name := buff_name(id, n, m)
		if out.size() < MEMBER_BUFF_ROWS:
			out.append({"text": name, "left": m.buffs.left(id), "fraction": m.buffs.fraction(id)})
			continue
		var last: Dictionary = out[-1]
		last["text"] += "  ·  " + name
		if m.buffs.left(id) < last["left"]:
			last["left"] = m.buffs.left(id)
			last["fraction"] = m.buffs.fraction(id)
	return out


## How to set off this hero's skills, or when a skill point comes.
func _hint(m: PartyMember) -> String:
	var hints := PackedStringArray()
	for id: StringName in Skills.SKILLS:
		if m.hero.has_skill(id):
			hints.append(Skills.SKILLS[id]["hint"])
	if hints.is_empty():
		return "A skill point comes every %d levels" % Hero.LEVELS_PER_POINT
	return "   ".join(hints)


func _draw_party_foe(e: Enemy, y: float) -> void:
	var w := size.x - 2 * PAD
	var icons := BattleView.weak_roles(battle.party, e.weak).size()
	var name_w := w - 100 - (ICON + 4) * (icons - 1)
	_text(Vector2(PAD, y + 18), _fit("FOE  %s" % e.name, 18, name_w), 18, "text")
	_weak_icons(e, y + 17, y + 12)
	_text(Vector2(PAD, y + 40), "HP  %d / %d" % [e.hp, e.max_hp], 15, "panel")
	_bar(Vector2(PAD + 120, y + 30), w - 120, float(e.hp) / e.max_hp, Battle.HP_LOW)
	var slot := mini(battle.aimed_at(), battle.party.size() - 1)
	var t := battle.threat(slot)
	var key := "panel"
	var fill: Color = COLORS["buff"]
	if t["staggered"] or t["frozen"]:
		key = "calm"
		fill = COLORS["calm"]
	elif t["counterable"]:
		key = "buff"
	elif t["heavy"]:
		key = "heavy"
		fill = COLORS["heavy"]
	var words := party_attack_text(t, e, battle.speed, battle.party[slot].label)
	_text(Vector2(PAD, y + 66), _fit(words, 15, w), 15, key)
	_bar(Vector2(PAD, y + 71), w, t["frac"], fill, 6.0)
	var gauge := "BREAK  %d / %d" % [e.break_pts, e.break_max]
	_text(Vector2(PAD, y + 98), gauge, 15, "calm" if e.broken else "panel")
	_draw_break_ticks(e, Vector2(PAD + 124, y + 86), w - 124)


## The last clears, newest first, each led by the board it came from.
func _draw_tagged_feed(y: float) -> void:
	_text(Vector2(PAD, y + 12), "LAST CLEARS", 14, "dim")
	var w := size.x - 2 * PAD
	var entries := battle.events.entries()
	if entries.is_empty():
		_text(Vector2(PAD, y + 32), "Match tiles to fight", 15, "dim")
	for i in mini(entries.size(), FEED_ROWS):
		var e: Dictionary = entries[i]
		var base := y + 32 + i * FEED_ROW_H
		var key: String = FEED_COLORS[mini(i, FEED_COLORS.size() - 1)]
		var x := PAD
		var slot: int = e.get("slot", -1)
		if slot >= 0:
			_text(Vector2(x, base), SIDE_TAGS[slot], 15, key)
			x += 16
		if e["text"] != "":
			_text(Vector2(x, base), _fit(e["text"], 15, PAD + w - x), 15, key)
			continue
		for kind: int in e["kinds"]:
			var who: StringName = battle.party[slot].hero.role if slot >= 0 else &""
			_icon(kind, Vector2(x + ICON / 2, base - 6), who)
			var count := "×%d" % e["kinds"][kind]
			_text(Vector2(x + ICON + 3, base), count, 15, key)
			x += ICON + 6 + _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var said := CombatFeed.describe(e)
		if said != "":
			_text(Vector2(x, base), _fit(": " + said, 15, PAD + w - x), 15, key)
