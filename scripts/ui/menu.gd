extends Control
## Menu principal : configuration des joueurs (1 à 4, humains en tour par tour ou IA).

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const Art = preload("res://scripts/art.gd")
const SavePanel = preload("res://scripts/ui/save_panel.gd")
const SaveGame = preload("res://scripts/save_game.gd")

var main
var rows: Array = []
var turn_opt: OptionButton
var res_opt: OptionButton
var fog_opt: OptionButton
var speed_opt: OptionButton
var map_opt: OptionButton
var map_desc: Label
var lang_opt: OptionButton
var err_label: Label
var help: Control
var anim_t := 0.0

const TURN_VALUES := [30.0, 45.0, 60.0, 90.0, 120.0, 0.0]
## Choix par joueur : 0 = humain, 1 à 5 = IA (débutant à expert), 6 = fermé.
const AI_LEVELS := ["Débutant", "Facile", "Normale", "Difficile", "Expert"]
const AI_TIPS := [
	"Apprend les bases : économie lente, petites attaques très tardives.",
	"Joue tranquillement, attaque vers 13 minutes avec de petites armées.",
	"Adversaire équilibré : économie correcte, attaques régulières.",
	"Bonne économie, deuxième hôtel de ville, adapte son armée à la vôtre.",
	"Économie optimisée et légère prime de récolte, harcèle vos villageois, attaque tôt.",
]
const CLOSED := 6


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = main.theme
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	cc.add_child(outer)
	var title := Label.new()
	title.text = L.t("ROYAUMES DE FER")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.96, 0.8, 0.42))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.03))
	outer.add_child(title)
	var sub := Label.new()
	sub.text = L.t("Stratégie médiévale en temps réel")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.9, 0.84, 0.7))
	outer.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	outer.add_child(sp)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 0)
	outer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var h := Label.new()
	h.text = L.t("Nouvelle partie")
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(h)

	var defaults := [[_pname(1), 0], [_pname(2), 3], [_pname(3), CLOSED], [_pname(4), CLOSED]]
	for i in 4:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		vb.add_child(hb)
		var sw := ColorRect.new()
		sw.color = D.PCOLORS[i]
		sw.custom_minimum_size = Vector2(28, 28)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(sw)
		var cl := Label.new()
		cl.text = L.t(D.PCOLOR_NAMES[i])
		cl.custom_minimum_size = Vector2(80, 0)
		hb.add_child(cl)
		var le := LineEdit.new()
		le.text = defaults[i][0]
		le.custom_minimum_size = Vector2(260, 34)
		le.max_length = 16
		hb.add_child(le)
		var ob := OptionButton.new()
		ob.add_item(L.t("Humain"))
		for lv in AI_LEVELS.size():
			ob.add_item(L.t("IA") + " — " + L.t(AI_LEVELS[lv]))
			ob.set_item_tooltip(lv + 1, L.t(AI_TIPS[lv]))
		ob.add_item(L.t("Fermé"))
		ob.select(defaults[i][1])
		ob.custom_minimum_size = Vector2(250, 34)
		ob.item_selected.connect(func(_x): _validate())
		hb.add_child(ob)
		rows.append([le, ob])

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var map_items := []
	for m in D.MAPS:
		map_items.append(m[1])
	map_items.append("Carte aléatoire")
	map_opt = _opt(grid, "Carte", map_items, 0)
	for i in D.MAPS.size():
		map_opt.set_item_tooltip(i, L.t(D.MAPS[i][2]))
	map_opt.set_item_tooltip(D.MAPS.size(), L.t("Type de carte et disposition tirés au hasard."))
	map_opt.item_selected.connect(func(_x): _update_map_desc())
	turn_opt = _opt(grid, "Durée d'un tour (joueurs humains)", ["30 s", "45 s", "60 s", "90 s", "120 s", "Illimitée"], 2)
	res_opt = _opt(grid, "Ressources de départ", ["Standard", "Abondantes"], 0)
	fog_opt = _opt(grid, "Exploration", ["Brouillard de guerre", "Carte révélée"], 0)
	speed_opt = _opt(grid, "Vitesse du jeu", ["Normale", "Rapide (x1,5)", "Très rapide (x2)"], 0)
	if main.saved_setup.size() > 0:
		_restore(main.saved_setup)
	map_desc = Label.new()
	map_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_desc.add_theme_font_size_override("font_size", 14)
	map_desc.add_theme_color_override("font_color", Color(0.92, 0.85, 0.65))
	vb.add_child(map_desc)
	_update_map_desc()

	var note := Label.new()
	note.text = L.t("Plusieurs humains : chacun joue à son tour sur cet ordinateur (le temps ne s'écoule que pendant les tours).")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(0.78, 0.72, 0.6))
	vb.add_child(note)
	err_label = Label.new()
	err_label.add_theme_color_override("font_color", Color(1, 0.45, 0.35))
	err_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(err_label)

	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 14)
	vb.add_child(bh)
	var start := Button.new()
	start.text = L.t("Lancer la partie")
	start.custom_minimum_size = Vector2(240, 48)
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(_start)
	bh.add_child(start)
	var lb := Button.new()
	lb.text = L.t("Charger une partie")
	lb.custom_minimum_size = Vector2(200, 48)
	lb.pressed.connect(_show_load)
	bh.add_child(lb)
	var hb2 := Button.new()
	hb2.text = L.t("Commandes")
	hb2.custom_minimum_size = Vector2(160, 48)
	hb2.pressed.connect(func(): help.visible = not help.visible)
	bh.add_child(hb2)
	var q := Button.new()
	q.text = L.t("Quitter")
	q.custom_minimum_size = Vector2(140, 48)
	q.pressed.connect(func(): get_tree().quit())
	bh.add_child(q)
	_build_lang()
	_build_help()
	_validate()


func _build_lang() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hb.offset_left = -330
	hb.offset_right = -20
	hb.offset_top = 16
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 8)
	add_child(hb)
	var l := Label.new()
	l.text = L.t("Langue")
	hb.add_child(l)
	lang_opt = OptionButton.new()
	for it in L.LANGS:
		lang_opt.add_item(it[1])
	lang_opt.select(L.index())
	lang_opt.custom_minimum_size = Vector2(200, 34)
	lang_opt.item_selected.connect(_on_lang)
	hb.add_child(lang_opt)


func _on_lang(idx: int) -> void:
	main.saved_setup = _snapshot()
	main.set_language(L.LANGS[idx][0])


static func _pname(n: int) -> String:
	return L.t("Joueur %d") % n


## Réglages du menu, conservés lors d'un changement de langue ou d'un retour au menu.
func _snapshot() -> Dictionary:
	var names := []
	var types := []
	for i in 4:
		var nm: String = rows[i][0].text.strip_edges()
		names.append("" if nm == _pname(i + 1) else nm)
		types.append(rows[i][1].selected)
	return {"names": names, "types": types, "opts": [map_opt.selected, turn_opt.selected, res_opt.selected, fog_opt.selected, speed_opt.selected]}


func _restore(d: Dictionary) -> void:
	for i in 4:
		if d["names"][i] != "":
			rows[i][0].text = d["names"][i]
		rows[i][1].select(d["types"][i])
	var opts: Array = d["opts"]
	var obs := [map_opt, turn_opt, res_opt, fog_opt, speed_opt]
	if opts.size() != obs.size():
		return
	for i in obs.size():
		obs[i].select(opts[i])


func _update_map_desc() -> void:
	var i := map_opt.selected
	map_desc.text = L.t(D.MAPS[i][2]) if i < D.MAPS.size() else L.t("Type de carte et disposition tirés au hasard.")


func _show_load() -> void:
	var p = SavePanel.new()
	add_child(p)
	p.build(main, false)


func _opt(grid: GridContainer, label: String, items: Array, sel: int) -> OptionButton:
	var l := Label.new()
	l.text = L.t(label)
	grid.add_child(l)
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(L.t(it))
	ob.select(sel)
	ob.custom_minimum_size = Vector2(240, 32)
	grid.add_child(ob)
	return ob


func _build_help() -> void:
	help = PanelContainer.new()
	help.visible = false
	help.set_anchors_preset(Control.PRESET_CENTER)
	add_child(help)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 15)
	l.text = L.t("@help_menu")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(820, 0)
	help.add_child(l)
	help.gui_input.connect(_on_help_input)
	help.resized.connect(func(): help.position = (size - help.size) * 0.5)


func _on_help_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		help.visible = false


func _validate() -> bool:
	var humans := 0
	var total := 0
	for r in rows:
		var t: int = r[1].selected
		if t == 0:
			humans += 1
		if t != CLOSED:
			total += 1
	if humans == 0:
		err_label.text = L.t("Il faut au moins un joueur humain.")
		return false
	if total == 1:
		err_label.text = L.t("Partie solo sans adversaire : mode bac à sable.")
		return true
	err_label.text = ""
	return true


func _start() -> void:
	if not _validate():
		return
	var players := []
	for i in 4:
		var t: int = rows[i][1].selected
		var nm: String = rows[i][0].text.strip_edges()
		if nm == "":
			nm = _pname(i + 1)
		var is_ai := t >= 1 and t < CLOSED
		if is_ai and nm == _pname(i + 1):
			nm = L.t(["Sire Aldric", "Dame Isaure", "Baron Gautier", "Comtesse Mahaut"][i])
		var kind := "human" if t == 0 else ("closed" if t == CLOSED else "ai")
		players.append({"type": kind, "name": nm, "level": t - 1 if is_ai else 0})
	var s := {
		"players": players,
		"turn_time": TURN_VALUES[turn_opt.selected],
		"rich": res_opt.selected == 1,
		"reveal": fog_opt.selected == 1,
		"speed": [1.0, 1.5, 2.0][speed_opt.selected],
		"map": D.MAPS[mini(map_opt.selected, D.MAPS.size() - 1)][0],
		"seed": D.MAP_SEED,
	}
	if map_opt.selected >= D.MAPS.size():
		s["map"] = D.MAPS[randi() % D.MAPS.size()][0]
		s["seed"] = randi() % 1000000
	main.saved_setup = _snapshot()
	main.start_game(s)


func _process(dt: float) -> void:
	anim_t += dt
	queue_redraw()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.09, 0.07, 0.05))
	# ciel dégradé
	for i in 24:
		var f := i / 24.0
		draw_rect(Rect2(0, sz.y * f * 0.6, sz.x, sz.y * 0.6 / 24.0 + 1), Color(0.16, 0.2, 0.3).lerp(Color(0.55, 0.38, 0.25), f))
	# collines
	var hills := PackedVector2Array()
	hills.append(Vector2(0, sz.y))
	for i in 41:
		var x := sz.x * i / 40.0
		hills.append(Vector2(x, sz.y * 0.6 - sin(i * 0.45) * 30.0 - sin(i * 0.17 + 1.0) * 40.0))
	hills.append(Vector2(sz.x, sz.y))
	draw_colored_polygon(hills, Color(0.2, 0.27, 0.13))
	var hills2 := PackedVector2Array()
	hills2.append(Vector2(0, sz.y))
	for i in 41:
		var x := sz.x * i / 40.0
		hills2.append(Vector2(x, sz.y * 0.72 - sin(i * 0.3 + 2.0) * 25.0))
	hills2.append(Vector2(sz.x, sz.y))
	draw_colored_polygon(hills2, Color(0.15, 0.21, 0.1))
	# château et arbres
	draw_set_transform(Vector2(sz.x * 0.82, sz.y * 0.7), 0.0, Vector2(1.6, 1.6))
	Art.building(self, "castle", D.PCOLORS[1], true, 1.0, anim_t, 1.0, 1.0)
	draw_set_transform(Vector2(sz.x * 0.16, sz.y * 0.74), 0.0, Vector2(1.4, 1.4))
	Art.building(self, "towncenter", D.PCOLORS[0], true, 1.0, anim_t, 1.0, 1.0)
	for i in 9:
		draw_set_transform(Vector2(sz.x * (0.03 + i * 0.035), sz.y * (0.86 + (i % 3) * 0.04)), 0.0, Vector2(1.5, 1.5))
		Art.tree(self, i)
	for i in 7:
		draw_set_transform(Vector2(sz.x * (0.7 + i * 0.045), sz.y * (0.9 + (i % 2) * 0.05)), 0.0, Vector2(1.5, 1.5))
		Art.tree(self, i + 3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0.25))
