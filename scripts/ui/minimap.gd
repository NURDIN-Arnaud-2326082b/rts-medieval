extends Control
## Minimap en losange (style RTS isométrique).

const D = preload("res://scripts/data.gd")

var hud
var base_tex: ImageTexture
var dragging := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func build_base() -> void:
	var g = hud.game
	var n: int = g.n
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var i := y * n + x
			var c := Color(0.36, 0.52, 0.2)
			if g.terrain[i] == 1:
				c = Color(0.16, 0.38, 0.58)
			else:
				var e = g.ents.get(g.foot[i])
				if e != null and e.kind == "resource" and e.type == "tree":
					c = Color(0.13, 0.3, 0.12)
			img.set_pixel(x, y, c)
	base_tex = ImageTexture.create_from_image(img)


func _xf() -> Transform2D:
	var n: float = hud.game.n
	var w := size.x - 10.0
	var s := w / (2.0 * n)
	var h := n * s
	var origin := Vector2(size.x * 0.5, (size.y - h) * 0.5)
	return Transform2D(Vector2(s, s * 0.5), Vector2(-s, s * 0.5), origin)


func _process(_d: float) -> void:
	if hud != null and hud.game != null and is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.02))
	if hud == null or hud.game == null or base_tex == null:
		return
	if hud.main.state == "transition":
		return
	var g = hud.game
	var xf := _xf()
	draw_set_transform_matrix(xf)
	draw_texture(base_tex, Vector2.ZERO)
	var pl = g.players[g.viewer]
	var expl: PackedByteArray = pl.explored
	var vis: PackedByteArray = pl.vis
	for r in g.resources:
		if r.dead or r.type == "tree":
			continue
		if expl[r.ty * g.n + r.tx] == 0:
			continue
		var c := Color(0.98, 0.82, 0.2) if r.type == "gold" else (Color(0.75, 0.75, 0.78) if r.type == "stone" else Color(0.85, 0.2, 0.3))
		draw_rect(Rect2(r.tx, r.ty, 1, 1), c)
	for b in g.buildings:
		if b.dead or not b.visible:
			continue
		draw_rect(Rect2(b.tx, b.ty, b.size, b.size), b.color.darkened(0.1) if b.built else b.color.darkened(0.45))
	for u in g.units:
		if u.dead or not u.visible:
			continue
		draw_rect(Rect2(u.p.x - 0.7, u.p.y - 0.7, 1.4, 1.4), u.color.lightened(0.25))
	if not g.reveal:
		draw_texture(g.fog_tex, Vector2.ZERO)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# losange de bordure
	var n: float = g.n
	var dia := PackedVector2Array([xf * Vector2(0, 0), xf * Vector2(n, 0), xf * Vector2(n, n), xf * Vector2(0, n), xf * Vector2(0, 0)])
	draw_polyline(dia, Color(0.72, 0.57, 0.28), 1.5, true)
	# vue caméra
	var vt: Array = hud.ctrl.view_tiles()
	var poly := PackedVector2Array()
	for t in vt:
		poly.append(xf * Vector2(t))
	poly.append(poly[0])
	draw_polyline(poly, Color(1, 1, 1, 0.9), 1.2, true)
	# alerte
	if pl.alert_pos != null and g.time - pl.last_alert < 6.0 and int(g.time * 4.0) % 2 == 0:
		var ap: Vector2 = xf * Vector2(pl.alert_pos)
		draw_arc(ap, 8.0, 0, TAU, 16, Color(1, 0.3, 0.2), 2.0)


func _tile_at(pos: Vector2) -> Vector2:
	return _xf().affine_inverse() * pos


func _gui_input(ev: InputEvent) -> void:
	if hud == null or hud.main.state != "playing":
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			dragging = ev.pressed
			if ev.pressed:
				hud.ctrl.focus(_tile_at(ev.position))
			accept_event()
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			var t := _tile_at(ev.position)
			hud.ctrl.command_at(t, null, false)
			accept_event()
	elif ev is InputEventMouseMotion and dragging:
		hud.ctrl.focus(_tile_at(ev.position))
		accept_event()
