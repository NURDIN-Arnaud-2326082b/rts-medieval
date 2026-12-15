extends Node2D
## Bâtiment : production, recherche, défense.

const D = preload("res://scripts/data.gd")
const Art = preload("res://scripts/art.gd")

var game
var id := 0
var kind := "building"
var type := ""
var pid := 0
var st: Dictionary
var hp := 1.0
var tx := 0
var ty := 0
var size := 1
var center := Vector2.ZERO
var built := false
var progress := 0.0
var queue: Array = []
var rally = null
var cd := 0.0
var dead := false
var amount := 0.0
var max_amount := 1.0
var worker = null
var selected := false
var sel_color := Color.WHITE
var color := Color.WHITE
var anim_t := 0.0
var redraw_t := 0.0
var last_key := ""
## Unités abritées (garnison) : elles quittent la carte et ajoutent des flèches.
var garrison: Array = []


func setup(g, t: String, owner_pid: int, x: int, y: int, is_built: bool) -> void:
	game = g
	type = t
	pid = owner_pid
	tx = x
	ty = y
	var pl = g.players[pid]
	st = pl.bstats[type]
	size = st["size"]
	center = Vector2(tx + size * 0.5, ty + size * 0.5)
	position = D.iso(center)
	built = is_built
	progress = 1.0 if built else 0.0
	hp = st["hp"] if built else 1.0
	color = pl.color
	anim_t = randf() * 5.0
	if type == "farm":
		amount = pl.farm_food
		max_amount = amount


func max_hp() -> float:
	return st["hp"]


## Raccord des palissades : 0 = poteau, 1 = voisins sur l'axe x, 2 = sur l'axe y, 3 = les deux.
func wall_code() -> int:
	var c := 0
	if _is_wall(tx - 1, ty) or _is_wall(tx + 1, ty):
		c |= 1
	if _is_wall(tx, ty - 1) or _is_wall(tx, ty + 1):
		c |= 2
	return c


func _is_wall(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= game.n or y >= game.n:
		return false
	var e = game.ents.get(game.foot[y * game.n + x])
	return e != null and e.kind == "building" and e.type == "palisade" and e.pid == pid


func garrison_cap() -> int:
	return int(st.get("garrison", 0)) if built else 0


var p: Vector2:
	get:
		return center


func tick(dt: float) -> void:
	anim_t += dt
	var key := "%d%d%d" % [1 if built else 0, int(progress * 20.0), int(hp / max_hp() * 5.0)]
	if type == "farm":
		key += str(int(amount / max_amount * 12.0))
	elif type == "palisade":
		key += str(wall_code())
	if key != last_key:
		last_key = key
		queue_redraw()
	if not built:
		return
	if type == "mill" or type == "blacksmith" or hp < max_hp() * 0.6 or type == "towncenter" or type == "castle" or type == "tower":
		redraw_t -= dt
		if redraw_t <= 0.0:
			redraw_t = 0.08 if type == "mill" or hp < max_hp() * 0.6 else 0.25
			queue_redraw()
	_production(dt)
	if st.get("atk", 0.0) > 0.0:
		_defend(dt)
	# les unités abritées se soignent
	for u in garrison:
		u.hp = minf(u.max_hp(), u.hp + 1.5 * dt)


func _production(dt: float) -> void:
	if queue.is_empty():
		return
	var q: Dictionary = queue[0]
	var pl = game.players[pid]
	if q["kind"] == "unit":
		if not q["started"]:
			if pl.pop >= pl.pop_cap:
				q["blocked"] = true
				return
			q["started"] = true
			q["blocked"] = false
			pl.pop += 1
		q["prog"] += dt / q["time"]
		if q["prog"] >= 1.0:
			queue.pop_front()
			game.produce_unit(self, q["type"])
	else:
		q["prog"] += dt / q["time"]
		if q["prog"] >= 1.0:
			queue.pop_front()
			game.apply_tech(pl, q["type"])


func _defend(dt: float) -> void:
	cd -= dt
	if cd > 0.0:
		return
	var e = game.find_enemy_for_building(self)
	if e == null:
		cd = 0.3
		return
	cd = st["rof"]
	var extra := 0
	for u in garrison:
		if u.type == "villager" or "infantry" in u.st["cls"] or "archer" in u.st["cls"]:
			extra += 1
	for i in int(st.get("arrows", 1)) + extra:
		game.fire(self, e)


func set_selected(v: bool, col := Color.WHITE) -> void:
	selected = v
	sel_color = col
	queue_redraw()


func _draw() -> void:
	if selected:
		var h := size * 0.5 + 0.1
		var pts := PackedVector2Array([Art.P(-h, -h, 0), Art.P(h, -h, 0), Art.P(h, h, 0), Art.P(-h, h, 0), Art.P(-h, -h, 0)])
		draw_polyline(pts, sel_color, 1.5, true)
	var extra := amount / max_amount if type == "farm" else 1.0
	if type == "palisade":
		extra = float(wall_code())
	Art.building(self, type, color, built, progress, anim_t, hp / max_hp(), extra)
