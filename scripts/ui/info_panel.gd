extends Control
## Panneau central : détails de la sélection, file de production.

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const Art = preload("res://scripts/art.gd")
const GOLD := Color(0.9, 0.75, 0.4)
const TXT := Color(0.95, 0.9, 0.76)
const DIM := Color(0.75, 0.7, 0.58)

var hud
var hits: Array = []
var font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = get_theme_default_font()
	clip_contents = true


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for h in hits:
			if h[0].has_point(ev.position):
				h[1].call(ev.shift_pressed)
				accept_event()
				return


func _txt(pos: Vector2, s: String, sz := 15, col := TXT) -> void:
	draw_string(font, pos + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.6))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


## Texte sur plusieurs lignes, limité à la largeur du panneau.
func _wrap(pos: Vector2, s: String, sz := 15, col := TXT) -> void:
	var w := maxf(60.0, size.x - pos.x - 12.0)
	draw_multiline_string(font, pos + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, w, sz, 2, Color(0, 0, 0, 0.6))
	draw_multiline_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, w, sz, 2, col)


func _bar(r: Rect2, ratio: float, col: Color) -> void:
	draw_rect(r, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * clampf(ratio, 0, 1), r.size.y - 2)), col)


func _portrait(r: Rect2, e) -> void:
	draw_rect(r, Color(0.08, 0.06, 0.04))
	draw_rect(r, GOLD.darkened(0.3), false, 2.0)
	var col: Color = e.color if e.kind != "resource" else Color.WHITE
	if e.kind == "resource":
		draw_set_transform(r.get_center() + Vector2(0, r.size.y * 0.3), 0.0, Vector2(1.6, 1.6))
		Art.resource(self, e.type, e.variant, e.amount / e.max_amount)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		Art.icon(self, e.kind, e.type, col, r.get_center(), r.size.x * 0.85)


func _draw() -> void:
	hits.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.05, 0.035, 0.85))
	draw_rect(Rect2(Vector2.ZERO, size), GOLD.darkened(0.45), false, 1.0)
	if hud == null or hud.game == null:
		return
	var s: Array = hud.selection()
	if s.is_empty():
		_txt(Vector2(18, 34), L.t("Aucune sélection"), 18, GOLD)
		var tips := L.t("@tips").split("\n")
		for i in tips.size():
			_txt(Vector2(18, 64 + i * 22), tips[i], 14, DIM)
		return
	if s.size() == 1:
		_single(s[0])
	else:
		_multi(s)


func _single(e) -> void:
	var g = hud.game
	var pr := Rect2(14, 14, 100, 100)
	_portrait(pr, e)
	_txt(Vector2(128, 32), D.ent_name(e), 20, GOLD)
	var x := 128.0
	var y := 56.0
	if e.kind != "resource":
		var pl = g.players[e.pid]
		_txt(Vector2(x, y), pl.name, 14, pl.color.lightened(0.35))
		y += 22
		_bar(Rect2(14, 120, 100, 12), e.hp / e.max_hp(), Color(0.25, 0.8, 0.3))
		_txt(Vector2(14, 150), "%d / %d" % [ceili(e.hp), int(e.max_hp())], 13, TXT)
	if e.kind == "unit":
		var st: Dictionary = e.st
		var atk := L.t("Attaque : %d") % int(st["atk"])
		if st["range"] > 0:
			atk += "   " + L.t("Portée : %d") % int(st["range"])
		_txt(Vector2(x, y), atk, 14)
		y += 20
		_txt(Vector2(x, y), L.t("Armure : %d / %d") % [int(st["am"]), int(st["ap"])] + ("" if st["ap"] < 100 else " " + L.t("(immunisé aux flèches)")), 14)
		y += 20
		var b: Dictionary = st.get("bonus", {})
		var bon := []
		var names := {"cavalry": "cavalerie", "spear": "piquiers", "infantry": "infanterie", "archer": "archers", "building": "bâtiments"}
		for k in b:
			if b[k] >= 3:
				bon.append("+%d vs %s" % [int(b[k]), L.t(names.get(k, k))])
		if not bon.is_empty():
			_txt(Vector2(x, y), L.t("Bonus : ") + ", ".join(bon), 13, Color(0.8, 0.9, 1.0))
			y += 20
		if e.type == "villager":
			var task := {"idle": "Inactif", "move": "Se déplace", "gather": "Récolte", "return": "Rapporte des ressources", "build": "Construit", "attack": "Combat"}
			var line: String = L.t(task.get(e.state, ""))
			if e.state == "gather" and g.alive(e.target):
				line += " : " + D.res_name(D.RES_OF[e.target.type]).to_lower()
			_txt(Vector2(x, y), line, 14, DIM)
			y += 20
			if e.carry > 0.5:
				_txt(Vector2(x, y), L.t("Transporte : %d %s") % [int(e.carry), D.res_name(e.carry_type)], 14, Color(0.95, 0.85, 0.5))
		elif e.pid == g.viewer:
			_wrap(Vector2(x, y), L.t(D.UNITS[e.type]["desc"]), 13, DIM)
	elif e.kind == "building":
		_building(e, x, y)
	else:
		_txt(Vector2(x, y), L.t("Quantité restante : %d %s") % [int(e.amount), D.res_name(D.RES_OF[e.type])], 15)
		y += 22
		_wrap(Vector2(x, y), L.t("Sélectionnez des villageois puis clic droit pour récolter."), 13, DIM)


func _building(b, x: float, y: float) -> void:
	var g = hud.game
	var own: bool = b.pid == g.viewer
	if not b.built:
		_txt(Vector2(x, y), L.t("En construction : %d%%") % int(b.progress * 100.0), 15)
		_bar(Rect2(x, y + 8, 220, 10), b.progress, Color(0.4, 0.7, 1.0))
		_wrap(Vector2(x, y + 40), L.t("Clic droit avec des villageois pour aider à construire."), 13, DIM)
		return
	var info := []
	if b.st.get("pop", 0) > 0:
		info.append(L.t("Population +%d") % int(b.st["pop"]))
	var drop: Array = b.st.get("drop", [])
	if not drop.is_empty():
		var names := []
		for r in drop:
			names.append(D.res_name(r))
		info.append(L.t("Dépôt : ") + ", ".join(names))
	if b.st.get("atk", 0.0) > 0.0:
		info.append(L.t("Attaque %d, portée %d") % [int(b.st["atk"]), int(b.st["range"])])
	if b.type == "farm":
		info.append(L.t("Nourriture : %d / %d") % [int(b.amount), int(b.max_amount)])
	if b.garrison_cap() > 0:
		info.append(L.t("Garnison : %d / %d") % [b.garrison.size(), b.garrison_cap()])
	if b.type == "mill" and own:
		info.append(L.t("Réensemencement auto : activé") if g.players[b.pid].auto_reseed else L.t("Réensemencement auto : désactivé"))
	_wrap(Vector2(x, y), "   •   ".join(info), 14, DIM)
	y += 24
	if not own:
		return
	if b.queue.is_empty():
		if not b.st.get("trains", []).is_empty():
			_txt(Vector2(x, y + 10), L.t("Clic droit sur la carte : point de ralliement"), 13, DIM)
		return
	var qx := x
	for i in b.queue.size():
		var q: Dictionary = b.queue[i]
		var sz := 52.0 if i == 0 else 40.0
		var r := Rect2(qx, y, sz, sz)
		draw_rect(r, Color(0.12, 0.09, 0.06))
		draw_rect(r, GOLD.darkened(0.2), false, 1.5)
		if q["kind"] == "unit":
			Art.icon(self, "unit", q["type"], b.color, r.get_center(), sz * 0.8)
		else:
			Art.icon(self, "tech", q["type"], b.color, r.get_center(), sz * 0.8)
		hits.append([r, _cancel_click.bind(b, i)])
		qx += sz + 6
	var q0: Dictionary = b.queue[0]
	_bar(Rect2(x, y + 58, 240, 10), q0["prog"], Color(0.95, 0.75, 0.3))
	var label: String = L.t(D.UNITS[q0["type"]]["name"] if q0["kind"] == "unit" else D.TECHS[q0["type"]]["name"])
	_txt(Vector2(x, y + 86), "%s — %d%%" % [label, int(q0["prog"] * 100.0)], 14)
	if q0.get("blocked", false):
		_txt(Vector2(x + 260, y + 68), L.t("Population maximale !"), 14, Color(1, 0.4, 0.35))
	_txt(Vector2(x + 260, y + 86), L.t("(clic sur une icône pour annuler)"), 12, DIM)


func _multi(s: Array) -> void:
	var g = hud.game
	var x := 14.0
	var y := 14.0
	var sz := 44.0
	var per_row := maxi(1, int((size.x - 20) / (sz + 4)))
	for i in mini(s.size(), per_row * 3):
		var e = s[i]
		var r := Rect2(x + (i % per_row) * (sz + 4), y + (i / per_row) * (sz + 12), sz, sz)
		draw_rect(r, Color(0.12, 0.09, 0.06))
		draw_rect(r, GOLD.darkened(0.3), false, 1.0)
		Art.icon(self, e.kind, e.type, e.color, r.get_center(), sz * 0.85)
		_bar(Rect2(r.position.x, r.end.y + 2, sz, 6), e.hp / e.max_hp(), Color(0.25, 0.8, 0.3))
		hits.append([r, _sel_click.bind(e)])
	if s.size() > per_row * 3:
		_txt(Vector2(x, size.y - 10), L.t("+ %d autres") % (s.size() - per_row * 3), 13, DIM)


func _sel_click(shift: bool, ent) -> void:
	if shift:
		var l: Array = hud.selection().duplicate()
		l.erase(ent)
		hud.ctrl.set_selection(l)
	else:
		hud.ctrl.set_selection([ent])


func _cancel_click(_shift: bool, b, idx: int) -> void:
	hud.game.cancel_queue(b, idx)
	hud.main.sfx.play("click")
