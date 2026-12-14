extends ColorRect
## Fenêtre des emplacements de sauvegarde (sauvegarder ou charger).

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const SaveGame = preload("res://scripts/save_game.gd")

var main
var saving := false


func build(m, is_saving: bool) -> void:
	main = m
	saving = is_saving
	color = Color(0.03, 0.02, 0.015, 0.8)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 6
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(760, 0)
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	var t := Label.new()
	t.text = L.t("Sauvegarder la partie") if saving else L.t("Charger une partie")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	vb.add_child(t)
	var slots: Dictionary = SaveGame.list()
	for slot in slots:
		var meta: Dictionary = slots[slot]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		vb.add_child(hb)
		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 15)
		var head := L.t("Sauvegarde rapide (F5 / F9)") if slot == SaveGame.QUICK else L.t("Emplacement %s") % slot
		info.text = head + "\n" + (_describe(meta) if not meta.is_empty() else "— " + L.t("vide") + " —")
		hb.add_child(info)
		var b := Button.new()
		b.custom_minimum_size = Vector2(170, 44)
		b.add_theme_font_size_override("font_size", 17)
		b.text = L.t("Sauvegarder") if saving else L.t("Charger")
		b.disabled = not saving and meta.is_empty()
		b.pressed.connect(_on_slot.bind(slot))
		hb.add_child(b)
	var close := Button.new()
	close.text = L.t("Fermer")
	close.custom_minimum_size = Vector2(260, 44)
	close.add_theme_font_size_override("font_size", 18)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(queue_free)
	vb.add_child(close)


func _describe(meta: Dictionary) -> String:
	var map_name := str(meta.get("map", ""))
	for m in D.MAPS:
		if m[0] == map_name:
			map_name = L.t(m[1])
	var tm := int(meta.get("time", 0.0))
	var names: Array = meta.get("players", [])
	return "%s  •  %s  •  %02d:%02d  •  %s" % [str(meta.get("date", "")), map_name, tm / 60, tm % 60, ", ".join(PackedStringArray(names))]


func _on_slot(slot: String) -> void:
	if saving:
		main.save_game(slot)
		queue_free()
	else:
		main.load_game(slot)
