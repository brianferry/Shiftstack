class_name Layout
extends RefCounted
## Where everything sits on screen, for the two orientations: landscape (the
## 960×720 desktop and embed layout) and portrait (720×1280, a phone held
## upright, with a bigger board). Data and lookups, and apply(), which the
## game calls to move its own nodes (call down: nothing here reads Settings).

const LANDSCAPE_SIZE := Vector2i(960, 720)
const PORTRAIT_SIZE := Vector2i(720, 1280)

## The battle strip's top-left and width.
const STRIP: Dictionary = {
	false: {"pos": Vector2(0, 530), "width": 960.0},
	true: {"pos": Vector2(0, 88), "width": 720.0},
}
## Boards: [portrait][dual] -> {pos: [left, right], scale}. Room is left above
## each well for its threat line and pending garbage (about 30 px at scale 1).
const BOARDS: Dictionary = {
	false:
	{
		false: {"pos": [Vector2(360, 28), Vector2(360, 28)], "scale": 1.0},
		true: {"pos": [Vector2(60, 40), Vector2(660, 40)], "scale": 1.0},
	},
	true:
	{
		false: {"pos": [Vector2(12, 336), Vector2(12, 336)], "scale": 1.7},
		true: {"pos": [Vector2(24, 540), Vector2(384, 540)], "scale": 1.3},
	},
}
## The combat panel (Normal) and the party panel (Dual).
const COMBAT_PANEL: Dictionary = {
	false: Rect2(624, 12, 324, 508),
	true: Rect2(432, 284, 276, 868),
}
const PARTY_PANEL: Dictionary = {
	false: Rect2(322, 50, 316, 402),
	true: Rect2(12, 284, 696, 216),
}
## The on-screen buttons: {menu, raise, scale}. In landscape they sit in the
## strip's bottom corners, clear of the heroes; in portrait, under the boards.
const TOUCH: Dictionary = {
	false: {"menu": Vector2(8, 632), "raise": Vector2(872, 632), "scale": 1.25},
	true: {"menu": Vector2(12, 1172), "raise": Vector2(612, 1172), "scale": 1.5},
}
## The pause menu's top centre, and the stage-end banner.
const PAUSE_TOP: Dictionary = {false: Vector2(480, 120), true: Vector2(360, 420)}
const BANNER: Dictionary = {
	false: Rect2(310, 140, 340, 260),
	true: Rect2(170, 560, 380, 280),
}
## The main menu's column and the tip bar under it.
const MENU: Dictionary = {
	false: Rect2(140, 2, 680, 514),
	true: Rect2(20, 300, 680, 860),
}
const MENU_TIP: Dictionary = {
	false: Rect2(0, 652, 960, 60),
	true: Rect2(0, 1196, 720, 76),
}


## The screen size for a window of `size`: portrait when it is taller than wide.
static func is_portrait(size: Vector2) -> bool:
	return size.y > size.x


static func screen_size(portrait: bool) -> Vector2i:
	return PORTRAIT_SIZE if portrait else LANDSCAPE_SIZE


## Board `i`'s top-left (its well's, unscaled origin) and its scale.
static func board_pos(portrait: bool, dual: bool, i: int) -> Vector2:
	return BOARDS[portrait][dual]["pos"][i]


static func board_scale(portrait: bool, dual: bool) -> float:
	return BOARDS[portrait][dual]["scale"]


## Board `i`'s well on screen.
static func board_rect(portrait: bool, dual: bool, i: int) -> Rect2:
	var well := Vector2(StackBoard.COLS, StackBoard.ROWS) * StackBoard.CELL
	return Rect2(board_pos(portrait, dual, i), well * board_scale(portrait, dual))


## The battle strip on screen.
static func strip_rect(portrait: bool) -> Rect2:
	return Rect2(STRIP[portrait]["pos"], Vector2(STRIP[portrait]["width"], Battle.HEIGHT))


## A touch button's rect on screen (`which`: "menu" or "raise").
static func touch_rect(portrait: bool, which: String) -> Rect2:
	var t: Dictionary = TOUCH[portrait]
	return Rect2(t[which], TouchButton.NORMAL.get_size() * float(t["scale"]))


## Moves the game's boards, strip, panels, buttons, banner and menus to the
## layout for `g.portrait` and `g.dual`.
static func apply(g: Game) -> void:
	var p: bool = g.portrait
	var dual: bool = g.dual
	for i in g.boards.size():
		var b: StackBoard = g.boards[i]
		b.position = board_pos(p, dual, i)
		b.scale = Vector2.ONE * board_scale(p, dual)
	var battle: Battle = g.battle
	battle.position = STRIP[p]["pos"]
	battle.set_width(STRIP[p]["width"])
	place(g.combat_panel, COMBAT_PANEL[p])
	place(g.party_panel, PARTY_PANEL[p])
	g.party_panel.wide = p
	for which: String in ["menu", "raise"]:
		var button: TouchButton = g.menu_button if which == "menu" else g.raise_button
		button.position = TOUCH[p][which]
		button.scale = Vector2.ONE * float(TOUCH[p]["scale"])
	place(g.get_node("HUD/Banner"), BANNER[p])
	place(g.main_menu, MENU[p])
	var tip: Control = g.get_node("HUD/MenuTip")
	place(tip, MENU_TIP[p])
	place(tip.get_node("Text"), Rect2(Vector2(40, 0), MENU_TIP[p].size - Vector2(80, 0)))
	g.options_menu.set_portrait(p)
	g.skill_tree.set_portrait(p)
	g.class_select.set_portrait(p)
	g.pause_menu.set_portrait(p)
	center_pause(g.pause_menu, p)
	g.main_menu.set_portrait(p)


## Centres the pause menu `menu` under its top centre for the screen shape.
static func center_pause(menu: Control, p: bool) -> void:
	menu.position = PAUSE_TOP[p] - Vector2(menu.size.x / 2.0, 0)


## Puts Control `c` at `r` on screen.
static func place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
