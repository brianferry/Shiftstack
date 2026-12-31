class_name PartyPanel
extends Control
## The live fight, between the two boards: a clay plaque per hero (name,
## level, HP, the Mecha's Charge, and an icon with a timer per buff) and one
## for the foe (name, HP, the Break gauge). On a portrait phone (`wide`) it is
## a bar over both boards: the heroes side by side, the foe under them. What
## the foe does next is on the boards (ThreatLine), and a buff is named in the
## strip as it is won. The game pushes `battle`, `fighting` and `wide`.

const MIN_TEXT_SIZE: int = 14
const MEMBER_H: float = 112.0
const FOE_H: float = 104.0
const WIDE_FOE_H: float = 76.0  ## Its pips go beside the name.
const GAP: float = 8.0
const PAD: float = 18.0
const NAME_SIZE: int = 22
const NAME_MIN: int = 16  ## A name shrinks this far before it is cut.
const TEXT_SIZE: int = 17
const BAR_H: float = 20.0
const CHARGE_H: float = 12.0
const BUFFS_SHOWN: int = 4
const BUFF_W: float = 36.0
const BUFF_ICON: float = 28.0
const PIP_STEP: float = 24.0

## Every text color, named, so the accessibility test checks them all.
const COLORS: Dictionary = {
	"text": ClayUi.TEXT,
	"soft": ClayUi.SOFT,
	"level": ClayUi.GOLD,
	"calm": ClayUi.CALM,
}

var battle: Battle
## A stage is being played: show the foe.
var fighting: bool = false
## True for the portrait bar: heroes side by side over their boards.
var wide: bool = false

var _font: Font
var _icons: Dictionary = {}


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if battle == null or battle.party.size() < 2:
		return
	var w := (size.x - GAP) / 2.0 if wide else size.x
	var step := Vector2(w + GAP, 0) if wide else Vector2(0, MEMBER_H + GAP)
	for i in 2:
		_draw_member(battle.party[i], Rect2(step * i, Vector2(w, MEMBER_H)))
	if fighting and battle.enemy != null:
		var top := (MEMBER_H + GAP) * (1 if wide else 2)
		_draw_foe(battle.enemy, Rect2(0, top, size.x, WIDE_FOE_H if wide else FOE_H))


func _draw_member(m: PartyMember, r: Rect2) -> void:
	var h := m.hero
	ClayUi.plaque(self, ClayUi.PLAQUE, r)
	var at := r.position + Vector2(PAD, 0)
	var w := r.size.x - 2 * PAD
	_text(at + Vector2(0, 29), m.label.capitalize(), NAME_SIZE, "text")
	_text_right(at + Vector2(w, 29), "Lv %d" % h.lv, TEXT_SIZE, "level")
	var roll := ClayUi.RED if h.is_low() else ClayUi.GREEN
	var hp := Rect2(at + Vector2(0, 38), Vector2(w, BAR_H))
	var row := 62.0  # The top of the line with the HP in numbers and the buffs.
	if m.uses_cannon():
		hp = Rect2(at + Vector2(0, 36), Vector2(w, 18))
		var full := float(m.charge) / m.charge_cap()
		ClayUi.bar(self, Rect2(at + Vector2(0, 56), Vector2(w, CHARGE_H)), full, ClayUi.BLUE)
		row = 70.0
		_text(at + Vector2(0, 103), charge_text(m), MIN_TEXT_SIZE, "calm")
	ClayUi.bar(self, hp, float(h.hp) / h.max_hp, roll)
	_text(at + Vector2(0, row + 17), "%d / %d" % [h.hp, h.max_hp], TEXT_SIZE, "text")
	_draw_buffs(m, at + Vector2(w, row))


## The Mecha's Charge in a word: FULL fires by itself, READY fires on a chain.
static func charge_text(m: PartyMember) -> String:
	if m.charge >= m.charge_cap():
		return "Charge FULL"
	return "Charge READY" if m.charge >= m.charge_to_fire() else "Charge"


## `m`'s buffs from the right edge at `end` leftwards, the soonest to run out
## first: each an icon, its stacks, and what is left of its time.
func _draw_buffs(m: PartyMember, end: Vector2) -> void:
	var shown := buffs_shown(m)
	for i in shown.size():
		var id := shown[i]
		var at := end - Vector2(BUFF_W * (i + 1) - (BUFF_W - BUFF_ICON), 0)
		draw_texture_rect(_icon(id, m), Rect2(at, Vector2.ONE * BUFF_ICON), false)
		var n := m.buffs.stacks(id)
		if n > 1:
			var corner := at + Vector2(BUFF_ICON + 3, BUFF_ICON)
			_text_right(corner, str(n), MIN_TEXT_SIZE, "text", true)
		var left := Rect2(at + Vector2(0, BUFF_ICON + 3), Vector2(BUFF_ICON, 6))
		ClayUi.bar(self, left, m.buffs.fraction(id), ClayUi.YELLOW)
	var more := m.buffs.ids().size() - shown.size()
	if more > 0:
		var beside := end - Vector2(BUFF_W * shown.size() + 4, -20)
		_text_right(beside, "+%d" % more, MIN_TEXT_SIZE, "soft")


## The buffs of `m` there is room for, the soonest to run out first. A ward is
## always one of them: how much it still soaks is written nowhere else.
static func buffs_shown(m: PartyMember) -> Array[StringName]:
	var ids := m.buffs.ids()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _sooner(m, a, b))
	var shown := ids.slice(0, BUFFS_SHOWN)
	if m.buffs.has(&"ward") and &"ward" not in shown:
		shown[-1] = &"ward"
	return shown


static func _sooner(m: PartyMember, a: StringName, b: StringName) -> bool:
	return m.buffs.left(a) < m.buffs.left(b)


## The name of buff `id`'s icon on a hero of class `role`: a ward is a Bubble
## for the Healer and a Shield for the rest.
static func buff_icon(id: StringName, role: StringName) -> StringName:
	return &"guard" if id == &"ward" and role != Classes.HEALER else id


func _icon(id: StringName, m: PartyMember) -> Texture2D:
	var named := buff_icon(id, m.hero.role)
	if not _icons.has(named):
		_icons[named] = load(ClayUi.icon_path(named))
	return _icons[named]


func _draw_foe(e: Enemy, r: Rect2) -> void:
	ClayUi.plaque(self, ClayUi.PLAQUE_FOE, r)
	var at := r.position + Vector2(PAD, 0)
	var w := r.size.x - 2 * PAD
	var line := name_line(e.name, w)
	_text(at + Vector2(0, 29), line[0], line[1], "text")
	var hp := Rect2(at + Vector2(0, 38), Vector2(w, BAR_H))
	ClayUi.bar(self, hp, float(e.hp) / e.max_hp, ClayUi.RED)
	var n := maxi(1, e.break_max)
	var step := minf(PIP_STEP, w / n)
	var pips := at + (Vector2(w - step * n, 10) if wide else Vector2(0, 67))
	ClayUi.pips(self, pips, step, n, n if e.broken else e.break_pts)


## A foe's name and the font size that fits it in `width`: smaller down to
## NAME_MIN, and only then cut short.
func name_line(foe_name: String, width: float) -> Array:
	for px in range(NAME_SIZE, NAME_MIN - 1, -1):
		if _font.get_string_size(foe_name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
			return [foe_name, px]
	var cut := foe_name
	while cut.length() > 1:
		cut = cut.left(cut.length() - 1)
		var tried := cut.strip_edges() + "..."
		if _font.get_string_size(tried, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_MIN).x <= width:
			return [tried, NAME_MIN]
	return ["...", NAME_MIN]


## Words with a soft shadow, so they sit on the clay; or with a dark outline
## (`edged`), over a picture.
func _text(at: Vector2, words: String, px: int, key: String, edged: bool = false) -> void:
	var left := HORIZONTAL_ALIGNMENT_LEFT
	if edged:
		draw_string_outline(
			_font, at, words, left, -1, maxi(MIN_TEXT_SIZE, px), 6, Color(0.05, 0.04, 0.1)
		)
	else:
		var shade := Color(0.03, 0.03, 0.08, 0.7)
		draw_string(_font, at + Vector2(1, 2), words, left, -1, maxi(MIN_TEXT_SIZE, px), shade)
	draw_string(_font, at, words, left, -1, maxi(MIN_TEXT_SIZE, px), COLORS[key])


## Text whose right edge is at `at`.
func _text_right(at: Vector2, words: String, px: int, key: String, edged: bool = false) -> void:
	var w := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_text(at - Vector2(w, 0), words, px, key, edged)
