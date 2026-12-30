class_name CombatPanel
extends Control
## The live combat panel beside the board, so the fight reads without looking
## away for long: the hero (HP, EXP, stats), the hero's buffs with what they
## do now and their timers, the foe (HP, the next attack in words, the Break
## gauge, its status) and a feed of what the last clears did. Every state is
## written out, never shown by color alone. The game pushes `hero`, `battle`,
## `fighting` and `easy` down; this only draws.

const MIN_TEXT_SIZE: int = 14
const PAD: float = 16.0
## Space between the level and the note right of it.
const NOTE_GAP: float = 8.0
const BAR_H: float = 12.0
const ROW_H: float = 24.0
const BUFF_ROWS: int = 3
const ICON: float = 16.0
## Where the feed of the last clears starts, and its rows' spacing.
const FEED_Y: float = 408.0
const FEED_ROW_H: float = 20.0

## Every text color, named, so the accessibility test checks them all.
const COLORS: Dictionary = {
	"text": Color.WHITE,
	"panel": Color(0.85, 0.85, 0.9),
	"dim": Color(0.6, 0.6, 0.65),
	"level": Color("#ffe066"),
	"buff": Color("#ffe066"),
	"heavy": Color("#ff8a8a"),
	"calm": Color("#9fd8ff"),
	"poison": Color("#9be36b"),
	"atk": Color("#ff8f8f"),
	"mag": Color("#8fd0ff"),
}
## Feed rows from newest to oldest: older ones step down, all still readable.
const FEED_COLORS: Array[String] = ["text", "panel", "dim", "dim"]

var hero: Hero
var battle: Battle
## A stage is being played: show the foe and the feed.
var fighting: bool = false
var easy: bool = false

var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_style_box(get_theme_stylebox("panel", "Panel"), Rect2(Vector2.ZERO, size))
	if hero == null:
		return
	_draw_hero(14.0)
	if battle == null or battle.party.is_empty():
		return
	_draw_buffs(battle.party[0], 124.0)
	_divider(226.0)
	if fighting and battle.enemy != null:
		_draw_foe(battle.enemy, 236.0)
	_divider(398.0)
	if fighting:
		_draw_feed(FEED_Y)


## The note right of the hero's name and level, in the longest form that
## fits `room` px at 15 px: a waiting skill point, or Easy mode.
static func header_note(h: Hero, is_easy: bool, room: float) -> String:
	var forms: Array[String] = []
	if h.skill_points > 0:
		forms = ["Skill point waiting", "Skill point", "Point"]
	elif is_easy:
		forms = ["Easy mode", "Easy"]
	var font := ThemeDB.fallback_font
	for f: String in forms:
		if font.get_string_size(f, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x <= room:
			return f
	return forms.back() if not forms.is_empty() else ""


## Buff `id`'s name with its count ("RAGE ×2", "SHIELD 12"; Zeal and Taunt
## have none), for member `m`: a ward takes the class's word.
static func buff_name(id: StringName, n: int, m: PartyMember) -> String:
	return PartyMember.buff_label(id, n, m.hero.role)


## What buff `id` at `n` stacks does right now, for member `m`.
static func buff_text(id: StringName, n: int, m: PartyMember) -> String:
	var head := buff_name(id, n, m)
	var now := ""
	match id:
		&"ward":
			now = "soaks %d HP" % n
		&"dodge":
			now = "may dodge the next hit"
		&"plating":
			now = "hits -%d%%" % roundi(n * Skills.PLATING_PER_STACK * 100)
		&"rage":
			now = (
				"hits +%d%%, swings +%d%%"
				% [
					roundi(n * Skills.RAGE_DAMAGE_PER_STACK * 100),
					roundi(n * Skills.RAGE_PER_STACK * 100)
				]
			)
			if m.has(&"cleave"):
				now += ", crit %d%%" % roundi(Skills.CLEAVE_CHANCE * 100)
		&"fortify":
			now = "%d%% of hits sent back" % roundi(n * Skills.FORTIFY_PER_STACK * 100)
		&"zeal":
			now = "attacks may strike twice"
		&"taunt":
			now = "the next hit comes to you"
		&"echo":
			now = "spells +%d%%" % roundi(n * Skills.ECHO_PER_STACK * 100)
		&"haste":
			now = "swings +%d%%" % roundi(n * Skills.HASTE_PER_STACK * 100)
		&"lock":
			now = "cannon ×%s" % str(1.0 + n * Skills.LOCK_PER_STACK)
		_:
			now = DualKit.buff_now(id, n)
	return head if now == "" else "%s  ·  %s" % [head, now]


## The Mecha's Charge in words: how much, and how to fire it. A full one
## is firing if a foe is `in_reach`, else holding (paused, between foes, or
## the stage over).
static func charge_text(m: PartyMember, in_reach: bool) -> String:
	if m.charge >= m.charge_cap():
		return "CHARGE FULL  ·  " + ("firing" if in_reach else "holding")
	if m.charge < m.charge_to_fire():
		return "CHARGE %d / %d  ·  fires at %d" % [m.charge, m.charge_cap(), m.charge_to_fire()]
	return "CHARGE %d / %d  ·  chain to fire" % [m.charge, m.charge_cap()]


## The foe's next attack in words, from Battle.threat(): staggered, frozen,
## the counter window, a heavy hit or a plain one, with seconds to go; or,
## outside the fight, that it is beaten or still coming.
static func attack_text(t: Dictionary, e: Enemy, speed: float) -> String:
	if not t.get("active", true):
		return "Defeated" if e.hp <= 0 else "Coming closer"
	if t["staggered"]:
		var what := "BREAK" if t["broken"] else "STAGGERED"
		return "%s %.1f s  ·  ×%s damage" % [what, e.stagger / speed, Battle.STAGGER_MULT]
	if t["frozen"]:
		return "FROZEN %.1f s  ·  no attacks" % (e.frost / speed)
	if t["counterable"]:
		return "COUNTER NOW: chain or clear 4+"
	if t["heavy"]:
		return "HEAVY in %.1f s  ·  sends garbage" % t["in"]
	return "Attack in %.1f s" % t["in"]


## The foe's ongoing effects, in words, with real seconds at game `speed`.
static func status_text(e: Enemy, speed: float) -> String:
	var parts := PackedStringArray()
	if e.poison > 0.0:
		var secs := e.poison / speed
		parts.append("Poison ×%d  %.0f s" % [maxi(1, e.buffs.stacks(&"toxin")), secs])
	var chill := e.buffs.stacks(&"chill")
	if chill > 0:
		var bonus := roundi(chill * Skills.CHILL_PER_STACK * 100)
		parts.append("Chill ×%d  spells +%d%%" % [chill, bonus])
	return "   ".join(parts)


func _draw_hero(y: float) -> void:
	var w := size.x - 2 * PAD
	var who := Classes.display_name(hero.role).to_upper()
	_text(Vector2(PAD, y + 22), who, 20, "dim")
	var name_w := _font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var lv := "LV %d" % hero.lv
	_text(Vector2(PAD + name_w + 12, y + 22), lv, 24, "level")
	var lv_end := PAD + name_w + 12 + _font.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var note := header_note(hero, easy, size.x - PAD - lv_end - NOTE_GAP)
	if note != "":
		var key := "level" if hero.skill_points > 0 else "dim"
		_text_right(Vector2(size.x - PAD, y + 20), note, 15, key)
	_text(Vector2(PAD, y + 50), "HP  %d / %d" % [hero.hp, hero.max_hp], 17, "text")
	var low := hero.is_low()
	_bar(
		Vector2(PAD, y + 56),
		w,
		float(hero.hp) / hero.max_hp,
		Battle.HP_LOW if low else Battle.HP_GOOD
	)
	_text(Vector2(PAD, y + 92), "ATK %d" % hero.atk, 16, "atk")
	_text(Vector2(PAD + 74, y + 92), "MAG %d" % hero.mag, 16, "mag")
	var prev := hero.exp_prev()
	var need := hero.exp_to_next()
	_text_right(Vector2(size.x - PAD, y + 92), "EXP %d / %d" % [hero.xp, need], 16, "panel")
	var frac := float(hero.xp - prev) / maxi(1, need - prev)
	_bar(Vector2(PAD, y + 98), w, frac, StackBoard.PALETTE[StackBoard.Kind.STAR], 5.0)


## Up to BUFF_ROWS rows of active buffs with timers; with none up, how to set
## off the learned skills, so the loop is learned while playing.
func _draw_buffs(m: PartyMember, y: float) -> void:
	_text(Vector2(PAD, y + 14), "SKILLS", 14, "dim")
	var w := size.x - 2 * PAD
	var row := y + 22
	var rows := BUFF_ROWS
	if m.uses_cannon():  # The Mecha's Charge always shows, on the first row.
		var in_reach := fighting and battle.phase == Battle.Phase.FIGHT
		_text(Vector2(PAD, row + 16), _fit(charge_text(m, in_reach), 16, w), 16, "calm")
		_bar(Vector2(PAD, row + 20), w, float(m.charge) / m.charge_cap(), COLORS["calm"], 3.0)
		row += ROW_H + 4
		rows -= 1
	var ids := m.buffs.ids()
	if not ids.is_empty():
		for id: StringName in ids.slice(0, rows):
			var n := m.buffs.stacks(id)
			_text(Vector2(PAD, row + 16), _fit(buff_text(id, n, m), 16, w - 48), 16, "buff")
			_text_right(Vector2(size.x - PAD, row + 16), "%.1f s" % m.buffs.left(id), 15, "panel")
			_bar(Vector2(PAD, row + 20), w, m.buffs.fraction(id), COLORS["buff"], 3.0)
			row += ROW_H + 4
		return
	for h in skill_hints(m.hero).slice(0, rows):
		_text(Vector2(PAD, row + 16), _fit(h, 15, w), 15, "dim")
		row += ROW_H + 4


func _draw_foe(e: Enemy, y: float) -> void:
	var w := size.x - 2 * PAD
	_text(Vector2(PAD, y + 20), _fit("FOE  %s" % e.name, 18, w - 110), 18, "text")
	_weak_icons(e, y + 19, y + 14)
	_text(Vector2(PAD, y + 46), "HP  %d / %d" % [e.hp, e.max_hp], 16, "panel")
	_bar(Vector2(PAD, y + 52), w, float(e.hp) / e.max_hp, Battle.HP_LOW)

	var t := battle.threat()
	var style := threat_style(t)
	var key: String = style[0]
	var fill: Color = style[1]
	_text(Vector2(PAD, y + 88), _fit(attack_text(t, e, battle.speed), 16, w), 16, key)
	_bar(Vector2(PAD, y + 94), w, t["frac"], fill, 8.0)

	var gauge := "BREAK  %d / %d" % [e.break_pts, e.break_max]
	_text(Vector2(PAD, y + 126), gauge, 16, "calm" if e.broken else "panel")
	_draw_break_ticks(e, Vector2(PAD + 132, y + 114), w - 132)
	var status := status_text(e, battle.speed)
	if status != "":
		_text(Vector2(PAD, y + 152), _fit(status, 15, w), 15, "poison")


## A threat's text color key and bar fill: calm while the foe is staggered
## or frozen, bright when a counter is open, red for a heavy hit.
static func threat_style(t: Dictionary) -> Array:
	if t["staggered"] or t["frozen"]:
		return ["calm", COLORS["calm"]]
	if t["counterable"]:
		return ["buff", COLORS["buff"]]
	if t["heavy"]:
		return ["heavy", COLORS["heavy"]]
	return ["panel", COLORS["buff"]]


## How to set off hero `h`'s learned skills, one hint each; with none, when a
## skill point comes.
static func skill_hints(h: Hero) -> PackedStringArray:
	var hints := PackedStringArray()
	for id: StringName in Skills.SKILLS:
		if h.has_skill(id):
			hints.append(Skills.SKILLS[id]["hint"])
	if hints.is_empty():
		hints.append("A skill point comes every %d levels" % Hero.LEVELS_PER_POINT)
	return hints


## A feed row's tiles, {kind: count}, as icons (in `role`'s symbols) with
## counts, from `x` on text baseline `base`. Returns the x after them.
func _draw_kinds(kinds: Dictionary, x: float, base: float, key: String, role: StringName) -> float:
	for kind: int in kinds:
		_icon(kind, Vector2(x + ICON / 2, base - 6), role)
		var count := "×%d" % kinds[kind]
		_text(Vector2(x + ICON + 3, base), count, 15, key)
		x += ICON + 6 + _font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	return x


## The Break gauge as countable ticks: filled ones are solid, empty outlined.
func _draw_break_ticks(e: Enemy, at: Vector2, w: float) -> void:
	var n := maxi(1, e.break_max)
	var step := w / n
	for i in n:
		var r := Rect2(at + Vector2(i * step, 0), Vector2(maxf(2.0, step - 2.0), 14))
		if i < e.break_pts:
			draw_rect(r, COLORS["calm"])
		else:
			draw_rect(r, COLORS["dim"], false, 1.0)


## The last events, newest first: a clear's tiles as icons with counts, then
## what it did (CombatFeed.describe); other events by name.
func _draw_feed(y: float) -> void:
	_text(Vector2(PAD, y + 14), "LAST CLEARS", 14, "dim")
	var w := size.x - 2 * PAD
	var entries := battle.events.entries()
	if entries.is_empty():
		_text(Vector2(PAD, feed_baseline(0)), "Match tiles to fight", 15, "dim")
	for i in entries.size():
		var e: Dictionary = entries[i]
		var row := feed_baseline(i) - 16
		var key: String = FEED_COLORS[mini(i, FEED_COLORS.size() - 1)]
		var x := PAD
		if e["text"] != "":
			_text(Vector2(x, row + 16), e["text"], 15, key)
			x += _font.get_string_size(e["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8
		x = _draw_kinds(e["kinds"], x, row + 16, key, hero.role if hero != null else &"")
		var said := CombatFeed.describe(e)
		if said != "":
			var lead := ": " if not (e["kinds"] as Dictionary).is_empty() else ""
			_text(Vector2(x, row + 16), _fit(lead + said, 15, PAD + w - x), 15, key)


## The baseline of feed row `i` (0 newest), in panel coordinates.
static func feed_baseline(i: int) -> float:
	return FEED_Y + 34 + i * FEED_ROW_H


func _divider(y: float) -> void:
	draw_line(Vector2(PAD, y), Vector2(size.x - PAD, y), Color(1, 1, 1, 0.12), 1.0)


func _bar(at: Vector2, w: float, frac: float, color: Color, h: float = BAR_H) -> void:
	draw_rect(Rect2(at, Vector2(w, h)), Color(0, 0, 0, 0.6))
	var inner := Vector2((w - 2) * clampf(frac, 0.0, 1.0), maxf(1.0, h - 2))
	draw_rect(Rect2(at + Vector2(1, 1), inner), color)


## "Weak to" and the foe's weakness in each hero's own symbol, right-aligned:
## text baseline at `text_y`, icons centred on `icon_y`.
func _weak_icons(e: Enemy, text_y: float, icon_y: float) -> void:
	var x := size.x - PAD - 10
	var roles := BattleView.weak_roles(battle.party, e.weak)
	for i in range(roles.size() - 1, -1, -1):
		_icon(e.weak, Vector2(x, icon_y), roles[i])
		x -= ICON + 4
	_text_right(Vector2(x + 4, text_y), "Weak to", 15, "dim")


## A tile kind's icon: its color square with its symbol (class `role`'s, or
## the generic one), so it never relies on color alone.
func _icon(kind: int, center: Vector2, role: StringName = &"") -> void:
	var half := Vector2(ICON, ICON) / 2
	var glyph := Classes.glyphs(role)[kind] if role != &"" else TileArt.GENERIC[kind]
	draw_rect(Rect2(center - half, half * 2), StackBoard.PALETTE[kind])
	TileArt.draw_glyph(self, glyph, center, 0.42, TileArt.glyph_color(kind))


func _text(at: Vector2, words: String, font_size: int, key: String) -> void:
	draw_string(
		_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(MIN_TEXT_SIZE, font_size), COLORS[key]
	)


## Text whose right edge is at `at`.
func _text_right(at: Vector2, words: String, font_size: int, key: String) -> void:
	var w := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(at - Vector2(w, 0), words, font_size, key)


## `words`, cut with "..." to fit `width` at `font_size`.
func _fit(words: String, font_size: int, width: float) -> String:
	if _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
		return words
	var cut := words
	while cut.length() > 1:
		cut = cut.left(cut.length() - 1)
		var tried := cut.strip_edges() + "..."
		if _font.get_string_size(tried, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			return tried
	return "..."
