extends Node2D
## Contrôles du joueur : caméra, sélection, ordres, placement, raccourcis. Dessine l'interface en monde.

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const Art = preload("res://scripts/art.gd")
const Layers = preload("res://scripts/layers.gd")

var game
var main
var hud
var cam: Camera2D
var ghost

var drag_start = null
var drag_screen := Vector2.ZERO
var dragging := false
var press_double := false
var place_type := ""
var amove_mode := false
var markers: Array = []
var mmb_drag := false
var hover = null
var last_group_key := -1
var last_group_t := 0.0
var idle_idx := 0
## Tracé de palissade en glisser-déposer : case de départ (null si pas de tracé).
var wall_start = null
const WALL_MAX := 40


func _ready() -> void:
	z_index = 50
	ghost = Layers.new()
	ghost.game = game
	ghost.mode = "ghost"
	ghost.modulate = Color(1, 1, 1, 0.65)
	ghost.z_index = 49
	game.add_child(ghost)


func viewer_pl():
	return game.players[game.viewer]


func sel() -> Array:
	var pl = viewer_pl()
	pl.selection = pl.selection.filter(func(e): return game.selectable(e))
	return pl.selection


func own_units() -> Array:
	return sel().filter(func(e): return e.kind == "unit" and e.pid == game.viewer)


func set_selection(list: Array) -> void:
	var pl = viewer_pl()
	for e in pl.selection:
		if game.alive(e):
			e.set_selected(false)
	pl.selection = list.filter(func(e): return game.selectable(e))
	for e in pl.selection:
		e.set_selected(true, game.sel_color_for(e))
	hud.on_selection_changed()


# ------------------------------------------------------------------ caméra

func focus(pt_tile: Vector2) -> void:
	cam.position = D.iso(pt_tile)
	_clamp_cam()


func focus_home() -> void:
	var pl = viewer_pl()
	if pl.cam != null:
		cam.position = pl.cam
	cam.zoom = Vector2(pl.zoom, pl.zoom)
	_clamp_cam()


func _clamp_cam() -> void:
	var w: float = game.n * D.HW
	cam.position.x = clampf(cam.position.x, -w, w)
	cam.position.y = clampf(cam.position.y, 0.0, game.n * D.HH * 2.0)


func view_tiles() -> Array:
	var vp := get_viewport().get_visible_rect().size
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var out := []
	for c in [Vector2(0, 0), Vector2(vp.x, 0), Vector2(vp.x, vp.y), Vector2(0, vp.y)]:
		out.append(D.to_tile(inv * c))
	return out


func _zoom(f: float, at: Vector2) -> void:
	var before := get_global_mouse_position()
	var z := clampf(cam.zoom.x * f, 0.45, 1.8)
	cam.zoom = Vector2(z, z)
	var after := get_viewport().get_canvas_transform().affine_inverse() * at
	cam.position += before - after
	_clamp_cam()


func _process(dt: float) -> void:
	if game == null:
		return
	if main.state == "playing" or main.state == "paused":
		_camera(dt)
	for m in markers:
		m["t"] += dt
	markers = markers.filter(func(m): return m["t"] < 0.8)
	if main.state == "playing":
		hover = game.entity_at(get_global_mouse_position())
		_cursor()
		if place_type != "":
			var o := _ghost_origin(get_global_mouse_position())
			ghost.ghost_type = place_type
			ghost.ghost_origin = o
			ghost.ghost_ok = game.can_place(place_type, o.x, o.y, game.viewer, true)
			ghost.ghost_color = viewer_pl().color
			ghost.ghost_tiles = _wall_preview(wall_start, o) if wall_start != null else []
		else:
			ghost.ghost_type = ""
			ghost.ghost_tiles = []
	queue_redraw()


func _camera(dt: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var mp := get_viewport().get_mouse_position()
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_key_pressed(KEY_DOWN):
		v.y += 1
	if main.edge_scroll and DisplayServer.window_is_focused() and Rect2(Vector2.ZERO, vp).has_point(mp):
		if mp.x < 4:
			v.x -= 1
		elif mp.x > vp.x - 5:
			v.x += 1
		if mp.y < 4:
			v.y -= 1
		elif mp.y > vp.y - 5:
			v.y += 1
	if v != Vector2.ZERO:
		cam.position += v.normalized() * 950.0 * dt / cam.zoom.x
		_clamp_cam()


func _cursor() -> void:
	var shape := Input.CURSOR_ARROW
	if place_type != "" or amove_mode:
		shape = Input.CURSOR_CROSS
	elif hover != null and not own_units().is_empty():
		if hover.pid != game.viewer:
			shape = Input.CURSOR_POINTING_HAND
	Input.set_default_cursor_shape(shape)


# ------------------------------------------------------------------ entrées

func _unhandled_input(ev: InputEvent) -> void:
	if game == null:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_F5 and main.state == "playing":
			main.quick_save()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_F9 and (main.state == "playing" or main.state == "paused"):
			main.quick_load()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_ESCAPE or ev.keycode == KEY_F10:
			if main.state == "paused":
				main.toggle_pause()
				get_viewport().set_input_as_handled()
				return
	if main.state != "playing":
		return
	if ev is InputEventMouseButton:
		var wp: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * ev.position
		match ev.button_index:
			MOUSE_BUTTON_LEFT:
				if ev.pressed:
					if place_type == "palisade":
						wall_start = _ghost_origin(wp)
						return
					if place_type != "":
						_try_place(wp, ev.shift_pressed)
						return
					if amove_mode:
						_group_move(own_units(), D.to_tile(wp), true)
						_marker(D.to_tile(wp), Color(1, 0.4, 0.3))
						amove_mode = false
						return
					drag_start = wp
					drag_screen = ev.position
					dragging = false
					press_double = ev.double_click
				else:
					if wall_start != null:
						if place_type == "palisade":
							_place_wall(wall_start, _ghost_origin(wp), ev.shift_pressed)
						wall_start = null
						return
					if drag_start == null:
						return
					if dragging:
						_box_select(drag_start, wp, ev.shift_pressed)
					else:
						_click_select(wp, ev.shift_pressed, press_double or ev.ctrl_pressed)
					drag_start = null
					dragging = false
			MOUSE_BUTTON_RIGHT:
				if ev.pressed:
					if place_type != "" or amove_mode:
						cancel_modes()
						return
					command_at(D.to_tile(wp), game.entity_at(wp), ev.shift_pressed)
			MOUSE_BUTTON_MIDDLE:
				mmb_drag = ev.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if ev.pressed:
					_zoom(1.1, ev.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					_zoom(1.0 / 1.1, ev.position)
	elif ev is InputEventMouseMotion:
		if drag_start != null and (ev.position - drag_screen).length() > 6.0:
			dragging = true
		if mmb_drag:
			cam.position -= ev.relative / cam.zoom.x
			_clamp_cam()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)


func cancel_modes() -> void:
	place_type = ""
	amove_mode = false
	wall_start = null


func start_place(type: String) -> void:
	place_type = type
	amove_mode = false


func start_amove() -> void:
	if own_units().is_empty():
		return
	amove_mode = true
	place_type = ""


func _key(ev: InputEventKey) -> void:
	var k := ev.keycode
	if k == KEY_ESCAPE:
		if place_type != "" or amove_mode:
			cancel_modes()
		elif hud.mode != "main":
			hud.set_mode("main")
		elif not sel().is_empty():
			set_selection([])
		else:
			main.toggle_pause()
		return
	if k == KEY_F10:
		main.toggle_pause()
		return
	if k >= KEY_0 and k <= KEY_9:
		var d := k - KEY_0
		var pl = viewer_pl()
		if ev.ctrl_pressed:
			pl.groups[d] = own_units().duplicate()
			hud.show_msg(L.t("Groupe %d créé (%d unités)") % [d, pl.groups[d].size()], Color(0.8, 0.9, 1))
		else:
			var g: Array = pl.groups.get(d, [])
			g = g.filter(func(e): return game.selectable(e))
			if g.is_empty():
				return
			set_selection(g)
			var now := Time.get_ticks_msec() / 1000.0
			if last_group_key == d and now - last_group_t < 0.5:
				focus(g[0].p)
			last_group_key = d
			last_group_t = now
		return
	match k:
		KEY_DELETE:
			delete_selected()
		KEY_H:
			for b in game.buildings:
				if not b.dead and b.pid == game.viewer and b.type == "towncenter":
					set_selection([b])
					focus(b.center)
					break
		KEY_PERIOD:
			select_idle_villager()
		KEY_SPACE:
			var pl = viewer_pl()
			if pl.alert_pos != null and game.time - pl.last_alert < 20.0:
				focus(pl.alert_pos)
			elif not sel().is_empty():
				focus(sel()[0].p)
		KEY_ENTER, KEY_KP_ENTER:
			main.request_end_turn()
		KEY_F1:
			hud.toggle_help()
		KEY_EQUAL, KEY_KP_ADD, KEY_PAGEUP:
			_zoom(1.15, get_viewport().get_visible_rect().size * 0.5)
		KEY_MINUS, KEY_KP_SUBTRACT, KEY_PAGEDOWN:
			_zoom(1.0 / 1.15, get_viewport().get_visible_rect().size * 0.5)
		_:
			hud.hotkey(k)


func select_idle_villager() -> void:
	var idle := []
	for u in game.units:
		if not u.dead and u.pid == game.viewer and u.type == "villager" and u.state == "idle":
			idle.append(u)
	if idle.is_empty():
		hud.show_msg(L.t("Aucun villageois inactif"), Color(0.9, 0.85, 0.7))
		return
	idle_idx = (idle_idx + 1) % idle.size()
	set_selection([idle[idle_idx]])
	focus(idle[idle_idx].p)


func delete_selected() -> void:
	for e in sel().duplicate():
		if e.pid == game.viewer:
			game.delete_entity(e)
	set_selection([])


# ------------------------------------------------------------------ sélection

func _click_select(wp: Vector2, add: bool, same_type: bool) -> void:
	var e = game.entity_at(wp)
	if e == null:
		if not add:
			set_selection([])
		return
	if same_type and e.kind == "unit" and e.pid == game.viewer:
		var vr := _screen_world_rect()
		var list := []
		for u in game.units:
			if not u.dead and u.pid == game.viewer and u.type == e.type and vr.has_point(u.position):
				list.append(u)
		set_selection(list)
	elif add and e.kind == "unit" and e.pid == game.viewer:
		var s := own_units()
		if e in s:
			s.erase(e)
		else:
			s.append(e)
		set_selection(s)
	else:
		set_selection([e])
	main.sfx.play("select")


func _screen_world_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * vp
	return Rect2(a, b - a)


func _box_select(a: Vector2, b: Vector2, add: bool) -> void:
	var r := Rect2(a, Vector2.ZERO).expand(b)
	var list := []
	for u in game.units:
		if not u.dead and u.pid == game.viewer and r.has_point(u.position + Vector2(0, -10)):
			list.append(u)
	if add:
		for u in own_units():
			if not u in list:
				list.append(u)
	if list.is_empty() and not add:
		set_selection([])
		return
	set_selection(list)
	if not list.is_empty():
		main.sfx.play("select")


# ------------------------------------------------------------------ ordres

func command_at(tile: Vector2, target, shift := false) -> void:
	var us := own_units()
	if us.is_empty():
		# point de ralliement
		var any := false
		for b in sel():
			if b.kind == "building" and b.pid == game.viewer and not b.st.get("trains", []).is_empty():
				b.rally = target if (target != null and target.kind != "unit" and target != b) else tile
				any = true
		if any:
			_marker(tile, Color(0.95, 0.85, 0.4))
			main.sfx.play("order")
		return
	main.sfx.play("order")
	if target != null and target.pid >= 0 and target.pid != game.viewer:
		for u in us:
			u.order_attack(target)
		_marker(target.p, Color(1, 0.3, 0.25))
		return
	if target != null and target.kind == "resource":
		var others := []
		for u in us:
			if u.type == "villager":
				u.order_gather(target)
			else:
				others.append(u)
		if not others.is_empty():
			_group_move(others, tile, false)
		_marker(target.p, Color(0.9, 0.9, 0.5))
		return
	if target != null and target.kind == "building" and target.pid == game.viewer:
		var others2 := []
		var into := 0
		for u in us:
			# garnison : soldats toujours, villageois seulement les mains vides et bâtiment intact
			var vill_ok: bool = u.type != "villager" or (u.carry < 0.5 and target.built and target.hp >= target.max_hp())
			if target.garrison_cap() > 0 and vill_ok and game.can_garrison(u, target):
				u.order_garrison(target)
				into += 1
				continue
			if u.type != "villager":
				others2.append(u)
				continue
			if not target.built or target.hp < target.max_hp():
				if shift:
					u.queue_build(target)
				else:
					u.order_build(target)
			elif target.type == "farm":
				u.order_gather(target)
			elif u.carry > 0.5 and u.carry_type in target.st.get("drop", []):
				u.order_return(target)
			else:
				u.order_move(game.adjacent_point(target, u.p))
		if not others2.is_empty():
			_group_move(others2, game.adjacent_point(target, others2[0].p), false)
		if into > 0:
			hud.show_msg(L.t("%d unité(s) entrent en garnison") % into, Color(0.8, 0.9, 1))
		_marker(target.p, Color(0.5, 1, 0.5))
		return
	_group_move(us, tile, false)
	_marker(tile, Color(0.5, 1, 0.5))


func _group_move(us: Array, goal: Vector2, amove: bool) -> void:
	var cnt := us.size()
	if cnt == 0:
		return
	var cols := int(ceil(sqrt(cnt)))
	var center := Vector2.ZERO
	for u in us:
		center += u.p
	center /= cnt
	var arr := us.duplicate()
	var dir := (goal - center).normalized()
	arr.sort_custom(func(a, b): return a.p.dot(dir) > b.p.dot(dir))
	var i := 0
	for u in arr:
		var r := i / cols
		var c := i % cols
		var off := Vector2((c - (cols - 1) * 0.5) * 0.8, (r - (cols - 1) * 0.5) * 0.8)
		var g := goal + off
		if not game.passable(int(g.x), int(g.y)):
			g = goal
		u.order_move(g, amove)
		i += 1


func _marker(tile: Vector2, col: Color) -> void:
	markers.append({"p": tile, "t": 0.0, "c": col})


func _ghost_origin(wp: Vector2) -> Vector2i:
	var t := D.to_tile(wp)
	var sz: int = D.BUILDINGS[place_type]["size"]
	return Vector2i(int(floor(t.x - sz * 0.5 + 0.5)), int(floor(t.y - sz * 0.5 + 0.5)))


func _try_place(wp: Vector2, shift: bool) -> void:
	var o := _ghost_origin(wp)
	var err: String = game.build_error(game.viewer, place_type)
	if err != "":
		hud.show_msg(err, Color(1, 0.5, 0.4))
		main.sfx.play("error")
		return
	if not game.can_place(place_type, o.x, o.y, game.viewer, true):
		hud.show_msg(L.t("Emplacement invalide"), Color(1, 0.5, 0.4))
		main.sfx.play("error")
		return
	var b = game.place_foundation(place_type, game.viewer, o.x, o.y)
	for u in own_units():
		if u.type == "villager":
			if shift:
				u.queue_build(b)
			else:
				u.order_build(b)
	main.sfx.play("place")
	if not shift:
		place_type = ""


## Ligne de cases 4-connexe de a à b (les palissades doivent se toucher par un côté).
func wall_line(a: Vector2i, b: Vector2i) -> Array:
	var out := [a]
	var c := a
	var dx := b.x - a.x
	var dy := b.y - a.y
	var sx := signi(dx)
	var sy := signi(dy)
	while c != b and out.size() < WALL_MAX:
		var ex := absf(float(c.x + sx - a.x) * dy - float(c.y - a.y) * dx)
		var ey := absf(float(c.x - a.x) * dy - float(c.y + sy - a.y) * dx)
		if c.x != b.x and (c.y == b.y or ex <= ey):
			c.x += sx
		else:
			c.y += sy
		out.append(c)
	return out


func _wall_preview(a: Vector2i, b: Vector2i) -> Array:
	var pl = viewer_pl()
	var cost: Dictionary = pl.bstats["palisade"]["cost"]
	var budget: Dictionary = pl.res.duplicate()
	var out := []
	for t in wall_line(a, b):
		var ok: bool = game.can_place("palisade", t.x, t.y, game.viewer, true)
		var state := 0
		if ok:
			state = 1
			for k in cost:
				budget[k] -= cost[k]
				if budget[k] < 0.0:
					state = 2
		out.append([t, state])
	return out


func _place_wall(a: Vector2i, b: Vector2i, shift: bool) -> void:
	var err: String = game.build_error(game.viewer, "palisade")
	if err != "":
		hud.show_msg(err, Color(1, 0.5, 0.4))
		main.sfx.play("error")
		return
	var pl = viewer_pl()
	var placed := []
	for t in wall_line(a, b):
		if not game.can_place("palisade", t.x, t.y, game.viewer, true):
			continue
		if not game.can_afford(pl, pl.bstats["palisade"]["cost"]):
			hud.show_msg(L.t("Ressources insuffisantes"), Color(1, 0.5, 0.4))
			break
		placed.append(game.place_foundation("palisade", game.viewer, t.x, t.y))
	if placed.is_empty():
		hud.show_msg(L.t("Emplacement invalide"), Color(1, 0.5, 0.4))
		main.sfx.play("error")
		return
	var vills := own_units().filter(func(u): return u.type == "villager")
	# chaque villageois commence par le segment le plus proche, puis suit la ligne
	for u in vills:
		var start := 0
		var bd := INF
		for i in placed.size():
			var d: float = u.p.distance_to(placed[i].center)
			if d < bd:
				bd = d
				start = i
		var order := []
		for i in placed.size():
			order.append(placed[(start + i) % placed.size()])
		if shift and u.state == "build":
			for f in order:
				u.queue_build(f)
		else:
			u.order_build(order[0])
			for j in range(1, order.size()):
				u.queue_build(order[j])
	main.sfx.play("place")
	if not shift:
		place_type = ""


# ------------------------------------------------------------------ dessin

func _draw() -> void:
	if game == null or main.state == "transition":
		return
	for m in markers:
		var f: float = m["t"] / 0.8
		var c: Color = m["c"]
		c.a = 1.0 - f
		Art.ellipse_line(self, D.iso(m["p"]), 14.0 * (1.0 - f * 0.5), 7.0 * (1.0 - f * 0.5), c, 2.0)
	# ralliement
	for e in sel():
		if e.kind == "building" and e.pid == game.viewer and e.rally != null:
			var rp: Vector2
			if e.rally is Vector2:
				rp = e.rally
			elif game.alive(e.rally):
				rp = e.rally.p
			else:
				continue
			var a := D.iso(e.center)
			var b := D.iso(rp)
			draw_dashed_line(a, b, Color(1, 0.9, 0.5, 0.6), 1.5, 6.0)
			Art.flag(self, b, viewer_pl().color, game.time, 22)
	# barres de vie
	var shown := sel().duplicate()
	if hover != null and game.alive(hover) and not hover in shown:
		shown.append(hover)
	for e in shown:
		if not game.alive(e) or e.kind == "resource" or not e.visible:
			continue
		var w: float
		var top: Vector2
		if e.kind == "unit":
			w = 22.0 if e.radius < 0.3 else 30.0
			top = e.position + Vector2(-w * 0.5, -36.0 if e.radius < 0.3 else -42.0)
		else:
			w = 30.0 + e.size * 14.0
			top = e.position + Vector2(-w * 0.5, -float(Art.BH.get(e.type, 40.0)) - 8.0)
		var ratio := clampf(e.hp / e.max_hp(), 0.0, 1.0)
		draw_rect(Rect2(top - Vector2(1, 1), Vector2(w + 2, 6)), Color(0, 0, 0, 0.75))
		var col := Color(0.2, 0.85, 0.25) if ratio > 0.5 else (Color(0.95, 0.75, 0.15) if ratio > 0.25 else Color(0.95, 0.2, 0.15))
		if e.pid != game.viewer:
			col = Color(0.9, 0.25, 0.2)
		draw_rect(Rect2(top, Vector2(w * ratio, 4)), col)
		if e.kind == "building" and not e.built:
			draw_rect(Rect2(top + Vector2(0, 6), Vector2(w, 3)), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(top + Vector2(0, 6), Vector2(w * e.progress, 3)), Color(0.4, 0.7, 1.0))
	# rectangle de sélection
	if drag_start != null and dragging:
		var r := Rect2(drag_start, Vector2.ZERO).expand(get_global_mouse_position())
		draw_rect(r, Color(1, 1, 1, 0.08), true)
		draw_rect(r, Color(1, 1, 1, 0.85), false, 1.2 / cam.zoom.x)
