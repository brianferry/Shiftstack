class_name PartyPanel
extends CombatPanel
## Dual Mode's combat panel, in the centre column between the two boards: a
## short block per hero (name, level, which board is in play, HP, buffs), the
## foe (HP, its next attack and whom it hits, the Break gauge) and the last
## clears, each marked L or R for the board it came from. On a portrait phone
## (`wide`) it is a bar over both boards: the heroes side by side, the foe
## under them, no feed. Each hero's row shows their aggro, brighter for the
## hero the foe's next hit is aimed at (which the foe's line names). Every state is in
## words; the game pushes `battle`, `fighting`, `focused`, `switch_prompt` and
## `wide`.

const MEMBER_H: float = 100.0
const FOE_H: float = 112.0
const MEMBER_BUFF_ROWS: int = 2
const FEED_ROWS: int = 3
const SIDE_TAGS: Array[String] = ["L", "R"]
const AGGRO_W: float = 96.0  ## Room for "AGGRO 999" at the HP row's end.
const FOE_NAME_SIZE: int = 18
const FOE_NAME_MIN: int = 15  ## The foe's name shrinks this far before it is cut.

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
	var top := battle.enemy != null and battle.aimed_at() == i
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
	var low := h.is_low()
	_bar(
		Vector2(left + 120, y + 30),
		w - 120 - AGGRO_W,
		float(h.hp) / h.max_hp,
		Battle.HP_LOW if low else Battle.HP_GOOD
	)
	_text_right(Vector2(right, y + 40), aggro_text(battle, i), 15, "level" if top else "dim")
	var row := y + 50
	var rows := MEMBER_BUFF_ROWS
	if m.uses_cannon():  # The Mecha's Charge always shows, on the first row.
		var in_reach := fighting and battle.phase == Battle.Phase.FIGHT
		_text(Vector2(left, row + 15), _fit(charge_text(m, in_reach), 15, w), 15, "calm")
		_bar(Vector2(left, row + 18), w, float(m.charge) / m.charge_cap(), COLORS["calm"], 3.0)
		row += 22
		rows -= 1
	var lines := buff_lines(m, rows)
	for line: Dictionary in lines:
		_text(Vector2(left, row + 15), _fit(line["text"], 15, w - 48), 15, "buff")
		_text_right(Vector2(right, row + 15), "%.1f s" % line["left"], 15, "panel")
		_bar(Vector2(left, row + 18), w, line["fraction"], COLORS["buff"], 3.0)
		row += 22
	if lines.is_empty() and rows > 0:
		_text(Vector2(left, row + 15), _fit(_hint(m), 15, w), 15, "dim")


## The member in `slot`'s aggro, for their row ("AGGRO 64").
static func aggro_text(b: Battle, slot: int) -> String:
	return "AGGRO %d" % b.aggro.shown(slot)


## Member `m`'s buff rows, {text, left, fraction} each: one per buff, but
## with more buffs than `rows` the last row names the rest
## ("FORTIFY ×1  ·  TAUNT"), timed by the soonest to run out.
static func buff_lines(m: PartyMember, rows: int = MEMBER_BUFF_ROWS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := m.buffs.ids()
	for i in ids.size():
		var id := ids[i]
		var n := m.buffs.stacks(id)
		if ids.size() <= rows or i < rows - 1:
			out.append(
				{
					"text": buff_text(id, n, m),
					"left": m.buffs.left(id),
					"fraction": m.buffs.fraction(id)
				}
			)
			continue
		var label := buff_name(id, n, m)
		if out.size() < rows:
			out.append({"text": label, "left": m.buffs.left(id), "fraction": m.buffs.fraction(id)})
			continue
		var last: Dictionary = out[-1]
		last["text"] += "  ·  " + label
		if m.buffs.left(id) < last["left"]:
			last["left"] = m.buffs.left(id)
			last["fraction"] = m.buffs.fraction(id)
	return out


## How to set off this hero's skills, or when a skill point comes.
func _hint(m: PartyMember) -> String:
	return "   ".join(skill_hints(m.hero))


func _draw_party_foe(e: Enemy, y: float) -> void:
	var w := size.x - 2 * PAD
	var icons := BattleView.weak_roles(battle.party, e.weak).size()
	var name_w := w - 100 - (ICON + 4) * (icons - 1)
	var line := foe_line(e.name, name_w)
	_text(Vector2(PAD, y + 18), line[0], line[1], "text")
	_weak_icons(e, y + 17, y + 12)
	_text(Vector2(PAD, y + 40), "HP  %d / %d" % [e.hp, e.max_hp], 15, "panel")
	_bar(Vector2(PAD + 120, y + 30), w - 120, float(e.hp) / e.max_hp, Battle.HP_LOW)
	var slot := mini(battle.aimed_at(), battle.party.size() - 1)
	var t := battle.threat(slot)
	var style := threat_style(t)
	var key: String = style[0]
	var fill: Color = style[1]
	var words := party_attack_text(t, e, battle.speed, battle.party[slot].label)
	_text(Vector2(PAD, y + 66), _fit(words, 15, w), 15, key)
	_bar(Vector2(PAD, y + 71), w, t["frac"], fill, 6.0)
	var gauge := "BREAK  %d / %d" % [e.break_pts, e.break_max]
	_text(Vector2(PAD, y + 98), gauge, 15, "calm" if e.broken else "panel")
	_draw_break_ticks(e, Vector2(PAD + 124, y + 86), w - 124)


## The foe's name line and its font size, to fit `width` beside the "Weak to"
## icons: "FOE  name" at 18 px, then smaller down to 15, then the name alone,
## and only then cut short.
func foe_line(foe_name: String, width: float) -> Array:
	for words: String in ["FOE  " + foe_name, foe_name]:
		for px in range(FOE_NAME_SIZE, FOE_NAME_MIN - 1, -1):
			if _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
				return [words, px]
	return [_fit(foe_name, FOE_NAME_MIN, width), FOE_NAME_MIN]


## The pair's combo (Synergy), for the feed's header: "COMBO: IRON FROST".
static func combo_text(b: Battle) -> String:
	var c := Synergy.combo(b.party[0].hero.role, b.party[1].hero.role)
	return "" if c.is_empty() else "COMBO: %s" % String(c["name"]).to_upper()


## The last clears, newest first, each led by the board it came from.
func _draw_tagged_feed(y: float) -> void:
	_text(Vector2(PAD, y + 12), "LAST CLEARS", 14, "dim")
	var w := size.x - 2 * PAD
	_text_right(Vector2(PAD + w, y + 12), combo_text(battle), 14, "dim")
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
		var who: StringName = battle.party[slot].hero.role if slot >= 0 else &""
		x = _draw_kinds(e["kinds"], x, base, key, who)
		var said := CombatFeed.describe(e)
		if said != "":
			_text(Vector2(x, base), _fit(": " + said, 15, PAD + w - x), 15, key)
