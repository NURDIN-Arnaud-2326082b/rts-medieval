extends Node
## Point d'entrée : menu, création de partie, gestion des tours (hot-seat), pause.

const L = preload("res://scripts/i18n.gd")

const Game = preload("res://scripts/game.gd")
const Controller = preload("res://scripts/controller.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const Menu = preload("res://scripts/ui/menu.gd")
const Sfx = preload("res://scripts/sfx.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const D = preload("res://scripts/data.gd")

var theme: Theme
var sfx
var menu_layer: CanvasLayer
var game
var ctrl
var hud
var cam: Camera2D
var state := "menu"
var turn_time := 60.0
var turn_left := 0.0
var hotseat := false
var speed := 1.0
var edge_scroll := true
var saved_setup := {}

# Test automatique (godot -- --autotest [--shots=dossier])
var autotest := false
var auto_report_t := 0.0
var auto_until := 900.0
var shot_dir := ""
var shots_done := {}
var auto_ms := 0.0
var auto_levels := [2, 2, 2]
var auto_map := "valley"
var auto_save_test := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var forced_lang := ""
	for a in args:
		if a.begins_with("--lang="):
			forced_lang = a.substr(7)
	L.init(forced_lang)
	theme = UiTheme.make()
	sfx = Sfx.new()
	add_child(sfx)
	RenderingServer.set_default_clear_color(Color(0.05, 0.04, 0.03))
	for a in args:
		if a.begins_with("--menushot="):
			show_menu()
			for i in 30:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(11))
			get_tree().quit()
			return
		if a.begins_with("--uitest="):
			_ui_test(a.substr(9))
			return
		if a.begins_with("--featuretest="):
			_feature_test(a.substr(14))
			return
		if a == "--autotest":
			autotest = true
		elif a.begins_with("--shots="):
			shot_dir = a.substr(8)
		elif a.begins_with("--ailevels="):
			auto_levels = Array(a.substr(11).split(",")).map(func(x): return int(x))
		elif a.begins_with("--until="):
			auto_until = float(a.substr(8))
		elif a.begins_with("--map="):
			auto_map = a.substr(6)
		elif a == "--savetest":
			auto_save_test = true
	if autotest:
		sfx.volume_db = -80.0
		for p in sfx.pool:
			p.volume_db = -80.0
		start_game({
			"players": [{"type": "human", "name": "Testeur"}, {"type": "ai", "name": "IA Rouge", "level": auto_levels[0]},
				{"type": "ai", "name": "IA Verte", "level": auto_levels[1]}, {"type": "ai", "name": "IA Jaune", "level": auto_levels[2]}],
			"turn_time": 0.0, "rich": false, "reveal": true, "speed": 1.0, "map": auto_map, "seed": D.MAP_SEED})
		edge_scroll = false
		if shot_dir != "":
			for b in game.buildings:
				if b.pid == 1 and b.type == "towncenter":
					ctrl.focus(b.center + Vector2(2, 2))
	else:
		show_menu()


func _cleanup_game() -> void:
	if hud != null:
		hud.queue_free()
		hud = null
	if game != null:
		game.queue_free()
		game = null
	ctrl = null
	cam = null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func show_menu() -> void:
	_cleanup_game()
	if menu_layer != null:
		menu_layer.queue_free()
	menu_layer = CanvasLayer.new()
	add_child(menu_layer)
	var menu = Menu.new()
	menu.main = self
	menu_layer.add_child(menu)
	state = "menu"


func set_language(code: String) -> void:
	L.set_lang(code)
	theme = UiTheme.make()
	show_menu()


func start_game(s: Dictionary, save := {}) -> void:
	_cleanup_game()
	if menu_layer != null:
		menu_layer.queue_free()
		menu_layer = null
	game = Game.new()
	game.sfx = sfx
	add_child(game)
	game.setup(s, save)
	cam = Camera2D.new()
	game.add_child(cam)
	cam.make_current()
	ctrl = Controller.new()
	ctrl.game = game
	ctrl.main = self
	ctrl.cam = cam
	game.add_child(ctrl)
	hud = Hud.new()
	hud.game = game
	hud.main = self
	hud.ctrl = ctrl
	ctrl.hud = hud
	add_child(hud)
	hud.build()
	game.notify.connect(hud.on_notify)
	game.game_over.connect(_on_game_over)
	turn_time = s["turn_time"]
	speed = s["speed"]
	hotseat = game.humans.size() > 1
	var first: int = game.humans[0] if game.humans.size() > 0 else game.active[0]
	if not save.is_empty():
		first = int(save.get("viewer", first))
		hotseat = bool(save.get("hotseat", hotseat))
		turn_left = float(save.get("turn_left", turn_time))
	game.set_viewer(first)
	ctrl.focus_home()
	if hotseat:
		state = "transition"
		hud.show_transition(first)
	else:
		state = "playing"
		if save.is_empty():
			hud.show_msg(L.t("Bonne chance, %s !") % game.players[game.viewer].name, Color(0.95, 0.85, 0.55))
		else:
			hud.show_msg(L.t("Partie chargée"), Color(0.8, 0.95, 0.7))


# ------------------------------------------------------------------ sauvegarde

func can_save() -> bool:
	return game != null and (state == "playing" or state == "paused")


func save_game(slot: String) -> bool:
	if not can_save():
		return false
	_save_view()
	var ok: bool = SaveGame.write(self, slot)
	if hud != null:
		hud.show_msg(L.t("Partie sauvegardée") if ok else L.t("Échec de la sauvegarde"), Color(0.8, 0.95, 0.7) if ok else Color(1, 0.5, 0.4))
	return ok


func load_game(slot: String) -> bool:
	var v: Dictionary = SaveGame.read(slot)
	if v.is_empty():
		if hud != null:
			hud.show_msg(L.t("Aucune sauvegarde à charger"), Color(1, 0.5, 0.4))
		return false
	var data: Dictionary = v["data"]
	start_game(data["settings"], data)
	return true


func quick_save() -> void:
	save_game(SaveGame.QUICK)


func quick_load() -> void:
	load_game(SaveGame.QUICK)


func _process(delta: float) -> void:
	if game == null:
		return
	if state == "playing":
		if autotest:
			_autotest_step()
			return
		var dt := minf(delta, 0.1) * speed
		while dt > 0.0001:
			var st := minf(dt, 0.05)
			game.step(st)
			dt -= st
		if hotseat:
			if game.players[game.viewer].defeated:
				end_turn()
			elif turn_time > 0.0:
				turn_left -= delta
				if turn_left <= 0.0:
					end_turn()


func request_end_turn() -> void:
	if hotseat and state == "playing":
		end_turn()


func _alive_humans() -> Array:
	return game.humans.filter(func(pid): return not game.players[pid].defeated)


func _save_view() -> void:
	var pl = game.players[game.viewer]
	pl.cam = cam.position
	pl.zoom = cam.zoom.x


func end_turn() -> void:
	if not hotseat:
		return
	_save_view()
	ctrl.cancel_modes()
	var hs := _alive_humans()
	if hs.size() <= 1:
		hotseat = false
		if hs.size() == 1 and hs[0] != game.viewer:
			game.set_viewer(hs[0])
			ctrl.focus_home()
		return
	var idx: int = game.humans.find(game.viewer)
	var next: int = hs[0]
	for k in range(1, game.humans.size() + 1):
		var cand: int = game.humans[(idx + k) % game.humans.size()]
		if not game.players[cand].defeated:
			next = cand
			break
	state = "transition"
	hud.show_transition(next)
	sfx.play("trained")


func begin_turn(pid: int) -> void:
	game.set_viewer(pid)
	var pl = game.players[pid]
	pl.report = {"lost_u": 0, "lost_b": 0, "attacked": 0}
	ctrl.focus_home()
	turn_left = turn_time
	hud.hide_transition()
	hud.on_selection_changed()
	state = "playing"
	sfx.play("select")


func toggle_pause() -> void:
	if state == "playing":
		state = "paused"
		hud.show_pause(true)
	elif state == "paused":
		state = "playing"
		hud.show_pause(false)


func _on_game_over(winner: int) -> void:
	state = "over"
	if autotest:
		print("FIN DE PARTIE : vainqueur = ", winner, " à t=", int(game.time))
		_autotest_report()
		get_tree().quit()
		return
	hud.show_end(winner)
	sfx.play("age" if winner >= 0 and not game.players[winner].is_ai else "collapse")


# ------------------------------------------------------------------ test automatique

func _autotest_step() -> void:
	# 2 secondes de jeu par image
	var t0 := Time.get_ticks_usec()
	for i in 40:
		game.step(0.05)
		if state != "playing":
			return
	auto_ms = (Time.get_ticks_usec() - t0) / 40000.0
	auto_report_t -= 2.0
	if auto_report_t <= 0.0:
		auto_report_t = 60.0
		_autotest_report()
	if shot_dir != "":
		for t in [6.0, 300.0, 700.0, 1000.0]:
			if game.time >= t and not shots_done.has(t):
				shots_done[t] = true
				_shot("t%04d" % int(t))
	if auto_save_test and game.time >= 300.0 and not shots_done.has("save"):
		shots_done["save"] = true
		var before := _summary()
		save_game("autotest")
		load_game("autotest")
		var after := _summary()
		print("SAVETEST avant : ", before)
		print("SAVETEST après : ", after)
		print("SAVETEST ", "OK" if before == after else "ÉCHEC")
		return
	if game.time >= auto_until:
		_autotest_report()
		print("AUTOTEST OK")
		get_tree().quit()


func _summary() -> String:
	var garr := 0
	for b in game.buildings:
		garr += b.garrison.size()
	var out := "t=%d u=%d b=%d r=%d g=%d next=%d" % [int(game.time), game.units.size(), game.buildings.size(), game.resources.size(), garr, game.next_id]
	for pid in game.active:
		var pl = game.players[pid]
		out += " P%d:%d/%d/%d/%d a%d t%d" % [pid, int(pl.res["food"]), int(pl.res["wood"]), int(pl.res["gold"]), int(pl.res["stone"]), pl.age, pl.techs.size()]
	return out


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(shot_dir.path_join(name + ".png"))
	print("capture : ", name)


func _autotest_report() -> void:
	var line := "t=%4d s %.2f ms/pas unités=%d |" % [int(game.time), auto_ms, game.units.size()]
	for pid in game.active:
		var pl = game.players[pid]
		var v := 0
		var a := 0
		var jobs := {}
		for u in game.units:
			if not u.dead and u.pid == pid:
				if u.type == "villager":
					v += 1
					var j: String = u.state
					if u.state == "gather" and game.alive(u.target):
						j = u.target.type
					jobs[j] = jobs.get(j, 0) + 1
				else:
					a += 1
		var b := 0
		for bb in game.buildings:
			if not bb.dead and bb.pid == pid:
				b += 1
		line += " P%d âge%d vil%d arm%d bât%d pop%d/%d F%d B%d O%d P%d%s |" % [pid, pl.age, v, a, b, pl.pop, pl.pop_cap,
			int(pl.res["food"]), int(pl.res["wood"]), int(pl.res["gold"]), int(pl.res["stone"]), " MORT" if pl.defeated else ""]
		if pid != 0:
			line += str(jobs) + " |"
	print(line)


# ------------------------------------------------------------------ test d'interface scripté

func _snap(dir: String, name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("capture : ", name)


func _key_ev(k: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	e.shift_pressed = shift
	Input.parse_input_event(e)
	await get_tree().process_frame
	var r := e.duplicate()
	r.pressed = false
	Input.parse_input_event(r)
	await get_tree().process_frame


func _mouse_ev(btn: MouseButton, pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = btn
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	Input.parse_input_event(e)
	await get_tree().process_frame


func _to_screen(tile: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * Vector2((tile.x - tile.y) * 32.0, (tile.x + tile.y) * 16.0)


func _ui_test(dir: String) -> void:
	sfx.volume_db = -80.0
	for p in sfx.pool:
		p.volume_db = -80.0
	edge_scroll = false
	start_game({"players": [{"type": "human", "name": "Alice"}, {"type": "human", "name": "Bruno"},
		{"type": "ai", "name": "IA Verte"}, {"type": "closed", "name": "x"}],
		"turn_time": 60.0, "rich": false, "reveal": false, "speed": 1.0})
	await _snap(dir, "u1_transition")
	hud.transition.get_child(0).get_child(0).get_child(0).get_child(2).emit_signal("pressed")
	var tc = null
	for b in game.buildings:
		if b.pid == 0 and b.type == "towncenter":
			tc = b
	# sélection par rectangle autour de l'hôtel de ville
	var a := _to_screen(tc.center + Vector2(-5, -5)) + Vector2(-260, -60)
	var b2 := _to_screen(tc.center + Vector2(5, 5)) + Vector2(260, 40)
	await _mouse_ev(MOUSE_BUTTON_LEFT, a, true)
	var m := InputEventMouseMotion.new()
	m.position = b2
	m.relative = b2 - a
	Input.parse_input_event(m)
	await get_tree().process_frame
	await _mouse_ev(MOUSE_BUTTON_LEFT, b2, false)
	print("sélection : ", ctrl.sel().size(), " entités")
	await _snap(dir, "u2_selection")
	# construire une maison : Q (éco) puis Q (maison)
	await _key_ev(KEY_Q)
	await _snap(dir, "u3_build_menu")
	await _key_ev(KEY_Q)
	print("mode placement : ", ctrl.place_type)
	var spot := Vector2i(int(tc.center.x) + 4, int(tc.center.y) - 1)
	var placed := false
	for dy in range(-3, 4):
		for dx in range(0, 6):
			if not placed and game.can_place("house", spot.x + dx, spot.y + dy, 0, true):
				var tile := Vector2(spot.x + dx + 1.0, spot.y + dy + 1.0)
				await _mouse_ev(MOUSE_BUTTON_LEFT, _to_screen(tile), true)
				await _mouse_ev(MOUSE_BUTTON_LEFT, _to_screen(tile), false)
				placed = true
	print("maison placée : ", placed, "  fondations : ", game.buildings.filter(func(x): return x.pid == 0 and not x.built).size())
	for i in 120:
		game.step(0.05)
	await _snap(dir, "u4_building")
	# sélectionner l'hôtel de ville (clic) et former 2 villageois
	ctrl.set_selection([tc])
	await _key_ev(KEY_Q)
	await _key_ev(KEY_Q)
	print("file HDV : ", tc.queue.size())
	await _snap(dir, "u5_towncenter")
	# clic droit sur l'or avec un villageois
	var vill = null
	for u in game.units:
		if u.pid == 0 and u.type == "villager":
			vill = u
	var gold = game.nearest_resource("gold", tc.center, 30.0, 0, vill)
	ctrl.set_selection([vill])
	ctrl.command_at(gold.center, gold)
	for i in 400:
		game.step(0.05)
	print("état villageois : ", vill.state, " porte ", vill.carry, " or joueur : ", game.players[0].res["gold"])
	await _snap(dir, "u6_gather")
	# fin du tour (Entrée) -> transition vers Bruno
	await _key_ev(KEY_ENTER)
	print("état après Entrée : ", state, "  prochain : ", hud.trans_pid)
	await _snap(dir, "u7_transition_bruno")
	begin_turn(hud.trans_pid)
	await _snap(dir, "u8_bruno")
	print("UITEST OK")
	get_tree().quit()


## Test des fonctions : murs en glisser-déposer, garnison, cloche, réensemencement, sauvegarde.
func _feature_test(dir: String) -> void:
	sfx.volume_db = -80.0
	for p in sfx.pool:
		p.volume_db = -80.0
	edge_scroll = false
	start_game({"players": [{"type": "human", "name": "Alice"}, {"type": "ai", "name": "IA", "level": 0},
		{"type": "closed", "name": "x"}, {"type": "closed", "name": "x"}],
		"turn_time": 0.0, "rich": true, "reveal": true, "speed": 1.0, "map": "river", "seed": D.MAP_SEED})
	var ok := true
	var tc = null
	for b in game.buildings:
		if b.pid == 0 and b.type == "towncenter":
			tc = b
	var vills: Array = game.units.filter(func(u): return u.pid == 0 and u.type == "villager")
	# --- palissade glissée : ligne libre de 7 cases sous l'hôtel de ville
	var row := -1
	for dy in range(6, 14):
		var free := true
		for dx in range(-2, 5):
			if not game.can_place("palisade", tc.tx + dx, tc.ty + dy, 0, true):
				free = false
		if free:
			row = tc.ty + dy
			break
	ctrl.set_selection(vills)
	ctrl.start_place("palisade")
	var a := _to_screen(Vector2(tc.tx - 2 + 0.5, row + 0.5))
	var b2 := _to_screen(Vector2(tc.tx + 4 + 0.5, row + 0.5))
	await _mouse_ev(MOUSE_BUTTON_LEFT, a, true)
	Input.warp_mouse(b2)
	var m := InputEventMouseMotion.new()
	m.position = b2
	m.global_position = b2
	Input.parse_input_event(m)
	for i in 3:
		await get_tree().process_frame
	await _snap(dir, "f1_wall_drag")
	await _mouse_ev(MOUSE_BUTTON_LEFT, b2, false)
	var walls: Array = game.buildings.filter(func(x): return x.type == "palisade" and x.pid == 0)
	print("palissades posées : ", walls.size(), "  file du villageois 0 : ", vills[0].build_queue.size() + 1)
	ok = ok and walls.size() == 7
	for i in 900:
		game.step(0.05)
	var built: int = walls.filter(func(x): return x.built).size()
	print("palissades construites : ", built)
	await _snap(dir, "f2_wall_built")
	# --- garnison au clic droit
	var scout = game.units.filter(func(u): return u.pid == 0 and u.type == "scout")[0]
	for u in vills:
		u.stop_all()
		u.carry = 0.0
	ctrl.set_selection([scout, vills[0], vills[1]])
	ctrl.command_at(tc.center, tc)
	for i in 300:
		game.step(0.05)
	print("garnison HDV : ", tc.garrison.size(), " / ", tc.garrison_cap(), "  unités sur la carte : ", game.units.filter(func(u): return u.pid == 0).size())
	ok = ok and tc.garrison.size() == 2 and scout.garrisoned == null
	ctrl.set_selection([tc])
	await _snap(dir, "f3_garrison")
	# --- sauvegarde / chargement avec garnison
	save_game("featuretest")
	load_game("featuretest")
	for b in game.buildings:
		if b.pid == 0 and b.type == "towncenter":
			tc = b
	print("garnison après chargement : ", tc.garrison.size())
	ok = ok and tc.garrison.size() == 2
	# --- libérer la garnison
	game.eject(tc)
	game.step(0.05)
	print("garnison après libération : ", tc.garrison.size(), "  unités sur la carte : ", game.units.filter(func(u): return u.pid == 0).size())
	ok = ok and tc.garrison.is_empty()
	# --- cloche : les villageois récoltent, se réfugient puis reprennent
	vills = game.units.filter(func(u): return u.pid == 0 and u.type == "villager")
	var wood = game.nearest_resource("tree", tc.center, 40.0, 0, vills[0])
	for u in vills:
		u.order_gather(wood)
	for i in 200:
		game.step(0.05)
	print("avant cloche : ", vills.map(func(u): return [u.state, u.target.type if game.alive(u.target) else "-"]))
	var n_in: int = game.ring_bell(0)
	print("reprise prévue : ", vills.map(func(u): return u.resume.type if game.alive(u.resume) else "-"))
	for i in 300:
		game.step(0.05)
	print("cloche : ", n_in, " villageois appelés, ", tc.garrison.size(), " à l'abri")
	ok = ok and tc.garrison.size() == vills.size()
	ctrl.set_selection([tc])
	await _snap(dir, "f4_bell")
	var had_task: int = vills.filter(func(u): return game.alive(u.resume)).size()
	game.end_bell(0)
	game.step(0.05)
	print("après alerte : ", vills.map(func(u): return [u.state, u.target.type if game.alive(u.target) else "-"]))
	var back: int = vills.filter(func(u): return u.state == "gather" or u.state == "return").size()
	print("fin d'alerte : ", back, " / ", had_task, " reprennent leur tâche")
	ok = ok and back == had_task and had_task > 0
	# --- réensemencement automatique
	var fx := -1
	var fy := -1
	for dy in range(-8, 9):
		for dx in range(-9, 9):
			if fx < 0 and game.can_place("farm", tc.tx + dx, tc.ty + dy, 0, true):
				fx = tc.tx + dx
				fy = tc.ty + dy
	var farm = game._make_building("farm", 0, fx, fy, true)
	farm.amount = 4.0
	var wood_before: float = game.players[0].res["wood"]
	vills[0].order_gather(farm)
	for i in 600:
		game.step(0.05)
	var nf = null
	for b in game.buildings:
		if b.type == "farm" and b.tx == fx and b.ty == fy and not b.dead:
			nf = b
	print("ferme réensemencée : ", nf != null and nf != farm, "  bois dépensé : ", int(wood_before - game.players[0].res["wood"]),
		"  fermier : ", vills[0].state, " sur ", vills[0].target.type if game.alive(vills[0].target) else "-")
	ok = ok and nf != null and nf != farm and vills[0].target == nf
	print("FEATURETEST ", "OK" if ok else "ÉCHEC")
	toggle_pause()
	hud.show_saves(false)
	await _snap(dir, "f5_saves")
	get_tree().quit()
