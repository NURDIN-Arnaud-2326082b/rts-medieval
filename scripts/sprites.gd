extends RefCounted
## Sprites isométriques générés depuis les modèles 3D Kenney (CC0) par tools/bake_kenney.gd.
## Chaque image est rendue à 2× ; sprites.json donne le point d'ancrage (centre au sol).

const D = preload("res://scripts/data.gd")
const DIR := "res://assets/kenney/"
const SS := 2.0

static var _tex := {}
static var _off := {}
static var _ready := false
static var enabled := true


static func _init_meta() -> void:
	_ready = true
	var f := FileAccess.open(DIR + "sprites.json", FileAccess.READ)
	if f == null:
		enabled = false
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary:
		_off = d
	else:
		enabled = false


static func has(name: String) -> bool:
	if not _ready:
		_init_meta()
	return enabled and _off.has(name)


static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = load(DIR + name + ".png")
	return _tex[name]


## Taille affichée (pixels de jeu).
static func size_of(name: String) -> Vector2:
	return tex(name).get_size() / SS


## Hauteur de l'image au-dessus du point d'ancrage (pixels de jeu).
static func height(name: String) -> float:
	if not has(name):
		return 0.0
	return float(_off[name][1]) / SS


## Numéro d'équipe (0..3) correspondant à une couleur de joueur.
static func team(col: Color) -> int:
	var best := 0
	var bd := INF
	for i in D.PCOLORS.size():
		var c: Color = D.PCOLORS[i]
		var d := Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length_squared()
		if d < bd:
			bd = d
			best = i
	return best


## Dessine le sprite avec son ancrage sur `at`. flip : miroir horizontal.
static func draw(ci: CanvasItem, name: String, at := Vector2.ZERO, mod := Color.WHITE, flip := false, sc := 1.0) -> void:
	var t := tex(name)
	if t == null:
		return
	var o := Vector2(_off[name][0], _off[name][1]) / SS * sc
	var sz := t.get_size() / SS * sc
	if flip:
		ci.draw_texture_rect(t, Rect2(at + Vector2(o.x, -o.y), Vector2(-sz.x, sz.y)), false, mod)
	else:
		ci.draw_texture_rect(t, Rect2(at - o, sz), false, mod)


## Dessine le sprite centré et ajusté dans un carré (icônes de l'interface).
static func draw_fit(ci: CanvasItem, name: String, c: Vector2, s: float) -> void:
	var t := tex(name)
	if t == null:
		return
	var sz := t.get_size()
	var k := minf(s / sz.x, s / sz.y)
	ci.draw_texture_rect(t, Rect2(c - sz * k * 0.5, sz * k), false)


# ---------------------------------------------------------------- unités (KayKit, CC0)
## Planches générées par tools/bake_kenney.gd : une image par type et équipe,
## images côte à côte ; ligne 0 = face (vers le bas de l'écran), ligne 1 = dos.

static var _units := {}
static var _units_ready := false


static func _init_units() -> void:
	_units_ready = true
	var f := FileAccess.open(DIR + "units.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d is Dictionary:
		_units = d


static func has_unit(type: String) -> bool:
	if not _units_ready:
		_init_units()
	return enabled and _units.has(type)


## Nombre d'images d'une animation (0 si absente).
static func unit_count(type: String, anim: String) -> int:
	if not has_unit(type):
		return 0
	return (_units[type]["frames"] as Dictionary).get(anim, []).size()


## Dessine l'image `idx` de l'animation `anim`, ancrée au sol sur `at`.
static func draw_unit(ci: CanvasItem, type: String, tm: int, anim: String, idx: int, back := false, at := Vector2.ZERO, mod := Color.WHITE, sc := 1.0) -> void:
	var m: Dictionary = _units[type]
	var fr: Array = (m["frames"] as Dictionary).get(anim, [])
	if fr.is_empty():
		fr = m["frames"]["idle"]
	var t := tex("unit_%s_%d" % [type, tm])
	if t == null:
		return
	var w := float(m["w"])
	var h := float(m["h"])
	var col := int(fr[posmod(idx, fr.size())])
	var src := Rect2(col * w * SS, (1.0 if back else 0.0) * h * SS, w * SS, h * SS)
	var dst := Rect2(at - Vector2(float(m["ax"]), float(m["ay"])) * sc, Vector2(w, h) * sc)
	ci.draw_texture_rect_region(t, dst, src, mod)
