extends Node2D
## Unité mobile : villageois, soldats, engins de siège.

const D = preload("res://scripts/data.gd")
const Art = preload("res://scripts/art.gd")

var game
var id := 0
var kind := "unit"
var type := ""
var pid := 0
var st: Dictionary
var hp := 1.0
var p := Vector2.ZERO
var radius := 0.25
var dead := false
var color := Color.WHITE

var state := "idle"
var path := PackedVector2Array()
var pi_ := 0
var target = null
var move_goal = null
var attack_move := false
var auto_target := false
var carry := 0.0
var carry_type := ""
var drop_target = null
var build_queue: Array = []
var last_res_pos := Vector2.ZERO
var last_res_type := ""
## Bâtiment qui abrite l'unité (null si elle est sur la carte).
var garrisoned = null
## Tâche à reprendre à la sortie de garnison (cloche de l'hôtel de ville).
var resume = null

var cd := 0.0
var dir := 1.0
var face_up := false
var anim_t := 0.0
var moving := false
var working := false
var atk_anim := 0.0
var scan_t := 0.0
var repath_t := 0.0
var stuck := 0
var frame_key := ""
var tool := ""
var selected := false
var sel_color := Color.WHITE


func setup(g, t: String, owner_pid: int, pos: Vector2) -> void:
	game = g
	type = t
	pid = owner_pid
	p = pos
	st = g.players[pid].ustats[type]
	hp = st["hp"]
	radius = st.get("radius", 0.25)
	color = g.players[pid].color
	position = D.iso(p)
	scan_t = randf() * 0.5
	anim_t = randf() * 3.0


func max_hp() -> float:
	return st["hp"]


func speed() -> float:
	return st["speed"]


# ------------------------------------------------------------------ ordres

func stop_all() -> void:
	state = "idle"
	target = null
	path = PackedVector2Array()
	pi_ = 0
	move_goal = null
	attack_move = false
	auto_target = false
	stuck = 0
	build_queue.clear()
	drop_target = null


func order_move(goal: Vector2, amove := false) -> void:
	stop_all()
	state = "move"
	move_goal = goal
	attack_move = amove
	path = game.find_path(p, goal)
	pi_ = 0


func order_attack(e) -> void:
	if not game.alive(e):
		return
	if st.get("only_buildings", false) and e.kind != "building":
		order_move(e.p)
		return
	stop_all()
	state = "attack"
	target = e


func order_gather(r) -> void:
	if not game.alive(r):
		return
	if type != "villager":
		order_move(r.center)
		return
	stop_all()
	state = "gather"
	target = r
	_set_tool(r.type)


func order_build(b) -> void:
	if type != "villager" or not game.alive(b):
		return
	stop_all()
	state = "build"
	target = b
	tool = "hammer"


func order_garrison(b) -> void:
	if not game.alive(b):
		return
	stop_all()
	state = "garrison"
	target = b


func queue_build(b) -> void:
	if state == "build" and game.alive(target):
		build_queue.append(b)
	else:
		order_build(b)


func order_return(b) -> void:
	if carry <= 0.0:
		return
	var keep = target if state == "gather" else null
	stop_all()
	target = keep
	state = "return"
	drop_target = b


func _set_tool(rtype: String) -> void:
	match rtype:
		"tree": tool = "axe"
		"gold", "stone": tool = "pick"
		"berries": tool = "basket"
		"farm": tool = "hoe"
		_: tool = ""


# ------------------------------------------------------------------ simulation

func tick(dt: float) -> void:
	if cd > 0.0:
		cd -= dt
	if atk_anim > 0.0:
		atk_anim -= dt
	moving = false
	working = false
	match state:
		"idle": _idle(dt)
		"move": _move(dt)
		"gather": _gather(dt)
		"return": _return(dt)
		"build": _build(dt)
		"attack": _attack(dt)
		"garrison": _garrison(dt)
	position = D.iso(p)
	anim_t += dt
	_update_frame()


func _follow(dt: float) -> bool:
	if pi_ >= path.size():
		return true
	var wp := path[pi_]
	var d := wp - p
	var l := d.length()
	var step := speed() * dt
	if l <= step:
		p = wp
		pi_ += 1
	else:
		p += d / l * step
	var sx := d.x - d.y
	if absf(sx) > 0.02:
		dir = 1.0 if sx > 0.0 else -1.0
	if absf(d.x + d.y) > 0.02:
		face_up = d.x + d.y < 0.0
	moving = true
	return pi_ >= path.size()


func _face(pt: Vector2) -> void:
	var d := pt - p
	var sx := d.x - d.y
	if absf(sx) > 0.02:
		dir = 1.0 if sx > 0.0 else -1.0
	if absf(d.x + d.y) > 0.02:
		face_up = d.x + d.y < 0.0


func _path_to_ent(e) -> void:
	pi_ = 0
	if e.kind == "unit":
		path = game.find_path(p, e.p)
	elif e.kind == "building" and e.st.get("walk", false):
		path = game.find_path(p, e.center)
	else:
		var t: Vector2 = game.adjacent_point(e, p)
		path = game.find_path(p, t)


## 1 = à portée, 0 = en route, -1 = inaccessible
func _approach(e, rng: float, dt: float) -> int:
	var d: float = game.dist_to(self, e)
	if d <= rng:
		path = PackedVector2Array()
		pi_ = 0
		stuck = 0
		return 1
	repath_t -= dt
	if pi_ >= path.size():
		if e.kind != "unit":
			stuck += 1
		if stuck > 4:
			return -1
		_path_to_ent(e)
		repath_t = 0.7 + randf() * 0.4
		if path.is_empty():
			stuck += 2
			if stuck > 4:
				return -1
			return 0
	elif e.kind == "unit" and repath_t <= 0.0:
		_path_to_ent(e)
		repath_t = 0.7 + randf() * 0.4
	_follow(dt)
	return 0


func _approach_point(pt: Vector2, rng: float, dt: float) -> int:
	if p.distance_to(pt) <= rng:
		path = PackedVector2Array()
		pi_ = 0
		stuck = 0
		return 1
	if pi_ >= path.size():
		stuck += 1
		if stuck > 4:
			return -1
		path = game.find_path(p, pt)
		pi_ = 0
		if path.is_empty():
			stuck += 2
			return 0
	_follow(dt)
	return 0


func _idle(dt: float) -> void:
	if type == "villager":
		return
	scan_t -= dt
	if scan_t > 0.0:
		return
	scan_t = 0.4 + randf() * 0.25
	var e = game.find_enemy(self, st["los"])
	if e != null:
		target = e
		state = "attack"
		auto_target = true


func _move(dt: float) -> void:
	if attack_move:
		scan_t -= dt
		if scan_t <= 0.0:
			scan_t = 0.5
			var e = game.find_enemy(self, st["los"])
			if e != null:
				target = e
				state = "attack"
				auto_target = true
				path = PackedVector2Array()
				pi_ = 0
				return
	if _follow(dt):
		state = "idle"
		move_goal = null
		attack_move = false
		scan_t = 0.0


func _attack(dt: float) -> void:
	if not game.alive(target):
		_target_lost()
		return
	var rng: float = st["range"]
	if rng <= 0.0:
		rng = 0.12 if target.kind == "unit" else 0.7
	var d: float = game.dist_to(self, target)
	var minr: float = st.get("min_range", 0.0)
	if d <= rng:
		if d < minr:
			_target_lost()
			return
		path = PackedVector2Array()
		pi_ = 0
		stuck = 0
		_face(target.p if target.kind == "unit" else target.center)
		if cd <= 0.0:
			cd = st["rof"]
			atk_anim = 0.35
			game.fire(self, target)
		return
	if auto_target and target.kind == "unit" and d > float(st["los"]) + 4.0:
		_target_lost()
		return
	var r := _approach(target, rng, dt)
	if r == -1:
		_target_lost()


func _target_lost() -> void:
	target = null
	path = PackedVector2Array()
	pi_ = 0
	stuck = 0
	auto_target = false
	if attack_move and move_goal != null:
		var g: Vector2 = move_goal
		order_move(g, true)
		return
	state = "idle"
	scan_t = 0.0


func _gather(dt: float) -> void:
	var r = target
	if not game.alive(r):
		_retarget()
		return
	if r.kind == "building":
		if r.type != "farm":
			_retarget()
			return
		if not r.built:
			order_build(r)
			return
	var rt: String = D.RES_OF[r.type]
	if carry_type != rt:
		carry = 0.0
		carry_type = rt
	var pl = game.players[pid]
	if carry >= pl.capacity:
		state = "return"
		drop_target = null
		path = PackedVector2Array()
		pi_ = 0
		return
	var ok: int
	if r.type == "farm":
		ok = _approach_point(r.center + Vector2(0.3, 0.3), 0.55, dt)
	else:
		ok = _approach(r, 0.72, dt)
	if ok == -1:
		if r.kind == "resource":
			r.blocked_until = game.time + 40.0
		state = "idle"
		target = null
		return
	if ok == 0:
		return
	working = true
	_face(r.center)
	last_res_pos = r.center
	last_res_type = r.type
	if r.type == "farm":
		r.worker = self
	var rate: float = D.GATHER[r.type] * pl.gather_mult[rt] * game.ai_mult(pid)
	var amt := minf(rate * dt, r.amount)
	r.amount -= amt
	carry += amt
	if r.amount <= 0.0:
		game.deplete(r, self)


func _garrison(dt: float) -> void:
	var b = target
	if not game.alive(b) or not game.can_garrison(self, b):
		state = "idle"
		target = null
		return
	var r := _approach(b, 0.72, dt)
	if r == -1:
		state = "idle"
		target = null
	elif r == 1:
		game.garrison_enter(self, b)


func _retarget() -> void:
	path = PackedVector2Array()
	pi_ = 0
	stuck = 0
	var r = null
	if last_res_type != "":
		r = game.nearest_resource(last_res_type, last_res_pos, 9.0, pid, self)
	if r != null:
		target = r
		state = "gather"
	elif carry > 0.0:
		target = null
		state = "return"
		drop_target = null
	else:
		target = null
		state = "idle"


func _return(dt: float) -> void:
	if not game.alive(drop_target) or not drop_target.built:
		drop_target = game.nearest_drop(pid, carry_type, p)
		path = PackedVector2Array()
		pi_ = 0
		stuck = 0
		if drop_target == null:
			state = "idle"
			return
	var r := _approach(drop_target, 0.72, dt)
	if r == -1:
		state = "idle"
		return
	if r == 1:
		var pl = game.players[pid]
		pl.res[carry_type] += carry
		pl.stats["gathered"] += carry
		carry = 0.0
		drop_target = null
		if game.alive(target):
			state = "gather"
			path = PackedVector2Array()
			pi_ = 0
		else:
			_retarget()


func _build(dt: float) -> void:
	var b = target
	if not game.alive(b):
		_next_build()
		return
	if b.built and b.hp >= b.max_hp():
		_after_build(b)
		return
	var r := _approach(b, 0.72, dt)
	if r == -1:
		_next_build()
		return
	if r == 0:
		return
	working = true
	_face(b.center)
	var t: float = b.st["time"]
	if not b.built:
		b.progress += dt / t
		b.hp = minf(b.max_hp(), b.hp + b.max_hp() * dt / t)
		if b.progress >= 1.0:
			game.complete_building(b)
	else:
		b.hp = minf(b.max_hp(), b.hp + b.max_hp() * dt / (t * 1.5))


func _next_build() -> void:
	while not build_queue.is_empty():
		var nb = build_queue.pop_front()
		if game.alive(nb) and not nb.built:
			target = nb
			state = "build"
			path = PackedVector2Array()
			pi_ = 0
			stuck = 0
			return
	state = "idle"
	target = null


func _after_build(b) -> void:
	if not build_queue.is_empty():
		_next_build()
		return
	var r = null
	match b.type:
		"farm":
			if b.worker == null or not game.alive(b.worker) or b.worker == self or b.worker.target != b:
				order_gather(b)
				return
		"lumbercamp":
			r = game.nearest_resource("tree", b.center, 10.0, pid, self)
		"miningcamp":
			r = game.nearest_resource("gold", b.center, 8.0, pid, self)
			if r == null:
				r = game.nearest_resource("stone", b.center, 8.0, pid, self)
		"mill":
			r = game.nearest_resource("berries", b.center, 10.0, pid, self)
	if r != null:
		order_gather(r)
	else:
		state = "idle"
		target = null


# ------------------------------------------------------------------ rendu

## Animation à afficher : [nom, image]. Le nom suit les planches KayKit (units.json).
func _anim() -> Array:
	if atk_anim > 0.0:
		return ["atk", clampi(int((1.0 - atk_anim / 0.35) * 4.0), 0, 3)]
	if moving:
		return ["walk", int(anim_t * 10.0) % 6]
	if working:
		var a := "gath" if (tool == "basket" or tool == "hoe") else "work"
		return [a, int(anim_t * 5.0) % 4]
	return ["idle", 0]


func _update_frame() -> void:
	var an := _anim()
	scale.x = dir
	var shown := tool if (state == "gather" or state == "build" or state == "return") else ""
	var key := "%s%d%d%d%d%s%s" % [an[0], an[1], 1 if face_up else 0, 1 if carry > 0.5 else 0, 1 if selected else 0, shown, carry_type]
	if key != frame_key:
		frame_key = key
		queue_redraw()


func set_selected(v: bool, col := Color.WHITE) -> void:
	selected = v
	sel_color = col
	frame_key = ""
	queue_redraw()


func _draw() -> void:
	if selected:
		var r := 9.0 if radius < 0.3 else 15.0
		Art.ellipse_line(self, Vector2(0, 0), r, r * 0.5, sel_color, 1.5)
	var carrying := carry_type if carry > 0.5 else ""
	if Art.Sprites.has_unit(type):
		var an := _anim()
		Art.unit_anim(self, type, color, an[0], an[1], face_up, carrying)
		return
	var f := 0
	if atk_anim > 0.0:
		f = 3
	elif moving:
		f = 1 + int(anim_t * 6.0) % 2
	elif working:
		f = 0 if int(anim_t * 2.6) % 2 == 0 else 3
	Art.unit(self, type, color, f, tool if (state == "gather" or state == "build" or state == "return") else "", carrying)
