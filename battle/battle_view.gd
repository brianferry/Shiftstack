class_name BattleView
extends RefCounted
## Battle's drawing half: the scenery, the party, the foe and its card, orbs,
## bursts and floating text. Static helpers that draw on the Battle they are
## given (`canvas`) and read its state; nothing here changes the fight.

const MIN_TEXT_SIZE: int = 14  ## No drawn text is smaller.
const CARD_TEXT_SIZE: int = 16
const SMALL_TEXT_SIZE: int = 14
const BUFF_COLOR := Color("#ffe066")
const BUFF_GAP: float = 10.0  ## Between two buff labels.
const BUFF_LINE: float = 18.0  ## A buff row's line height, when it wraps.
const BUFF_ROW_PAD: float = 4.0  ## From the strip's ends.
const CARD_GAP: float = 12.0  ## From the foe's sprite to its card.
const CARD_BAR: float = 110.0  ## The card's bars' width.

## The Mecha's charge ring: steady, its size and opacity following Charge.
const CHARGE_COLOR := Color("#9fd8ff")


## How far the strip is shaken this frame: sideways only, so the strip never
## covers the board.
static func shake_offset(canvas: Battle) -> Vector2:
	if canvas._shake > 0.0:
		return Vector2(sin(canvas._time * 70.0 + 1.3) * canvas._shake, 0.0)
	return Vector2.ZERO


static func draw(canvas: Battle) -> void:
	var info := canvas.stage_info()
	var ground_y := Battle.GROUND_Y
	canvas.draw_rect(Rect2(0, 0, canvas.width, Battle.HEIGHT), info["sky"])
	canvas.draw_set_transform(shake_offset(canvas))
	# Far hills scroll slowly, ground details scroll with the walk.
	var hill: Color = info["hill"]
	var off := fmod(canvas._walk * 0.3, 240.0)
	for i in 6:
		var hx := i * 240.0 - off
		(
			canvas
			. draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(hx - 40, ground_y),
						Vector2(hx + 80, ground_y - 70),
						Vector2(hx + 200, ground_y),
					]
				),
				hill
			)
		)
	var ground: Color = info["ground"]
	canvas.draw_rect(Rect2(0, ground_y, canvas.width, Battle.HEIGHT - ground_y), ground)
	canvas.draw_rect(Rect2(0, ground_y, canvas.width, 4), ground.lightened(0.25))
	var goff := fmod(canvas._walk, 60.0)
	for i in 18:
		var gx := i * 60.0 - goff
		canvas.draw_rect(Rect2(gx, ground_y + 14 + (i % 3) * 7, 14, 3), ground.darkened(0.25))

	if canvas.enemy != null:
		_draw_enemy(canvas, canvas.enemy)
	for m in canvas.party:
		_draw_member(canvas, m)
	_draw_effects(canvas)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_line(Vector2(0, 0), Vector2(canvas.width, 0), StackBoard.BORDER_COLOR, 3.0)


static func _draw_effects(canvas: Battle) -> void:
	for f in canvas._fx:
		var k: float = 1.0 - f["t"] / 0.3
		var c: Color = f["color"]
		c.a = clampf(f["t"] / 0.3, 0.0, 1.0)
		if f.get("slash", false):
			var r: float = f["r"] * (0.6 + k)
			canvas.draw_line(
				f["pos"] + Vector2(-r, -r), f["pos"] + Vector2(r, r), c.lightened(0.4), 6.0
			)
		else:
			canvas.draw_arc(f["pos"], f["r"] * (0.4 + k), 0, TAU, 24, c, 4.0)

	for o in canvas._orbs:
		if o["delay"] > 0.0:
			continue
		var c: Color = StackBoard.PALETTE[o["kind"]]
		var grow := 2.0 * mini(o["chain"] - 1, 4)  # Chains send bigger orbs.
		for back: float in [0.12, 0.06]:  # A short trail.
			var tp := canvas._orb_point(o, maxf(0.0, o["t"] - back))
			canvas.draw_circle(tp, 6 + grow * 0.5, Color(c, 0.25))
		var p := canvas._orb_point(o, o["t"])
		canvas.draw_circle(p, 15 + grow, Color(c, 0.3))
		canvas.draw_circle(p, 10 + grow, c.lightened(0.15))
		var glyphs := Classes.glyphs(canvas.party[o.get("slot", 0)].hero.role)
		TileArt.draw_glyph(canvas, glyphs[o["kind"]], p, 0.5 + grow / 20.0, c.darkened(0.6))

	for f in canvas.floats.items:
		var a: float = clampf(f["t"] / 0.3, 0.0, 1.0)
		var size: int = maxi(Floats.MIN_SIZE, f.get("size", Floats.SIZE))
		var w := (
			ThemeDB.fallback_font.get_string_size(f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		)
		var pos: Vector2 = float_pos(f) - Vector2(w / 2.0, 0)  # Centred, never clipped.
		var col: Color = f["color"]
		text(canvas, pos, f["text"], size, Color(col, a), 6, Color(0, 0, 0, a))


static func _draw_member(canvas: Battle, m: PartyMember) -> void:
	var ground_y := Battle.GROUND_Y
	var walking := canvas.phase == Battle.Phase.WALK
	var bob := 0.0
	if not canvas.reduce_motion:
		bob = sin(canvas._time * (12.0 if walking else 3.0)) * (3.0 if walking else 1.5)
	var lunge := sin(m.lunge / Battle.LUNGE_TIME * PI) * 34.0
	var tint := m.tint
	if m.flash > 0.0:
		tint = Color(1.6, 0.6, 0.6)
	if m.hero.hp <= 0:
		tint = Color(0.4, 0.4, 0.45)

	_draw_shadow(canvas, Vector2(m.x, ground_y), 26.0, 1.0)
	# Drawn in the member's own frame: x = 0 under its feet, +x toward the foe.
	var frame := Transform2D(
		0.0, Vector2(m.facing, 1.0), 0.0, shake_offset(canvas) + Vector2(m.x, 0)
	)
	canvas.draw_set_transform_matrix(frame)
	var base := Vector2(lunge, ground_y)
	var size := Vector2(16, 16) * Battle.SPRITE_SCALE
	canvas.draw_texture_rect(
		Battle.SPRITES[m.sprite],
		Rect2(base + Vector2(-size.x / 2, -size.y + bob), size),
		false,
		tint
	)
	if m.weapon != "":  # Weapon in the right hand, swung forward during a lunge.
		var hand := base + Vector2(26, -34 + bob)
		var angle := 0.5
		if m.lunge > 0.0:
			angle = lerpf(-0.6, 1.6, 1.0 - m.lunge / Battle.LUNGE_TIME)
		var s := Battle.SWORD_SCALE
		canvas.draw_set_transform_matrix(frame * Transform2D(angle, Vector2(s, s), 0.0, hand))
		canvas.draw_texture(Battle.SPRITES[m.weapon], Vector2(-8, -13), tint)
	canvas.draw_set_transform(shake_offset(canvas))

	var h := m.hero
	var bar := Vector2(m.x - 40, ground_y - 118)
	var hp_color := Battle.HP_LOW if h.is_low() else Battle.HP_GOOD
	_draw_bar(canvas, bar, 80, float(h.hp) / h.max_hp, hp_color)
	if shows_label(canvas, canvas.party.find(m)):
		text(canvas, bar + Vector2(0, -6), m.label, CARD_TEXT_SIZE, Color.WHITE, 5, Color.BLACK, 80)
	_draw_buffs(canvas, m, Vector2(m.x, bar.y + 26))
	if m.uses_cannon() and m.charge > 0:
		var frac := float(m.charge) / m.charge_cap()
		var at := Vector2(m.x + 30 * m.facing, ground_y - 36)
		canvas.draw_arc(at, 6 + 10 * frac, 0, TAU, 24, Color(CHARGE_COLOR, 0.4 + 0.5 * frac), 3)


## The member's buffs as words with a timer bar under each ("RAGE ×3"),
## centred on `at`: never shown by color alone.
static func _draw_buffs(canvas: Battle, m: PartyMember, at: Vector2) -> void:
	var words: Array[String] = []
	var ids: Array[StringName] = []
	for id in m.buffs.ids():
		if not PartyMember.BUFF_WORDS.has(id):  # Only buffs with words show here.
			continue
		words.append(PartyMember.buff_label(id, m.buffs.stacks(id), m.hero.role))
		ids.append(id)
	if words.is_empty():
		return
	var widths: Array[float] = []
	for w in words:
		widths.append(_small_width(w))
	var span := row_span(canvas, m)
	var y := at.y
	for line in wrap_row(widths, BUFF_GAP, span.y - span.x):
		var total := -BUFF_GAP
		for i: int in line:
			total += widths[i] + BUFF_GAP
		# Centred on the hero, kept in its span (on the strip if it can't fit).
		var x := minf(maxf(at.x - total / 2.0, span.x), span.y - total)
		for i: int in line:
			text(canvas, Vector2(x, y), words[i], SMALL_TEXT_SIZE, BUFF_COLOR)
			var frac := m.buffs.fraction(ids[i])
			canvas.draw_rect(Rect2(x, y + 3, widths[i], 3), Color(0, 0, 0, 0.6))
			canvas.draw_rect(Rect2(x, y + 3, widths[i] * frac, 3), BUFF_COLOR)
			x += widths[i] + BUFF_GAP
		y += BUFF_LINE


## The strip's x range (from, to) a party member's buff rows may use, clear
## of the foe and its card: a left hero's ends before the foe, a right
## hero's starts after the card. A lone hero's rows stay centred as ever.
static func row_span(canvas: Battle, m: PartyMember) -> Vector2:
	if canvas.party.size() < 2:
		return Vector2(-INF, INF)
	var span := Vector2(BUFF_ROW_PAD, canvas.width - BUFF_ROW_PAD)
	var foe_x := canvas.enemy_home_x
	var half := 8.0 * Battle.SPRITE_SCALE
	if canvas.enemy != null:
		foe_x = canvas.enemy.x
		half = 8.0 * (Battle.BOSS_SCALE if canvas.enemy.boss else Battle.SPRITE_SCALE)
	if m.x < foe_x:
		span.y = foe_x - half - BUFF_GAP
	else:
		span.x = foe_x + half + CARD_GAP + card_width() + BUFF_GAP
	return span


## How far the foe's card reaches right of its left edge: its bars, or the
## STAGGER word beside them.
static func card_width() -> float:
	return maxf(CARD_BAR + 14.0, CARD_BAR + 6.0 + _small_width("STAGGER"))


## Splits a row of labels `widths` wide (with `gap` between) into lines that
## fit `room`: arrays of indices, in order. A label wider than `room` gets a
## line of its own.
static func wrap_row(widths: Array[float], gap: float, room: float) -> Array[Array]:
	var lines: Array[Array] = [[]]
	var used := -gap
	for i in widths.size():
		if not lines[-1].is_empty() and used + gap + widths[i] > room:
			lines.append([])
			used = -gap
		lines[-1].append(i)
		used += gap + widths[i]
	return lines


static func _small_width(words: String) -> float:
	var font := ThemeDB.fallback_font
	return font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_TEXT_SIZE).x


## The roles whose glyph for tile `kind` to show for a foe's weakness: one
## per party member, but one only when their glyphs are the same.
static func weak_roles(party: Array[PartyMember], kind: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var seen: Array[StringName] = []
	for m in party:
		var glyph: StringName = Classes.glyphs(m.hero.role)[kind]
		if not seen.has(glyph):
			seen.append(glyph)
			out.append(m.hero.role)
	return out


static func _draw_enemy(canvas: Battle, e: Enemy) -> void:
	var ground_y := Battle.GROUND_Y
	var a := 1.0
	var sink := 0.0
	if canvas.phase == Battle.Phase.DYING:
		var k := canvas._phase_t / Battle.DYING_TIME
		a = 1.0 - k
		sink = k * 20.0
	elif canvas.phase == Battle.Phase.WALK and canvas.enemy_enter_x == canvas.enemy_home_x:
		a = clampf(canvas._phase_t / Battle.WALK_TIME, 0.0, 1.0)  # Fades in where it stands.
	var tint := Color(e.tint, a)
	if e.flash > 0.0:
		tint = Color(2.0, 2.0, 2.0, a)
	elif e.frost > 0.0:
		tint = Color(0.7, 0.9, 1.4, a)
	var party := canvas.party
	var aim := mini(canvas.aimed_at(), party.size() - 1)
	var target := party[aim]
	var window := canvas.counter_window(aim) if e.next_is_heavy() else Battle.WINDUP_TIME
	var windup := (
		e.every - e.clock < window
		and e.frost <= 0.0
		and e.stagger <= 0.0
		and canvas.phase == Battle.Phase.FIGHT
	)
	var motion := not canvas.reduce_motion
	var shake := sin(canvas._time * 60.0) * 3.0 if windup and motion else 0.0
	if windup and motion and party.size() > 1:
		shake += signf(target.x - e.x) * Battle.LEAN  # Leans toward the member it will hit.
	var hover := e.hover
	if e.hover > 0.0 and motion:
		hover += sin(canvas._time * 4.0) * 8.0
	var scale := Battle.BOSS_SCALE if e.boss else Battle.SPRITE_SCALE
	var size := Vector2(16, 16) * scale
	var knock := e.knock if motion else 0.0
	if e.stagger > 0.0 and motion:
		hover -= 6.0  # Slumped while staggered.
	var base := Vector2(e.x + shake + knock, ground_y + sink - hover)
	_draw_shadow(canvas, Vector2(e.x, ground_y), size.x * 0.4, a)
	canvas.draw_texture_rect(
		Battle.SPRITES[e.sprite], Rect2(base + Vector2(-size.x / 2, -size.y), size), false, tint
	)
	if canvas.phase != Battle.Phase.DYING:
		_draw_card(canvas, e, e.x + size.x / 2 + CARD_GAP, target)


## The info card to the foe's right: name, HP, attack clock, Break gauge,
## weakness, its poison and chill, and (in a party) who is hit next.
static func _draw_card(canvas: Battle, e: Enemy, left: float, target: PartyMember) -> void:
	var top := 34.0
	text(canvas, Vector2(left, top), e.name, CARD_TEXT_SIZE, Color.WHITE, 5)
	var hp_color := Battle.HP_LOW.lerp(Color("#ff9f43"), 0.3)
	_draw_bar(canvas, Vector2(left, top + 8), CARD_BAR, float(e.hp) / e.max_hp, hp_color)
	# Attack clock: fills toward the next attack; red with "!" when it sends garbage.
	var heavy := e.next_is_heavy()
	var clock_color := Color("#ffd166")
	if e.frost > 0.0:
		clock_color = Color("#9fd8ff")
	elif heavy:
		clock_color = Color("#ff5b5b")
	_draw_bar(canvas, Vector2(left, top + 20), CARD_BAR, e.clock / e.every, clock_color, 5.0)
	_draw_break_bar(canvas, e, Vector2(left, top + 29), CARD_BAR)
	if e.stagger > 0.0:
		text(
			canvas,
			Vector2(left + CARD_BAR + 6.0, top + 38),
			"STAGGER",
			SMALL_TEXT_SIZE,
			Color("#9fd8ff")
		)
	elif heavy:
		text(canvas, Vector2(left + CARD_BAR + 4.0, top + 28), "!", 18, Color("#ff5b5b"))
	var wc := Vector2(left + 11, top + 50)
	for role in weak_roles(canvas.party, e.weak):  # Each hero's own symbol for it.
		var glyph: StringName = Classes.glyphs(role)[e.weak]
		canvas.draw_circle(wc, 11, Color(0, 0, 0, 0.6))
		TileArt.draw_glyph(canvas, glyph, wc, 0.6, StackBoard.PALETTE[e.weak].lightened(0.2))
		wc.x += 24
	text(canvas, wc + Vector2(-8, 5), "weak", SMALL_TEXT_SIZE, Color.WHITE)
	var status := foe_status(e)
	if status != "":
		text(canvas, Vector2(left, top + 70), status, SMALL_TEXT_SIZE, Color("#9be36b"))
	if canvas.party.size() > 1:  # Who the next hit is for, in words.
		var next := "next: %s" % target.label
		text(canvas, Vector2(left, top + 88), next, SMALL_TEXT_SIZE, Color.WHITE)


## The foe's poison, chill and slow in words, as the card shows them, or "".
static func foe_status(e: Enemy) -> String:
	var status: PackedStringArray = []
	if e.poison > 0.0:
		var toxin := e.buffs.stacks(&"toxin")
		status.append("poison ×%d" % toxin if toxin > 1 else "poison")
	if e.buffs.has(&"chill"):
		status.append("chill ×%d" % e.buffs.stacks(&"chill"))
	if e.buffs.has(&"frostbind"):
		status.append("slowed ×%d" % e.buffs.stacks(&"frostbind"))
	return "  ".join(status)


## The Break gauge: one tick per point, so its fill reads by length and
## count, not color. Full ticks are light blue; a stagger fills it solid.
static func _draw_break_bar(canvas: Battle, e: Enemy, pos: Vector2, w: float) -> void:
	var n := maxi(1, e.break_max)
	var gap := 2.0
	var seg := (w - gap * (n - 1)) / n
	for i in n:
		var r := Rect2(pos + Vector2(i * (seg + gap), 0), Vector2(seg, 4))
		canvas.draw_rect(r, Color(0, 0, 0, 0.6))
		if e.broken or i < e.break_pts:
			canvas.draw_rect(r, Color("#9fd8ff"))


## Whether member `slot`'s name is drawn over its HP bar: not while its
## skill-word line is up there, in the name's place.
static func shows_label(canvas: Battle, slot: int) -> bool:
	var key := "say%d" % slot
	var says := canvas.floats.items.any(func(f: Dictionary) -> bool: return f["key"] == key)
	return canvas.party[slot].label != "" and not says


## Where float `f` is drawn now: its text's centre at the baseline. It rises
## as it fades, but never out of the strip, over the panels above it.
static func float_pos(f: Dictionary) -> Vector2:
	var size: int = maxi(Floats.MIN_SIZE, f.get("size", Floats.SIZE))
	var top := ThemeDB.fallback_font.get_ascent(size) + 2.0
	var pos: Vector2 = f["pos"] + Vector2(0, -(1.0 - f["t"]) * Floats.RISE)
	return Vector2(pos.x, maxf(pos.y, top))


## Text with a dark outline, so it reads on any sky, never under MIN_TEXT_SIZE.
## `width` > 0 centres it in that width from `at`.
static func text(
	canvas: CanvasItem,
	at: Vector2,
	words: String,
	size: int,
	color: Color,
	outline: int = 4,
	outline_color: Color = Color.BLACK,
	width: float = -1.0
) -> void:
	var font := ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_CENTER if width > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
	canvas.draw_string_outline(
		font, at, words, align, width, maxi(MIN_TEXT_SIZE, size), outline, outline_color
	)
	canvas.draw_string(font, at, words, align, width, maxi(MIN_TEXT_SIZE, size), color)


static func _draw_shadow(canvas: Battle, c: Vector2, w: float, a: float) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * i / 16.0
		pts.append(c + Vector2(cos(ang) * w, sin(ang) * w * 0.22))
	canvas.draw_colored_polygon(pts, Color(0, 0, 0, 0.3 * a))


static func _draw_bar(
	canvas: Battle, pos: Vector2, w: float, frac: float, color: Color, h: float = 8.0
) -> void:
	canvas.draw_rect(Rect2(pos, Vector2(w, h)), Color(0, 0, 0, 0.6))
	var fill := Vector2((w - 2) * clampf(frac, 0.0, 1.0), h - 2)
	canvas.draw_rect(Rect2(pos + Vector2(1, 1), fill), color)
