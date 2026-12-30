class_name CombatPanel
extends Control
## The base the party panel (PartyPanel) draws with: its colors, the words
## for buffs, the Mecha's Charge and the foe's next attack, and the drawing
## helpers (text that fits, bars, tile icons, the Break ticks, a feed row's
## tiles). Every state is written out, never shown by color alone. The game
## pushes `battle` and `fighting` down; this only draws.

const MIN_TEXT_SIZE: int = 14
const PAD: float = 16.0
const BAR_H: float = 12.0
const ICON: float = 16.0
## The spacing of the feed's rows.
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
}
## Feed rows from newest to oldest: older ones step down, all still readable.
const FEED_COLORS: Array[String] = ["text", "panel", "dim", "dim"]

var battle: Battle
## A stage is being played: show the foe and the feed.
var fighting: bool = false

var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Buff `id`'s name with its count ("RENEW ×2", "SHIELD 12"; Taunt has
## none), for member `m`: a ward takes the class's word.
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
		&"taunt":
			now = "the next hit comes to you"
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
