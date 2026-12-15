extends RefCounted
## Graphismes procéduraux (vectoriels) : unités, bâtiments, ressources, icônes.
## Toutes les fonctions dessinent sur un CanvasItem, origine = point au sol.

const D = preload("res://scripts/data.gd")
const Sprites = preload("res://scripts/sprites.gd")
const LINE := Color(0, 0, 0, 0.45)
const WOOD := Color(0.5, 0.33, 0.18)
const WOOD_L := Color(0.72, 0.53, 0.31)
const STONE := Color(0.66, 0.63, 0.58)
const PLASTER := Color(0.88, 0.82, 0.68)
const ROOF_RED := Color(0.62, 0.25, 0.17)
const ROOF_BROWN := Color(0.47, 0.3, 0.17)
const SKIN := Color(0.93, 0.75, 0.59)
const STEEL := Color(0.72, 0.74, 0.78)

const BH := {"towncenter": 82.0, "castle": 80.0, "tower": 86.0, "mill": 64.0, "house": 40.0, "barracks": 48.0,
	"archery": 44.0, "stable": 40.0, "blacksmith": 60.0, "siegeworkshop": 60.0, "lumbercamp": 34.0,
	"miningcamp": 34.0, "farm": 6.0, "palisade": 26.0}


## Hauteur visuelle d'un bâtiment au-dessus de son centre (barres de vie, clics).
static func bh(type: String) -> float:
	if Sprites.has(type + "_0"):
		return maxf(Sprites.height(type + "_0") - 8.0, 12.0)
	return float(BH.get(type, 40.0))


static func P(x: float, y: float, z: float) -> Vector2:
	return Vector2((x - y) * 32.0, (x + y) * 16.0 - z)


static func poly(ci: CanvasItem, pts: Array, col: Color, outline := true) -> void:
	var pa := PackedVector2Array(pts)
	ci.draw_colored_polygon(pa, col)
	if outline:
		pa.append(pts[0])
		ci.draw_polyline(pa, LINE, 1.0)


static func ellipse_pts(c: Vector2, rx: float, ry: float, seg := 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color) -> void:
	ci.draw_colored_polygon(ellipse_pts(c, rx, ry), col)


static func ellipse_line(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, w := 1.5) -> void:
	var p := ellipse_pts(c, rx, ry, 28)
	p.append(p[0])
	ci.draw_polyline(p, col, w, true)


# ---------------------------------------------------------------- primitives iso

static func box(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z0: float, h: float, top: Color, side: Color) -> void:
	poly(ci, [P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z0 + h), P(x0, y1, z0 + h)], side)
	poly(ci, [P(x1, y1, z0), P(x1, y0, z0), P(x1, y0, z0 + h), P(x1, y1, z0 + h)], side.darkened(0.28))
	poly(ci, [P(x0, y0, z0 + h), P(x1, y0, z0 + h), P(x1, y1, z0 + h), P(x0, y1, z0 + h)], top)


static func sq(ci: CanvasItem, xa: float, xb: float, y: float, za: float, zb: float, col: Color) -> void:
	poly(ci, [P(xa, y, za), P(xb, y, za), P(xb, y, zb), P(xa, y, zb)], col, false)


static func eq(ci: CanvasItem, x: float, ya: float, yb: float, za: float, zb: float, col: Color) -> void:
	poly(ci, [P(x, ya, za), P(x, yb, za), P(x, yb, zb), P(x, ya, zb)], col, false)


static func roof_x(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z: float, rh: float, col: Color, gable: Color, oh := 0.12) -> void:
	x0 -= oh; x1 += oh; y0 -= oh; y1 += oh
	var ym := (y0 + y1) * 0.5
	var r0 := P(x0, ym, z + rh)
	var r1 := P(x1, ym, z + rh)
	poly(ci, [P(x0, y0, z), P(x1, y0, z), r1, r0], col.darkened(0.12))
	poly(ci, [P(x0, y1, z), P(x1, y1, z), r1, r0], col)
	poly(ci, [P(x1 - oh, y0 + oh, z), P(x1 - oh, y1 - oh, z), P(x1 - oh, ym, z + rh - 2)], gable.darkened(0.2))
	# tuiles
	for k in range(1, 5):
		var f := k / 5.0
		ci.draw_line(P(x0, lerpf(y1, ym, f), z + rh * f), P(x1, lerpf(y1, ym, f), z + rh * f), col.darkened(0.25), 1.0)
	ci.draw_line(r0, r1, col.lightened(0.25), 2.0)


static func roof_y(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z: float, rh: float, col: Color, gable: Color, oh := 0.12) -> void:
	x0 -= oh; x1 += oh; y0 -= oh; y1 += oh
	var xm := (x0 + x1) * 0.5
	var r0 := P(xm, y0, z + rh)
	var r1 := P(xm, y1, z + rh)
	poly(ci, [P(x0, y0, z), P(x0, y1, z), r1, r0], col)
	poly(ci, [P(x1, y0, z), P(x1, y1, z), r1, r0], col.darkened(0.3))
	poly(ci, [P(x0 + oh, y1 - oh, z), P(x1 - oh, y1 - oh, z), P(xm, y1 - oh, z + rh - 2)], gable)
	for k in range(1, 5):
		var f := k / 5.0
		ci.draw_line(P(lerpf(x1, xm, f), y0, z + rh * f), P(lerpf(x1, xm, f), y1, z + rh * f), col.darkened(0.42), 1.0)
	ci.draw_line(r0, r1, col.lightened(0.25), 2.0)


static func roof_pyr(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z: float, rh: float, col: Color) -> void:
	var apex := P((x0 + x1) * 0.5, (y0 + y1) * 0.5, z + rh)
	poly(ci, [P(x0, y0, z), P(x1, y0, z), apex], col.darkened(0.1))
	poly(ci, [P(x0, y0, z), P(x0, y1, z), apex], col.lightened(0.05))
	poly(ci, [P(x0, y1, z), P(x1, y1, z), apex], col)
	poly(ci, [P(x1, y0, z), P(x1, y1, z), apex], col.darkened(0.3))
	for k in range(1, 4):
		var f := k / 4.0
		var a := P(lerpf(x0, (x0 + x1) * 0.5, f), lerpf(y1, (y0 + y1) * 0.5, f), z + rh * f)
		var b := P(lerpf(x1, (x0 + x1) * 0.5, f), lerpf(y1, (y0 + y1) * 0.5, f), z + rh * f)
		var c := P(lerpf(x1, (x0 + x1) * 0.5, f), lerpf(y0, (y0 + y1) * 0.5, f), z + rh * f)
		ci.draw_polyline(PackedVector2Array([a, b, c]), col.darkened(0.35), 1.0)


static func pad(ci: CanvasItem, s: float, col: Color) -> void:
	var h := s * 0.5 + 0.05
	poly(ci, [P(-h, -h, 0), P(h, -h, 0), P(h, h, 0), P(-h, h, 0)], col, false)


static func flag(ci: CanvasItem, base: Vector2, col: Color, t: float, h := 24.0) -> void:
	ci.draw_line(base, base + Vector2(0, -h), Color(0.25, 0.17, 0.1), 1.6)
	var top := base + Vector2(0, -h)
	var w := sin(t * 4.0 + base.x) * 1.6
	poly(ci, [top + Vector2(0, 1), top + Vector2(7, 0 + w), top + Vector2(13, 2 + w * 0.5), top + Vector2(13, 8 + w * 0.5), top + Vector2(7, 7 + w), top + Vector2(0, 8)], col)
	ci.draw_circle(top, 1.5, Color(0.9, 0.75, 0.3))


static func banner_s(ci: CanvasItem, x: float, y: float, z: float, col: Color, h := 14.0, w := 0.22) -> void:
	poly(ci, [P(x - w, y + 0.02, z), P(x + w, y + 0.02, z), P(x + w, y + 0.02, z - h), P(x, y + 0.02, z - h - 4), P(x - w, y + 0.02, z - h)], col)
	ci.draw_line(P(x - w - 0.04, y + 0.02, z), P(x + w + 0.04, y + 0.02, z), Color(0.9, 0.75, 0.3), 1.5)


static func crenels(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z: float, col: Color) -> void:
	var step := 0.22
	var x := x0
	while x < x1 - 0.05:
		box(ci, x, y0, minf(x + 0.12, x1), y0 + 0.12, z, 4, col.lightened(0.1), col)
		x += step
	var y := y0
	while y < y1 - 0.05:
		box(ci, x0, y, x0 + 0.12, minf(y + 0.12, y1), z, 4, col.lightened(0.1), col)
		y += step
	x = x0
	while x < x1 - 0.05:
		box(ci, x, y1 - 0.12, minf(x + 0.12, x1), y1, z, 4, col.lightened(0.1), col)
		x += step
	y = y0
	while y < y1 - 0.05:
		box(ci, x1 - 0.12, y, x1, minf(y + 0.12, y1), z, 4, col.lightened(0.1), col)
		y += step


static func bricks(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z0: float, h: float, col: Color) -> void:
	var c := col.darkened(0.22)
	var z := z0 + 5.0
	var row := 0
	while z < z0 + h - 1:
		ci.draw_line(P(x0, y1, z), P(x1, y1, z), c, 1.0)
		ci.draw_line(P(x1, y1, z), P(x1, y0, z), c.darkened(0.2), 1.0)
		var off := 0.18 if row % 2 == 0 else 0.0
		var x := x0 + off
		while x < x1:
			ci.draw_line(P(x, y1, z), P(x, y1, minf(z + 5.0, z0 + h)), c, 1.0)
			x += 0.36
		z += 5.0
		row += 1


static func timber(ci: CanvasItem, x0: float, y0: float, x1: float, y1: float, z0: float, h: float) -> void:
	var c := Color(0.33, 0.21, 0.11)
	var n := maxi(2, int((x1 - x0) / 0.4))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		ci.draw_line(P(x, y1, z0), P(x, y1, z0 + h), c, 1.6)
	var m := maxi(2, int((y1 - y0) / 0.4))
	for i in m + 1:
		var y := lerpf(y0, y1, float(i) / m)
		ci.draw_line(P(x1, y, z0), P(x1, y, z0 + h), c.darkened(0.2), 1.6)
	ci.draw_line(P(x0, y1, z0 + h * 0.5), P(x1, y1, z0 + h * 0.5), c, 1.6)
	ci.draw_line(P(x1, y1, z0 + h * 0.5), P(x1, y0, z0 + h * 0.5), c.darkened(0.2), 1.6)
	ci.draw_line(P(x0, y1, z0 + h), P(x1, y1, z0 + h), c, 2.0)
	ci.draw_line(P(x1, y1, z0 + h), P(x1, y0, z0 + h), c, 2.0)


static func window_s(ci: CanvasItem, x: float, y: float, z: float, w := 0.12, h := 6.0) -> void:
	sq(ci, x - w, x + w, y + 0.01, z, z + h, Color(0.16, 0.12, 0.09))


static func window_e(ci: CanvasItem, x: float, y: float, z: float, w := 0.12, h := 6.0) -> void:
	eq(ci, x + 0.01, y - w, y + w, z, z + h, Color(0.12, 0.09, 0.07))


static func door_s(ci: CanvasItem, x: float, y: float, w := 0.22, h := 11.0) -> void:
	sq(ci, x - w, x + w, y + 0.01, 0, h, Color(0.27, 0.16, 0.08))
	ci.draw_line(P(x, y + 0.01, 0), P(x, y + 0.01, h), Color(0.15, 0.08, 0.03), 1.0)


static func fire(ci: CanvasItem, pos: Vector2, t: float, s := 1.0) -> void:
	var f := sin(t * 13.0 + pos.x * 0.3) * 2.0
	var g := cos(t * 9.0 + pos.y) * 1.5
	ci.draw_circle(pos + Vector2(g, -22 - f) * s, 5.0 * s, Color(0.2, 0.2, 0.2, 0.35))
	poly(ci, [pos + Vector2(-5, 0) * s, pos + Vector2(-2 + g, -12 - f) * s, pos + Vector2(1, -16 - f) * s, pos + Vector2(5, 0) * s], Color(1, 0.42, 0.08, 0.9), false)
	poly(ci, [pos + Vector2(-2.5, 0) * s, pos + Vector2(g * 0.5, -9 + f * 0.5) * s, pos + Vector2(2.5, 0) * s], Color(1, 0.88, 0.3, 0.95), false)


# ---------------------------------------------------------------- bâtiments

static func building(ci: CanvasItem, type: String, col: Color, built := true, prog := 1.0, t := 0.0, hp_ratio := 1.0, extra := 1.0) -> void:
	var size: int = D.BUILDINGS[type]["size"]
	if not built and type != "farm":
		foundation(ci, size, prog)
		return
	if Sprites.has("farm_0") and type == "farm":
		if built:
			Sprites.draw(ci, "farm_%d" % (2 if extra > 0.6 else (1 if extra > 0.25 else 0)))
		else:
			Sprites.draw(ci, "farm_0", Vector2.ZERO, Color(1, 1, 1, 0.35 + prog * 0.65))
		return
	if type == "palisade" and Sprites.has("palisade_x_0"):
		var tm := Sprites.team(col)
		var code := int(extra)
		var nm := "palisade_post" if (code == 0 or code == 3) else ("palisade_x" if code == 1 else "palisade_y")
		Sprites.draw(ci, "%s_%d" % [nm, tm])
		return
	if Sprites.has(type + "_0"):
		pad(ci, size, Color(0.56, 0.49, 0.36, 0.85))
		Sprites.draw(ci, "%s_%d" % [type, Sprites.team(col)])
	else:
		_building_vector(ci, type, col, t)
	if built and hp_ratio < 0.6 and type != "farm" and type != "palisade":
		var h := size * 0.3
		fire(ci, P(-h, h * 0.5, 10), t, 0.8 + size * 0.15)
		if hp_ratio < 0.35:
			fire(ci, P(h * 0.6, -h * 0.4, 18), t + 1.7, 0.8 + size * 0.15)
			fire(ci, P(h * 0.2, h, 6), t + 0.6, 0.7 + size * 0.1)


## Ancien rendu vectoriel (utilisé si les sprites Kenney sont absents).
static func _building_vector(ci: CanvasItem, type: String, col: Color, t: float) -> void:
	var extra := 1.0
	var built := true
	var prog := 1.0
	match type:
		"towncenter": _towncenter(ci, col, t)
		"house": _house(ci, col, t)
		"mill": _mill(ci, col, t)
		"lumbercamp": _lumbercamp(ci, col, t)
		"miningcamp": _miningcamp(ci, col, t)
		"farm": _farm(ci, col, extra if built else prog * 0.3, built)
		"barracks": _barracks(ci, col, t)
		"archery": _archery(ci, col, t)
		"stable": _stable(ci, col, t)
		"blacksmith": _blacksmith(ci, col, t)
		"palisade": _palisade(ci, col)
		"tower": _tower(ci, col, t)
		"siegeworkshop": _siegeworkshop(ci, col, t)
		"castle": _castle(ci, col, t)


static func foundation(ci: CanvasItem, size: int, prog: float) -> void:
	var h := size * 0.5 - 0.08
	pad(ci, size, Color(0.5, 0.4, 0.27, 0.9))
	var plank := Color(0.62, 0.46, 0.27)
	ci.draw_polyline(PackedVector2Array([P(-h, -h, 0), P(h, -h, 0), P(h, h, 0), P(-h, h, 0), P(-h, -h, 0)]), plank, 2.0)
	var hh := (8.0 + size * 9.0) * clampf(prog, 0.05, 1.0)
	var corners := [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]
	for c in corners:
		ci.draw_line(P(c.x, c.y, 0), P(c.x, c.y, hh), WOOD, 2.5)
	ci.draw_polyline(PackedVector2Array([P(-h, -h, hh), P(h, -h, hh), P(h, h, hh), P(-h, h, hh), P(-h, -h, hh)]), WOOD_L, 1.8)
	if prog > 0.3:
		ci.draw_line(P(-h, h, 0), P(h, h, hh), WOOD, 1.2)
		ci.draw_line(P(h, h, 0), P(h, -h, hh), WOOD, 1.2)
		ci.draw_polyline(PackedVector2Array([P(-h, h, hh * 0.5), P(h, h, hh * 0.5), P(h, -h, hh * 0.5)]), WOOD_L, 1.2)
	if prog > 0.6 and size > 1:
		poly(ci, [P(-h, -h, hh), P(h, -h, hh), P(h, h, hh), P(-h, h, hh)], Color(0.7, 0.55, 0.35, 0.55), false)
	# matériaux
	for i in 3:
		ci.draw_line(P(h + 0.15, -h * 0.5 + i * 0.12, 2 + i * 2.5), P(h + 0.15, -h * 0.5 + i * 0.12 + 0.7, 2 + i * 2.5), WOOD_L, 2.5)


static func _towncenter(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 4.0, Color(0.58, 0.53, 0.43))
	box(ci, -1.85, -1.85, 1.85, 1.85, 0, 14, STONE.lightened(0.12), STONE)
	bricks(ci, -1.85, -1.85, 1.85, 1.85, 0, 14, STONE)
	box(ci, -1.3, -1.3, 1.3, 1.3, 14, 26, PLASTER, PLASTER)
	timber(ci, -1.3, -1.3, 1.3, 1.3, 14, 26)
	for x in [-0.8, 0.0, 0.8]:
		window_s(ci, x, 1.3, 26)
	for y in [-0.8, 0.0, 0.8]:
		window_e(ci, 1.3, y, 26)
	door_s(ci, -0.9, 1.85, 0.3, 12)
	door_s(ci, 0.9, 1.85, 0.3, 12)
	roof_pyr(ci, -1.55, -1.55, 1.55, 1.55, 40, 38, ROOF_RED)
	# lanterne de toit
	box(ci, -0.25, -0.25, 0.25, 0.25, 70, 10, ROOF_RED.lightened(0.1), PLASTER)
	roof_pyr(ci, -0.32, -0.32, 0.32, 0.32, 80, 10, ROOF_RED.darkened(0.1))
	flag(ci, P(0, 0, 90), col, t, 18)
	banner_s(ci, 0.0, 1.3, 38, col, 16, 0.25)
	flag(ci, P(-1.75, 1.75, 14), col, t)
	flag(ci, P(1.75, -1.75, 14), col, t)


static func _house(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 2.0, Color(0.55, 0.47, 0.33))
	box(ci, -0.72, -0.72, 0.72, 0.72, 0, 18, PLASTER, PLASTER)
	timber(ci, -0.72, -0.72, 0.72, 0.72, 0, 18)
	door_s(ci, -0.2, 0.72, 0.17, 11)
	window_s(ci, 0.35, 0.72, 8, 0.1, 5)
	window_e(ci, 0.72, 0.0, 8, 0.12, 5)
	roof_x(ci, -0.72, -0.72, 0.72, 0.72, 18, 17, Color(0.6, 0.46, 0.25), PLASTER)
	ci.draw_line(P(-0.84, 0, 35), P(0.84, 0, 35), col, 2.5)
	box(ci, -0.45, -0.45, -0.25, -0.25, 26, 14, STONE, STONE.darkened(0.1))


static func _mill(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 2.0, Color(0.6, 0.55, 0.38))
	box(ci, -0.6, -0.6, 0.6, 0.6, 0, 30, STONE.lightened(0.1), PLASTER.darkened(0.05))
	door_s(ci, 0.0, 0.6, 0.14, 10)
	window_e(ci, 0.6, 0.0, 18, 0.1, 5)
	roof_pyr(ci, -0.72, -0.72, 0.72, 0.72, 30, 22, ROOF_BROWN)
	ci.draw_line(P(0, 0, 52), P(0, 0, 58), WOOD, 2)
	poly(ci, [P(0, 0, 58), P(0, 0, 52) + Vector2(10, 0), P(0, 0, 55)], col)
	# ailes
	var hub := P(0.15, 0.75, 34)
	for k in 4:
		var a := t * 1.4 + k * PI * 0.5
		var d := Vector2(cos(a), sin(a) * 0.85)
		var nrm := Vector2(-d.y, d.x)
		var tip := hub + d * 30.0
		ci.draw_line(hub, tip, Color(0.35, 0.22, 0.12), 2.0)
		poly(ci, [hub + d * 8.0, tip, tip + nrm * 6.0, hub + d * 8.0 + nrm * 6.0], Color(0.92, 0.88, 0.78, 0.92))
		ci.draw_line(hub + d * 8.0 + nrm * 3.0, tip + nrm * 3.0, Color(0.5, 0.4, 0.3, 0.6), 1.0)
	ci.draw_circle(hub, 2.5, Color(0.3, 0.2, 0.1))


static func _shed(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 2.0, Color(0.52, 0.43, 0.3))
	box(ci, -0.85, -0.85, -0.65, 0.85, 0, 16, WOOD_L, WOOD)
	box(ci, -0.65, -0.85, 0.35, -0.65, 0, 16, WOOD_L, WOOD)
	for p in [Vector2(0.35, 0.85), Vector2(-0.65, 0.85), Vector2(0.35, -0.65)]:
		ci.draw_line(P(p.x, p.y, 0), P(p.x, p.y, 16), WOOD.darkened(0.2), 2.5)
	roof_y(ci, -0.85, -0.85, 0.35, 0.85, 16, 11, ROOF_BROWN.lightened(0.08), WOOD_L)
	flag(ci, P(0.75, 0.8, 0), col, t, 20)


static func _lumbercamp(ci: CanvasItem, col: Color, t: float) -> void:
	_shed(ci, col, t)
	for layer in 3:
		for i in 3 - layer:
			var y := -0.55 + i * 0.32 + layer * 0.16
			var z := 3.0 + layer * 5.5
			var a := P(0.55, y, z)
			ci.draw_line(P(-0.2, y, z), a, WOOD.darkened(0.1), 5.0)
			ci.draw_circle(a, 3.0, Color(0.78, 0.6, 0.38))
			ci.draw_circle(a, 1.3, Color(0.55, 0.38, 0.2))
	ci.draw_line(P(0.1, 0.55, 0), P(0.1, 0.55, 6), WOOD, 4)
	ci.draw_line(P(0.1, 0.55, 6), P(0.1, 0.55, 14) + Vector2(4, 0), WOOD_L, 1.5)
	poly(ci, [P(0.1, 0.55, 14) + Vector2(2, 0), P(0.1, 0.55, 14) + Vector2(8, -2), P(0.1, 0.55, 14) + Vector2(7, 4)], STEEL)


static func _miningcamp(ci: CanvasItem, col: Color, t: float) -> void:
	_shed(ci, col, t)
	var g := P(0.55, -0.35, 0)
	for i in 6:
		var o := Vector2((i % 3 - 1) * 5.0, -(i / 3) * 4.0 - 2)
		poly(ci, [g + o + Vector2(-3, 0), g + o + Vector2(0, -3), g + o + Vector2(3, 0), g + o + Vector2(0, 2)], Color(0.95, 0.78, 0.2))
	var s := P(0.4, 0.45, 0)
	for i in 5:
		var o := Vector2((i % 3 - 1) * 6.0, -(i / 3) * 4.0 - 2)
		poly(ci, [s + o + Vector2(-4, 1), s + o + Vector2(-2, -3), s + o + Vector2(3, -3), s + o + Vector2(4, 1)], Color(0.62, 0.62, 0.64))
	# chariot
	var c := P(-0.2, 0.6, 0)
	poly(ci, [c + Vector2(-8, -10), c + Vector2(8, -10), c + Vector2(6, -4), c + Vector2(-6, -4)], WOOD)
	ci.draw_circle(c + Vector2(-5, -3), 2.5, Color(0.25, 0.17, 0.1))
	ci.draw_circle(c + Vector2(5, -3), 2.5, Color(0.25, 0.17, 0.1))


static func _farm(ci: CanvasItem, col: Color, ratio: float, built: bool) -> void:
	var s := 1.45
	poly(ci, [P(-s, -s, 0), P(s, -s, 0), P(s, s, 0), P(-s, s, 0)], Color(0.47, 0.34, 0.2), false)
	var rows := 8
	for k in rows:
		var y := -s + (k + 0.5) * (2.0 * s / rows)
		ci.draw_line(P(-s + 0.05, y, 0), P(s - 0.05, y, 0), Color(0.36, 0.25, 0.14), 2.0)
	if built:
		var cols := 10
		var crop := Color(0.78, 0.7, 0.25) if ratio > 0.4 else Color(0.55, 0.62, 0.22)
		for k in rows:
			for m in cols:
				var h := fmod(sin(k * 12.9898 + m * 78.233) * 43758.5453, 1.0)
				if absf(h) > ratio:
					continue
				var y := -s + (k + 0.5) * (2.0 * s / rows)
				var x := -s + (m + 0.5) * (2.0 * s / cols)
				var p := P(x, y, 0)
				ci.draw_line(p, p + Vector2(-1, -5), crop, 1.4)
				ci.draw_line(p, p + Vector2(1.5, -4), crop.darkened(0.15), 1.4)
	for c in [Vector2(-s, -s), Vector2(s, -s), Vector2(-s, s), Vector2(s, s)]:
		ci.draw_line(P(c.x, c.y, 0), P(c.x, c.y, 7), WOOD, 2)
	ci.draw_polyline(PackedVector2Array([P(-s, s, 5), P(s, s, 5), P(s, -s, 5)]), WOOD_L, 1.0)


static func _barracks(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 3.0, Color(0.55, 0.49, 0.38))
	box(ci, -1.35, -1.35, 0.25, 1.35, 0, 24, STONE.lightened(0.1), STONE.darkened(0.05))
	bricks(ci, -1.35, -1.35, 0.25, 1.35, 0, 24, STONE.darkened(0.05))
	door_s(ci, -0.55, 1.35, 0.3, 14)
	window_e(ci, 0.25, -0.6, 12)
	window_e(ci, 0.25, 0.6, 12)
	roof_y(ci, -1.35, -1.35, 0.25, 1.35, 24, 18, Color(0.42, 0.3, 0.22), STONE)
	banner_s(ci, -0.55, 1.35, 23, col, 9, 0.18)
	# cour d'entraînement
	for y in [-1.3, -0.5, 0.3, 1.1]:
		ci.draw_line(P(1.4, y, 0), P(1.4, y, 7), WOOD, 2)
	ci.draw_line(P(1.4, -1.3, 6), P(1.4, 1.1, 6), WOOD_L, 1.2)
	# râtelier d'armes
	for i in 4:
		var b := P(0.8, -0.9 + i * 0.18, 0)
		ci.draw_line(b, b + Vector2(1, -14), STEEL.darkened(0.2), 1.2)
	ci.draw_line(P(0.8, -0.95, 8), P(0.8, -0.3, 8), WOOD, 1.8)
	# mannequin
	var m := P(0.9, 0.6, 0)
	ci.draw_line(m, m + Vector2(0, -16), WOOD, 2)
	ci.draw_line(m + Vector2(-5, -12), m + Vector2(5, -12), WOOD, 2)
	ci.draw_circle(m + Vector2(0, -18), 3, Color(0.8, 0.7, 0.45))
	flag(ci, P(1.35, 1.35, 0), col, t, 26)


static func _archery(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 3.0, Color(0.55, 0.5, 0.36))
	box(ci, -1.35, -1.35, 1.35, -0.25, 0, 20, WOOD_L, WOOD_L.darkened(0.08))
	for i in 7:
		var x := -1.35 + i * 0.45
		ci.draw_line(P(x, -0.25, 0), P(x, -0.25, 20), WOOD.darkened(0.1), 1.0)
	door_s(ci, 0.0, -0.25, 0.25, 12)
	roof_x(ci, -1.35, -1.35, 1.35, -0.25, 20, 16, Color(0.38, 0.44, 0.24), WOOD_L)
	for x in [-0.7, 0.6]:
		var b := P(x, 0.9, 0)
		ci.draw_line(b + Vector2(-3, 0), b + Vector2(0, -12), WOOD, 1.5)
		ci.draw_line(b + Vector2(3, 0), b + Vector2(0, -12), WOOD, 1.5)
		ci.draw_circle(b + Vector2(0, -14), 6.5, Color(0.95, 0.92, 0.85))
		ci.draw_circle(b + Vector2(0, -14), 4.5, Color(0.8, 0.15, 0.12))
		ci.draw_circle(b + Vector2(0, -14), 2.5, Color(0.95, 0.92, 0.85))
		ci.draw_circle(b + Vector2(0, -14), 1.0, Color(0.8, 0.15, 0.12))
	flag(ci, P(1.35, 1.3, 0), col, t, 26)


static func _stable(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 3.0, Color(0.56, 0.48, 0.32))
	box(ci, -1.35, -1.35, 1.35, 0.15, 0, 18, WOOD_L, WOOD)
	for x in [-1.0, -0.4, 0.2, 0.8]:
		sq(ci, x - 0.18, x + 0.18, 0.16, 0, 11, Color(0.25, 0.15, 0.08))
		ci.draw_line(P(x - 0.18, 0.16, 5.5), P(x + 0.18, 0.16, 5.5), WOOD_L, 1.0)
	roof_x(ci, -1.35, -1.35, 1.35, 0.15, 18, 16, Color(0.46, 0.33, 0.2), WOOD_L)
	for x in [-1.35, -0.45, 0.45, 1.35]:
		ci.draw_line(P(x, 1.35, 0), P(x, 1.35, 8), WOOD, 2)
	ci.draw_line(P(-1.35, 1.35, 7), P(1.35, 1.35, 7), WOOD_L, 1.5)
	ci.draw_line(P(-1.35, 1.35, 3.5), P(1.35, 1.35, 3.5), WOOD_L, 1.5)
	box(ci, 0.9, 0.5, 1.25, 0.85, 0, 7, Color(0.9, 0.8, 0.4), Color(0.8, 0.68, 0.3))
	box(ci, 0.95, 0.55, 1.2, 0.8, 7, 6, Color(0.9, 0.8, 0.4), Color(0.8, 0.68, 0.3))
	flag(ci, P(-1.3, 1.3, 0), col, t, 26)


static func _blacksmith(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 3.0, Color(0.48, 0.44, 0.38))
	var st := Color(0.5, 0.48, 0.46)
	box(ci, -1.25, -1.25, 0.95, 0.95, 0, 22, st.lightened(0.1), st)
	bricks(ci, -1.25, -1.25, 0.95, 0.95, 0, 22, st)
	sq(ci, -0.4, 0.2, 0.96, 0, 13, Color(0.12, 0.08, 0.05))
	sq(ci, -0.3, 0.1, 0.97, 0, 6, Color(1.0, 0.5, 0.12, 0.85 + sin(t * 8.0) * 0.1))
	roof_x(ci, -1.25, -1.25, 0.95, 0.95, 22, 16, Color(0.32, 0.33, 0.38), st)
	box(ci, -1.0, -1.0, -0.6, -0.6, 22, 30, st.lightened(0.05), st.darkened(0.05))
	for i in 3:
		var ph := fmod(t * 0.6 + i * 0.33, 1.0)
		ci.draw_circle(P(-0.8, -0.8, 54) + Vector2(ph * 10.0, -ph * 26.0), 3.0 + ph * 5.0, Color(0.55, 0.55, 0.55, 0.45 * (1.0 - ph)))
	var a := P(1.25, 0.2, 0)
	box(ci, 1.05, 0.05, 1.35, 0.3, 0, 5, Color(0.3, 0.28, 0.27), Color(0.25, 0.23, 0.22))
	poly(ci, [a + Vector2(-8, -6), a + Vector2(8, -6), a + Vector2(10, -9), a + Vector2(-6, -9)], Color(0.2, 0.2, 0.22))
	flag(ci, P(1.35, 1.35, 0), col, t, 24)


static func _palisade(ci: CanvasItem, col: Color) -> void:
	var pts := []
	for y in [-0.3, 0.0, 0.3]:
		for x in [-0.3, 0.0, 0.3]:
			pts.append(Vector2(x, y))
	pts.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
	for p in pts:
		var b := P(p.x, p.y, 0)
		var h := 20.0 + fmod(absf(p.x * 37.0 + p.y * 91.0), 4.0)
		ci.draw_line(b, b + Vector2(0, -h), WOOD.darkened(0.15), 6.0)
		ci.draw_line(b + Vector2(-1.5, 0), b + Vector2(-1.5, -h), WOOD_L, 2.0)
		poly(ci, [b + Vector2(-3, -h), b + Vector2(3, -h), b + Vector2(0, -h - 5)], WOOD_L.darkened(0.1), false)
	ci.draw_line(P(-0.45, 0.45, 9), P(0.45, -0.45, 9), col.darkened(0.2), 1.5)


static func _tower(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 1.0, Color(0.55, 0.5, 0.42))
	box(ci, -0.4, -0.4, 0.4, 0.4, 0, 52, STONE.lightened(0.1), STONE)
	bricks(ci, -0.4, -0.4, 0.4, 0.4, 0, 52, STONE)
	window_s(ci, 0.0, 0.4, 30, 0.04, 8)
	window_e(ci, 0.4, 0.0, 36, 0.04, 8)
	door_s(ci, 0.0, 0.4, 0.12, 10)
	box(ci, -0.5, -0.5, 0.5, 0.5, 52, 6, STONE.lightened(0.15), STONE.darkened(0.05))
	crenels(ci, -0.5, -0.5, 0.5, 0.5, 58, STONE)
	roof_pyr(ci, -0.42, -0.42, 0.42, 0.42, 58, 22, ROOF_RED)
	flag(ci, P(0, 0, 80), col, t, 16)


static func _siegeworkshop(ci: CanvasItem, col: Color, t: float) -> void:
	pad(ci, 3.0, Color(0.55, 0.47, 0.33))
	box(ci, -1.35, -1.35, 0.85, 0.6, 0, 24, WOOD_L, WOOD_L.darkened(0.05))
	timber(ci, -1.35, -1.35, 0.85, 0.6, 0, 24)
	sq(ci, -0.7, 0.2, 0.61, 0, 18, Color(0.2, 0.12, 0.06))
	roof_y(ci, -1.35, -1.35, 0.85, 0.6, 24, 20, Color(0.4, 0.28, 0.18), WOOD_L)
	var b := P(1.15, 1.0, 0)
	ci.draw_line(b, b + Vector2(0, -40), WOOD, 3)
	ci.draw_line(b + Vector2(0, -38), b + Vector2(-22, -30), WOOD, 2.5)
	ci.draw_line(b + Vector2(-20, -31), b + Vector2(-20, -14), Color(0.3, 0.25, 0.2), 1)
	ellipse_line(ci, P(0.3, 1.2, 7), 7, 7, WOOD.darkened(0.2), 2.0)
	ci.draw_line(P(0.3, 1.2, 7) + Vector2(-7, 0), P(0.3, 1.2, 7) + Vector2(7, 0), WOOD, 1.5)
	ci.draw_line(P(0.3, 1.2, 7) + Vector2(0, -7), P(0.3, 1.2, 7) + Vector2(0, 7), WOOD, 1.5)
	flag(ci, P(-1.35, 1.35, 0), col, t, 28)


static func _castle(ci: CanvasItem, col: Color, t: float) -> void:
	var st := Color(0.62, 0.6, 0.56)
	pad(ci, 4.0, Color(0.5, 0.47, 0.42))
	var w := 0.32
	var h := 30.0
	var e := 1.85
	# murs arrière
	box(ci, -e, -e, e, -e + w, 0, h, st.lightened(0.1), st)
	crenels(ci, -e, -e, e, -e + w, h, st)
	box(ci, -e, -e + w, -e + w, e, 0, h, st.lightened(0.1), st)
	crenels(ci, -e, -e + w, -e + w, e, h, st)
	# tours arrière
	for c in [Vector2(-e, -e), Vector2(e, -e), Vector2(-e, e)]:
		box(ci, c.x - 0.4, c.y - 0.4, c.x + 0.4, c.y + 0.4, 0, 44, st.lightened(0.12), st.lightened(0.03))
		crenels(ci, c.x - 0.4, c.y - 0.4, c.x + 0.4, c.y + 0.4, 44, st)
	# donjon
	box(ci, -0.85, -0.85, 0.85, 0.85, 0, 62, st.lightened(0.12), st.lightened(0.04))
	bricks(ci, -0.85, -0.85, 0.85, 0.85, 0, 62, st.lightened(0.04))
	window_s(ci, -0.35, 0.85, 40, 0.06, 9)
	window_s(ci, 0.35, 0.85, 40, 0.06, 9)
	window_e(ci, 0.85, 0.0, 44, 0.06, 9)
	crenels(ci, -0.85, -0.85, 0.85, 0.85, 62, st)
	roof_pyr(ci, -0.6, -0.6, 0.6, 0.6, 66, 26, ROOF_RED)
	flag(ci, P(0, 0, 92), col, t, 18)
	banner_s(ci, 0.0, 0.85, 58, col, 16, 0.22)
	# murs avant
	box(ci, -e + w, e - w, e, e, 0, h, st.lightened(0.1), st)
	crenels(ci, -e + w, e - w, e, e, h, st)
	box(ci, e - w, -e + w, e, e - w, 0, h, st.lightened(0.1), st)
	crenels(ci, e - w, -e + w, e, e - w, h, st)
	sq(ci, -0.35, 0.35, e + 0.01, 0, 18, Color(0.15, 0.1, 0.07))
	for i in 5:
		var x := -0.3 + i * 0.15
		ci.draw_line(P(x, e + 0.02, 0), P(x, e + 0.02, 18), Color(0.3, 0.3, 0.32), 1.0)
	banner_s(ci, -1.1, e, 27, col, 12, 0.16)
	banner_s(ci, 1.1, e, 27, col, 12, 0.16)
	# tour avant
	box(ci, e - 0.4, e - 0.4, e + 0.4, e + 0.4, 0, 46, st.lightened(0.12), st.lightened(0.03))
	crenels(ci, e - 0.4, e - 0.4, e + 0.4, e + 0.4, 46, st)
	flag(ci, P(e, e, 50), col, t, 14)
	flag(ci, P(-e, e, 48), col, t, 14)
	flag(ci, P(e, -e, 48), col, t, 14)


static func rubble(ci: CanvasItem, size: int, alpha: float) -> void:
	var h := size * 0.5
	poly(ci, [P(-h, -h, 0), P(h, -h, 0), P(h, h, 0), P(-h, h, 0)], Color(0.2, 0.17, 0.14, 0.55 * alpha), false)
	for i in size * 6:
		var x := fmod(sin(i * 12.9898) * 43758.5453, 1.0) * h
		var y := fmod(sin(i * 78.233) * 12345.6789, 1.0) * h
		var p := P(x, y, 0)
		ci.draw_circle(p, 2.0 + fmod(absf(x * 7.0), 3.0), Color(0.45, 0.42, 0.38, alpha))
	for i in size * 3:
		var x := fmod(sin(i * 4.1) * 9871.3, 1.0) * h
		var y := fmod(sin(i * 7.7) * 5531.1, 1.0) * h
		ci.draw_line(P(x, y, 0), P(x, y, 0) + Vector2(8, -3), Color(0.15, 0.1, 0.06, alpha), 2.0)


# ---------------------------------------------------------------- unités

## Unité rendue depuis les planches KayKit : ombre, socle aux couleurs du joueur, image animée.
static func unit_anim(ci: CanvasItem, type: String, col: Color, anim: String, idx: int, back := false, carrying := "") -> void:
	var big := type == "scout" or type == "knight"
	var r := 12.0 if big else 6.5
	ellipse(ci, Vector2.ZERO, r, r * 0.42, Color(0, 0, 0, 0.3))
	ellipse(ci, Vector2.ZERO, r * 0.72, r * 0.3, Color(col.r, col.g, col.b, 0.55))
	if carrying != "" and back:
		_carry(ci, carrying)
	Sprites.draw_unit(ci, type, Sprites.team(col), anim, idx, back)
	if carrying != "" and not back:
		_carry(ci, carrying)


static func unit(ci: CanvasItem, type: String, col: Color, f: int, tool := "", carrying := "") -> void:
	if type != "ram" and type != "mangonel" and Sprites.has_unit(type):
		unit_anim(ci, type, col, "idle", 0, false, carrying)
		return
	match type:
		"villager":
			ellipse(ci, Vector2.ZERO, 7, 3, Color(0, 0, 0, 0.28))
			if carrying != "":
				_carry(ci, carrying)
			_human(ci, f, {"tunic": col.lerp(Color(0.6, 0.48, 0.3), 0.35), "head": "straw", "weapon": tool if tool != "" else "none", "pants": Color(0.4, 0.3, 0.2)})
		"militia":
			ellipse(ci, Vector2.ZERO, 7, 3, Color(0, 0, 0, 0.28))
			_human(ci, f, {"tunic": col, "head": "helm", "weapon": "sword", "shield": true, "armor": true})
		"spearman":
			ellipse(ci, Vector2.ZERO, 7, 3, Color(0, 0, 0, 0.28))
			_human(ci, f, {"tunic": col, "head": "helm", "weapon": "spear", "shield": true})
		"archer":
			ellipse(ci, Vector2.ZERO, 7, 3, Color(0, 0, 0, 0.28))
			ci.draw_line(Vector2(-4, -12), Vector2(-2, -22), Color(0.4, 0.25, 0.12), 3.0)
			_human(ci, f, {"tunic": col, "head": "hood", "weapon": "bow", "pants": Color(0.3, 0.3, 0.2)})
		"guard":
			ellipse(ci, Vector2.ZERO, 8, 3.5, Color(0, 0, 0, 0.3))
			_human(ci, f, {"tunic": col, "head": "greathelm", "weapon": "greatsword", "armor": true, "shield": false, "cape": col.darkened(0.3)})
		"scout":
			ellipse(ci, Vector2(0, 0), 13, 4, Color(0, 0, 0, 0.28))
			_horse(ci, f, Color(0.62, 0.45, 0.28), Color(0, 0, 0, 0))
			_human(ci, f, {"tunic": col, "head": "helm", "weapon": "sword", "rider": true, "off": Vector2(-1, -10)})
		"knight":
			ellipse(ci, Vector2(0, 0), 14, 4.5, Color(0, 0, 0, 0.3))
			_horse(ci, f, Color(0.35, 0.27, 0.22), col)
			_human(ci, f, {"tunic": col, "head": "plume", "plume": col, "weapon": "lance", "rider": true, "armor": true, "shield": true, "off": Vector2(-1, -11)})
		"ram", "mangonel":
			if Sprites.has("u_ram_0"):
				ellipse(ci, Vector2.ZERO, 17, 6, Color(0, 0, 0, 0.3))
				Sprites.draw(ci, "u_%s_%d" % [type, Sprites.team(col)], Vector2(3.0 if f == 3 else 0.0, 0))
			elif type == "ram":
				_ram(ci, col, f)
			else:
				_mangonel(ci, col, f)


static func _carry(ci: CanvasItem, res: String) -> void:
	match res:
		"wood":
			ci.draw_line(Vector2(-7, -14), Vector2(1, -22), Color(0.45, 0.3, 0.15), 3.5)
			ci.draw_line(Vector2(-6, -12), Vector2(2, -20), Color(0.55, 0.38, 0.2), 3.0)
		"gold":
			ci.draw_circle(Vector2(-5, -15), 4.0, Color(0.6, 0.48, 0.3))
			ci.draw_circle(Vector2(-5, -17), 2.0, Color(0.98, 0.8, 0.2))
		"stone":
			ci.draw_circle(Vector2(-5, -15), 4.0, Color(0.55, 0.55, 0.57))
		"food":
			ci.draw_circle(Vector2(-5, -14), 4.0, Color(0.62, 0.45, 0.22))
			ci.draw_circle(Vector2(-6, -17), 1.6, Color(0.85, 0.15, 0.2))
			ci.draw_circle(Vector2(-3.5, -16.5), 1.6, Color(0.85, 0.15, 0.2))


static func _human(ci: CanvasItem, f: int, o: Dictionary) -> void:
	var O: Vector2 = o.get("off", Vector2.ZERO)
	var tunic: Color = o.get("tunic", Color.GRAY)
	var pants: Color = o.get("pants", Color(0.32, 0.25, 0.17))
	var rider: bool = o.get("rider", false)
	var la := 0.0
	var lb := 0.0
	if f == 1:
		la = 2.6
		lb = -2.2
	elif f == 2:
		la = -2.2
		lb = 2.6
	if o.has("cape"):
		poly(ci, [O + Vector2(-3, -20), O + Vector2(-1, -20), O + Vector2(-3 - la * 0.3, -4), O + Vector2(-7 - la * 0.3, -5)], o["cape"])
	# bras arrière
	ci.draw_line(O + Vector2(-2, -18), O + Vector2(-4.5 + lb * 0.4, -11), tunic.darkened(0.35), 2.3)
	if rider:
		ci.draw_line(O + Vector2(1, -9), O + Vector2(3, -3), pants, 2.6)
	else:
		ci.draw_line(O + Vector2(-1.4, -9), O + Vector2(-1.4 + la, -0.8), pants.darkened(0.25), 2.7)
		ci.draw_line(O + Vector2(1.4, -9), O + Vector2(1.4 + lb, -0.8), pants, 2.7)
		ci.draw_line(O + Vector2(-1.4 + la, -0.8), O + Vector2(0.4 + la, -0.6), Color(0.2, 0.13, 0.07), 2.2)
		ci.draw_line(O + Vector2(1.4 + lb, -0.8), O + Vector2(3.2 + lb, -0.6), Color(0.2, 0.13, 0.07), 2.2)
	var body := [O + Vector2(-4.3, -8.5), O + Vector2(4.3, -8.5), O + Vector2(3.4, -19.5), O + Vector2(-3.4, -19.5)]
	if o.get("armor", false):
		poly(ci, body, Color(0.6, 0.62, 0.66))
		poly(ci, [O + Vector2(-2.6, -8.5), O + Vector2(2.6, -8.5), O + Vector2(2.2, -18.5), O + Vector2(-2.2, -18.5)], tunic, false)
		ci.draw_line(O + Vector2(0, -9), O + Vector2(0, -18), tunic.lightened(0.4), 1.0)
	else:
		poly(ci, body, tunic)
		ci.draw_line(O + Vector2(-3.8, -10), O + Vector2(3.8, -10), tunic.darkened(0.25), 1.0)
	ci.draw_line(O + Vector2(-4.0, -12), O + Vector2(4.0, -12), Color(0.28, 0.17, 0.08), 1.6)
	# tête
	var hc := O + Vector2(0.6, -23.2)
	ci.draw_circle(hc, 3.5, SKIN)
	ci.draw_circle(hc + Vector2(2.0, -0.3), 0.6, Color(0.15, 0.1, 0.08))
	match o.get("head", "hair"):
		"straw":
			ellipse(ci, hc + Vector2(-0.3, -2.4), 5.6, 1.6, Color(0.85, 0.72, 0.4))
			poly(ci, [hc + Vector2(-3, -2.5), hc + Vector2(2.6, -2.5), hc + Vector2(1.5, -5.5), hc + Vector2(-2, -5.5)], Color(0.82, 0.68, 0.36))
		"helm":
			poly(ci, [hc + Vector2(-3.8, -0.5), hc + Vector2(3.8, -0.5), hc + Vector2(3, -3.5), hc + Vector2(0, -5.2), hc + Vector2(-3, -3.5)], STEEL)
			ci.draw_line(hc + Vector2(2.4, -0.5), hc + Vector2(2.4, 2.0), STEEL.darkened(0.2), 1.2)
		"plume":
			poly(ci, [hc + Vector2(-3.8, 1.5), hc + Vector2(3.8, 1.5), hc + Vector2(3.6, -3.5), hc + Vector2(0, -5), hc + Vector2(-3.6, -3.5)], STEEL)
			ci.draw_line(hc + Vector2(1, -0.5), hc + Vector2(3.8, -0.5), Color(0.1, 0.1, 0.1), 1.0)
			poly(ci, [hc + Vector2(-1, -5), hc + Vector2(1, -5), hc + Vector2(-5, -9), hc + Vector2(-7, -6)], o.get("plume", Color.RED), false)
		"greathelm":
			poly(ci, [hc + Vector2(-3.9, 2.5), hc + Vector2(3.9, 2.5), hc + Vector2(3.9, -3.2), hc + Vector2(0, -4.8), hc + Vector2(-3.9, -3.2)], STEEL.darkened(0.05))
			ci.draw_line(hc + Vector2(0.5, -0.6), hc + Vector2(3.9, -0.6), Color(0.1, 0.1, 0.1), 1.2)
			ci.draw_line(hc + Vector2(-0.5, -4.6), hc + Vector2(-0.5, 2.5), Color(0.9, 0.75, 0.3), 1.0)
		"hood":
			poly(ci, [hc + Vector2(-4, 3), hc + Vector2(-4.2, -2), hc + Vector2(-1, -5), hc + Vector2(3, -4), hc + Vector2(3.8, -1.5), hc + Vector2(1, -1.8), hc + Vector2(-1, 3)], Color(0.32, 0.38, 0.2))
		_:
			poly(ci, [hc + Vector2(-3.6, 0), hc + Vector2(-3, -3), hc + Vector2(0, -4.2), hc + Vector2(3, -3), hc + Vector2(3.3, -1.5)], Color(0.35, 0.22, 0.12))
	if o.get("shield", false):
		var sc := O + Vector2(-1.0, -13.5)
		ellipse(ci, sc, 3.6, 4.6, o["tunic"].darkened(0.1))
		ellipse_line(ci, sc, 3.6, 4.6, Color(0.85, 0.72, 0.3), 1.2)
		ci.draw_circle(sc, 1.0, Color(0.85, 0.72, 0.3))
	# bras avant + arme
	var attack := f == 3
	var hand := O + (Vector2(7.5, -18.5) if attack else Vector2(5.2, -13.5))
	ci.draw_line(O + Vector2(2.4, -18), hand, tunic.darkened(0.08), 2.3)
	_weapon(ci, o.get("weapon", ""), hand, attack)
	ci.draw_circle(hand, 1.3, SKIN)


static func _weapon(ci: CanvasItem, w: String, hand: Vector2, attack: bool) -> void:
	var handle := Color(0.42, 0.27, 0.13)
	match w:
		"sword":
			var d := Vector2(0.9, 0.45).normalized() if attack else Vector2(0.25, -1).normalized()
			ci.draw_line(hand, hand + d * 11.0, STEEL.lightened(0.2), 1.8)
			ci.draw_line(hand - d.orthogonal() * 2.5, hand + d.orthogonal() * 2.5, Color(0.6, 0.5, 0.2), 1.4)
		"greatsword":
			var d := Vector2(1, 0.25).normalized() if attack else Vector2(0.15, -1).normalized()
			ci.draw_line(hand - d * 3.0, hand + d * 15.0, STEEL.lightened(0.25), 2.2)
			ci.draw_line(hand - d.orthogonal() * 3.5, hand + d.orthogonal() * 3.5, Color(0.8, 0.65, 0.25), 1.6)
		"spear":
			var d := Vector2(1, -0.12).normalized() if attack else Vector2(0.12, -1).normalized()
			ci.draw_line(hand - d * 9.0, hand + d * 15.0, handle, 1.6)
			poly(ci, [hand + d * 15.0 + d.orthogonal() * 1.8, hand + d * 20.0, hand + d * 15.0 - d.orthogonal() * 1.8], STEEL, false)
		"lance":
			var d := Vector2(1, 0.05).normalized() if attack else Vector2(0.7, -0.7).normalized()
			ci.draw_line(hand - d * 6.0, hand + d * 20.0, Color(0.6, 0.45, 0.3), 2.0)
			poly(ci, [hand + d * 20.0 + d.orthogonal() * 1.5, hand + d * 25.0, hand + d * 20.0 - d.orthogonal() * 1.5], STEEL, false)
		"bow":
			var c := hand + Vector2(1.5, 0)
			ci.draw_arc(c, 8.0, -1.25, 1.25, 10, Color(0.45, 0.28, 0.12), 1.6)
			var t := c + Vector2(cos(-1.25), sin(-1.25)) * 8.0
			var b := c + Vector2(cos(1.25), sin(1.25)) * 8.0
			var pull := c + Vector2(-4.5 if attack else 0.5, 0)
			ci.draw_polyline(PackedVector2Array([t, pull, b]), Color(0.9, 0.9, 0.85, 0.8), 0.8)
			if attack:
				ci.draw_line(pull, pull + Vector2(12, 0), Color(0.5, 0.35, 0.2), 1.0)
		"axe":
			var d := Vector2(0.8, 0.6).normalized() if attack else Vector2(0.3, -1).normalized()
			ci.draw_line(hand, hand + d * 10.0, handle, 1.6)
			var h := hand + d * 9.0
			poly(ci, [h, h + d.orthogonal() * 4.0 + d * 1.5, h + d.orthogonal() * 4.0 - d * 2.5], STEEL, false)
		"pick":
			var d := Vector2(0.8, 0.6).normalized() if attack else Vector2(0.3, -1).normalized()
			ci.draw_line(hand, hand + d * 10.0, handle, 1.6)
			var h := hand + d * 9.5
			ci.draw_line(h - d.orthogonal() * 4.5, h + d.orthogonal() * 4.5, STEEL.darkened(0.1), 1.8)
		"hammer":
			var d := Vector2(0.8, 0.6).normalized() if attack else Vector2(0.3, -1).normalized()
			ci.draw_line(hand, hand + d * 8.0, handle, 1.6)
			var h := hand + d * 8.0
			ci.draw_line(h - d.orthogonal() * 2.5, h + d.orthogonal() * 2.5, Color(0.35, 0.35, 0.38), 3.5)
		"hoe":
			var d := Vector2(0.7, 0.7).normalized() if attack else Vector2(0.2, -1).normalized()
			ci.draw_line(hand - d * 3.0, hand + d * 11.0, handle, 1.5)
			ci.draw_line(hand + d * 11.0, hand + d * 11.0 + d.orthogonal() * 3.5, STEEL, 2.0)
		"basket":
			ci.draw_circle(hand + Vector2(1, 3), 3.4, Color(0.62, 0.45, 0.22))
			ci.draw_circle(hand + Vector2(0, 1.5), 1.2, Color(0.85, 0.15, 0.2))
			ci.draw_circle(hand + Vector2(2.2, 1.8), 1.2, Color(0.85, 0.15, 0.2))


static func _horse(ci: CanvasItem, f: int, coat: Color, capar: Color) -> void:
	var la := 0.0
	var lb := 0.0
	if f == 1:
		la = 3.0
		lb = -3.0
	elif f == 2:
		la = -3.0
		lb = 3.0
	var dark := coat.darkened(0.4)
	ci.draw_line(Vector2(-7, -9), Vector2(-7 + lb, 0), dark, 2.4)
	ci.draw_line(Vector2(6, -9), Vector2(6 + la, 0), dark, 2.4)
	ci.draw_line(Vector2(-10, -13), Vector2(-14, -5 + la * 0.3), Color(0.15, 0.1, 0.08), 2.5)
	ellipse(ci, Vector2(0, -12.5), 10.5, 5.2, coat)
	poly(ci, [Vector2(5.5, -16), Vector2(9.5, -13.5), Vector2(14, -22), Vector2(10.5, -24.5)], coat)
	poly(ci, [Vector2(10, -25), Vector2(13.5, -23), Vector2(18, -19.5), Vector2(16.5, -17), Vector2(12, -19)], coat)
	ci.draw_line(Vector2(6, -17), Vector2(10.5, -24.5), Color(0.15, 0.1, 0.08), 2.0)
	ci.draw_circle(Vector2(13.5, -21.5), 0.7, Color.BLACK)
	ci.draw_line(Vector2(-5, -9), Vector2(-5 + la, 0), coat.darkened(0.15), 2.6)
	ci.draw_line(Vector2(8, -9), Vector2(8 + lb, 0), coat.darkened(0.15), 2.6)
	if capar.a > 0.0:
		poly(ci, [Vector2(-10, -15), Vector2(8, -15), Vector2(9, -6.5), Vector2(4, -7.5), Vector2(-2, -6.5), Vector2(-9, -7.5)], capar)
		ci.draw_line(Vector2(-10, -15), Vector2(8, -15), Color(0.9, 0.75, 0.3), 1.2)
		poly(ci, [Vector2(9.5, -14), Vector2(13.5, -21.5), Vector2(11, -24), Vector2(7, -16)], capar.darkened(0.1), false)
	else:
		poly(ci, [Vector2(-4, -17), Vector2(4, -17), Vector2(4, -12), Vector2(-4, -12)], Color(0.45, 0.25, 0.12))


static func _ram(ci: CanvasItem, col: Color, f: int) -> void:
	ellipse(ci, Vector2.ZERO, 17, 6, Color(0, 0, 0, 0.3))
	var push := 4.0 if f == 3 else 0.0
	poly(ci, [Vector2(12 + push, -10), Vector2(22 + push, -9), Vector2(22 + push, -13), Vector2(12 + push, -13)], Color(0.45, 0.3, 0.16))
	poly(ci, [Vector2(21 + push, -8), Vector2(25 + push, -9.5), Vector2(25 + push, -12.5), Vector2(21 + push, -14)], STEEL.darkened(0.2))
	poly(ci, [Vector2(-14, -4), Vector2(14, -4), Vector2(14, -15), Vector2(-14, -15)], WOOD)
	for i in 5:
		var x := -14.0 + i * 7.0
		ci.draw_line(Vector2(x, -4), Vector2(x, -15), WOOD.darkened(0.3), 1.0)
	poly(ci, [Vector2(-17, -14), Vector2(17, -14), Vector2(10, -26), Vector2(-10, -26)], Color(0.55, 0.42, 0.28))
	for i in 3:
		ci.draw_line(Vector2(-15 + i * 2.5, -14 - i * 4), Vector2(15 - i * 2.5, -14 - i * 4), Color(0.4, 0.3, 0.2), 1.0)
	ci.draw_line(Vector2(-10, -26), Vector2(10, -26), col, 2.5)
	var rot := (f % 3) * 0.5
	for x in [-9.0, 9.0]:
		var c := Vector2(x, -3)
		ci.draw_circle(c, 4.2, Color(0.28, 0.18, 0.1))
		ci.draw_line(c + Vector2(cos(rot), sin(rot)) * 4.0, c - Vector2(cos(rot), sin(rot)) * 4.0, Color(0.5, 0.36, 0.2), 1.2)


static func _mangonel(ci: CanvasItem, col: Color, f: int) -> void:
	ellipse(ci, Vector2.ZERO, 16, 5.5, Color(0, 0, 0, 0.3))
	ci.draw_line(Vector2(-14, -6), Vector2(14, -6), WOOD, 4.0)
	ci.draw_line(Vector2(-2, -6), Vector2(-1, -19), WOOD, 3.0)
	ci.draw_line(Vector2(4, -6), Vector2(3, -19), WOOD, 3.0)
	ci.draw_line(Vector2(-3, -19), Vector2(5, -19), WOOD.darkened(0.2), 3.0)
	var arm_end := Vector2(13, -30) if f == 3 else Vector2(-14, -12)
	ci.draw_line(Vector2(1, -17), arm_end, Color(0.55, 0.38, 0.2), 2.5)
	ci.draw_circle(arm_end, 3.2, Color(0.35, 0.25, 0.15))
	if f != 3:
		ci.draw_circle(arm_end + Vector2(0, -1.5), 2.0, Color(0.55, 0.55, 0.55))
	for x in [-10.0, 10.0]:
		ci.draw_circle(Vector2(x, -3.5), 3.8, Color(0.28, 0.18, 0.1))
		ci.draw_circle(Vector2(x, -3.5), 1.2, Color(0.5, 0.36, 0.2))
	poly(ci, [Vector2(-14, -6), Vector2(-14, -16), Vector2(-8, -14), Vector2(-14, -12)], col)


static func corpse(ci: CanvasItem, type: String, col: Color, alpha: float) -> void:
	var c := Color(col.r, col.g, col.b, alpha).darkened(0.2)
	if (type == "ram" or type == "mangonel") and Sprites.has("u_ram_dead_0"):
		Sprites.draw(ci, "u_%s_dead_%d" % [type, Sprites.team(col)], Vector2.ZERO, Color(1, 1, 1, alpha))
		return
	if type != "ram" and type != "mangonel" and Sprites.has_unit(type):
		ellipse(ci, Vector2(1, -1), 9, 3, Color(0.35, 0.05, 0.05, alpha * 0.4))
		Sprites.draw_unit(ci, type, Sprites.team(col), "dead", 0, false, Vector2.ZERO, Color(1, 1, 1, alpha))
		return
	if type == "ram" or type == "mangonel":
		for i in 5:
			ci.draw_line(Vector2(-12 + i * 5, -2 - (i % 2) * 3), Vector2(-6 + i * 5, -5 + (i % 3) * 2), Color(0.4, 0.27, 0.15, alpha), 3.0)
		return
	if type == "knight" or type == "scout":
		ellipse(ci, Vector2(0, -4), 11, 4, Color(0.45, 0.33, 0.24, alpha))
		ci.draw_line(Vector2(8, -4), Vector2(16, -2), Color(0.45, 0.33, 0.24, alpha), 3.0)
	ellipse(ci, Vector2(1, -1), 9, 3, Color(0.35, 0.05, 0.05, alpha * 0.4))
	poly(ci, [Vector2(-8, -1), Vector2(3, -1), Vector2(3, -5), Vector2(-8, -5)], c, false)
	ci.draw_circle(Vector2(6, -3), 3.0, Color(SKIN.r, SKIN.g, SKIN.b, alpha))


# ---------------------------------------------------------------- ressources

static func tree(ci: CanvasItem, v: int, alpha := 1.0) -> void:
	if Sprites.has("tree_0"):
		ellipse(ci, Vector2(6, 1), 17, 6.5, Color(0, 0, 0, 0.22 * alpha))
		Sprites.draw(ci, "tree_%d" % (v % 12), Vector2.ZERO, Color(1, 1, 1, alpha), v % 2 == 1)
		return
	var hue := 0.85 + (v % 7) * 0.05
	ellipse(ci, Vector2(5, 0), 15, 5.5, Color(0, 0, 0, 0.25 * alpha))
	if v % 6 >= 4:
		ci.draw_line(Vector2(0, 0), Vector2(0, -12), Color(0.35, 0.22, 0.12, alpha), 4.0)
		for k in 4:
			var w := 15.0 - k * 3.2
			var y0 := -7.0 - k * 10.0
			var dk := Color(0.13 * hue, 0.3 * hue, 0.16, alpha)
			poly(ci, [Vector2(-w, y0), Vector2(w, y0), Vector2(0, y0 - 19)], dk, false)
			poly(ci, [Vector2(-w, y0), Vector2(-w * 0.15, y0 + 1), Vector2(0, y0 - 19)], Color(0.2 * hue, 0.42 * hue, 0.2, alpha), false)
	else:
		ci.draw_line(Vector2(0, 0), Vector2(-0.5, -17), Color(0.36, 0.23, 0.12, alpha), 5.0)
		ci.draw_line(Vector2(0, -12), Vector2(-5, -18), Color(0.36, 0.23, 0.12, alpha), 2.0)
		var blobs := [Vector3(-8, -22, 9), Vector3(8, -21, 9), Vector3(0, -31, 11), Vector3(-6, -38, 8), Vector3(6, -36, 8)]
		var dark := Color(0.16 * hue, 0.33 * hue, 0.12, alpha)
		var mid := Color(0.24 * hue, 0.45 * hue, 0.16, alpha)
		var light := Color(0.36 * hue, 0.58 * hue, 0.22, alpha)
		for b in blobs:
			ci.draw_circle(Vector2(b.x, b.y), b.z, dark)
		for b in blobs:
			ci.draw_circle(Vector2(b.x - 1.5, b.y - 1.5), b.z * 0.72, mid)
		for b in blobs:
			ci.draw_circle(Vector2(b.x - 3, b.y - 3), b.z * 0.32, light)


static func resource(ci: CanvasItem, type: String, v: int, ratio: float) -> void:
	match type:
		"tree":
			tree(ci, v)
		"gold", "stone":
			if Sprites.has("gold_0"):
				ellipse(ci, Vector2(3, 0), 17, 6.5, Color(0, 0, 0, 0.22))
				Sprites.draw(ci, "%s_%d" % [type, v % 4], Vector2.ZERO, Color.WHITE, v % 2 == 1, 0.75 + 0.25 * clampf(ratio * 1.5, 0.0, 1.0))
				return
			ellipse(ci, Vector2(2, -1), 15, 6, Color(0, 0, 0, 0.25))
			var base := Color(0.47, 0.42, 0.35) if type == "gold" else Color(0.6, 0.6, 0.62)
			poly(ci, [Vector2(-14, 0), Vector2(-15, -7), Vector2(-7, -15), Vector2(3, -14), Vector2(12, -8), Vector2(13, 0)], base)
			poly(ci, [Vector2(-7, -15), Vector2(3, -14), Vector2(0, -7), Vector2(-9, -6)], base.lightened(0.2), false)
			poly(ci, [Vector2(3, -14), Vector2(12, -8), Vector2(13, 0), Vector2(4, -2), Vector2(0, -7)], base.darkened(0.2), false)
			if type == "gold":
				var cnt := int(3 + ratio * 6)
				for i in cnt:
					var p := Vector2(-10 + fmod(i * 7.3 + v * 3.1, 20.0), -2 - fmod(i * 4.7 + v, 11.0))
					poly(ci, [p + Vector2(-2.5, 0), p + Vector2(0, -2.5), p + Vector2(2.5, 0), p + Vector2(0, 2)], Color(0.98, 0.8, 0.18), false)
					ci.draw_circle(p + Vector2(-0.5, -0.8), 0.7, Color(1, 1, 0.8))
			else:
				ci.draw_line(Vector2(-8, -9), Vector2(-3, -4), base.darkened(0.35), 1.0)
				ci.draw_line(Vector2(5, -10), Vector2(8, -3), base.darkened(0.35), 1.0)
				poly(ci, [Vector2(4, 0), Vector2(6, -6), Vector2(14, -5), Vector2(16, 1)], base.lightened(0.1))
		"berries":
			ellipse(ci, Vector2(1, -1), 12, 4.5, Color(0, 0, 0, 0.25))
			if Sprites.has("berries_0"):
				Sprites.draw(ci, "berries_%d" % (v % 2), Vector2.ZERO, Color.WHITE, v % 2 == 1)
			for b in ([] if Sprites.has("berries_0") else [Vector3(-6, -6, 6), Vector3(5, -6, 6), Vector3(0, -11, 7)]):
				ci.draw_circle(Vector2(b.x, b.y), b.z, Color(0.17, 0.38, 0.15))
			for b in ([] if Sprites.has("berries_0") else [Vector3(-7, -7, 4), Vector3(4, -7, 4), Vector3(-1, -12, 4.5)]):
				ci.draw_circle(Vector2(b.x, b.y), b.z, Color(0.25, 0.5, 0.2))
			var cnt := int(2 + ratio * 9)
			for i in cnt:
				var p := Vector2(-8 + fmod(i * 5.3 + v * 2.1, 16.0), -3 - fmod(i * 3.7 + v, 12.0))
				ci.draw_circle(p, 1.5, Color(0.82, 0.1, 0.2))
				ci.draw_circle(p + Vector2(-0.4, -0.4), 0.5, Color(1, 0.6, 0.6))


# ---------------------------------------------------------------- icônes

static func icon(ci: CanvasItem, kind: String, id: String, col: Color, c: Vector2, s: float) -> void:
	match kind:
		"unit":
			var big := id in ["knight", "scout", "ram", "mangonel"]
			var sc := s / (52.0 if big else 34.0)
			ci.draw_set_transform(c + Vector2(-2 if big else 0, s * 0.36), 0.0, Vector2(sc, sc))
			unit(ci, id, col, 0, "", "")
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"building":
			if Sprites.has(id + "_0") or (id == "palisade" and Sprites.has("palisade_post_0")):
				var nm := "palisade_post" if id == "palisade" else id
				Sprites.draw_fit(ci, "%s_%d" % [nm, Sprites.team(col)], c, s * 0.96)
				return
			if id == "farm" and Sprites.has("farm_2"):
				Sprites.draw_fit(ci, "farm_2", c, s * 0.96)
				return
			var size: int = D.BUILDINGS[id]["size"]
			var bh: float = BH.get(id, 40.0)
			var sc := minf(s / (size * 64.0 + 10.0), s / (size * 32.0 + bh + 6.0))
			var cy := c.y - (size * 16.0 - bh) * 0.5 * sc
			ci.draw_set_transform(Vector2(c.x, cy), 0.0, Vector2(sc, sc))
			building(ci, id, col, true, 1.0, 0.0, 1.0, 1.0)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"tech":
			_tech_icon(ci, id, c, s)
		"cmd":
			_cmd_icon(ci, id, c, s)
		"res":
			res_icon(ci, id, c, s)


static func res_icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var k := s / 24.0
	match id:
		"food":
			ellipse(ci, c + Vector2(-1, 1) * k, 8 * k, 6.5 * k, Color(0.75, 0.3, 0.2))
			ellipse(ci, c + Vector2(-2, 0) * k, 5.5 * k, 4.2 * k, Color(0.9, 0.45, 0.35))
			ci.draw_line(c + Vector2(5, -3) * k, c + Vector2(10, -8) * k, Color(0.95, 0.92, 0.85), 2.5 * k)
			ci.draw_circle(c + Vector2(10.5, -8.5) * k, 2.0 * k, Color(0.95, 0.92, 0.85))
		"wood":
			poly(ci, [c + Vector2(-9, -2) * k, c + Vector2(6, -8) * k, c + Vector2(9, -1) * k, c + Vector2(-6, 5) * k], Color(0.55, 0.36, 0.18))
			ellipse(ci, c + Vector2(-7.5, 1.5) * k, 3.2 * k, 3.6 * k, Color(0.85, 0.66, 0.42))
			ellipse_line(ci, c + Vector2(-7.5, 1.5) * k, 1.6 * k, 1.8 * k, Color(0.55, 0.36, 0.18), 1.0)
		"gold":
			for i in 3:
				var o := c + Vector2(0, 5 - i * 4) * k
				ellipse(ci, o, 8 * k, 3 * k, Color(0.85, 0.65, 0.12))
				ellipse(ci, o + Vector2(0, -1) * k, 7 * k, 2.4 * k, Color(1.0, 0.85, 0.3))
		"stone":
			poly(ci, [c + Vector2(-9, 5) * k, c + Vector2(-8, -3) * k, c + Vector2(-2, -8) * k, c + Vector2(7, -6) * k, c + Vector2(10, 3) * k, c + Vector2(4, 7) * k], Color(0.62, 0.62, 0.65))
			poly(ci, [c + Vector2(-8, -3) * k, c + Vector2(-2, -8) * k, c + Vector2(2, -2) * k, c + Vector2(-4, 1) * k], Color(0.78, 0.78, 0.8), false)
		"pop":
			ci.draw_circle(c + Vector2(0, -5) * k, 4.0 * k, Color(0.9, 0.8, 0.65))
			poly(ci, [c + Vector2(-8, 9) * k, c + Vector2(-6, 0) * k, c + Vector2(6, 0) * k, c + Vector2(8, 9) * k], Color(0.75, 0.6, 0.35))
		"age":
			poly(ci, [c + Vector2(-9, 6) * k, c + Vector2(-9, -6) * k, c + Vector2(-4.5, -1) * k, c + Vector2(0, -8) * k, c + Vector2(4.5, -1) * k, c + Vector2(9, -6) * k, c + Vector2(9, 6) * k], Color(0.95, 0.78, 0.25))
			ci.draw_circle(c + Vector2(0, 2) * k, 1.8 * k, Color(0.8, 0.15, 0.2))
		"time":
			ci.draw_circle(c, 9 * k, Color(0.9, 0.85, 0.7))
			ci.draw_arc(c, 9 * k, 0, TAU, 24, Color(0.4, 0.3, 0.15), 1.5 * k)
			ci.draw_line(c, c + Vector2(0, -6) * k, Color(0.2, 0.15, 0.1), 1.6 * k)
			ci.draw_line(c, c + Vector2(4, 2) * k, Color(0.2, 0.15, 0.1), 1.6 * k)


static func _tech_icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var k := s / 48.0
	match id:
		"feudal", "castle":
			var st := Color(0.7, 0.68, 0.62)
			poly(ci, [c + Vector2(-14, 14) * k, c + Vector2(-14, -6) * k, c + Vector2(-10, -6) * k, c + Vector2(-10, -10) * k, c + Vector2(-6, -10) * k, c + Vector2(-6, -6) * k, c + Vector2(-2, -6) * k, c + Vector2(-2, -10) * k, c + Vector2(2, -10) * k, c + Vector2(2, -6) * k, c + Vector2(6, -6) * k, c + Vector2(6, -10) * k, c + Vector2(10, -10) * k, c + Vector2(10, -6) * k, c + Vector2(14, -6) * k, c + Vector2(14, 14) * k], st)
			poly(ci, [c + Vector2(-4, 14) * k, c + Vector2(-4, 5) * k, c + Vector2(0, 1) * k, c + Vector2(4, 5) * k, c + Vector2(4, 14) * k], Color(0.25, 0.17, 0.1))
			if id == "castle":
				res_icon(ci, "age", c + Vector2(0, -17) * k, 20 * k)
			else:
				ci.draw_line(c + Vector2(0, -10) * k, c + Vector2(0, -20) * k, WOOD, 1.5 * k)
				poly(ci, [c + Vector2(0, -20) * k, c + Vector2(9, -17) * k, c + Vector2(0, -14) * k], Color(0.8, 0.2, 0.15))
		"loom":
			ellipse(ci, c + Vector2(0, -10) * k, 11 * k, 3 * k, WOOD)
			ellipse(ci, c + Vector2(0, 10) * k, 11 * k, 3 * k, WOOD)
			poly(ci, [c + Vector2(-8, -9) * k, c + Vector2(8, -9) * k, c + Vector2(8, 9) * k, c + Vector2(-8, 9) * k], Color(0.85, 0.82, 0.75))
			for i in 5:
				ci.draw_line(c + Vector2(-8, -6 + i * 3.5) * k, c + Vector2(8, -5 + i * 3.5) * k, Color(0.6, 0.3, 0.3), 1.0)
		"wheelbarrow":
			poly(ci, [c + Vector2(-12, -6) * k, c + Vector2(8, -6) * k, c + Vector2(4, 4) * k, c + Vector2(-10, 4) * k], WOOD_L)
			ci.draw_circle(c + Vector2(8, 8) * k, 5 * k, Color(0.3, 0.2, 0.1))
			ci.draw_line(c + Vector2(-10, 0) * k, c + Vector2(-18, 8) * k, WOOD, 2 * k)
		"doublebit", "bowsaw":
			ci.draw_line(c + Vector2(-10, 14) * k, c + Vector2(6, -10) * k, WOOD, 3 * k)
			poly(ci, [c + Vector2(2, -14) * k, c + Vector2(14, -8) * k, c + Vector2(8, 2) * k], STEEL)
			if id == "doublebit":
				poly(ci, [c + Vector2(0, -8) * k, c + Vector2(-6, -16) * k, c + Vector2(4, -16) * k], STEEL)
		"horsecollar":
			ci.draw_arc(c, 11 * k, PI * 0.1, PI * 0.9 + PI, 18, Color(0.5, 0.3, 0.15), 5 * k)
			ci.draw_arc(c, 11 * k, PI * 0.1, PI * 0.9 + PI, 18, Color(0.8, 0.65, 0.3), 1.5 * k)
		"goldmining", "stonemining":
			res_icon(ci, "gold" if id == "goldmining" else "stone", c + Vector2(4, 6) * k, 26 * k)
			ci.draw_line(c + Vector2(-12, 10) * k, c + Vector2(0, -8) * k, WOOD, 3 * k)
			ci.draw_arc(c + Vector2(2, -6) * k, 10 * k, PI * 1.05, PI * 1.75, 8, STEEL, 3 * k)
		"forging":
			ci.draw_line(c + Vector2(-10, 12) * k, c + Vector2(10, -12) * k, STEEL.lightened(0.2), 4 * k)
			ci.draw_line(c + Vector2(-12, 4) * k, c + Vector2(-2, 14) * k, Color(0.7, 0.55, 0.2), 3 * k)
			ci.draw_circle(c + Vector2(10, 10) * k, 5 * k, Color(1, 0.5, 0.1, 0.8))
		"scalemail":
			poly(ci, [c + Vector2(-11, -12) * k, c + Vector2(11, -12) * k, c + Vector2(11, 2) * k, c + Vector2(0, 14) * k, c + Vector2(-11, 2) * k], STEEL)
			for i in 3:
				for j in 3:
					ci.draw_arc(c + Vector2(-6 + j * 6, -6 + i * 6) * k, 3 * k, 0, PI, 6, STEEL.darkened(0.3), 1.0)
		"fletching":
			ci.draw_line(c + Vector2(-12, 12) * k, c + Vector2(10, -10) * k, WOOD, 2.5 * k)
			poly(ci, [c + Vector2(10, -10) * k, c + Vector2(4, -10) * k, c + Vector2(14, -14) * k, c + Vector2(10, -4) * k], STEEL)
			poly(ci, [c + Vector2(-12, 12) * k, c + Vector2(-14, 4) * k, c + Vector2(-8, 8) * k], Color(0.9, 0.9, 0.9))
			poly(ci, [c + Vector2(-12, 12) * k, c + Vector2(-4, 14) * k, c + Vector2(-8, 8) * k], Color(0.8, 0.2, 0.15))
		"barding":
			poly(ci, [c + Vector2(-8, 14) * k, c + Vector2(-6, -4) * k, c + Vector2(2, -14) * k, c + Vector2(12, -2) * k, c + Vector2(10, 4) * k, c + Vector2(2, 2) * k, c + Vector2(4, 14) * k], Color(0.45, 0.32, 0.22))
			poly(ci, [c + Vector2(-6, -4) * k, c + Vector2(2, -14) * k, c + Vector2(6, -8) * k, c + Vector2(-2, 2) * k], STEEL)


static func _cmd_icon(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var k := s / 48.0
	match id:
		"eco":
			poly(ci, [c + Vector2(-14, 12) * k, c + Vector2(-14, -2) * k, c + Vector2(-2, -12) * k, c + Vector2(10, -2) * k, c + Vector2(10, 12) * k], PLASTER)
			poly(ci, [c + Vector2(-17, -1) * k, c + Vector2(-2, -15) * k, c + Vector2(13, -1) * k, c + Vector2(10, 1) * k, c + Vector2(-2, -10) * k, c + Vector2(-14, 1) * k], ROOF_RED)
			ci.draw_line(c + Vector2(2, 16) * k, c + Vector2(14, 2) * k, WOOD, 3 * k)
			ci.draw_line(c + Vector2(9, -2) * k, c + Vector2(18, 6) * k, Color(0.35, 0.35, 0.38), 5 * k)
		"mil":
			ci.draw_line(c + Vector2(-12, 12) * k, c + Vector2(12, -12) * k, STEEL.lightened(0.2), 3.5 * k)
			ci.draw_line(c + Vector2(12, 12) * k, c + Vector2(-12, -12) * k, STEEL.lightened(0.2), 3.5 * k)
			ci.draw_line(c + Vector2(-13, 5) * k, c + Vector2(-5, 13) * k, Color(0.7, 0.55, 0.2), 2.5 * k)
			ci.draw_line(c + Vector2(13, 5) * k, c + Vector2(5, 13) * k, Color(0.7, 0.55, 0.2), 2.5 * k)
		"stop":
			var pts := []
			for i in 8:
				pts.append(c + Vector2.from_angle(PI / 8 + i * PI / 4) * 14 * k)
			poly(ci, pts, Color(0.75, 0.15, 0.12))
			ci.draw_line(c + Vector2(-8, 0) * k, c + Vector2(8, 0) * k, Color.WHITE, 3.5 * k)
		"delete":
			ci.draw_line(c + Vector2(-11, -11) * k, c + Vector2(11, 11) * k, Color(0.85, 0.2, 0.15), 5 * k)
			ci.draw_line(c + Vector2(11, -11) * k, c + Vector2(-11, 11) * k, Color(0.85, 0.2, 0.15), 5 * k)
		"back":
			poly(ci, [c + Vector2(-14, 0) * k, c + Vector2(-2, -11) * k, c + Vector2(-2, -4) * k, c + Vector2(13, -4) * k, c + Vector2(13, 4) * k, c + Vector2(-2, 4) * k, c + Vector2(-2, 11) * k], Color(0.9, 0.8, 0.5))
		"amove":
			ci.draw_line(c + Vector2(-12, 12) * k, c + Vector2(10, -10) * k, STEEL.lightened(0.2), 3.5 * k)
			ci.draw_line(c + Vector2(-12, 4) * k, c + Vector2(-4, 12) * k, Color(0.7, 0.55, 0.2), 2.5 * k)
			poly(ci, [c + Vector2(4, 14) * k, c + Vector2(16, 8) * k, c + Vector2(10, 4) * k], Color(0.9, 0.3, 0.2))
		"rally":
			ci.draw_line(c + Vector2(-6, 14) * k, c + Vector2(-6, -14) * k, WOOD, 2.5 * k)
			poly(ci, [c + Vector2(-6, -14) * k, c + Vector2(12, -9) * k, c + Vector2(-6, -3) * k], Color(0.9, 0.75, 0.3))
		"repair":
			ci.draw_line(c + Vector2(-10, 12) * k, c + Vector2(6, -4) * k, WOOD, 3 * k)
			ci.draw_line(c + Vector2(2, -10) * k, c + Vector2(12, 0) * k, Color(0.35, 0.35, 0.38), 6 * k)
		"idle":
			res_icon(ci, "pop", c, s * 0.7)
		"bell":
			poly(ci, [c + Vector2(-12, 8) * k, c + Vector2(-9, 4) * k, c + Vector2(-8, -6) * k, c + Vector2(-4, -11) * k, c + Vector2(4, -11) * k, c + Vector2(8, -6) * k, c + Vector2(9, 4) * k, c + Vector2(12, 8) * k], Color(0.85, 0.65, 0.2))
			poly(ci, [c + Vector2(-6, -6) * k, c + Vector2(-3, -9) * k, c + Vector2(-2, 4) * k, c + Vector2(-6, 4) * k], Color(1.0, 0.88, 0.45), false)
			ci.draw_circle(c + Vector2(0, 11) * k, 3 * k, Color(0.55, 0.4, 0.12))
			ci.draw_line(c + Vector2(0, -11) * k, c + Vector2(0, -15) * k, WOOD, 3 * k)
		"bell_off":
			_cmd_icon(ci, "bell", c, s)
			ci.draw_line(c + Vector2(-14, -14) * k, c + Vector2(14, 14) * k, Color(0.2, 0.75, 0.3), 4 * k)
		"ungarrison":
			poly(ci, [c + Vector2(-14, 14) * k, c + Vector2(-14, -8) * k, c + Vector2(-6, -14) * k, c + Vector2(2, -8) * k, c + Vector2(2, 14) * k], Color(0.62, 0.6, 0.58))
			poly(ci, [c + Vector2(-9, 14) * k, c + Vector2(-9, 2) * k, c + Vector2(-3, 2) * k, c + Vector2(-3, 14) * k], Color(0.25, 0.18, 0.1))
			poly(ci, [c + Vector2(2, 0) * k, c + Vector2(10, -7) * k, c + Vector2(10, -3) * k, c + Vector2(17, -3) * k, c + Vector2(17, 3) * k, c + Vector2(10, 3) * k, c + Vector2(10, 7) * k], Color(0.9, 0.8, 0.5))
		"reseed", "reseed_off":
			poly(ci, [c + Vector2(-16, 4) * k, c + Vector2(0, -6) * k, c + Vector2(16, 4) * k, c + Vector2(0, 14) * k], Color(0.62, 0.48, 0.25))
			for i in 3:
				var o := c + Vector2(-6 + i * 6, 3 - absf(i - 1) * 2.0) * k
				ci.draw_line(o, o + Vector2(0, -12) * k, Color(0.45, 0.75, 0.25), 2 * k)
				ellipse(ci, o + Vector2(0, -12) * k, 2.2 * k, 3.4 * k, Color(0.95, 0.82, 0.35))
			if id == "reseed_off":
				ci.draw_line(c + Vector2(-14, -14) * k, c + Vector2(14, 14) * k, Color(0.85, 0.2, 0.15), 4 * k)
