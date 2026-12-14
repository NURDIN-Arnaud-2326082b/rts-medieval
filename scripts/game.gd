extends Node2D
## Monde de jeu : état de la simulation, carte, entités, combat, brouillard de guerre.

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const MapGen = preload("res://scripts/map_gen.gd")
const UnitScript = preload("res://scripts/unit.gd")
const BuildingScript = preload("res://scripts/building.gd")
const ResScript = preload("res://scripts/resource_node.gd")
const Layers = preload("res://scripts/layers.gd")
const AIScript = preload("res://scripts/ai.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const TERRAIN_SHADER = preload("res://shaders/terrain.gdshader")

signal notify(pid: int, text: String, color: Color)
signal game_over(winner: int)


class Player:
	var id := 0
	var name := ""
	var is_ai := false
	var color := Color.WHITE
	var res := {"food": 200.0, "wood": 200.0, "gold": 100.0, "stone": 200.0}
	var age := 0
	var techs := {}
	var researching := {}
	var pop := 0
	var pop_cap := 0
	var defeated := false
	var ustats := {}
	var bstats := {}
	var gather_mult := {"food": 1.0, "wood": 1.0, "gold": 1.0, "stone": 1.0}
	var capacity := 10.0
	var farm_food := 300.0
	var explored := PackedByteArray()
	var vis := PackedByteArray()
	var cam = null
	var zoom := 1.0
	var selection: Array = []
	var groups := {}
	var report := {"lost_u": 0, "lost_b": 0, "attacked": 0}
	var stats := {"trained": 0, "killed": 0, "lost": 0, "gathered": 0.0, "built": 0, "razed": 0}
	var ai = null
	var last_alert := -100.0
	var alert_pos = null
	var bell := false
	var auto_reseed := true


var settings := {}
var players: Array = []
var active: Array = []
var humans: Array = []
var viewer := 0
var n: int = D.N
var terrain := PackedByteArray()
var occ := PackedInt32Array()
var foot := PackedInt32Array()
var astar := AStarGrid2D.new()
var ents := {}
var units: Array = []
var buildings: Array = []
var resources: Array = []
var projectiles: Array = []
var effects: Array = []
var next_id := 1
var time := 0.0
var fog_t := 0.0
var vic_t := 0.0
var reveal := false
var sandbox := false
var over := false
var sfx = null
var _dirty := false
var _los_cache := {}
var _pending_in: Array = []
var _pending_out: Array = []

var terrain_sprite: Sprite2D
var ground: Node2D
var world: Node2D
var decals: Node2D
var fx: Node2D
var fog_sprite: Sprite2D
var fog_img: Image
var fog_tex: ImageTexture
var fog_data := PackedByteArray()


func setup(s: Dictionary, save := {}) -> void:
	settings = s
	reveal = s.get("reveal", false)
	var md := MapGen.generate(str(s.get("map", "valley")), int(s.get("seed", D.MAP_SEED)))
	terrain = md["terrain"]
	occ.resize(n * n)
	foot.resize(n * n)
	astar.region = Rect2i(0, 0, n, n)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in n:
		for x in n:
			if terrain[y * n + x] == 1:
				astar.set_point_solid(Vector2i(x, y), true)

	# Calques
	terrain_sprite = Sprite2D.new()
	terrain_sprite.centered = false
	terrain_sprite.z_index = -20
	terrain_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(terrain_sprite)
	ground = Node2D.new()
	ground.z_index = -10
	add_child(ground)
	decals = Layers.new()
	decals.game = self
	decals.mode = "decals"
	decals.z_index = -9
	add_child(decals)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	fx = Layers.new()
	fx.game = self
	fx.mode = "fx"
	fx.z_index = 5
	add_child(fx)
	fog_sprite = Sprite2D.new()
	fog_sprite.centered = false
	fog_sprite.z_index = 10
	fog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(fog_sprite)
	var xf := Transform2D(Vector2(D.HW, D.HH), Vector2(-D.HW, D.HH), Vector2.ZERO)
	terrain_sprite.transform = xf
	fog_sprite.transform = xf

	# Joueurs
	var rich: bool = s.get("rich", false)
	for slot in 4:
		var cfg: Dictionary = s["players"][slot]
		if cfg["type"] == "closed":
			players.append(null)
			continue
		var pl := Player.new()
		pl.id = slot
		pl.name = cfg["name"]
		pl.is_ai = cfg["type"] == "ai"
		pl.color = D.PCOLORS[slot]
		if rich:
			pl.res = {"food": 1000.0, "wood": 1000.0, "gold": 800.0, "stone": 800.0}
		pl.ustats = D.UNITS.duplicate(true)
		pl.bstats = D.BUILDINGS.duplicate(true)
		for k in pl.bstats:
			var b: Dictionary = pl.bstats[k]
			b["cls"] = ["building"]
			b["dmg"] = "p"
			b["bonus"] = {}
			if not b.has("atk"):
				b["atk"] = 0.0
		var ex := PackedByteArray()
		ex.resize(n * n)
		var vi := PackedByteArray()
		vi.resize(n * n)
		if reveal:
			ex.fill(1)
			vi.fill(1)
		pl.explored = ex
		pl.vis = vi
		players.append(pl)
		active.append(slot)
		if not pl.is_ai:
			humans.append(slot)
	sandbox = active.size() == 1

	if not save.is_empty():
		SaveGame.restore(self, save)
		_finish_setup()
		return

	# Ressources
	var res_map: Dictionary = md["res"]
	for idx in res_map:
		var r = ResScript.new()
		r.setup(self, res_map[idx], idx % n, idx / n)
		_register(r)
		resources.append(r)
		world.add_child(r)
		_set_block(r, true)

	# Bases de départ
	for slot in active:
		var sp: Vector2i = D.STARTS[slot]
		var tc = _make_building("towncenter", slot, sp.x - 2, sp.y - 2, true)
		var toward := (Vector2(n * 0.5, n * 0.5) - Vector2(sp)).normalized()
		for i in 3:
			var pos := free_tile_near(tc.tx, tc.ty, tc.size, tc.center + toward * 3.0 + Vector2(i - 1, 1 - i))
			spawn_unit("villager", slot, pos)
		spawn_unit("scout", slot, free_tile_near(tc.tx, tc.ty, tc.size, tc.center + toward * 5.0))
		players[slot].cam = D.iso(tc.center)
		if players[slot].is_ai:
			players[slot].ai = AIScript.new(self, slot, int(s["players"][slot].get("level", s.get("ai_level", 2))))
	viewer = humans[0] if humans.size() > 0 else active[0]
	_finish_setup()


func _finish_setup() -> void:
	_build_terrain_texture()
	fog_img = Image.create(n, n, false, Image.FORMAT_LA8)
	fog_data.resize(n * n * 2)
	fog_tex = ImageTexture.create_from_image(fog_img)
	fog_sprite.texture = fog_tex
	_recount_pop()
	update_fog()


func _build_terrain_texture() -> void:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var i := y * n + x
			var water := terrain[i] == 1
			var sand := false
			if not water:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var xx := x + dx
						var yy := y + dy
						if xx >= 0 and yy >= 0 and xx < n and yy < n and terrain[yy * n + xx] == 1:
							sand = true
			var forest := 0.0
			var e = ents.get(foot[i])
			if e != null and e.kind == "resource" and e.type == "tree":
				forest = 1.0
			img.set_pixel(x, y, Color(1.0 if water else 0.0, 1.0 if sand else 0.0, forest, 1.0))
	var tex := ImageTexture.create_from_image(img)
	terrain_sprite.texture = tex
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("n_tiles", float(n))
	terrain_sprite.material = mat


# ------------------------------------------------------------------ utilitaires

func alive(e) -> bool:
	return e != null and is_instance_valid(e) and not e.dead


func _register(e) -> void:
	e.id = next_id
	next_id += 1
	ents[e.id] = e


## Enregistre une entité avec un identifiant imposé (chargement d'une sauvegarde).
func register_with_id(e, id: int) -> void:
	e.id = id
	ents[id] = e
	next_id = maxi(next_id, id + 1)


## Unité sélectionnable/commandable : vivante et sur la carte (pas en garnison).
func selectable(e) -> bool:
	return alive(e) and (e.kind != "unit" or e.garrisoned == null)


func passable(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= n or y >= n:
		return false
	var i := y * n + x
	return terrain[i] != 1 and occ[i] == 0


func tile_idx(pt: Vector2) -> int:
	return clampi(int(pt.y), 0, n - 1) * n + clampi(int(pt.x), 0, n - 1)


func _set_block(e, blocks: bool) -> void:
	for yy in range(e.ty, e.ty + e.size):
		for xx in range(e.tx, e.tx + e.size):
			var i: int = yy * n + xx
			foot[i] = e.id
			if blocks:
				occ[i] = e.id
				astar.set_point_solid(Vector2i(xx, yy), true)


func _clear_block(e) -> void:
	for yy in range(e.ty, e.ty + e.size):
		for xx in range(e.tx, e.tx + e.size):
			var i: int = yy * n + xx
			if foot[i] == e.id:
				foot[i] = 0
			if occ[i] == e.id:
				occ[i] = 0
				if terrain[i] != 1:
					astar.set_point_solid(Vector2i(xx, yy), false)


func nearest_free(t: Vector2i) -> Vector2i:
	if passable(t.x, t.y):
		return t
	for r in range(1, 12):
		var best := Vector2i(-1, -1)
		var bd := INF
		for y in range(t.y - r, t.y + r + 1):
			for x in range(t.x - r, t.x + r + 1):
				if absi(x - t.x) != r and absi(y - t.y) != r:
					continue
				if passable(x, y):
					var d := Vector2(x - t.x, y - t.y).length_squared()
					if d < bd:
						bd = d
						best = Vector2i(x, y)
		if best.x >= 0:
			return best
	return t


func free_tile_near(x0: int, y0: int, sz: int, prefer: Vector2) -> Vector2:
	for r in range(1, 14):
		var best := Vector2(-1, -1)
		var bd := INF
		for y in range(y0 - r, y0 + sz + r):
			for x in range(x0 - r, x0 + sz + r):
				if x > x0 - r and x < x0 + sz + r - 1 and y > y0 - r and y < y0 + sz + r - 1:
					continue
				if not passable(x, y):
					continue
				var c := Vector2(x + 0.5, y + 0.5)
				var d := c.distance_squared_to(prefer)
				if d < bd:
					bd = d
					best = c
		if bd < INF:
			return best
	return Vector2(x0 + 0.5, y0 + 0.5)


func adjacent_point(e, from: Vector2) -> Vector2:
	var best := Vector2(-1, -1)
	var bd := INF
	for y in range(e.ty - 1, e.ty + e.size + 1):
		for x in range(e.tx - 1, e.tx + e.size + 1):
			if x >= e.tx and x < e.tx + e.size and y >= e.ty and y < e.ty + e.size:
				continue
			if not passable(x, y):
				continue
			var c := Vector2(x + 0.5, y + 0.5)
			var d := c.distance_squared_to(from)
			if d < bd:
				bd = d
				best = c
	if bd == INF:
		return e.center
	return best


func _has_free_adjacent(e) -> bool:
	for y in range(e.ty - 1, e.ty + e.size + 1):
		for x in range(e.tx - 1, e.tx + e.size + 1):
			if passable(x, y):
				return true
	return false


func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var s := Vector2i(clampi(int(a.x), 0, n - 1), clampi(int(a.y), 0, n - 1))
	var t := Vector2i(clampi(int(b.x), 0, n - 1), clampi(int(b.y), 0, n - 1))
	if not passable(s.x, s.y):
		s = nearest_free(s)
		if s == t:
			out.append(Vector2(s.x + 0.5, s.y + 0.5))
			return out
	if s == t:
		out.append(b)
		return out
	var ids := astar.get_id_path(s, t, true)
	if ids.size() < 2:
		return out
	for k in range(1, ids.size()):
		out.append(Vector2(ids[k].x + 0.5, ids[k].y + 0.5))
	if ids[ids.size() - 1] == t and passable(t.x, t.y):
		out[out.size() - 1] = b
	return _smooth(a, out)


func _smooth(from: Vector2, pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 2:
		return pts
	var out := PackedVector2Array()
	var anchor := from
	var i := 0
	while i < pts.size():
		var k := mini(i + 6, pts.size() - 1)
		while k > i:
			if _los(anchor, pts[k]):
				break
			k -= 1
		out.append(pts[k])
		anchor = pts[k]
		i = k + 1
	return out


func _los(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var steps := int(d * 3.0) + 1
	for s in range(1, steps + 1):
		var q := a.lerp(b, float(s) / steps)
		if not passable(int(q.x + 0.22), int(q.y + 0.22)) or not passable(int(q.x - 0.22), int(q.y - 0.22)):
			return false
		if not passable(int(q.x + 0.22), int(q.y - 0.22)) or not passable(int(q.x - 0.22), int(q.y + 0.22)):
			return false
	return true


func rect_dist(e, pt: Vector2) -> float:
	var dx := maxf(maxf(e.tx - pt.x, 0.0), pt.x - (e.tx + e.size))
	var dy := maxf(maxf(e.ty - pt.y, 0.0), pt.y - (e.ty + e.size))
	return sqrt(dx * dx + dy * dy)


func dist_to(a, e) -> float:
	if e.kind == "unit":
		if a.kind == "building":
			return rect_dist(a, e.p) - e.radius
		return a.p.distance_to(e.p) - e.radius - a.radius
	return rect_dist(e, a.p)


func ai_mult(pid: int) -> float:
	var pl = players[pid]
	return pl.ai.gather if pl.is_ai and pl.ai != null else 1.0


func can_afford(pl, cost: Dictionary) -> bool:
	for k in cost:
		if pl.res[k] < cost[k]:
			return false
	return true


func pay(pl, cost: Dictionary) -> void:
	for k in cost:
		pl.res[k] -= cost[k]


func refund(pl, cost: Dictionary) -> void:
	for k in cost:
		pl.res[k] += cost[k]


func has_built(pid: int, type: String) -> bool:
	for b in buildings:
		if not b.dead and b.pid == pid and b.type == type and b.built:
			return true
	return false


func _sfx(name: String, at = null) -> void:
	if sfx == null:
		return
	if at != null:
		var pl = players[viewer]
		if pl.vis[tile_idx(at)] == 0:
			return
	sfx.play(name)


# ------------------------------------------------------------------ création

func spawn_unit(type: String, pid: int, pos: Vector2):
	var u = UnitScript.new()
	u.setup(self, type, pid, pos)
	_register(u)
	units.append(u)
	world.add_child(u)
	u.visible = pid == viewer or reveal or players[viewer].vis[tile_idx(pos)] == 1
	return u


func _make_building(type: String, pid: int, x: int, y: int, built: bool):
	var b = BuildingScript.new()
	b.setup(self, type, pid, x, y, built)
	_register(b)
	buildings.append(b)
	if type == "farm":
		ground.add_child(b)
	else:
		world.add_child(b)
	_set_block(b, not b.st.get("walk", false))
	return b


func build_error(pid: int, type: String) -> String:
	var pl = players[pid]
	var def: Dictionary = D.BUILDINGS[type]
	if pl.age < def["age"]:
		return D.age_req(def["age"])
	if def.has("req") and not has_built(pid, def["req"]):
		return L.t("Nécessite : %s") % L.t(D.BUILDINGS[def["req"]]["name"])
	if not can_afford(pl, pl.bstats[type]["cost"]):
		return L.t("Ressources insuffisantes")
	return ""


func can_place(type: String, x: int, y: int, pid: int, check_explored := true, margin := 0) -> bool:
	var sz: int = D.BUILDINGS[type]["size"]
	var pl = players[pid]
	for yy in range(y - margin, y + sz + margin):
		for xx in range(x - margin, x + sz + margin):
			var inside := xx >= x and yy >= y and xx < x + sz and yy < y + sz
			if xx < 0 or yy < 0 or xx >= n or yy >= n:
				if inside:
					return false
				continue
			var i := yy * n + xx
			if inside:
				if terrain[i] == 1 or foot[i] != 0:
					return false
				if check_explored and pl.explored[i] == 0:
					return false
			elif foot[i] != 0:
				var e = ents.get(foot[i])
				if e != null and e.kind == "building" and e.type != "palisade":
					return false
	return true


func place_foundation(type: String, pid: int, x: int, y: int):
	var pl = players[pid]
	pay(pl, pl.bstats[type]["cost"])
	var b = _make_building(type, pid, x, y, false)
	if not b.st.get("walk", false):
		for u in units:
			if u.dead:
				continue
			if u.p.x >= x and u.p.y >= y and u.p.x < x + b.size and u.p.y < y + b.size:
				u.p = free_tile_near(x, y, b.size, u.p)
				u.position = D.iso(u.p)
				u.path = PackedVector2Array()
				u.pi_ = 0
	b.visible = pid == viewer or players[viewer].explored[tile_idx(b.center)] == 1
	return b


func queue_unit(b, type: String) -> String:
	var pl = players[b.pid]
	var def: Dictionary = pl.ustats[type]
	if not b.built:
		return L.t("Bâtiment en construction")
	if pl.age < def["age"]:
		return D.age_req(def["age"])
	if b.queue.size() >= 6:
		return L.t("File de production pleine")
	if not can_afford(pl, def["cost"]):
		return L.t("Ressources insuffisantes")
	pay(pl, def["cost"])
	b.queue.append({"kind": "unit", "type": type, "prog": 0.0, "started": false, "blocked": false, "time": def["time"]})
	return ""


func tech_error(b, t: String) -> String:
	var pl = players[b.pid]
	var def: Dictionary = D.TECHS[t]
	if pl.techs.has(t):
		return L.t("Déjà recherchée")
	if pl.researching.has(t):
		return L.t("Recherche en cours")
	if pl.age < def["age"]:
		return D.age_req(def["age"])
	if def.has("req") and not pl.techs.has(def["req"]):
		return L.t("Nécessite : %s") % L.t(D.TECHS[def["req"]]["name"])
	if not can_afford(pl, def["cost"]):
		return L.t("Ressources insuffisantes")
	return ""


func queue_tech(b, t: String) -> String:
	var err := tech_error(b, t)
	if err != "":
		return err
	if not b.built:
		return L.t("Bâtiment en construction")
	if b.queue.size() >= 6:
		return L.t("File de production pleine")
	var pl = players[b.pid]
	pay(pl, D.TECHS[t]["cost"])
	pl.researching[t] = true
	b.queue.append({"kind": "tech", "type": t, "prog": 0.0, "started": true, "blocked": false, "time": D.TECHS[t]["time"]})
	return ""


func cancel_queue(b, idx: int) -> void:
	if idx < 0 or idx >= b.queue.size():
		return
	var q: Dictionary = b.queue[idx]
	var pl = players[b.pid]
	if q["kind"] == "unit":
		refund(pl, pl.ustats[q["type"]]["cost"])
	else:
		refund(pl, D.TECHS[q["type"]]["cost"])
		pl.researching.erase(q["type"])
	b.queue.remove_at(idx)


func delete_entity(e) -> void:
	if not alive(e):
		return
	if e.kind == "building":
		var pl = players[e.pid]
		if not e.built and e.progress < 0.02:
			refund(pl, e.st["cost"])
		while not e.queue.is_empty():
			cancel_queue(e, e.queue.size() - 1)
	kill(e, -1)


func complete_building(b) -> void:
	b.built = true
	b.progress = 1.0
	var pl = players[b.pid]
	pl.stats["built"] += 1
	if b.type == "farm":
		b.amount = pl.farm_food
		b.max_amount = b.amount
	if b.type != "palisade" and b.type != "farm":
		notify.emit(b.pid, L.t("%s terminé(e)") % D.ent_name(b), Color(0.75, 1.0, 0.65))
	if b.pid == viewer:
		_sfx("built")


func produce_unit(b, type: String) -> void:
	var prefer: Vector2 = b.center + Vector2(b.size, b.size)
	var r = b.rally
	if r is Vector2:
		prefer = r
	elif alive(r):
		prefer = r.p
	var pos := free_tile_near(b.tx, b.ty, b.size, prefer)
	var u = spawn_unit(type, b.pid, pos)
	players[b.pid].stats["trained"] += 1
	if r is Vector2:
		u.order_move(r)
	elif alive(r):
		if u.type == "villager" and (r.kind == "resource" or (r.kind == "building" and r.type == "farm")):
			u.order_gather(r)
		elif u.type == "villager" and r.kind == "building" and not r.built:
			u.order_build(r)
		else:
			u.order_move(adjacent_point(r, u.p) if r.kind != "unit" else r.p)
	if b.pid == viewer:
		_sfx("trained")


func apply_tech(pl, t: String) -> void:
	pl.techs[t] = true
	pl.researching.erase(t)
	var us: Dictionary = pl.ustats
	match t:
		"feudal":
			pl.age = 1
		"castle":
			pl.age = 2
		"loom":
			us["villager"]["hp"] += 15.0
			us["villager"]["am"] += 1.0
			us["villager"]["ap"] += 2.0
			for u in units:
				if not u.dead and u.pid == pl.id and u.type == "villager":
					u.hp += 15.0
		"wheelbarrow":
			us["villager"]["speed"] *= 1.1
			pl.capacity += 5.0
		"doublebit", "bowsaw":
			pl.gather_mult["wood"] *= 1.2
		"goldmining":
			pl.gather_mult["gold"] *= 1.15
		"stonemining":
			pl.gather_mult["stone"] *= 1.15
		"horsecollar":
			pl.farm_food += 100.0
		"forging":
			for k in us:
				if "infantry" in us[k]["cls"] or "cavalry" in us[k]["cls"]:
					us[k]["atk"] += 1.0
		"scalemail":
			for k in us:
				if "infantry" in us[k]["cls"]:
					us[k]["am"] += 1.0
					us[k]["ap"] += 1.0
		"barding":
			for k in us:
				if "cavalry" in us[k]["cls"]:
					us[k]["am"] += 1.0
					us[k]["ap"] += 1.0
		"fletching":
			us["archer"]["atk"] += 1.0
			us["archer"]["range"] += 1.0
			us["archer"]["los"] += 1
			for k in ["towncenter", "tower", "castle"]:
				pl.bstats[k]["atk"] += 1.0
				pl.bstats[k]["range"] += 1.0
	if t == "feudal" or t == "castle":
		notify.emit(-1, L.t(["", "%s entre dans l'Âge féodal !", "%s entre dans l'Âge des châteaux !"][pl.age]) % pl.name, pl.color.lightened(0.4))
		if pl.id == viewer:
			_sfx("age")
	else:
		notify.emit(pl.id, L.t("Recherche terminée : %s") % L.t(D.TECHS[t]["name"]), Color(0.75, 0.9, 1.0))
		if pl.id == viewer:
			_sfx("built")


# ------------------------------------------------------------------ requêtes

func nearest_drop(pid: int, rt: String, pos: Vector2):
	var best = null
	var bd := INF
	for b in buildings:
		if b.dead or b.pid != pid or not b.built:
			continue
		var drop: Array = b.st.get("drop", [])
		if not rt in drop:
			continue
		var d := rect_dist(b, pos)
		if d < bd:
			bd = d
			best = b
	return best


func nearest_resource(rtype: String, pos: Vector2, maxd: float, pid: int, asker, exclude = null):
	var best = null
	var bd := maxd
	if rtype == "farm":
		for b in buildings:
			if b.dead or b.pid != pid or b.type != "farm" or not b.built or b == exclude:
				continue
			var w = b.worker
			if alive(w) and w != asker and w.target == b and (w.state == "gather" or w.state == "return"):
				continue
			var d: float = b.center.distance_to(pos)
			if d < bd:
				bd = d
				best = b
		return best
	for r in resources:
		if r.dead or r.type != rtype or r == exclude:
			continue
		var d: float = r.center.distance_to(pos)
		if d < bd and r.blocked_until <= time and _has_free_adjacent(r):
			bd = d
			best = r
	return best


func find_enemy(u, r: float):
	var only_b: bool = u.st.get("only_buildings", false)
	var best = null
	var bd := r
	if not only_b:
		for e in units:
			if e.dead or e.pid == u.pid:
				continue
			var d: float = u.p.distance_squared_to(e.p)
			if d < bd * bd:
				bd = sqrt(d)
				best = e
		if best != null:
			return best
	bd = r if only_b else minf(r, 3.5)
	for b in buildings:
		if b.dead or b.pid == u.pid:
			continue
		var d := rect_dist(b, u.p)
		if d < bd:
			bd = d
			best = b
	return best


func find_enemy_for_building(b):
	var rng: float = b.st["range"]
	var best = null
	var bd := rng
	for e in units:
		if e.dead or e.pid == b.pid:
			continue
		var d := rect_dist(b, e.p)
		if d <= bd:
			bd = d
			best = e
	return best


# ------------------------------------------------------------------ combat

func fire(src, t) -> void:
	var sst: Dictionary = src.st
	var proj: String = "arrow" if src.kind == "building" else sst.get("proj", "")
	var info := {"st": sst, "pid": src.pid, "src": src}
	if proj == "":
		damage(info, t, 1.0)
		if randf() < 0.6:
			_sfx("hit", src.p)
		return
	var from: Vector2 = src.p
	var to: Vector2 = t.p
	if src.kind == "building":
		from += Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
	var spd := 11.0 if proj == "arrow" else 6.5
	var h0: float = 14.0 if src.kind == "unit" else 30.0 + src.size * 9.0
	projectiles.append({"kind": proj, "from": from, "pos": from, "target": t, "pt": to, "t": 0.0,
		"dur": maxf(0.12, from.distance_to(to) / spd), "info": info, "h0": h0, "done": false})
	_sfx("arrow" if proj == "arrow" else "throw", from)


func _update_projectiles(dt: float) -> void:
	for pr in projectiles:
		pr["t"] += dt
		var f: float = pr["t"] / pr["dur"]
		if pr["kind"] == "arrow" and alive(pr["target"]):
			pr["pt"] = pr["target"].p
		var from: Vector2 = pr["from"]
		pr["pos"] = from.lerp(pr["pt"], minf(f, 1.0))
		if f >= 1.0:
			pr["done"] = true
			if pr["kind"] == "arrow":
				if alive(pr["target"]):
					damage(pr["info"], pr["target"], 1.0)
			else:
				_splash(pr["info"], pr["pt"])
	if not projectiles.is_empty():
		projectiles = projectiles.filter(func(x): return not x["done"])


func _splash(info: Dictionary, pt: Vector2) -> void:
	var r: float = info["st"].get("splash", 0.8)
	var apid: int = info["pid"]
	effects.append({"type": "dust", "p": pt, "t": 0.0})
	_sfx("hit", pt)
	for u in units:
		if u.dead or u.pid == apid:
			continue
		if u.p.distance_to(pt) - u.radius <= r:
			damage(info, u, 1.0)
	for b in buildings:
		if b.dead or b.pid == apid:
			continue
		if rect_dist(b, pt) <= r * 0.5:
			damage(info, b, 1.0)


func damage(info: Dictionary, t, mult: float) -> void:
	if not alive(t) or t.kind == "resource":
		return
	var ast: Dictionary = info["st"]
	var tst: Dictionary = t.st
	var armor: float = tst["ap"] if ast.get("dmg", "m") == "p" else tst["am"]
	var dmg: float = ast["atk"] - armor
	var bonus: Dictionary = ast.get("bonus", {})
	var cls: Array = tst.get("cls", [])
	for k in bonus:
		if k in cls:
			dmg += bonus[k]
	dmg = maxf(1.0, dmg) * mult
	t.hp -= dmg
	_on_attacked(t, info)
	if t.hp <= 0.0:
		kill(t, info["pid"])


func _on_attacked(t, info: Dictionary) -> void:
	var apid: int = info["pid"]
	if t.pid < 0 or t.pid == apid:
		return
	var pl = players[t.pid]
	if pl == null:
		return
	if time - pl.last_alert > 14.0:
		pl.last_alert = time
		pl.alert_pos = t.p
		pl.report["attacked"] += 1
		notify.emit(t.pid, L.t("Vous êtes attaqué !"), Color(1, 0.45, 0.35))
		if t.pid == viewer:
			_sfx("alert")
	var src = info.get("src")
	if t.kind == "unit" and alive(src) and src.kind == "unit":
		if t.type != "villager" and not t.st.get("only_buildings", false):
			if t.state == "idle" or (t.state == "move" and t.attack_move):
				t.target = src
				t.state = "attack"
				t.auto_target = true


func kill(t, killer: int) -> void:
	if t.dead:
		return
	t.dead = true
	_dirty = true
	match t.kind:
		"unit":
			effects.append({"type": "corpse", "p": t.p, "color": t.color, "ut": t.type, "t": 0.0, "dir": t.dir})
			var pl = players[t.pid]
			pl.stats["lost"] += 1
			pl.report["lost_u"] += 1
			if killer >= 0 and killer != t.pid and players[killer] != null:
				players[killer].stats["killed"] += 1
			_sfx("death", t.p)
		"building":
			_clear_block(t)
			if t.type != "farm":
				effects.append({"type": "rubble", "p": t.center, "size": t.size, "t": 0.0})
			var pl = players[t.pid]
			for q in t.queue:
				if q["kind"] == "tech":
					pl.researching.erase(q["type"])
			if killer >= 0 and killer != t.pid:
				pl.report["lost_b"] += 1
				if players[killer] != null:
					players[killer].stats["razed"] += 1
				if t.type != "palisade":
					notify.emit(t.pid, L.t("%s détruit(e) !") % D.ent_name(t), Color(1, 0.45, 0.35))
				_sfx("collapse", t.center)
			if not t.garrison.is_empty():
				eject(t)
		"resource":
			_clear_block(t)
	ents.erase(t.id)
	t.visible = false
	t.queue_free()


## Ressource ou ferme épuisée. Une ferme est automatiquement réensemencée (60 bois)
## si le joueur en a les moyens : le fermier reconstruit puis reprend le travail.
func deplete(r, by = null) -> void:
	if r.kind == "building" and r.type == "farm":
		var pl = players[r.pid]
		var tx: int = r.tx
		var ty: int = r.ty
		var pid: int = r.pid
		kill(r, -1)
		if pl.auto_reseed and can_afford(pl, pl.bstats["farm"]["cost"]):
			var nf = place_foundation("farm", pid, tx, ty)
			if by != null and alive(by) and by.type == "villager":
				by.order_build(nf)
		elif pl.auto_reseed:
			notify.emit(pid, L.t("Une ferme est épuisée : pas assez de bois pour la réensemencer"), Color(0.95, 0.85, 0.6))
		else:
			notify.emit(pid, L.t("Une ferme est épuisée"), Color(0.95, 0.85, 0.6))
		return
	kill(r, -1)


# ------------------------------------------------------------------ garnison

func garrison_load(b, exclude = null) -> int:
	var used: int = b.garrison.size()
	for pr in _pending_in:
		if pr[1] == b and pr[0] != exclude:
			used += 1
	for u in units:
		if u != exclude and not u.dead and u.state == "garrison" and u.target == b:
			used += 1
	return used


func can_garrison(u, b) -> bool:
	if not alive(b) or b.kind != "building" or b.pid != u.pid or not b.built:
		return false
	if b.garrison_cap() <= 0:
		return false
	var cls: Array = u.st["cls"]
	if "siege" in cls:
		return false
	if "cavalry" in cls and b.type != "castle":
		return false
	return garrison_load(b, u) < b.garrison_cap()


func garrison_enter(u, b) -> void:
	if u.garrisoned != null or u.state == "garrisoned":
		return
	if not can_garrison(u, b):
		u.state = "idle"
		u.target = null
		return
	u.state = "garrisoned"
	_pending_in.append([u, b])


## Applique les entrées/sorties de garnison hors des boucles de simulation.
func flush_garrison() -> void:
	for pr in _pending_in:
		var u = pr[0]
		var b = pr[1]
		if u.dead:
			continue
		if not alive(b):
			u.state = "idle"
			u.target = null
			continue
		units.erase(u)
		if u.get_parent() == world:
			world.remove_child(u)
		b.garrison.append(u)
		u.garrisoned = b
		u.target = null
		u.path = PackedVector2Array()
		u.pi_ = 0
		u.p = b.center
		for pid in active:
			players[pid].selection.erase(u)
		u.set_selected(false)
	_pending_in.clear()
	for u in _pending_out:
		if not u in units:
			units.append(u)
		if u.get_parent() == null:
			world.add_child(u)
	_pending_out.clear()


## Fait sortir la garnison. only_villagers : seulement les villageois ;
## resume_tasks : ils reprennent la tâche qu'ils avaient avant la cloche.
func eject(b, only_villagers := false, resume_tasks := false) -> int:
	var keep := []
	var out := 0
	for u in b.garrison:
		if only_villagers and u.type != "villager":
			keep.append(u)
			continue
		var prefer: Vector2 = b.center + Vector2(b.size, b.size)
		if b.rally is Vector2:
			prefer = b.rally
		u.p = free_tile_near(b.tx, b.ty, b.size, prefer + Vector2(randf() - 0.5, randf() - 0.5))
		u.position = D.iso(u.p)
		u.garrisoned = null
		u.state = "idle"
		u.target = null
		_pending_out.append(u)
		out += 1
		var r = u.resume
		u.resume = null
		if resume_tasks and r != null and alive(r):
			if r.kind == "resource" or (r.kind == "building" and r.type == "farm" and r.built):
				u.order_gather(r)
			elif r.kind == "building" and not r.built:
				u.order_build(r)
		elif b.rally is Vector2 and not resume_tasks:
			u.order_move(b.rally)
	b.garrison = keep
	return out


## Cloche de l'hôtel de ville : les villageois proches se mettent à l'abri.
func ring_bell(pid: int) -> int:
	var pl = players[pid]
	pl.bell = true
	var count := 0
	for u in units:
		if u.dead or u.pid != pid or u.type != "villager" or u.state == "garrisoned" or u.state == "garrison":
			continue
		var best = null
		var bd := 30.0
		for b in buildings:
			if b.dead or b.pid != pid or b.garrison_cap() <= 0:
				continue
			var d := rect_dist(b, u.p)
			if d < bd and can_garrison(u, b):
				bd = d
				best = b
		if best == null:
			continue
		var task = u.target if (u.state == "gather" or u.state == "build" or u.state == "return") else null
		if u.state == "return" and alive(u.target) == false:
			task = null
		u.resume = task if alive(task) else null
		u.order_garrison(best)
		count += 1
	return count


func end_bell(pid: int) -> int:
	players[pid].bell = false
	var count := 0
	for b in buildings:
		if not b.dead and b.pid == pid and not b.garrison.is_empty():
			count += eject(b, true, true)
	for u in units:
		if not u.dead and u.pid == pid and u.state == "garrison" and u.type == "villager":
			var r = u.resume
			u.resume = null
			u.stop_all()
			if alive(r):
				if r.kind == "building" and not r.built:
					u.order_build(r)
				else:
					u.order_gather(r)
	return count


# ------------------------------------------------------------------ boucle

func step(dt: float) -> void:
	if over and not sandbox:
		pass
	time += dt
	flush_garrison()
	_recount_pop()
	for u in units:
		if not u.dead:
			u.tick(dt)
	_separate(dt)
	for b in buildings:
		if not b.dead:
			b.tick(dt)
	_update_projectiles(dt)
	for pid in active:
		var pl = players[pid]
		if pl.ai != null and not pl.defeated:
			pl.ai.update(dt)
	if not effects.is_empty():
		for e in effects:
			e["t"] += dt
		effects = effects.filter(func(e): return e["t"] < (2.0 if e["type"] == "dust" else (25.0 if e["type"] == "corpse" else 40.0)))
	flush_garrison()
	if _dirty:
		_dirty = false
		units = units.filter(func(e): return not e.dead)
		buildings = buildings.filter(func(e): return not e.dead)
		resources = resources.filter(func(e): return not e.dead)
		for pid in active:
			var pl = players[pid]
			pl.selection = pl.selection.filter(func(e): return alive(e))
	fog_t -= dt
	if fog_t <= 0.0:
		fog_t = 0.2
		update_fog()
	vic_t -= dt
	if vic_t <= 0.0:
		vic_t = 1.0
		_check_victory()


func _recount_pop() -> void:
	for pid in active:
		players[pid].pop = 0
		players[pid].pop_cap = 0
	for u in units:
		if not u.dead:
			players[u.pid].pop += 1
	for b in buildings:
		if b.dead:
			continue
		var pl = players[b.pid]
		if b.built:
			pl.pop_cap += int(b.st.get("pop", 0))
		pl.pop += b.garrison.size()
		if not b.queue.is_empty() and b.queue[0]["kind"] == "unit" and b.queue[0]["started"]:
			pl.pop += 1
	for pid in active:
		players[pid].pop_cap = mini(players[pid].pop_cap, 200)


func _separate(dt: float) -> void:
	var grid := {}
	for u in units:
		if u.dead:
			continue
		var k := int(u.p.x) * 1000 + int(u.p.y)
		if grid.has(k):
			grid[k].append(u)
		else:
			grid[k] = [u]
	var f := minf(1.0, dt * 10.0)
	for u in units:
		if u.dead:
			continue
		var cx := int(u.p.x)
		var cy := int(u.p.y)
		var push := Vector2.ZERO
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var k := (cx + dx) * 1000 + cy + dy
				if not grid.has(k):
					continue
				for o in grid[k]:
					if o == u:
						continue
					var d: Vector2 = u.p - o.p
					var l := d.length()
					var m: float = (u.radius + o.radius) * 0.9
					if l < m:
						if l < 0.001:
							d = Vector2(randf() - 0.5, randf() - 0.5)
							l = d.length() + 0.001
						push += d / l * (m - l)
		if push != Vector2.ZERO:
			var w := 0.25 if u.working else 0.5
			var np: Vector2 = u.p + push * w * f
			if passable(int(np.x), int(np.y)):
				u.p = np


func _check_victory() -> void:
	var alive_pl := []
	for pid in active:
		var pl = players[pid]
		if pl.defeated:
			continue
		var has := false
		for u in units:
			if not u.dead and u.pid == pid:
				has = true
				break
		if not has:
			for b in buildings:
				if not b.dead and b.pid == pid and b.type != "palisade" and b.type != "farm":
					has = true
					break
		if not has:
			pl.defeated = true
			notify.emit(-1, L.t("%s a été vaincu !") % pl.name, Color(1, 0.55, 0.3))
			if sfx:
				sfx.play("collapse")
		else:
			alive_pl.append(pid)
	if over:
		return
	var humans_alive := 0
	for pid in humans:
		if not players[pid].defeated:
			humans_alive += 1
	if sandbox:
		if alive_pl.is_empty():
			over = true
			game_over.emit(-1)
		return
	if alive_pl.size() <= 1:
		over = true
		game_over.emit(alive_pl[0] if alive_pl.size() == 1 else -1)
	elif humans_alive == 0 and humans.size() > 0:
		over = true
		game_over.emit(-1)


# ------------------------------------------------------------------ brouillard

func _offsets(r: int) -> PackedInt32Array:
	if _los_cache.has(r):
		return _los_cache[r]
	var a := PackedInt32Array()
	var rr := (r + 0.5) * (r + 0.5)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= rr:
				a.append(dx)
				a.append(dy)
	_los_cache[r] = a
	return a


func _stamp(vis: PackedByteArray, expl: PackedByteArray, c: Vector2, r: int) -> void:
	var cx := int(c.x)
	var cy := int(c.y)
	var offs := _offsets(r)
	var i := 0
	var sz := offs.size()
	while i < sz:
		var x := cx + offs[i]
		var y := cy + offs[i + 1]
		i += 2
		if x < 0 or y < 0 or x >= n or y >= n:
			continue
		var k := y * n + x
		vis[k] = 1
		expl[k] = 1


func update_fog() -> void:
	if not reveal:
		var vmap := {}
		var emap := {}
		for pid in humans:
			var vz := PackedByteArray()
			vz.resize(n * n)
			vmap[pid] = vz
			emap[pid] = players[pid].explored
		for u in units:
			if not u.dead and vmap.has(u.pid):
				_stamp(vmap[u.pid], emap[u.pid], u.p, int(u.st["los"]))
		for b in buildings:
			if not b.dead and vmap.has(b.pid):
				_stamp(vmap[b.pid], emap[b.pid], b.center, int(b.st["los"]) + b.size / 2)
		for pid in humans:
			players[pid].vis = vmap[pid]
			players[pid].explored = emap[pid]
	_update_fog_texture()
	_update_visibility()


func _update_fog_texture() -> void:
	var pl = players[viewer]
	var vis: PackedByteArray = pl.vis
	var expl: PackedByteArray = pl.explored
	for i in n * n:
		fog_data[i * 2] = 0
		fog_data[i * 2 + 1] = 0 if vis[i] == 1 else (120 if expl[i] == 1 else 255)
	fog_img.set_data(n, n, false, Image.FORMAT_LA8, fog_data)
	fog_tex.update(fog_img)


func _update_visibility() -> void:
	var pl = players[viewer]
	var vis: PackedByteArray = pl.vis
	var expl: PackedByteArray = pl.explored
	for u in units:
		if not u.dead:
			u.visible = u.pid == viewer or vis[tile_idx(u.p)] == 1
	for b in buildings:
		if not b.dead:
			b.visible = b.pid == viewer or expl[tile_idx(b.center)] == 1
	for r in resources:
		if not r.dead:
			r.visible = expl[r.ty * n + r.tx] == 1


func is_visible_to(pid: int, pt: Vector2) -> bool:
	return players[pid].vis[tile_idx(pt)] == 1


func set_viewer(pid: int) -> void:
	var old = players[viewer]
	if old != null:
		for e in old.selection:
			if alive(e):
				e.set_selected(false)
	viewer = pid
	var pl = players[pid]
	pl.selection = pl.selection.filter(func(e): return alive(e))
	for e in pl.selection:
		e.set_selected(true, sel_color_for(e))
	update_fog()


func sel_color_for(e) -> Color:
	if e.pid == viewer:
		return Color(1, 1, 1, 0.9)
	if e.pid < 0:
		return Color(1, 0.9, 0.5, 0.9)
	return Color(1, 0.3, 0.25, 0.9)


func entity_at(wp: Vector2):
	var pl = players[viewer]
	var best = null
	var by := -INF
	for u in units:
		if u.dead or not u.visible:
			continue
		var big: bool = u.radius > 0.3
		var c: Vector2 = u.position + Vector2(0, -14 if big else -12)
		var rx := 16.0 if big else 9.0
		var ry := 16.0 if big else 15.0
		var d := wp - c
		if absf(d.x) <= rx and absf(d.y) <= ry and u.position.y > by:
			by = u.position.y
			best = u
	if best != null:
		return best
	var t := D.to_tile(wp)
	var ti := Vector2i(int(floor(t.x)), int(floor(t.y)))
	if ti.x >= 0 and ti.y >= 0 and ti.x < n and ti.y < n:
		var e = ents.get(foot[ti.y * n + ti.x])
		if e != null and e.visible and e.kind == "building":
			return e
	# partie haute des bâtiments
	for b in buildings:
		if b.dead or not b.visible or b.type == "farm":
			continue
		var hw: float = b.size * 28.0
		var top: float = b.position.y - float(Art_BH(b.type))
		if wp.x >= b.position.x - hw and wp.x <= b.position.x + hw and wp.y >= top and wp.y <= b.position.y + b.size * 12.0:
			if b.position.y > by:
				by = b.position.y
				best = b
	if best != null:
		return best
	if ti.x >= 0 and ti.y >= 0 and ti.x < n and ti.y < n:
		var e2 = ents.get(foot[ti.y * n + ti.x])
		if e2 != null and e2.visible:
			return e2
		# arbres : partie haute
		var e3 = ents.get(foot[mini(ti.y + 1, n - 1) * n + mini(ti.x + 1, n - 1)])
		if e3 != null and e3.visible and e3.kind == "resource" and e3.type == "tree":
			return e3
	return null


func Art_BH(type: String) -> float:
	return {"towncenter": 82.0, "castle": 80.0, "tower": 86.0, "mill": 64.0, "house": 40.0, "barracks": 48.0,
		"archery": 44.0, "stable": 40.0, "blacksmith": 60.0, "siegeworkshop": 60.0, "lumbercamp": 34.0,
		"miningcamp": 34.0, "farm": 6.0, "palisade": 26.0}.get(type, 40.0)
