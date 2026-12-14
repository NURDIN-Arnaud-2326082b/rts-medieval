extends RefCounted
## Sauvegarde et chargement d'une partie (fichiers binaires Godot dans user://saves/).
## Les entités sont enregistrées avec leur identifiant ; les références (cibles,
## garnisons, ralliements…) sont stockées comme identifiants puis résolues au chargement.

const D = preload("res://scripts/data.gd")
const UnitScript = preload("res://scripts/unit.gd")
const BuildingScript = preload("res://scripts/building.gd")
const ResScript = preload("res://scripts/resource_node.gd")
const AIScript = preload("res://scripts/ai.gd")

const VERSION := 1
const DIR := "user://saves"
const SLOTS := 5
const QUICK := "quick"

const PLAYER_FIELDS := ["res", "age", "techs", "researching", "defeated", "ustats", "bstats", "gather_mult",
	"capacity", "farm_food", "explored", "cam", "zoom", "report", "stats", "last_alert", "alert_pos", "bell", "auto_reseed"]


static func path_for(slot: String) -> String:
	return DIR.path_join("slot_%s.save" % slot)


static func _ref(e) -> int:
	if e == null or not is_instance_valid(e) or e.dead:
		return 0
	return e.id


static func _refs(list: Array) -> Array:
	var out := []
	for e in list:
		var i := _ref(e)
		if i != 0:
			out.append(i)
	return out


# ------------------------------------------------------------------ capture

static func capture(main) -> Dictionary:
	var g = main.game
	var data := {"version": VERSION, "settings": g.settings.duplicate(true), "time": g.time, "next_id": g.next_id,
		"viewer": g.viewer, "over": g.over, "hotseat": main.hotseat, "turn_left": main.turn_left}
	var pls := {}
	for pid in g.active:
		var pl = g.players[pid]
		var d := {}
		for f in PLAYER_FIELDS:
			var v = pl.get(f)
			d[f] = v.duplicate(true) if (v is Dictionary or v is Array) else v
		d["selection"] = _refs(pl.selection)
		var groups := {}
		for k in pl.groups:
			groups[k] = _refs(pl.groups[k])
		d["groups"] = groups
		if pl.ai != null:
			d["ai"] = {"level": pl.ai.level, "home": pl.ai.home, "wave": pl.ai.wave, "rebalance_t": pl.ai.rebalance_t,
				"last_attack": pl.ai.last_attack, "raid_t": pl.ai.raid_t}
		pls[pid] = d
	data["players"] = pls
	var res := []
	for r in g.resources:
		if not r.dead:
			res.append({"id": r.id, "type": r.type, "x": r.tx, "y": r.ty, "amount": r.amount, "max": r.max_amount, "blocked": r.blocked_until})
	data["resources"] = res
	var blds := []
	var units := []
	for b in g.buildings:
		if b.dead:
			continue
		var rally = null
		if b.rally is Vector2:
			rally = ["v", b.rally]
		elif _ref(b.rally) != 0:
			rally = ["e", b.rally.id]
		blds.append({"id": b.id, "type": b.type, "pid": b.pid, "x": b.tx, "y": b.ty, "built": b.built, "progress": b.progress,
			"hp": b.hp, "queue": b.queue.duplicate(true), "rally": rally, "cd": b.cd, "amount": b.amount, "max": b.max_amount,
			"worker": _ref(b.worker), "garrison": _refs(b.garrison)})
		for u in b.garrison:
			units.append(_unit_data(u))
	for u in g.units:
		if not u.dead:
			units.append(_unit_data(u))
	data["buildings"] = blds
	data["units"] = units
	return data


static func _unit_data(u) -> Dictionary:
	return {"id": u.id, "type": u.type, "pid": u.pid, "p": u.p, "hp": u.hp, "state": u.state, "target": _ref(u.target),
		"move_goal": u.move_goal, "attack_move": u.attack_move, "auto_target": u.auto_target, "carry": u.carry,
		"carry_type": u.carry_type, "drop_target": _ref(u.drop_target), "build_queue": _refs(u.build_queue),
		"last_res_pos": u.last_res_pos, "last_res_type": u.last_res_type, "garrisoned": _ref(u.garrisoned),
		"resume": _ref(u.resume), "path": u.path, "pi": u.pi_, "dir": u.dir, "tool": u.tool, "cd": u.cd}


# ------------------------------------------------------------------ restauration

## Appelé par game.setup() après la création de la carte et des joueurs.
static func restore(g, data: Dictionary) -> void:
	g.time = float(data["time"])
	g.over = bool(data.get("over", false))
	g.viewer = int(data["viewer"])
	# ressources
	for rd in data["resources"]:
		var r = ResScript.new()
		r.setup(g, rd["type"], int(rd["x"]), int(rd["y"]))
		r.amount = rd["amount"]
		r.max_amount = rd["max"]
		r.blocked_until = rd.get("blocked", 0.0)
		g.register_with_id(r, int(rd["id"]))
		g.resources.append(r)
		g.world.add_child(r)
		g._set_block(r, true)
		r.refresh()
	# joueurs (avant les entités : les bâtiments et unités lisent ustats/bstats)
	var pls: Dictionary = data["players"]
	for pid in g.active:
		if not pls.has(pid):
			continue
		var d: Dictionary = pls[pid]
		var pl = g.players[pid]
		for f in PLAYER_FIELDS:
			if d.has(f):
				pl.set(f, d[f])
		pl.vis = PackedByteArray()
		pl.vis.resize(g.n * g.n)
		if g.reveal:
			pl.vis.fill(1)
		if pl.is_ai and d.has("ai"):
			var a: Dictionary = d["ai"]
			pl.ai = AIScript.new(g, pid, int(a["level"]))
			pl.ai.home = a["home"]
			pl.ai.wave = int(a["wave"])
			pl.ai.rebalance_t = a["rebalance_t"]
			pl.ai.last_attack = a["last_attack"]
			pl.ai.raid_t = a["raid_t"]
	# bâtiments
	for bd in data["buildings"]:
		var b = BuildingScript.new()
		b.setup(g, bd["type"], int(bd["pid"]), int(bd["x"]), int(bd["y"]), bool(bd["built"]))
		b.progress = bd["progress"]
		b.hp = bd["hp"]
		b.queue = bd["queue"]
		b.cd = bd["cd"]
		b.amount = bd["amount"]
		b.max_amount = bd["max"]
		g.register_with_id(b, int(bd["id"]))
		g.buildings.append(b)
		if b.type == "farm":
			g.ground.add_child(b)
		else:
			g.world.add_child(b)
		g._set_block(b, not b.st.get("walk", false))
	# unités
	for ud in data["units"]:
		var u = UnitScript.new()
		u.setup(g, ud["type"], int(ud["pid"]), ud["p"])
		u.hp = ud["hp"]
		u.state = ud["state"]
		u.move_goal = ud["move_goal"]
		u.attack_move = ud["attack_move"]
		u.auto_target = ud["auto_target"]
		u.carry = ud["carry"]
		u.carry_type = ud["carry_type"]
		u.last_res_pos = ud["last_res_pos"]
		u.last_res_type = ud["last_res_type"]
		u.path = ud["path"]
		u.pi_ = int(ud["pi"])
		u.dir = ud["dir"]
		u.tool = ud["tool"]
		u.cd = ud["cd"]
		g.register_with_id(u, int(ud["id"]))
		if int(ud["garrisoned"]) == 0:
			g.units.append(u)
			g.world.add_child(u)
	# références
	for ud in data["units"]:
		var u = g.ents.get(int(ud["id"]))
		u.target = g.ents.get(int(ud["target"]))
		u.drop_target = g.ents.get(int(ud["drop_target"]))
		u.resume = g.ents.get(int(ud["resume"]))
		u.build_queue = _resolve(g, ud["build_queue"])
		if u.state in ["gather", "build", "attack", "garrison"] and u.target == null:
			u.state = "idle"
	for bd in data["buildings"]:
		var b = g.ents.get(int(bd["id"]))
		b.worker = g.ents.get(int(bd["worker"]))
		var rl = bd["rally"]
		if rl != null:
			b.rally = rl[1] if rl[0] == "v" else g.ents.get(int(rl[1]))
		for uid in bd["garrison"]:
			var u = g.ents.get(int(uid))
			if u != null:
				u.garrisoned = b
				u.state = "garrisoned"
				u.p = b.center
				b.garrison.append(u)
	for pid in g.active:
		if not pls.has(pid):
			continue
		var d: Dictionary = pls[pid]
		var pl = g.players[pid]
		pl.selection = _resolve(g, d["selection"]).filter(func(e): return g.selectable(e))
		pl.groups = {}
		for k in d["groups"]:
			pl.groups[k] = _resolve(g, d["groups"][k])
	g.next_id = maxi(g.next_id, int(data["next_id"]))
	for u in g.units:
		u.visible = u.pid == g.viewer or g.reveal


static func _resolve(g, ids: Array) -> Array:
	var out := []
	for i in ids:
		var e = g.ents.get(int(i))
		if e != null:
			out.append(e)
	return out


# ------------------------------------------------------------------ fichiers

static func write(main, slot: String) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var g = main.game
	var names := []
	for pid in g.active:
		names.append(g.players[pid].name)
	var meta := {"version": VERSION, "date": Time.get_datetime_string_from_system(false, true), "map": g.settings.get("map", "valley"),
		"time": g.time, "players": names}
	var f := FileAccess.open(path_for(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"meta": meta, "data": capture(main)})
	f.close()
	return true


static func read(slot: String) -> Dictionary:
	if not FileAccess.file_exists(path_for(slot)):
		return {}
	var f := FileAccess.open(path_for(slot), FileAccess.READ)
	if f == null:
		return {}
	var v = f.get_var()
	f.close()
	if not v is Dictionary or not v.has("meta") or int(v["meta"].get("version", 0)) != VERSION:
		return {}
	return v


## Métadonnées de chaque emplacement (dictionnaire vide si libre).
static func list() -> Dictionary:
	var out := {}
	for s in [QUICK] + range(1, SLOTS + 1).map(func(i): return str(i)):
		var v := read(s)
		out[s] = v["meta"] if not v.is_empty() else {}
	return out
