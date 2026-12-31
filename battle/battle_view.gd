class_name BattleView
extends RefCounted
## Battle's drawing half: the scenery, the party, the foe and its card, orbs,
## bursts and floating text. Static helpers that draw on the Battle they are
## given (`canvas`) and read its state; nothing here changes the fight.

const MIN_TEXT_SIZE: int = 14  ## No drawn text is smaller.
const CARD_TEXT_SIZE: int = 18
const SMALL_TEXT_SIZE: int = 15
const BAR_H: float = 14.0  ## An HP bar, its groove included.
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
	if canvas.scene == null:
		return  # No stage yet.
	canvas.scene.draw(canvas, canvas.width, canvas._walk, shake_offset(canvas))
	canvas.draw_set_transform(shake_offset(canvas))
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
		canvas.draw_circle(p, TileArt.BALL_RADIUS + 3 + grow, Color(c, 0.3))
		var glyphs := Classes.glyphs(canvas.party[o.get("slot", 0)].hero.role)
		TileArt.draw_ball(canvas, p, TileArt.BALL_RADIUS + grow, o["kind"], glyphs[o["kind"]])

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
	if walking and m.hero.hp > 0 and not canvas.reduce_motion:  # Hops along, on the poses' beat.
		bob = -4.0 * (int(canvas._time * ClayCast.POSE_RATE) % 2)
	var lunge := sin(m.lunge / Battle.LUNGE_TIME * PI) * 34.0
	var tint := Color.WHITE
	if m.flash > 0.0:
		tint = Color(1.6, 0.6, 0.6)
	if m.hero.hp <= 0:
		tint = Color(0.6, 0.6, 0.66)

	var swing := m.lunge / Battle.LUNGE_TIME
	var still := canvas.reduce_motion
	var pose := ClayCast.hero_pose(m.hero.hp, m.flash, swing, canvas._time, still)
	var feet := Vector2(m.x + lunge * m.facing, ground_y + ClayCast.STAND)
	_draw_shadow(canvas, Vector2(m.x, feet.y), 30.0, 1.0)
	ClayCast.draw(
		canvas,
		canvas.scene.sheet(m.sprite),
		pose,
		m.facing < 0.0,
		feet + Vector2(0, bob),
		16.0 * Battle.SPRITE_SCALE,
		tint
	)
	var h := m.hero
	var bar := Vector2(m.x - 40, ground_y - 118)
	var roll := ClayUi.RED if h.is_low() else ClayUi.GREEN
	if m.label != "":  # The hero on the main menu is only there to be looked at.
		ClayUi.bar(canvas, Rect2(bar, Vector2(80, BAR_H)), float(h.hp) / h.max_hp, roll)
	if shows_label(canvas, canvas.party.find(m)):
		text(
			canvas,
			bar + Vector2(0, -6),
			m.label.capitalize(),
			CARD_TEXT_SIZE,
			ClayUi.TEXT,
			6,
			Color.BLACK,
			80
		)
	if m.uses_cannon() and m.charge > 0:
		var frac := float(m.charge) / m.charge_cap()
		var at := Vector2(m.x + 30 * m.facing, ground_y - 36)
		canvas.draw_arc(at, 6 + 10 * frac, 0, TAU, 24, Color(CHARGE_COLOR, 0.4 + 0.5 * frac), 3)


## Whether the foe turns to the left: it faces the hero it is after.
static func faces_left(canvas: Battle) -> bool:
	return canvas.party[mini(canvas.aimed_at(), canvas.party.size() - 1)].x < canvas.enemy.x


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
	var tint := Color(1, 1, 1, a)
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
	var toward := signf(target.x - e.x)
	var motion := not canvas.reduce_motion
	var shake := sin(canvas._time * 60.0) * 3.0 if windup and motion else 0.0
	if windup and motion and party.size() > 1:
		shake += toward * Battle.LEAN  # Leans toward the member it will hit.
	var hover := e.hover
	if e.hover > 0.0 and motion:
		hover += sin(canvas._time * 4.0) * 8.0
	var scale := Battle.BOSS_SCALE if e.boss else Battle.SPRITE_SCALE
	var size := Vector2(16, 16) * scale
	var knock := e.knock if motion else 0.0
	if e.stagger > 0.0 and motion:
		hover -= 6.0  # Slumped while staggered.
	var pose := ClayCast.foe_pose(e, windup, canvas._time, not motion)
	if pose == ClayCast.Pose.STRIKE and motion:
		shake += toward * Battle.LEAN * 1.5
	var stand := ground_y + ClayCast.STAND
	_draw_shadow(canvas, Vector2(e.x, stand), size.x * 0.4, a)
	ClayCast.draw(
		canvas,
		canvas.scene.sheet(e.sprite),
		pose,
		faces_left(canvas),
		Vector2(e.x + shake + knock, stand + sink - hover),
		size.y,
		tint
	)
	if canvas.phase != Battle.Phase.DYING:
		_draw_card(canvas, e, e.x + size.x / 2 + CARD_GAP)


## The info card to the foe's right: name, HP, and its poison and chill. Its
## next hit shows in its pose, where it faces and on that hero's board
## (ThreatLine); its Break gauge is in the panel.
static func _draw_card(canvas: Battle, e: Enemy, left: float) -> void:
	var top := 34.0
	text(canvas, Vector2(left, top), e.name, CARD_TEXT_SIZE, ClayUi.TEXT, 6)
	var hp := Rect2(left, top + 7, CARD_BAR, BAR_H)
	ClayUi.bar(canvas, hp, float(e.hp) / e.max_hp, ClayUi.RED)
	var status := foe_status(e)
	if status != "":
		text(canvas, Vector2(left, top + 38), status, SMALL_TEXT_SIZE, Color("#9be36b"))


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
