extends RefCounted
## Génération des cartes. Chaque carte garde des départs symétriques et équitables :
## lisière de bois, baies, or et pierre autour de chaque hôtel de ville.
##   valley : Vallée des Quatre Couronnes (lac central)
##   plains : Plaines Dorées (terrain ouvert, or au centre)
##   forest : Bois Profonds (forêt dense percée de chemins)
##   river  : Les Deux Rives (rivière avec trois gués)

const D = preload("res://scripts/data.gd")


static func generate(map_id: String, seed_val: int) -> Dictionary:
	var n: int = D.N
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var terrain := PackedByteArray()
	terrain.resize(n * n)
	var res := {}

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.07
	noise.fractal_octaves = 3
	var noise2 := FastNoiseLite.new()
	noise2.seed = seed_val + 77
	noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.frequency = 0.15

	var center := Vector2(n * 0.5, n * 0.5)
	var starts: Array = D.STARTS

	# ---------------------------------------------------------------- eau
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var water := false
			match map_id:
				"plains":
					for q in [Vector2(30, 48), Vector2(66, 48), Vector2(48, 30), Vector2(48, 66)]:
						if p.distance_to(q) < 2.8 + noise2.get_noise_2d(x + 300, y) * 1.0:
							water = true
				"forest":
					if p.distance_to(center) < 3.0 + noise2.get_noise_2d(x, y) * 1.0:
						water = true
				"river":
					var ry := center.y + sin(x * 0.11) * 3.5 + noise2.get_noise_2d(x, 0) * 1.5
					var ford := absf(x - 20.0) < 2.5 or absf(x - 48.0) < 2.5 or absf(x - 76.0) < 2.5
					if absf(p.y - ry) < 2.4 and not ford:
						water = true
				_:
					var r := 8.0 + noise2.get_noise_2d(x, y) * 2.5
					water = p.distance_to(center) < r
					for q in [Vector2(48, 7), Vector2(48, 89), Vector2(7, 48), Vector2(89, 48)]:
						if p.distance_to(q) < 3.6 + noise2.get_noise_2d(x + 300, y) * 1.2:
							water = true
			if water:
				terrain[y * n + x] = 1

	# ---------------------------------------------------------------- forêts
	var thr := 0.27
	var center_clear := 12.0
	match map_id:
		"plains":
			thr = 0.42
			center_clear = 16.0
		"forest":
			thr = -0.12
			center_clear = 7.0
		"river":
			thr = 0.3
			center_clear = 6.0
	for y in n:
		for x in n:
			var idx := y * n + x
			if terrain[idx] == 1:
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			var near_start := 999.0
			for s in starts:
				near_start = minf(near_start, p.distance_to(Vector2(s) + Vector2(0.5, 0.5)))
			var edge := mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var v := noise.get_noise_2d(x * 1.0 + 500.0, y * 1.0)
			var tree := false
			if edge < 3 and v > -0.35:
				tree = true
			elif v > thr and near_start > 13.0 and p.distance_to(center) > center_clear:
				tree = true
			if tree and not _near_water(terrain, n, x, y):
				res[idx] = "tree"

	# Bois Profonds : chemins de 3 cases entre les bases, et de chaque base vers le centre.
	if map_id == "forest":
		var lanes := []
		for i in starts.size():
			lanes.append([Vector2(starts[i]), center])
			lanes.append([Vector2(starts[i]), Vector2(starts[(i + 1) % starts.size()])])
		for ln in lanes:
			_carve(res, n, ln[0], ln[1], 1.6, noise2)
	# Les Deux Rives : dégager l'accès aux gués.
	if map_id == "river":
		for fx in [20.0, 48.0, 76.0]:
			_carve(res, n, Vector2(fx, center.y - 9.0), Vector2(fx, center.y + 9.0), 2.0, noise2)

	# ---------------------------------------------------------------- départs
	for s in starts:
		var sp := Vector2(s) + Vector2(0.5, 0.5)
		var a0 := (center - sp).angle()
		# Bois : lisière derrière la base
		var wc := sp + Vector2.from_angle(a0 + PI - 0.5) * 11.0
		for y in range(int(wc.y) - 4, int(wc.y) + 5):
			for x in range(int(wc.x) - 4, int(wc.x) + 5):
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				if Vector2(x + 0.5, y + 0.5).distance_to(wc) < 3.4 + noise2.get_noise_2d(x, y) * 0.8 and terrain[y * n + x] == 0:
					res[y * n + x] = "tree"
		var wc2 := sp + Vector2.from_angle(a0 + PI + 1.1) * 12.0
		for y in range(int(wc2.y) - 3, int(wc2.y) + 4):
			for x in range(int(wc2.x) - 3, int(wc2.x) + 4):
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				if Vector2(x + 0.5, y + 0.5).distance_to(wc2) < 2.6 and terrain[y * n + x] == 0:
					res[y * n + x] = "tree"
		# Dégager la zone de départ
		var clear_r := 10.0 if map_id == "forest" else 8.0
		for y in range(s.y - 11, s.y + 12):
			for x in range(s.x - 11, s.x + 12):
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				if Vector2(x + 0.5, y + 0.5).distance_to(sp) < clear_r:
					res.erase(y * n + x)
		var spots := [
			[sp + Vector2.from_angle(a0 + 1.25) * 6.5, 6, "berries"],
			[sp + Vector2.from_angle(a0 - 1.35) * 8.0, 7, "gold"],
			[sp + Vector2.from_angle(a0 + 2.6) * 9.0, 5, "stone"],
		]
		if map_id != "river":
			spots.append([sp + Vector2.from_angle(a0 + 0.25) * 18.0, 6, "gold"])
			spots.append([sp + Vector2.from_angle(a0 - 0.45) * 19.0, 5, "stone"])
			spots.append([sp + Vector2.from_angle(a0 - 0.2) * 14.0, 5, "berries"])
		else:
			# Pas de ressources secondaires dans la rivière : on les place le long de la rive.
			var along := Vector2(1.0 if sp.x < center.x else -1.0, 0.0)
			var side := 1.0 if sp.y < center.y else -1.0
			spots.append([sp + along * 16.0, 6, "gold"])
			spots.append([sp + along * 11.0 + Vector2(0, 5.0 * side), 5, "stone"])
			spots.append([sp + along * 6.0 + Vector2(0, -9.0 * side), 5, "berries"])
		for sd in spots:
			if map_id == "forest":
				# clairière et chemin pour que le gisement reste accessible
				_carve(res, n, sp, sd[0], 1.2, noise2)
				_carve(res, n, sd[0], sd[0], 3.5, noise2)
			_cluster(res, terrain, n, sd[0], sd[1], sd[2], rng)

	# ---------------------------------------------------------------- centre
	match map_id:
		"plains":
			for q in [Vector2(48, 41), Vector2(48, 55), Vector2(41, 48), Vector2(55, 48)]:
				_cluster(res, terrain, n, q, 7, "gold", rng)
			for q in [Vector2(40, 40), Vector2(56, 56)]:
				_cluster(res, terrain, n, q, 5, "stone", rng)
			for q in [Vector2(56, 40), Vector2(40, 56)]:
				_cluster(res, terrain, n, q, 6, "berries", rng)
		"forest":
			for q in [Vector2(48, 42), Vector2(48, 54), Vector2(42, 48), Vector2(54, 48)]:
				_cluster(res, terrain, n, q, 5, "gold", rng)
		"river":
			for q in [Vector2(20, 40), Vector2(76, 56), Vector2(48, 41), Vector2(48, 55), Vector2(20, 56), Vector2(76, 40)]:
				_cluster(res, terrain, n, q, 5, "gold", rng)
		_:
			for q in [Vector2(48, 35), Vector2(48, 61), Vector2(35, 48), Vector2(61, 48)]:
				_cluster(res, terrain, n, q, 6, "gold", rng)

	return {"terrain": terrain, "res": res}


static func _carve(res: Dictionary, n: int, a: Vector2, b: Vector2, w: float, nz: FastNoiseLite) -> void:
	var steps := int(a.distance_to(b) * 2.0) + 1
	for i in steps + 1:
		var q := a.lerp(b, float(i) / steps)
		q += Vector2(nz.get_noise_2d(q.x * 3.0, q.y * 3.0), nz.get_noise_2d(q.y * 3.0, q.x * 3.0)) * 2.0
		var r := int(ceil(w))
		for y in range(int(q.y) - r, int(q.y) + r + 1):
			for x in range(int(q.x) - r, int(q.x) + r + 1):
				if x < 3 or y < 3 or x >= n - 3 or y >= n - 3:
					continue
				if Vector2(x + 0.5, y + 0.5).distance_to(q) <= w:
					res.erase(y * n + x)


static func _near_water(terrain: PackedByteArray, n: int, x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var xx := x + dx
			var yy := y + dy
			if xx >= 0 and yy >= 0 and xx < n and yy < n and terrain[yy * n + xx] == 1:
				return true
	return false


static func _cluster(res: Dictionary, terrain: PackedByteArray, n: int, c: Vector2, count: int, type: String, rng: RandomNumberGenerator) -> void:
	var placed := 0
	var frontier: Array = [Vector2i(int(c.x), int(c.y))]
	var seen := {}
	var guard := 0
	while frontier.size() > 0 and placed < count and guard < 500:
		guard += 1
		var i := rng.randi() % mini(frontier.size(), 3)
		var t: Vector2i = frontier[i]
		frontier.remove_at(i)
		if seen.has(t):
			continue
		seen[t] = true
		if t.x < 1 or t.y < 1 or t.x >= n - 1 or t.y >= n - 1:
			continue
		var idx := t.y * n + t.x
		if terrain[idx] == 1:
			continue
		if res.has(idx) and res[idx] != "tree":
			continue
		res[idx] = type
		placed += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			frontier.append(t + d)
