extends Button
## Bouton de la grille de commandes (icône dessinée + raccourci).

const D = preload("res://scripts/data.gd")
const L = preload("res://scripts/i18n.gd")
const Art = preload("res://scripts/art.gd")

var slot := 0
var hud
var data = null
var ok := true


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(58, 58)


func set_data(d, enabled: bool) -> void:
	var changed: bool = (d == null) != (data == null) or enabled != ok
	if d != null and data != null and d["name"] != data["name"]:
		changed = true
	data = d
	ok = enabled
	disabled = d == null
	if d == null:
		tooltip_text = ""
	else:
		var tip: String = "%s  [%s]" % [d["name"], D.HOTKEYS[slot]]
		if d.has("cost"):
			tip += "\n" + L.t("Coût : ") + D.cost_text(d["cost"])
		if d.has("desc") and d["desc"] != "":
			tip += "\n" + d["desc"]
		if d.has("err") and d["err"] != "":
			tip += "\n⚠ " + d["err"]
		tooltip_text = tip
	if changed:
		queue_redraw()


func _draw() -> void:
	if data == null:
		return
	var ic: Array = data["icon"]
	var col: Color = hud.player_color()
	Art.icon(self, ic[0], ic[1], col, size * 0.5 + Vector2(0, 1), size.x * 0.74)
	if not ok:
		draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.05, 0.04, 0.03, 0.55))
	var f := get_theme_default_font()
	draw_string(f, Vector2(4, size.y - 4), D.HOTKEYS[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.88, 0.55))
