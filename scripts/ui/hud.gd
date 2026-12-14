extends CanvasLayer
## Interface en jeu : ressources, commandes, sélection, minimap, tours, menus.

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const Art = preload("res://scripts/art.gd")
const CmdButton = preload("res://scripts/ui/cmd_button.gd")
const InfoPanel = preload("res://scripts/ui/info_panel.gd")
const Minimap = preload("res://scripts/ui/minimap.gd")
const IconRect = preload("res://scripts/ui/icon_rect.gd")
const UiTheme = preload("res://scripts/ui/ui_theme.gd")
const SavePanel = preload("res://scripts/ui/save_panel.gd")

var game
var main
var ctrl

var root: Control
var res_labels := {}
var pop_label: Label
var age_label: Label
var turn_box: HBoxContainer
var turn_label: Label
var timer_label: Label
var end_turn_btn: Button
var idle_btn: Button
var cmd_buttons: Array = []
var info
var minimap
var msg_box: VBoxContainer
var mode := "main"
var cmds: Array = []
var refresh_t := 0.0

var transition: Control
var trans_title: Label
var trans_body: Label
var trans_pid := -1
var pause_menu: Control
var end_screen: Control
var end_title: Label
var end_stats: Label
var help_panel: Control


func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = main.theme
	add_child(root)
	_build_top()
	_build_bottom()
	msg_box = VBoxContainer.new()
	msg_box.position = Vector2(14, 56)
	msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg_box)
	_build_transition()
	_build_pause()
	_build_end()
	_build_help()
	minimap.build_base()
	refresh_commands()


func _build_top() -> void:
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 46
	top.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.12, 0.085, 0.055, 0.97), UiTheme.GOLD.darkened(0.2), 2, 0, 10))
	root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	top.add_child(hb)
	for r in D.RES:
		var ic := IconRect.new()
		ic.kind = "res"
		ic.id = r
		ic.custom_minimum_size = Vector2(30, 30)
		ic.tooltip_text = D.res_name(r)
		hb.add_child(ic)
		var l := Label.new()
		l.custom_minimum_size = Vector2(64, 0)
		l.add_theme_font_size_override("font_size", 18)
		l.tooltip_text = D.res_name(r)
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		hb.add_child(l)
		res_labels[r] = l
	var ip := IconRect.new()
	ip.id = "pop"
	ip.custom_minimum_size = Vector2(30, 30)
	ip.tooltip_text = L.t("Population")
	hb.add_child(ip)
	pop_label = Label.new()
	pop_label.custom_minimum_size = Vector2(80, 0)
	pop_label.add_theme_font_size_override("font_size", 18)
	hb.add_child(pop_label)
	var ia := IconRect.new()
	ia.id = "age"
	ia.custom_minimum_size = Vector2(30, 30)
	hb.add_child(ia)
	age_label = Label.new()
	age_label.add_theme_font_size_override("font_size", 17)
	age_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	hb.add_child(age_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sp)
	idle_btn = Button.new()
	idle_btn.text = L.t("Inactifs : %d") % 0
	idle_btn.focus_mode = Control.FOCUS_NONE
	idle_btn.tooltip_text = L.t("Sélectionner un villageois inactif") + "  [.]"
	idle_btn.pressed.connect(func(): ctrl.select_idle_villager())
	hb.add_child(idle_btn)
	turn_box = HBoxContainer.new()
	turn_box.add_theme_constant_override("separation", 8)
	hb.add_child(turn_box)
	turn_label = Label.new()
	turn_label.add_theme_font_size_override("font_size", 17)
	turn_box.add_child(turn_label)
	var it := IconRect.new()
	it.id = "time"
	it.custom_minimum_size = Vector2(26, 26)
	turn_box.add_child(it)
	timer_label = Label.new()
	timer_label.custom_minimum_size = Vector2(56, 0)
	timer_label.add_theme_font_size_override("font_size", 18)
	turn_box.add_child(timer_label)
	end_turn_btn = Button.new()
	end_turn_btn.text = L.t("Fin du tour")
	end_turn_btn.focus_mode = Control.FOCUS_NONE
	end_turn_btn.tooltip_text = L.t("Passer la main au joueur suivant") + "  [" + L.t("Entrée") + "]"
	end_turn_btn.pressed.connect(func(): main.request_end_turn())
	turn_box.add_child(end_turn_btn)
	var menu_btn := Button.new()
	menu_btn.text = L.t("Menu")
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.tooltip_text = L.t("Pause") + "  [" + L.t("Échap") + " / F10]"
	menu_btn.pressed.connect(func(): main.toggle_pause())
	hb.add_child(menu_btn)


func _build_bottom() -> void:
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -214
	bottom.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.12, 0.085, 0.055, 0.97), UiTheme.GOLD.darkened(0.2), 2, 0, 8))
	root.add_child(bottom)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	bottom.add_child(hb)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(grid)
	for i in 15:
		var b := CmdButton.new()
		b.slot = i
		b.hud = self
		b.pressed.connect(_on_cmd.bind(i))
		grid.add_child(b)
		cmd_buttons.append(b)
	info = InfoPanel.new()
	info.hud = self
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)
	minimap = Minimap.new()
	minimap.hud = self
	minimap.custom_minimum_size = Vector2(360, 196)
	hb.add_child(minimap)


func _overlay(alpha := 0.88) -> Control:
	var c := ColorRect.new()
	c.color = Color(0.03, 0.02, 0.015, alpha)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.visible = false
	root.add_child(c)
	return c


func _center_panel(parent: Control, w: float) -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(w, 0)
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	pc.add_child(vb)
	return vb


func _title(text: String, sz := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	return b


func _build_transition() -> void:
	transition = _overlay(1.0)
	var vb := _center_panel(transition, 560)
	trans_title = _title("…", 34)
	vb.add_child(trans_title)
	trans_body = Label.new()
	trans_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trans_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trans_body.add_theme_font_size_override("font_size", 17)
	vb.add_child(trans_body)
	var b := _button(L.t("Commencer mon tour"), func(): main.begin_turn(trans_pid))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(b)


func _build_pause() -> void:
	pause_menu = _overlay(0.7)
	var vb := _center_panel(pause_menu, 380)
	vb.add_child(_title(L.t("Pause"), 32))
	for item in [[L.t("Reprendre"), func(): main.toggle_pause()], [L.t("Sauvegarder"), func(): show_saves(true)],
			[L.t("Charger"), func(): show_saves(false)], [L.t("Commandes"), func(): toggle_help()],
			[L.t("Quitter vers le menu"), func(): main.show_menu()], [L.t("Quitter le jeu"), func(): main.get_tree().quit()]]:
		var b := _button(item[0], item[1])
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vb.add_child(b)


func _build_end() -> void:
	end_screen = _overlay(0.85)
	var vb := _center_panel(end_screen, 640)
	end_title = _title("", 40)
	vb.add_child(end_title)
	end_stats = Label.new()
	end_stats.add_theme_font_size_override("font_size", 16)
	if not L.is_cjk():
		var mono := SystemFont.new()
		mono.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
		end_stats.add_theme_font_override("font", mono)
	end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(end_stats)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	hb.add_child(_button(L.t("Continuer à regarder"), _continue_watching))
	hb.add_child(_button(L.t("Menu principal"), func(): main.show_menu()))


func _build_help() -> void:
	help_panel = _overlay(0.75)
	help_panel.z_index = 5
	var vb := _center_panel(help_panel, 900)
	vb.add_child(_title(L.t("Commandes"), 28))
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 15)
	l.text = L.t("@help_game") + "\n\n" + L.t("@help_more")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(860, 0)
	vb.add_child(l)
	var b := _button(L.t("Fermer"), func(): toggle_help())
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(b)


# ------------------------------------------------------------------ mise à jour

func player_color() -> Color:
	if game == null:
		return Color.WHITE
	return game.players[game.viewer].color


func selection() -> Array:
	return ctrl.sel() if ctrl != null else []


func _process(dt: float) -> void:
	if game == null:
		return
	refresh_t -= dt
	if refresh_t <= 0.0:
		refresh_t = 0.15
		_refresh_top()
		refresh_commands()
		info.queue_redraw()


func _refresh_top() -> void:
	var pl = game.players[game.viewer]
	for r in D.RES:
		res_labels[r].text = str(int(pl.res[r]))
	pop_label.text = "%d / %d" % [pl.pop, pl.pop_cap]
	pop_label.add_theme_color_override("font_color", Color(1, 0.45, 0.35) if pl.pop >= pl.pop_cap else Color(0.96, 0.9, 0.74))
	var age_txt: String = D.age_name(pl.age)
	for t in ["feudal", "castle"]:
		if pl.researching.has(t):
			age_txt += "  " + L.t("(évolution…)")
	age_label.text = age_txt
	var idle := 0
	for u in game.units:
		if not u.dead and u.pid == game.viewer and u.type == "villager" and u.state == "idle":
			idle += 1
	idle_btn.text = L.t("Inactifs : %d") % idle
	turn_box.visible = main.hotseat
	if main.hotseat:
		turn_label.text = pl.name
		turn_label.add_theme_color_override("font_color", pl.color.lightened(0.35))
		if main.turn_time > 0:
			var s := maxi(0, ceili(main.turn_left))
			timer_label.text = "%d:%02d" % [s / 60, s % 60]
			timer_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if s <= 10 else Color(0.96, 0.9, 0.74))
		else:
			timer_label.text = "∞"


func on_selection_changed() -> void:
	mode = "main"
	refresh_commands()
	if info:
		info.queue_redraw()


func set_mode(m: String) -> void:
	mode = m
	refresh_commands()


func refresh_commands() -> void:
	if game == null:
		return
	cmds = _build_commands()
	for i in 15:
		var c = cmds[i]
		var en := true
		if c != null and c.has("check"):
			var e: String = c["check"].call()
			c["err"] = e
			en = e == ""
		cmd_buttons[i].set_data(c, en)


func _build_commands() -> Array:
	var list := []
	list.resize(15)
	var s := selection()
	if s.is_empty():
		mode = "main"
		return list
	var first = s[0]
	if first.pid != game.viewer:
		return list
	var pl = game.players[game.viewer]
	if first.kind == "unit":
		var has_vill := false
		for e in s:
			if e.kind == "unit" and e.type == "villager":
				has_vill = true
		if has_vill:
			if mode == "build_eco" or mode == "build_mil":
				var arr: Array = D.BUILD_ECO if mode == "build_eco" else D.BUILD_MIL
				for i in arr.size():
					list[i] = _bcmd(arr[i])
				list[14] = {"icon": ["cmd", "back"], "name": L.t("Retour"), "desc": "", "act": func(): set_mode("main")}
				return list
			list[0] = {"icon": ["cmd", "eco"], "name": L.t("Bâtiments économiques"), "desc": L.t("Maisons, moulin, camps, fermes, hôtel de ville."), "act": func(): set_mode("build_eco")}
			list[1] = {"icon": ["cmd", "mil"], "name": L.t("Bâtiments militaires"), "desc": L.t("Caserne, archerie, écurie, forge, défenses…"), "act": func(): set_mode("build_mil")}
		else:
			list[0] = {"icon": ["cmd", "amove"], "name": L.t("Attaque-déplacement"), "desc": L.t("Puis clic gauche sur la carte : les unités attaquent tout ennemi rencontré."), "act": func(): ctrl.start_amove()}
		list[10] = {"icon": ["cmd", "stop"], "name": L.t("Stop"), "desc": L.t("Arrêter l'action en cours."), "act": _act_stop}
		list[14] = {"icon": ["cmd", "delete"], "name": L.t("Supprimer"), "desc": L.t("Supprimer la sélection (Suppr)."), "act": func(): ctrl.delete_selected()}
		return list
	if first.kind == "building":
		var b = first
		if b.built:
			var i := 0
			for t in b.st.get("trains", []):
				list[i] = _ucmd(b, t)
				i += 1
			var j := 5
			for t in b.st.get("research", []):
				if pl.techs.has(t):
					continue
				if j < 12:
					list[j] = _tcmd(b, t)
					j += 1
			if b.type == "towncenter":
				if pl.bell:
					list[12] = {"icon": ["cmd", "bell_off"], "name": L.t("Fin de l'alerte"), "desc": L.t("Les villageois sortent et reprennent leur travail."), "act": _act_bell.bind(false)}
				else:
					list[12] = {"icon": ["cmd", "bell"], "name": L.t("Sonner la cloche"), "desc": L.t("Les villageois proches se réfugient dans l'hôtel de ville, les tours et le château."), "act": _act_bell.bind(true)}
			if b.type == "mill":
				var on: bool = pl.auto_reseed
				list[12] = {"icon": ["cmd", "reseed" if on else "reseed_off"],
					"name": L.t("Réensemencement auto : activé") if on else L.t("Réensemencement auto : désactivé"),
					"desc": L.t("Une ferme épuisée est automatiquement replantée (60 bois) et son fermier reprend le travail."),
					"act": func(): pl.auto_reseed = not pl.auto_reseed}
			if not b.garrison.is_empty():
				list[13] = {"icon": ["cmd", "ungarrison"], "name": L.t("Libérer la garnison"), "desc": L.t("Faire sortir toutes les unités abritées."), "act": _act_ungarrison.bind(b)}
		list[14] = {"icon": ["cmd", "delete"], "name": L.t("Supprimer le bâtiment"), "desc": L.t("Les fondations non commencées sont remboursées."), "act": func(): ctrl.delete_selected()}
	return list


func _bcmd(type: String) -> Dictionary:
	var def: Dictionary = D.BUILDINGS[type]
	return {"icon": ["building", type], "name": L.t(def["name"]), "cost": def["cost"], "desc": L.t(def["desc"]),
		"check": game.build_error.bind(game.viewer, type), "act": _act_build.bind(type)}


func _ucmd(b, type: String) -> Dictionary:
	var def: Dictionary = game.players[b.pid].ustats[type]
	var desc: String = L.t(def["desc"]) + "\n" + L.t("PV %d  •  Attaque %d  •  Armure %d/%d") % [int(def["hp"]), int(def["atk"]), int(def["am"]), int(def["ap"])]
	if def["range"] > 0:
		desc += "  •  " + L.t("Portée %d") % int(def["range"])
	desc += "\n" + L.t("(Maj+clic : 5 unités)")
	return {"icon": ["unit", type], "name": L.t(def["name"]), "cost": def["cost"], "desc": desc,
		"check": _check_unit.bind(b, type), "act": _act_train.bind(b, type)}


func _tcmd(b, t: String) -> Dictionary:
	var def: Dictionary = D.TECHS[t]
	return {"icon": ["tech", t], "name": L.t(def["name"]), "cost": def["cost"], "desc": L.t(def["desc"]) + "\n" + L.t("Durée : %d s") % int(def["time"]),
		"check": game.tech_error.bind(b, t), "act": _act_tech.bind(b, t)}


func _act_bell(on: bool) -> void:
	if on:
		var cnt: int = game.ring_bell(game.viewer)
		show_msg(L.t("La cloche sonne : %d villageois se mettent à l'abri") % cnt, Color(1, 0.8, 0.4))
		main.sfx.play("alert")
	else:
		game.end_bell(game.viewer)
		show_msg(L.t("Fin de l'alerte : retour au travail"), Color(0.8, 0.95, 0.7))
		main.sfx.play("click")


func _act_ungarrison(b) -> void:
	var cnt: int = game.eject(b)
	show_msg(L.t("%d unité(s) quittent la garnison") % cnt, Color(0.8, 0.9, 1))
	main.sfx.play("click")


func _act_stop() -> void:
	for u in ctrl.own_units():
		u.stop_all()


func _act_build(type: String) -> void:
	var e: String = game.build_error(game.viewer, type)
	if e != "":
		show_msg(e, Color(1, 0.5, 0.4))
		main.sfx.play("error")
	else:
		ctrl.start_place(type)


func _check_unit(b, type: String) -> String:
	var pl = game.players[b.pid]
	var def: Dictionary = pl.ustats[type]
	if pl.age < def["age"]:
		return D.age_req(def["age"])
	if not game.can_afford(pl, def["cost"]):
		return L.t("Ressources insuffisantes")
	return ""


func _act_train(b, type: String) -> void:
	var cnt := 5 if Input.is_key_pressed(KEY_SHIFT) else 1
	for k in cnt:
		var e: String = game.queue_unit(b, type)
		if e != "":
			if k == 0:
				show_msg(e, Color(1, 0.5, 0.4))
				main.sfx.play("error")
			return
	main.sfx.play("click")


func _act_tech(b, t: String) -> void:
	var e: String = game.queue_tech(b, t)
	if e != "":
		show_msg(e, Color(1, 0.5, 0.4))
		main.sfx.play("error")
	else:
		main.sfx.play("click")


func _continue_watching() -> void:
	end_screen.visible = false
	main.state = "playing"


func _on_cmd(i: int) -> void:
	if main.state != "playing":
		return
	if i >= cmds.size() or cmds[i] == null:
		return
	cmds[i]["act"].call()
	refresh_commands()


func hotkey(k: int) -> bool:
	var idx: int = D.KEYCODES.find(k)
	if idx < 0:
		return false
	if idx < cmds.size() and cmds[idx] != null:
		_on_cmd(idx)
		return true
	return false


# ------------------------------------------------------------------ messages

func show_msg(text: String, col := Color(0.96, 0.9, 0.74)) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	msg_box.add_child(l)
	while msg_box.get_child_count() > 6:
		msg_box.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


func on_notify(pid: int, text: String, col: Color) -> void:
	if pid == -1 or pid == game.viewer:
		show_msg(text, col)


# ------------------------------------------------------------------ écrans

func show_transition(pid: int) -> void:
	trans_pid = pid
	var pl = game.players[pid]
	trans_title.text = L.t("Au tour de %s") % pl.name
	trans_title.add_theme_color_override("font_color", pl.color.lightened(0.3))
	var r: Dictionary = pl.report
	var lines := []
	if r["attacked"] > 0:
		lines.append("⚔ " + L.t("Vous avez été attaqué pendant votre absence !"))
	if r["lost_u"] > 0:
		lines.append(L.t("Unités perdues : %d") % r["lost_u"])
	if r["lost_b"] > 0:
		lines.append(L.t("Bâtiments perdus : %d") % r["lost_b"])
	if lines.is_empty():
		lines.append(L.t("Rien à signaler depuis votre dernier tour."))
	lines.append("")
	lines.append(L.t("Les autres joueurs ne doivent pas regarder l'écran."))
	if main.turn_time > 0:
		lines.append(L.t("Durée du tour : %d secondes de jeu.") % int(main.turn_time))
	trans_body.text = "\n".join(lines)
	transition.visible = true
	pause_menu.visible = false


func hide_transition() -> void:
	transition.visible = false
	for b in cmd_buttons:
		b.queue_redraw()


func show_pause(v: bool) -> void:
	pause_menu.visible = v
	if not v:
		help_panel.visible = false


func show_saves(saving: bool) -> void:
	var p = SavePanel.new()
	root.add_child(p)
	p.build(main, saving)


func toggle_help() -> void:
	help_panel.visible = not help_panel.visible


func show_end(winner: int) -> void:
	end_screen.visible = true
	transition.visible = false
	if winner >= 0:
		var pl = game.players[winner]
		end_title.text = L.t("Victoire de %s !") % pl.name
		end_title.add_theme_color_override("font_color", pl.color.lightened(0.3))
	else:
		end_title.text = L.t("Défaite…")
		end_title.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3))
	var lines := ["%-16s %8s %8s %8s %8s %10s" % [L.t("Joueur"), L.t("Formées"), L.t("Tuées"), L.t("Pertes"), L.t("Bâtis"), L.t("Récolté")]]
	for pid in game.active:
		var p = game.players[pid]
		var s: Dictionary = p.stats
		lines.append("%-16s %8d %8d %8d %8d %10d" % [p.name.left(16), s["trained"], s["killed"], s["lost"], s["built"], int(s["gathered"])])
	lines.append("")
	lines.append(L.t("Durée : %d min %02d s") % [int(game.time) / 60, int(game.time) % 60])
	end_stats.text = "\n".join(lines)
