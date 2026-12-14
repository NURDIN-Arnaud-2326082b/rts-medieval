extends RefCounted
## Thème de l'interface : bois sombre, bordures dorées, police à empattements.

const L = preload("res://scripts/i18n.gd")

const GOLD := Color(0.72, 0.57, 0.28)
const TEXT := Color(0.96, 0.9, 0.74)


static func sb(bg: Color, border: Color, bw := 2, r := 4, m := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.content_margin_left = m
	s.content_margin_right = m
	s.content_margin_top = m * 0.6
	s.content_margin_bottom = m * 0.6
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
	return s


static func font() -> Font:
	var f := SystemFont.new()
	var names := ["Cinzel", "Trajan Pro", "Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"]
	# Cinzel n'a pas de cyrillique ; les langues asiatiques demandent une police CJK du système.
	match L.lang:
		"ru": names = ["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"]
		"zh": names = ["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Noto Sans SC", "SimHei", "sans-serif"]
		"ja": names = ["Yu Gothic UI", "Meiryo UI", "Meiryo", "Hiragino Sans", "Noto Sans CJK JP", "Noto Sans JP", "MS Gothic", "sans-serif"]
		"ko": names = ["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR", "Gulim", "sans-serif"]
	f.font_names = PackedStringArray(names)
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


static func make() -> Theme:
	var th := Theme.new()
	th.default_font = font()
	th.default_font_size = 16
	var panel := sb(Color(0.13, 0.09, 0.06, 0.97), GOLD.darkened(0.15), 2, 4, 10)
	th.set_stylebox("panel", "PanelContainer", panel)
	th.set_stylebox("panel", "Panel", panel)
	var bn := sb(Color(0.3, 0.21, 0.12), GOLD.darkened(0.25), 2, 4, 6)
	var bh := sb(Color(0.42, 0.3, 0.16), GOLD, 2, 4, 6)
	var bp := sb(Color(0.2, 0.14, 0.08), GOLD.lightened(0.2), 2, 4, 6)
	var bd := sb(Color(0.18, 0.15, 0.12), Color(0.35, 0.3, 0.22), 2, 4, 6)
	var bf := sb(Color(0, 0, 0, 0), GOLD.lightened(0.3), 1, 4, 6)
	bf.shadow_size = 0
	for cls in ["Button", "OptionButton", "CheckBox", "MenuButton"]:
		th.set_stylebox("normal", cls, bn)
		th.set_stylebox("hover", cls, bh)
		th.set_stylebox("pressed", cls, bp)
		th.set_stylebox("disabled", cls, bd)
		th.set_stylebox("focus", cls, bf)
		th.set_color("font_color", cls, TEXT)
		th.set_color("font_hover_color", cls, Color(1, 0.96, 0.82))
		th.set_color("font_pressed_color", cls, GOLD.lightened(0.3))
		th.set_color("font_disabled_color", cls, Color(0.55, 0.5, 0.42))
	th.set_color("font_color", "Label", TEXT)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	th.set_constant("shadow_offset_x", "Label", 1)
	th.set_constant("shadow_offset_y", "Label", 1)
	var le := sb(Color(0.08, 0.06, 0.04), GOLD.darkened(0.3), 1, 3, 6)
	th.set_stylebox("normal", "LineEdit", le)
	th.set_stylebox("focus", "LineEdit", sb(Color(0.1, 0.07, 0.05), GOLD, 1, 3, 6))
	th.set_color("font_color", "LineEdit", TEXT)
	th.set_stylebox("panel", "PopupMenu", sb(Color(0.15, 0.1, 0.07), GOLD, 2, 3, 6))
	th.set_stylebox("hover", "PopupMenu", sb(Color(0.4, 0.28, 0.15), GOLD, 0, 2, 4))
	th.set_color("font_color", "PopupMenu", TEXT)
	th.set_color("font_hover_color", "PopupMenu", Color(1, 0.95, 0.8))
	th.set_stylebox("panel", "TooltipPanel", sb(Color(0.1, 0.07, 0.05, 0.97), GOLD, 1, 3, 8))
	th.set_color("font_color", "TooltipLabel", TEXT)
	th.set_font_size("font_size", "TooltipLabel", 14)
	th.set_stylebox("panel", "PopupPanel", sb(Color(0.13, 0.09, 0.06), GOLD, 2, 4, 8))
	return th
