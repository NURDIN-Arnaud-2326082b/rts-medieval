extends RefCounted
## Intelligence artificielle : économie, construction, armée, attaques par vagues.
## Cinq niveaux, du débutant à l'expert. Les niveaux bas jouent comme un joueur novice
## (réactions lentes, villageois oubliés, pas d'améliorations, attaques tardives et petites) ;
## les niveaux hauts optimisent l'économie, construisent un 2e hôtel de ville, adaptent
## leur armée aux unités adverses et harcèlent les villageois ennemis.

const D = preload("res://scripts/data.gd")

var g
var pid := 0
var level := 2
var gather := 1.0
var t := 0.0
var home := Vector2.ZERO
var wave := 0
var rebalance_t := 0.0
var last_attack := 0.0
var raid_t := 0.0

const NAMES := ["Débutant", "Facile", "Normale", "Difficile", "Expert"]
#                      Débutant          Facile            Normale           Difficile         Expert
const THINK := [2.5, 1.6, 1.0, 0.7, 0.5]                 # secondes entre deux décisions
const GATHER := [0.75, 0.9, 1.0, 1.0, 1.1]               # vitesse de récolte (seul l'expert a un bonus)
const TARGET_V := [[16, 20, 24], [18, 24, 30], [22, 32, 42], [26, 40, 52], [28, 46, 62]]
const AGE_V := [[15, 999], [16, 26], [18, 28], [19, 27], [20, 28]]  # villageois avant de changer d'âge
const TC_QUEUE := [1, 1, 2, 2, 2]                        # villageois en file à l'hôtel de ville
const LAZY := [0.55, 0.25, 0.0, 0.0, 0.0]                # chance d'oublier un villageois inactif
const REBALANCE := [0.0, 25.0, 12.0, 8.0, 6.0]           # 0 = jamais
const ARMY_MAX := [8, 16, 40, 60, 80]
const FIRST_ATTACK := [1200.0, 780.0, 480.0, 360.0, 300.0]
const WAVE_BASE := [4, 6, 9, 11, 12]
const WAVE_GROW := [1, 2, 4, 4, 5]
const DEFEND_R := [10.0, 14.0, 18.0, 22.0, 24.0]
const TOWERS := [0, 0, 1, 2, 2]
const MIL_BUILDINGS := [1, 2, 4, 6, 7]                   # nombre max de casernes/archeries/écuries
const TECHS_ALLOWED := [
	[],
	["doublebit", "horsecollar", "wheelbarrow"],
	["doublebit", "horsecollar", "wheelbarrow", "loom", "forging", "fletching", "goldmining", "scalemail", "barding", "bowsaw", "stonemining"],
	["doublebit", "horsecollar", "wheelbarrow", "loom", "forging", "fletching", "goldmining", "scalemail", "barding", "bowsaw", "stonemining"],
	["doublebit", "horsecollar", "wheelbarrow", "loom", "forging", "fletching", "goldmining", "scalemail", "barding", "bowsaw", "stonemining"],
]
const TECH_ORDER := ["doublebit", "horsecollar", "wheelbarrow", "loom", "forging", "fletching", "goldmining",
	"scalemail", "barding", "bowsaw", "stonemining"]


func _init(game, p: int, lvl: int) -> void:
	g = game
	pid = p
	level = clampi(lvl, 0, NAMES.size() - 1)
	gather = GATHER[level]
	t = randf() * THINK[level]


func update(dt: float) -> void:
	t -= dt
	rebalance_t -= dt
	raid_t -= dt
	if t > 0.0:
		return
	t = THINK[level]
	_think()


func _think() -> void:
	var P = g.players[pid]
	var vills := []
	var army := []
	for u in g.units:
		if u.dead or u.pid != pid:
			continue
		if u.type == "villager":
			vills.append(u)
		else:
			army.append(u)
	var my_b := []
	var cnt := {}
	var unbuilt := {}
	var tc = null
	var tcs := []
	for b in g.buildings:
		if b.dead or b.pid != pid:
			continue
		my_b.append(b)
		cnt[b.type] = cnt.get(b.type, 0) + 1
		if not b.built:
			unbuilt[b.type] = unbuilt.get(b.type, 0) + 1
		elif b.type == "towncenter":
			if tc == null:
				tc = b
			tcs.append(b)
	if tc != null:
		home = tc.center
	elif home == Vector2.ZERO and not vills.is_empty():
		home = vills[0].p

	_finish_foundations(my_b, vills)

	var target_v: int = TARGET_V[level][P.age]
	var aging: bool = P.researching.has("feudal") or P.researching.has("castle")
	if tc != null:
		var qv := 0
		for b in tcs:
			for q in b.queue:
				if q["type"] == "villager":
					qv += 1
		var want_age := false
		if P.age < 2 and not aging:
			var need: int = AGE_V[level][P.age]
			var tech := "feudal" if P.age == 0 else "castle"
			if vills.size() >= need and (P.age == 0 or cnt.get("blacksmith", 0) > 0 or vills.size() >= need + 4):
				# Les bons joueurs continuent de former des villageois tant que le passage d'âge
				# n'est pas payable ; les autres arrêtent dès qu'ils commencent à économiser.
				want_age = level < 3 or g.can_afford(P, D.TECHS[tech]["cost"])
				if g.tech_error(tc, tech) == "" and tc.queue.size() == 0:
					g.queue_tech(tc, tech)
		for b in tcs:
			if want_age and b == tc:
				continue
			var bq := 0
			for q in b.queue:
				if q["type"] == "villager":
					bq += 1
			if vills.size() + qv < target_v and bq < TC_QUEUE[level]:
				if g.queue_unit(b, "villager") == "":
					qv += 1
		# Expansion : second hôtel de ville près de l'or (niveaux difficile et expert)
		if level >= 3 and P.age >= 1 and cnt.get("towncenter", 0) < 2 and vills.size() >= 24 and P.res["stone"] >= 100:
			var gold = g.nearest_resource("gold", home + (Vector2(g.n * 0.5, g.n * 0.5) - home).normalized() * 10.0, 30.0, pid, null)
			if gold != null and gold.center.distance_to(home) > 9.0:
				_build("towncenter", gold.center, 4, 9)
	elif not vills.is_empty() and P.res["wood"] >= 275 and P.res["stone"] >= 100 and unbuilt.get("towncenter", 0) == 0 and P.age >= 1:
		_build("towncenter", home, 2, 12)

	# Maisons
	var house_margin := 3 if P.age == 0 else 7
	if level == 0:
		house_margin = 1
	elif level >= 3:
		house_margin += 2
	if P.pop_cap < 200 and P.pop_cap - P.pop <= house_margin and unbuilt.get("house", 0) < (1 if P.age == 0 or level == 0 else 2):
		_build("house", home, 4, 13)

	_dropsites(cnt, unbuilt, vills)

	# Bâtiments militaires
	var mil: int = cnt.get("barracks", 0) + cnt.get("archery", 0) + cnt.get("stable", 0)
	var mil_ok: bool = mil < MIL_BUILDINGS[level]
	if vills.size() >= (14 if level == 0 else 11) and cnt.get("barracks", 0) == 0:
		_build("barracks", home, 6, 14)
	if P.age >= 1:
		if cnt.get("blacksmith", 0) == 0 and level >= 1:
			_build("blacksmith", home, 6, 14)
		if mil_ok and cnt.get("archery", 0) == 0 and g.has_built(pid, "barracks"):
			_build("archery", home, 6, 15)
		if mil_ok and cnt.get("stable", 0) == 0 and g.has_built(pid, "barracks") and vills.size() >= (16 if level >= 3 else 20):
			_build("stable", home, 6, 15)
		if cnt.get("tower", 0) < TOWERS[level] and P.res["stone"] >= 250 and vills.size() >= 22:
			var toward := (Vector2(g.n * 0.5, g.n * 0.5) - home).normalized()
			_build("tower", home + toward * 8.0, 1, 5)
	if P.age >= 2:
		if cnt.get("siegeworkshop", 0) == 0 and g.has_built(pid, "blacksmith"):
			_build("siegeworkshop", home, 6, 16)
		if cnt.get("castle", 0) == 0 and P.res["stone"] >= 650:
			_build("castle", home, 7, 16)
		if mil_ok and cnt.get("barracks", 0) < 2 and P.res["wood"] >= 450:
			_build("barracks", home, 7, 16)
		if mil_ok and cnt.get("archery", 0) < 2 and P.res["wood"] >= 600:
			_build("archery", home, 7, 16)
		if mil_ok and level >= 3 and cnt.get("stable", 0) < 2 and P.res["wood"] >= 500:
			_build("stable", home, 7, 16)

	_farms(cnt, unbuilt, vills)
	_assign(vills, P, tc)
	if tc != null and not aging and tc.queue.is_empty():
		for tech in ["loom", "wheelbarrow"]:
			if tech in TECHS_ALLOWED[level] and g.tech_error(tc, tech) == "" and _rich(D.TECHS[tech]["cost"], 120):
				g.queue_tech(tc, tech)
				break
	_research(my_b, aging)
	_train(my_b, army, vills.size(), target_v, aging)
	_military(army)
	if level >= 4:
		_raid(army)


# ------------------------------------------------------------------ économie

func _job(v) -> String:
	if v.state == "gather" and g.alive(v.target):
		return D.RES_OF.get(v.target.type, "food")
	if v.state == "return":
		return v.carry_type
	if v.state == "build":
		return "build"
	return "idle"


func _ratios(age: int) -> Dictionary:
	if level >= 3 and age == 1:
		return {"food": 0.47, "wood": 0.33, "gold": 0.15, "stone": 0.05}
	match age:
		0: return {"food": 0.5, "wood": 0.45, "gold": 0.05, "stone": 0.0}
		1: return {"food": 0.42, "wood": 0.36, "gold": 0.16, "stone": 0.06}
	return {"food": 0.4, "wood": 0.32, "gold": 0.2, "stone": 0.08}


func _assign(vills: Array, P, tc) -> void:
	var counts := {"food": 0, "wood": 0, "gold": 0, "stone": 0}
	var idle := []
	for v in vills:
		var j := _job(v)
		if counts.has(j):
			counts[j] += 1
		elif j == "idle":
			if randf() >= LAZY[level]:
				idle.append(v)
	var total := 0
	for k in counts:
		total += counts[k]
	total += idle.size()
	var ratios := _ratios(P.age)
	# Famine : l'hôtel de ville ne peut plus former de villageois faute de nourriture.
	if level >= 1 and tc != null and tc.queue.is_empty() and P.res["food"] < 50.0 and idle.is_empty() \
			and counts["food"] < ratios["food"] * total and counts["wood"] > 0:
		for v in vills:
			if _job(v) == "wood" and v.carry < 3.0:
				v.stop_all()
				if _send(v, "food"):
					counts["wood"] -= 1
					counts["food"] += 1
				break
	# rééquilibrage
	if REBALANCE[level] > 0.0 and rebalance_t <= 0.0 and idle.is_empty():
		rebalance_t = REBALANCE[level]
		var worst := ""
		var best := ""
		var wd := 0.0
		var bd := 0.0
		for k in counts:
			var diff: float = counts[k] - ratios[k] * total
			if diff > wd:
				wd = diff
				worst = k
			if diff < bd:
				bd = diff
				best = k
		var thr := 1.0 if level >= 3 else 1.5
		if worst != "" and best != "" and wd >= thr and bd <= -thr:
			for v in vills:
				if _job(v) == worst and v.carry < 1.0:
					v.stop_all()
					idle.append(v)
					counts[worst] -= 1
					break
	for v in idle:
		var order := ["food", "wood", "gold", "stone"]
		order.sort_custom(func(a, b): return (counts[a] - ratios[a] * total) < (counts[b] - ratios[b] * total))
		for k in order:
			if _send(v, k):
				counts[k] += 1
				break


func _send(v, k: String) -> bool:
	var r = null
	match k:
		"food":
			r = g.nearest_resource("berries", home, 18.0, pid, v)
			if r == null:
				r = g.nearest_resource("farm", home, 30.0, pid, v)
		"wood":
			var from := home
			var lc = _nearest_own("lumbercamp", home, 40.0)
			if lc != null:
				from = lc.center
			r = g.nearest_resource("tree", from, 40.0, pid, v)
		"gold":
			r = g.nearest_resource("gold", home, 45.0, pid, v)
		"stone":
			r = g.nearest_resource("stone", home, 45.0, pid, v)
	if r == null:
		return false
	v.order_gather(r)
	return true


func _nearest_own(type: String, pos: Vector2, maxd: float):
	var best = null
	var bd := maxd
	for b in g.buildings:
		if b.dead or b.pid != pid or b.type != type:
			continue
		var d: float = b.center.distance_to(pos)
		if d < bd:
			bd = d
			best = b
	return best


func _dropsites(cnt: Dictionary, unbuilt: Dictionary, vills: Array) -> void:
	var P = g.players[pid]
	if vills.size() < 4:
		return
	var pending: int = unbuilt.get("lumbercamp", 0) + unbuilt.get("mill", 0) + unbuilt.get("miningcamp", 0)
	if pending > 0:
		return
	var tree = g.nearest_resource("tree", home, 30.0, pid, null)
	if tree != null and _nearest_own("lumbercamp", tree.center, 6.0) == null and tree.center.distance_to(home) > 6.0:
		if _build("lumbercamp", tree.center, 1, 5, 0):
			return
	var berry = g.nearest_resource("berries", home, 16.0, pid, null)
	if berry != null and _nearest_own("mill", berry.center, 6.0) == null and berry.center.distance_to(home) > 5.5:
		if _build("mill", berry.center, 1, 4, 0):
			return
	if vills.size() >= 10:
		var gold = g.nearest_resource("gold", home, 35.0, pid, null)
		if gold != null and _nearest_own("miningcamp", gold.center, 6.0) == null and gold.center.distance_to(home) > 6.0:
			if _build("miningcamp", gold.center, 1, 4, 0):
				return
	if P.age >= 1 and vills.size() >= 18:
		var stone = g.nearest_resource("stone", home, 35.0, pid, null)
		if stone != null and _nearest_own("miningcamp", stone.center, 6.0) == null and stone.center.distance_to(home) > 6.0:
			_build("miningcamp", stone.center, 1, 4, 0)


func _farms(cnt: Dictionary, unbuilt: Dictionary, vills: Array) -> void:
	var P = g.players[pid]
	var berries = g.nearest_resource("berries", home, 18.0, pid, null)
	var berry_workers := 0
	var farm_workers := 0
	for v in vills:
		if v.state == "gather" and g.alive(v.target):
			if v.target.type == "berries":
				berry_workers += 1
	var farms := 0
	for b in g.buildings:
		if not b.dead and b.pid == pid and b.type == "farm":
			farms += 1
	var want_food := int(round(vills.size() * _ratios(P.age)["food"]))
	# Les baies ne comptent que pour les villageois qui y travaillent vraiment :
	# des buissons inaccessibles ne doivent pas empêcher de construire des fermes.
	var needed := want_food - (berry_workers if berries != null else 0)
	if farms >= needed or unbuilt.get("farm", 0) > 0:
		return
	if not g.has_built(pid, "mill"):
		if cnt.get("mill", 0) == 0:
			_build("mill", home, 4, 8)
		return
	if P.res["wood"] < 60:
		return
	var near := home
	var mill = _nearest_own("mill", home, 20.0)
	if farms % 2 == 1 and mill != null:
		near = mill.center
	_build("farm", near, 3, 9, 0)


# ------------------------------------------------------------------ construction

func _finish_foundations(my_b: Array, vills: Array) -> void:
	for b in my_b:
		if b.built:
			continue
		var has := false
		for v in vills:
			if v.state == "build" and (v.target == b or b in v.build_queue):
				has = true
				break
		if not has:
			var v = _pick_builder(b.center, vills)
			if v != null:
				v.order_build(b)


func _pick_builder(near: Vector2, vills = null):
	if vills == null:
		vills = []
		for u in g.units:
			if not u.dead and u.pid == pid and u.type == "villager":
				vills.append(u)
	var best = null
	var bs := INF
	for v in vills:
		if v.state == "build":
			continue
		var score: float = v.p.distance_to(near)
		var j := _job(v)
		if j == "idle":
			score -= 20.0
		elif j == "wood":
			score -= 5.0
		elif j == "gold" or j == "stone":
			score += 8.0
		if v.carry > 3.0:
			score += 4.0
		if score < bs:
			bs = score
			best = v
	return best


func _build(type: String, near: Vector2, rmin: int, rmax: int, margin := 1) -> bool:
	if g.build_error(pid, type) != "":
		return false
	var spot = _find_spot(type, near, rmin, rmax, margin)
	if spot == null:
		return false
	var v = _pick_builder(near)
	if v == null:
		return false
	var b = g.place_foundation(type, pid, spot.x, spot.y)
	v.order_build(b)
	if type == "towncenter" or type == "castle" or type == "blacksmith" or type == "barracks":
		var v2 = _pick_builder(near)
		if v2 != null:
			v2.order_build(b)
	return true


func _find_spot(type: String, near: Vector2, rmin: int, rmax: int, margin: int):
	var sz: int = D.BUILDINGS[type]["size"]
	var dropsite: bool = type in ["lumbercamp", "miningcamp", "mill", "farm"]
	for r in range(rmin, rmax + 1):
		var tries := 8 + r * 2
		for k in tries:
			var c := near + Vector2.from_angle(randf() * TAU) * (r + randf())
			var x := int(c.x - sz * 0.5)
			var y := int(c.y - sz * 0.5)
			if not g.can_place(type, x, y, pid, false, margin):
				continue
			if not dropsite and not _ring_clear(x, y, sz):
				continue
			if dropsite and type != "farm" and not _ring_clear(x, y, sz, true):
				continue
			return Vector2i(x, y)
	return null


## Vérifie que l'anneau autour du bâtiment laisse passer (pas de ressource bloquante).
func _ring_clear(x: int, y: int, sz: int, allow_res := false) -> bool:
	var free := 0
	for yy in range(y - 1, y + sz + 1):
		for xx in range(x - 1, x + sz + 1):
			if xx >= x and xx < x + sz and yy >= y and yy < y + sz:
				continue
			if xx < 0 or yy < 0 or xx >= g.n or yy >= g.n:
				continue
			var e = g.ents.get(g.foot[yy * g.n + xx])
			if e != null and e.kind == "resource" and not allow_res and e.type != "tree":
				return false
			if g.passable(xx, yy):
				free += 1
	return free >= sz * 2


# ------------------------------------------------------------------ recherche & armée

func _rich(cost: Dictionary, margin: float) -> bool:
	var P = g.players[pid]
	for k in cost:
		if P.res[k] < cost[k] + margin:
			return false
	return true


func _research(my_b: Array, aging: bool) -> void:
	if aging:
		return
	for b in my_b:
		if not b.built or not b.queue.is_empty() or b.type == "towncenter":
			continue
		var list: Array = b.st.get("research", [])
		for tech in TECH_ORDER:
			if tech in list and tech in TECHS_ALLOWED[level] and g.tech_error(b, tech) == "" and _rich(D.TECHS[tech]["cost"], 150):
				g.queue_tech(b, tech)
				return


func _train(my_b: Array, army: Array, nv: int, target_v: int, aging: bool) -> void:
	var P = g.players[pid]
	if army.size() >= ARMY_MAX[level]:
		return
	if P.pop >= P.pop_cap:
		return
	var n_rams := 0
	var n_mang := 0
	var n_scout := 0
	for u in army:
		if u.type == "ram":
			n_rams += 1
		elif u.type == "mangonel":
			n_mang += 1
		elif u.type == "scout":
			n_scout += 1
	var food_reserve := 50.0 if nv < target_v else 0.0
	if P.age == 0 and not aging and nv >= AGE_V[level][0] - 2:
		food_reserve = 500.0
	elif P.age == 1 and not aging and nv >= AGE_V[level][1] and g.has_built(pid, "blacksmith"):
		food_reserve = 800.0
	var foe := _enemy_mix() if level >= 3 else {}
	var spear_p := 0.45
	if not foe.is_empty():
		spear_p = clampf(0.15 + foe["cavalry"] * 1.2, 0.1, 0.9)
	for b in my_b:
		if not b.built or b.queue.size() >= (1 if level == 0 else 2):
			continue
		var choice := ""
		match b.type:
			"barracks":
				choice = "spearman" if (P.age >= 1 and randf() < spear_p) else "militia"
			"archery":
				choice = "archer"
				# Trop de cavalerie adverse : les archers sont des proies, on préfère des piquiers.
				if not foe.is_empty() and foe["cavalry"] > 0.5 and randf() < 0.5:
					continue
			"stable":
				var max_scout := 4 if level >= 4 else 3
				choice = "knight" if P.age >= 2 else ("scout" if n_scout < max_scout else "")
				if not foe.is_empty() and foe["spear"] > 0.4 and randf() < 0.6:
					continue
			"castle":
				choice = "guard"
			"siegeworkshop":
				if n_rams < 3:
					choice = "ram"
				elif n_mang < 2:
					choice = "mangonel"
		if choice == "":
			continue
		var cost: Dictionary = P.ustats[choice]["cost"]
		if cost.get("food", 0) > 0 and P.res["food"] - cost.get("food", 0) < food_reserve:
			continue
		if P.age < 2 and cost.get("gold", 0) > 0 and P.res["gold"] - cost.get("gold", 0) < (200.0 if P.age == 1 else 0.0) and aging:
			continue
		g.queue_unit(b, choice)


func _military(army: Array) -> void:
	if army.is_empty():
		return
	# Défense
	var threat = null
	var td: float = DEFEND_R[level]
	for e in g.units:
		if e.dead or e.pid == pid:
			continue
		var d: float = e.p.distance_to(home)
		if d < td:
			td = d
			threat = e
	if threat != null:
		for u in army:
			if u.state == "idle" or (u.state == "move" and not u.attack_move) or (u.state == "attack" and u.p.distance_to(home) > 30.0):
				if not u.st.get("only_buildings", false):
					if level >= 3:
						u.order_attack(_focus_target(u, threat))
					else:
						u.order_attack(threat)
		return
	# Unités désœuvrées loin de la base : continuer l'offensive
	for u in army:
		if u.state == "idle" and u.p.distance_to(home) > 18.0:
			var tgt = _enemy_building_near(u.p)
			if tgt != null:
				u.order_move(_goal(tgt, u.p), true)
	# Vague d'attaque
	var idle_army := []
	for u in army:
		if u.state == "idle" and u.p.distance_to(home) <= 18.0:
			idle_army.append(u)
	var wave_size: int = mini(WAVE_BASE[level] + wave * WAVE_GROW[level], 30)
	if g.time >= FIRST_ATTACK[level] and idle_army.size() >= wave_size and g.time - last_attack > 60.0:
		var tgt = _enemy_building_near(home)
		if tgt == null:
			return
		last_attack = g.time
		wave += 1
		for u in idle_army:
			u.order_move(_goal(tgt, u.p), true)
	else:
		# rassemblement
		var rally := home + (Vector2(g.n * 0.5, g.n * 0.5) - home).normalized() * 7.0
		for u in idle_army:
			if u.p.distance_to(rally) > 5.0 and randf() < 0.3:
				u.order_move(rally + Vector2(randf_range(-2, 2), randf_range(-2, 2)))


func _goal(tgt, from: Vector2) -> Vector2:
	if tgt.kind == "unit":
		return tgt.p
	return g.adjacent_point(tgt, from)


func _enemy_building_near(pos: Vector2):
	var best = null
	var bd := INF
	for b in g.buildings:
		if b.dead or b.pid == pid or b.type == "palisade":
			continue
		var pl = g.players[b.pid]
		if pl == null or pl.defeated:
			continue
		var d: float = b.center.distance_to(pos)
		if b.type == "towncenter":
			d -= 6.0
		if d < bd:
			bd = d
			best = b
	if best == null:
		for u in g.units:
			if u.dead or u.pid == pid:
				continue
			var d2: float = u.p.distance_to(pos)
			if d2 < bd:
				bd = d2
				best = u
	return best


# ------------------------------------------------------------------ niveaux avancés

## Proportion de chaque classe dans l'armée adverse (cavalerie, piquiers, archers, infanterie).
func _enemy_mix() -> Dictionary:
	var c := {"cavalry": 0.0, "spear": 0.0, "archer": 0.0, "infantry": 0.0}
	var total := 0.0
	for u in g.units:
		if u.dead or u.pid == pid or u.type == "villager":
			continue
		total += 1.0
		for k in c:
			if k in u.st["cls"]:
				c[k] += 1.0
	if total < 3.0:
		return {}
	for k in c:
		c[k] /= total
	return c


## Choisit la cible : l'ennemi le plus affaibli proche de la menace, en priorité celui que l'unité contre.
func _focus_target(u, threat):
	var best = threat
	var bs := INF
	var bonus: Dictionary = u.st.get("bonus", {})
	for e in g.units:
		if e.dead or e.pid == pid:
			continue
		if e.p.distance_to(threat.p) > 5.0:
			continue
		var score: float = e.hp + e.p.distance_to(u.p) * 4.0
		for k in bonus:
			if k in e.st["cls"] and bonus[k] >= 3.0:
				score -= 40.0
		if score < bs:
			bs = score
			best = e
	return best


## Expert : harcèlement des villageois adverses par les éclaireurs et chevaliers.
func _raid(army: Array) -> void:
	if g.time < 240.0 or raid_t > 0.0:
		return
	raid_t = 20.0
	for u in army:
		if u.type != "scout" and u.type != "knight":
			continue
		if u.hp < u.max_hp() * 0.4:
			if u.p.distance_to(home) > 8.0:
				u.order_move(home)
			continue
		if u.state != "idle" or u.p.distance_to(home) > 18.0:
			continue
		var tgt = null
		var bd := INF
		for e in g.units:
			if e.dead or e.pid == pid or e.type != "villager":
				continue
			if _defended(e.p, e.pid):
				continue
			var d: float = e.p.distance_to(u.p)
			if d < bd:
				bd = d
				tgt = e
		if tgt != null:
			u.order_attack(tgt)


func _defended(pos: Vector2, owner: int) -> bool:
	for b in g.buildings:
		if b.dead or b.pid != owner or not b.built:
			continue
		if b.st.get("atk", 0.0) > 0.0 and b.center.distance_to(pos) < float(b.st.get("range", 0.0)) + 2.0:
			return true
	for e in g.units:
		if not e.dead and e.pid == owner and e.type != "villager" and e.p.distance_to(pos) < 6.0:
			return true
	return false
