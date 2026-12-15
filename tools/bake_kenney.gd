extends SceneTree
## Génère les sprites isométriques du jeu à partir des modèles 3D Kenney (licence CC0).
## Lancement (avec fenêtre, le rendu 3D est nécessaire) :
##   godot --path . -s res://tools/bake_kenney.gd [-- --only=house,tower]
## Sortie : assets/kenney/*.png + assets/kenney/sprites.json (point d'ancrage de chaque image).
## Les toits, bannières et engins sont recolorés pour chacune des 4 couleurs de joueur.

const D = preload("res://scripts/data.gd")
const SRC := "res://assets_src/kenney/"
const SRC_ROOT := "res://assets_src/"
const OUT := "res://assets/kenney/"
const SS := 2                       # suréchantillonnage : pixels d'image par pixel de jeu
const PPU := 45.254834              # pixels de jeu par unité de monde (1 case = 64 px de large)
## Cases de palette recolorées aux couleurs du joueur : [colonne, ligne] (cases de 32 × 128 px).
const TEAM_CELLS := {"fantasy-town-kit": [[0, 3], [1, 3], [2, 3], [3, 3]], "castle-kit": [[8, 2], [9, 2]]}
## Teintes harmonisées avec le terrain du jeu (matériaux du Nature Kit).
const NATURE_COLORS := {
	"leafsGreen": Color(0.36, 0.62, 0.24), "leafsDark": Color(0.2, 0.46, 0.25), "leafsFall": Color(0.85, 0.55, 0.2),
	"grass": Color(0.3, 0.58, 0.22), "woodBark": Color(0.55, 0.36, 0.22), "woodBarkDark": Color(0.42, 0.28, 0.18),
	"dirt": Color(0.6, 0.45, 0.3), "dirtDark": Color(0.45, 0.32, 0.2), "stone": Color(0.64, 0.64, 0.66),
}

var vp: SubViewport
var cam: Camera3D
var stage: Node3D
var cache := {}
var palettes := {}
var team := -1
var offsets := {}
var only: Array = []
var override_color = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	_run()


func _run() -> void:
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.82, 0.86, 1.0)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.directional_shadow_max_distance = 40.0
	vp.add_child(sun)
	sun.look_at_from_position(Vector3(-0.55, 1.0, 0.8) * 10.0, Vector3.ZERO)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.1
	cam.far = 200.0
	vp.add_child(cam)
	var dir := Vector3(sin(PI / 4) * cos(PI / 6), sin(PI / 6), cos(PI / 4) * cos(PI / 6))
	cam.look_at_from_position(dir * 60.0, Vector3.ZERO)
	stage = Node3D.new()
	vp.add_child(stage)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var f := FileAccess.open(OUT + "sprites.json", FileAccess.READ)
	if f != null:
		offsets = JSON.parse_string(f.get_as_text())
		f.close()
	await _bake_all()
	var w := FileAccess.open(OUT + "sprites.json", FileAccess.WRITE)
	w.store_string(JSON.stringify(offsets, "\t", true))
	w.close()
	await _bake_units()
	print("BAKE OK : ", offsets.size(), " sprites")
	quit()


# ------------------------------------------------------------------ modèles

func _load(path: String) -> Node3D:
	if not cache.has(path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(SRC + path), st)
		if err != OK:
			push_error("modèle introuvable : " + path)
			return Node3D.new()
		cache[path] = doc.generate_scene(st)
	return cache[path].duplicate()


func _palette(kit: String, pid: int) -> Texture2D:
	var key := "%s/%d" % [kit, pid]
	if palettes.has(key):
		return palettes[key]
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC + kit + "/Textures/colormap.png"))
	img.convert(Image.FORMAT_RGBA8)
	if pid >= 0 and TEAM_CELLS.has(kit):
		var tc: Color = D.PCOLORS[pid]
		for cell in TEAM_CELLS[kit]:
			var x0: int = cell[0] * 32
			var y0: int = cell[1] * 128
			var avg := 0.0
			for y in 128:
				for x in 32:
					avg += img.get_pixel(x0 + x, y0 + y).get_luminance()
			avg /= 32.0 * 128.0
			for y in 128:
				for x in 32:
					var l := img.get_pixel(x0 + x, y0 + y).get_luminance()
					var k := clampf(l / maxf(avg, 0.01), 0.55, 1.45)
					img.set_pixel(x0 + x, y0 + y, Color(tc.r * k, tc.g * k, tc.b * k))
	var tex := ImageTexture.create_from_image(img)
	palettes[key] = tex
	return tex


func _apply_materials(n: Node, kit: String) -> void:
	if n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			var m = n.mesh.surface_get_material(i)
			if not m is BaseMaterial3D:
				continue
			var mm: BaseMaterial3D = m.duplicate()
			mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			if mm.albedo_texture != null and kit != "nature-kit":
				mm.albedo_texture = _palette(kit, team)
			elif override_color != null:
				mm.albedo_color = override_color
			elif NATURE_COLORS.has(String(mm.resource_name)):
				mm.albedo_color = NATURE_COLORS[String(mm.resource_name)]
			mm.metallic = 0.0
			mm.roughness = 1.0
			n.set_surface_override_material(i, mm)
	for c in n.get_children():
		_apply_materials(c, kit)


## Ajoute une pièce : chemin « kit/nom », position en cases, rotation en degrés, échelle.
func put(parent: Node3D, path: String, pos := Vector3.ZERO, rot := 0.0, sc = 1.0) -> Node3D:
	var kit := path.get_slice("/", 0)
	var file := path if path.ends_with(".glb") else path + ".glb"
	var n := _load(file)
	_apply_materials(n, kit)
	n.position = pos
	n.rotation_degrees = Vector3(0, rot, 0)
	n.scale = sc if sc is Vector3 else Vector3.ONE * float(sc)
	parent.add_child(n)
	return n


func group(parent: Node3D, pos := Vector3.ZERO, sc = 1.0, rot := 0.0) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, rot, 0)
	g.scale = sc if sc is Vector3 else Vector3.ONE * float(sc)
	parent.add_child(g)
	return g


## Rend la scène actuelle dans une image rognée et enregistre son point d'ancrage
## (projection de l'origine du monde = centre au sol de l'emprise).
func shot(name: String, w: int, h: int) -> void:
	vp.size = Vector2i(w * SS, h * SS)
	cam.size = float(h) / PPU
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var r := img.get_used_rect()
	if r.size.x <= 0:
		push_error("image vide : " + name)
		r = Rect2i(0, 0, 2, 2)
	var out := img.get_region(r)
	out.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	offsets[name] = [w * SS * 0.5 - r.position.x, h * SS * 0.5 - r.position.y]
	for c in stage.get_children():
		stage.remove_child(c)
		c.queue_free()


func _want(name: String) -> bool:
	return only.is_empty() or name in only


# ------------------------------------------------------------------ catalogue

func _bake_all() -> void:
	# bâtiments et engins : une image par couleur de joueur
	var teamed := {"towncenter": [4, 300], "house": [2, 200], "mill": [2, 240], "lumbercamp": [2, 170], "miningcamp": [2, 170],
		"barracks": [3, 230], "archery": [3, 220], "stable": [3, 210], "blacksmith": [3, 230], "tower": [1, 240],
		"siegeworkshop": [3, 230], "castle": [4, 330], "palisade_x": [1, 120], "palisade_y": [1, 120], "palisade_post": [1, 120],
		"u_ram": [1, 150], "u_mangonel": [1, 150], "u_ram_dead": [1, 150], "u_mangonel_dead": [1, 150]}
	for name in teamed:
		if not _want(name):
			continue
		for pid in 4:
			team = pid
			call("_b_" + name.trim_prefix("u_"), stage)
			var sz: int = teamed[name][0]
			await shot("%s_%d" % [name, pid], sz * 64 + 140, teamed[name][1] + sz * 32)
	team = -1
	# champs
	for st in 3:
		if _want("farm"):
			_b_farm(stage, st)
			await shot("farm_%d" % st, 3 * 64 + 40, 160)
	# arbres (silhouettes pleines, élargies pour former des forêts denses)
	var trees := ["tree_default", "tree_oak", "tree_detailed", "tree_fat", "tree_plateau", "tree_simple",
		"tree_default_dark", "tree_oak_dark", "tree_pineRoundA", "tree_pineRoundC", "tree_pineDefaultA", "tree_pineRoundE"]
	for i in trees.size():
		if _want("tree"):
			var s := 1.0 + (i % 3) * 0.08
			put(stage, "nature-kit/" + trees[i], Vector3.ZERO, (i * 47) % 360, Vector3(1.75 * s, 1.25 * s, 1.75 * s))
			await shot("tree_%d" % i, 170, 200)
	# or, pierre, baies
	var rocks := ["stone_largeA", "stone_largeB", "stone_largeC", "stone_largeD"]
	var smalls := ["stone_smallA", "stone_smallB", "stone_smallC", "stone_smallD", "stone_smallE", "stone_smallF"]
	for i in rocks.size():
		if _want("gold"):
			override_color = Color(0.45, 0.4, 0.36)
			put(stage, "nature-kit/" + rocks[i], Vector3(-0.05, 0, -0.05), i * 70.0, Vector3(1.25, 1.5, 1.25))
			override_color = Color(1.0, 0.78, 0.15)
			for k in 4:
				var a := k * 1.7 + i
				put(stage, "nature-kit/" + smalls[(k + i) % 6], Vector3(cos(a) * 0.3, 0.05 + (k % 2) * 0.12, sin(a) * 0.3), k * 60.0, 1.3)
			override_color = null
			await shot("gold_%d" % i, 130, 120)
		if _want("stone"):
			put(stage, "nature-kit/" + rocks[(i + 2) % 4], Vector3.ZERO, i * 70.0 + 35.0, Vector3(1.3, 1.6, 1.3))
			put(stage, "nature-kit/" + smalls[i], Vector3(-0.32, 0, 0.3), 10.0, 1.4)
			put(stage, "nature-kit/" + smalls[i + 1], Vector3(0.3, 0, 0.28), 70.0, 1.2)
			await shot("stone_%d" % i, 130, 120)
	for i in 3:
		if _want("berries"):
			put(stage, "nature-kit/" + ["plant_bushDetailed", "plant_bushLarge", "plant_bushLargeTriangle"][i], Vector3.ZERO, i * 80.0, 2.8)
			await shot("berries_%d" % i, 120, 110)


# ------------------------------------------------------------------ assemblages
# Repère : X = axe x des cases, Z = axe y des cases, Y = hauteur ; origine = centre de l'emprise.

## Cellule de maison (Fantasy Town Kit) : murs sur les faces demandées.
## faces : {"e": pièce, "s": ..., "w": ..., "n": ...} (e = +X, s = +Z, w = -X, n = -Z).
func cell(parent: Node3D, pos: Vector3, faces: Dictionary) -> void:
	var rots := {"e": 0.0, "n": 90.0, "w": 180.0, "s": 270.0}
	for k in faces:
		if faces[k] != "":
			put(parent, "fantasy-town-kit/" + faces[k], pos, rots[k])


func _b_house(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, Vector3(1.45, 1.1, 1.45))
	cell(g, Vector3.ZERO, {"e": "wall-wood-window-shutters", "s": "wall-wood-door", "w": "wall-wood", "n": "wall-wood"})
	put(g, "fantasy-town-kit/roof-high-point", Vector3(0, 1, 0))
	put(g, "fantasy-town-kit/chimney", Vector3(-0.1, 0.9, -0.25), 0.0, 0.8)


func _b_mill(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, Vector3(1.4, 1.1, 1.4))
	cell(g, Vector3.ZERO, {"e": "wall-window-round", "s": "wall-door", "w": "wall", "n": "wall"})
	cell(g, Vector3(0, 1, 0), {"e": "wall-wood-window-small", "s": "wall-wood", "w": "wall-wood", "n": "wall-wood"})
	put(g, "fantasy-town-kit/roof-high-point", Vector3(0, 2, 0))
	put(g, "fantasy-town-kit/windmill", Vector3(0.62, 1.55, 0.0), 0.0, 0.62)


func _b_lumbercamp(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, 1.2)
	for c in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.25), Vector2(0.45, 0.25)]:
		put(g, "fantasy-town-kit/pillar-wood", Vector3(c.x, 0, c.y), 0.0, Vector3(1, 0.75, 1))
	put(g, "fantasy-town-kit/roof", Vector3(0, 0.75, -0.1), 90.0, Vector3(1.0, 0.8, 0.8))
	put(g, "nature-kit/log_stack", Vector3(0, 0, -0.15), 90.0, 1.3)
	put(g, "nature-kit/log_stackLarge", Vector3(0.55, 0, 0.55), 0.0, 1.0)
	put(g, "nature-kit/stump_roundDetailed", Vector3(-0.5, 0, 0.6), 0.0, 1.0)
	put(g, "castle-kit/flag-pennant", Vector3(0.5, 0.75, -0.5), 0.0, 0.7)


func _b_miningcamp(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, 1.2)
	for c in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.25), Vector2(0.45, 0.25)]:
		put(g, "fantasy-town-kit/pillar-wood", Vector3(c.x, 0, c.y), 0.0, Vector3(1, 0.75, 1))
	put(g, "fantasy-town-kit/roof", Vector3(0, 0.75, -0.1), 90.0, Vector3(1.0, 0.8, 0.8))
	put(g, "fantasy-town-kit/cart", Vector3(0.0, 0, -0.1), 30.0, 0.9)
	put(g, "castle-kit/rocks-small", Vector3(0.5, 0, 0.55), 0.0, 0.7)
	put(g, "nature-kit/stone_smallA", Vector3(-0.5, 0, 0.6), 0.0, 1.2)
	put(g, "castle-kit/flag-pennant", Vector3(0.5, 0.75, -0.5), 0.0, 0.7)


func _b_farm(p: Node3D, stage_i: int) -> void:
	var g := group(p, Vector3.ZERO, 1.0)
	for r in 5:
		var z := -1.2 + r * 0.6
		for c in 3:
			var x := -1.0 + c * 1.0
			put(g, "nature-kit/crops_dirtRow", Vector3(x, 0, z), 0.0, Vector3(1.0, 1, 1.0))
			if stage_i > 0:
				override_color = Color(0.5, 0.7, 0.25) if stage_i == 1 else Color(0.92, 0.74, 0.3)
				for k in 3:
					put(g, "nature-kit/" + ("crops_wheatStageA" if stage_i == 1 else "crops_wheatStageB"),
						Vector3(x - 0.33 + k * 0.33, 0, z), (r * 3 + k) * 40.0, 0.55)
				override_color = null


func _stone_hall(g: Node3D, w: int, d: int, door_face := "s", upper := "wall-wood-window-shutters") -> void:
	# w × d cellules, rez-de-chaussée en pierre, étage en colombage, toits en pointe
	for i in w:
		for j in d:
			var pos := Vector3(i - (w - 1) * 0.5, 0, j - (d - 1) * 0.5)
			var f := {"e": "", "s": "", "w": "", "n": ""}
			if i == w - 1:
				f["e"] = "wall-window-stone" if j % 2 == 0 else "wall"
			if i == 0:
				f["w"] = "wall"
			if j == d - 1:
				f["s"] = "wall-doorway-round" if (door_face == "s" and i == w / 2) else "wall-window-small"
			if j == 0:
				f["n"] = "wall"
			cell(g, pos, f)
			var f2 := {}
			for k in f:
				f2[k] = "" if f[k] == "" else (upper if (k == "e" or k == "s") else "wall-wood")
			cell(g, pos + Vector3(0, 1, 0), f2)
			put(g, "fantasy-town-kit/roof-high-point", pos + Vector3(0, 2, 0))


func _b_barracks(p: Node3D) -> void:
	var g := group(p, Vector3(0, 0, 0), Vector3(1.2, 0.8, 1.2))
	_stone_hall(g, 2, 2)
	put(g, "fantasy-town-kit/banner-red", Vector3(0, 0, 0.5), 270.0)
	put(g, "fantasy-town-kit/banner-red", Vector3(0.5, 0, 0), 0.0)


func _b_archery(p: Node3D) -> void:
	var g := group(p, Vector3(-0.2, 0, -0.2), Vector3(1.15, 0.8, 1.15))
	for i in 2:
		var pos := Vector3(i - 0.5, 0, -0.3)
		cell(g, pos, {"e": "wall-wood-window-shutters" if i == 1 else "", "s": "wall-wood-door" if i == 0 else "wall-wood-window-small",
			"w": "wall-wood" if i == 0 else "", "n": "wall-wood"})
		put(g, "fantasy-town-kit/roof-high-point", pos + Vector3(0, 1, 0))
	put(g, "fantasy-town-kit/fence", Vector3(0.2, 0, 1.0), 0.0, 1.0)
	put(g, "fantasy-town-kit/fence", Vector3(1.2, 0, 0.6), 90.0, 1.0)
	put(g, "castle-kit/flag-banner-short", Vector3(1.1, 0, 1.0), 0.0, 0.9)


func _b_stable(p: Node3D) -> void:
	var g := group(p, Vector3(-0.2, 0, -0.2), Vector3(1.15, 0.75, 1.15))
	for i in 2:
		var pos := Vector3(i - 0.5, 0, -0.3)
		cell(g, pos, {"e": "wall-wood-window-shutters" if i == 1 else "", "s": "wall-wood-doorway-square-wide",
			"w": "wall-wood" if i == 0 else "", "n": "wall-wood"})
		put(g, "fantasy-town-kit/roof-high-point", pos + Vector3(0, 1, 0))
	put(g, "fantasy-town-kit/fence", Vector3(-0.3, 0, 1.1), 0.0)
	put(g, "fantasy-town-kit/fence", Vector3(0.7, 0, 1.1), 0.0)
	put(g, "fantasy-town-kit/fence", Vector3(1.2, 0, 0.6), 90.0)
	put(g, "fantasy-town-kit/stall-bench", Vector3(0.5, 0, 0.7), 0.0)
	put(g, "fantasy-town-kit/banner-red", Vector3(1.0, 0, -0.3), 0.0)


func _b_blacksmith(p: Node3D) -> void:
	var g := group(p, Vector3(-0.2, 0, -0.2), Vector3(1.15, 0.85, 1.15))
	for i in 2:
		var pos := Vector3(i - 0.5, 0, -0.3)
		cell(g, pos, {"e": "wall-window-stone" if i == 1 else "", "s": "wall-doorway-square" if i == 0 else "wall-window-small",
			"w": "wall" if i == 0 else "", "n": "wall"})
		put(g, "fantasy-town-kit/roof-high-point", pos + Vector3(0, 1, 0))
	put(g, "fantasy-town-kit/chimney", Vector3(0.25, 0.85, -0.55), 0.0, 0.9)
	put(g, "fantasy-town-kit/stall", Vector3(0.6, 0, 1.0), 90.0, 0.9)
	put(g, "nature-kit/stone_smallFlatA", Vector3(-0.3, 0, 1.0), 0.0, 1.5)
	put(g, "fantasy-town-kit/banner-red", Vector3(1.0, 0, -0.3), 0.0)


func _b_siegeworkshop(p: Node3D) -> void:
	var g := group(p, Vector3(-0.3, 0, -0.3), Vector3(1.15, 0.85, 1.15))
	for i in 2:
		var pos := Vector3(i - 0.5, 0, -0.3)
		cell(g, pos, {"e": "wall-window-stone" if i == 1 else "", "s": "wall-doorway-square-wide", "w": "wall" if i == 0 else "", "n": "wall"})
		put(g, "fantasy-town-kit/roof-high-point", pos + Vector3(0, 1, 0))
	put(g, "castle-kit/siege-ballista", Vector3(0.9, 0, 1.0), 200.0, 0.5)
	put(g, "nature-kit/log_stackLarge", Vector3(-0.4, 0, 1.0), 0.0, 1.1)


func _b_tower(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, Vector3(0.78, 0.72, 0.78))
	put(g, "castle-kit/tower-square-base")
	put(g, "castle-kit/tower-square-mid-windows", Vector3(0, 1.31, 0))
	put(g, "castle-kit/tower-square-top-roof-high", Vector3(0, 2.62, 0))


func _b_towncenter(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, Vector3(1.25, 0.8, 1.25))
	_stone_hall(g, 3, 3)
	put(g, "fantasy-town-kit/roof-high-point", Vector3(0, 2.05, 0), 0.0, Vector3(1.25, 1.7, 1.25))
	put(g, "fantasy-town-kit/banner-red", Vector3(0, 0.2, 1.5), 270.0)
	put(g, "fantasy-town-kit/banner-red", Vector3(1.5, 0.2, 0), 0.0)
	put(g, "castle-kit/flag", Vector3(-1.4, 0, 1.4), 0.0, 1.4)
	put(g, "castle-kit/flag", Vector3(1.4, 0, -1.4), 0.0, 1.4)


func _b_castle(p: Node3D) -> void:
	var g := group(p, Vector3.ZERO, Vector3(1.0, 0.72, 1.0))
	for cx in [-1.5, 1.5]:
		for cz in [-1.5, 1.5]:
			put(g, "castle-kit/tower-hexagon-base", Vector3(cx, 0, cz))
			put(g, "castle-kit/tower-hexagon-mid", Vector3(cx, 1.31, cz))
			put(g, "castle-kit/tower-hexagon-roof", Vector3(cx, 2.62, cz))
	for k in [-0.5, 0.5]:
		put(g, "castle-kit/wall", Vector3(k, 0, -1.5), 0.0)
		put(g, "castle-kit/wall" if k < 0 else "castle-kit/wall-doorway", Vector3(k, 0, 1.5), 180.0)
		put(g, "castle-kit/wall", Vector3(-1.5, 0, k), 90.0)
		put(g, "castle-kit/wall", Vector3(1.5, 0, k), 270.0)
	put(g, "castle-kit/tower-square-base", Vector3(0, 0, -0.2), 0.0, Vector3(1.6, 1, 1.6))
	put(g, "castle-kit/tower-square-mid-windows", Vector3(0, 1.31, -0.2), 0.0, Vector3(1.6, 1, 1.6))
	put(g, "castle-kit/tower-square-top-roof-high", Vector3(0, 2.62, -0.2), 0.0, Vector3(1.6, 1.2, 1.6))
	put(g, "castle-kit/flag-wide", Vector3(0.4, 3.9, -0.2), 0.0, 1.2)


## Palissade : rangée de pieux appointés (le long de x, de y, ou poteau isolé).
func _palisade(p: Node3D, axis: String) -> void:
	var g := group(p, Vector3.ZERO, 1.0)
	var pts := []
	if axis == "x" or axis == "post":
		for k in 4:
			pts.append(Vector3(-0.375 + k * 0.25, 0, 0))
	if axis == "y" or axis == "post":
		for k in 4:
			pts.append(Vector3(0, 0, -0.375 + k * 0.25))
	for i in pts.size():
		var h := 0.75 + (i * 37 % 5) * 0.04
		put(g, "fantasy-town-kit/pillar-wood", pts[i], (i * 53) % 360, Vector3(1.6, h, 1.6))


func _b_palisade_x(p: Node3D) -> void:
	_palisade(p, "x")


func _b_palisade_y(p: Node3D) -> void:
	_palisade(p, "y")


func _b_palisade_post(p: Node3D) -> void:
	_palisade(p, "post")


func _b_ram(p: Node3D) -> void:
	put(p, "castle-kit/siege-ram", Vector3.ZERO, 0.0, 0.68)


func _b_mangonel(p: Node3D) -> void:
	put(p, "castle-kit/siege-catapult", Vector3(0.2, 0, 0), 0.0, 0.68)


func _b_ram_dead(p: Node3D) -> void:
	put(p, "castle-kit/siege-ram-demolished", Vector3.ZERO, 0.0, 0.68)


func _b_mangonel_dead(p: Node3D) -> void:
	put(p, "castle-kit/siege-catapult-demolished", Vector3(0.2, 0, 0), 0.0, 0.68)


# ================================================================== unités (KayKit + cheval Quaternius)

## Zones de tissu recolorées (colonne, ligne) dans les textures KayKit (cases de 128 × 256 px).
const KK_TEAM := {"knight": [[0, 1]], "barbarian": [[0, 1], [1, 1]], "rogue": [[0, 1], [1, 1]]}
## Définition des unités : modèle, accessoires visibles, cape, arme ajoutée, animations, échelle.
const UNITS := {
	"villager": {"model": "Rogue_Hooded", "tex": "rogue", "show": [], "cape": false, "tool": "axe_1handed",
		"idle": "Idle", "walk": "Walking_A", "atk": "1H_Melee_Attack_Chop", "work": "1H_Melee_Attack_Chop", "gath": "PickUp", "sc": 0.36},
	"militia": {"model": "Knight", "tex": "knight", "show": ["1H_Sword", "Round_Shield"], "cape": true,
		"idle": "Idle", "walk": "Walking_A", "atk": "1H_Melee_Attack_Slice_Diagonal", "sc": 0.4},
	"spearman": {"model": "Barbarian", "tex": "barbarian", "show": ["Barbarian_Round_Shield"], "cape": true, "weapon": "staff",
		"idle": "Idle", "walk": "Walking_A", "atk": "1H_Melee_Attack_Stab", "sc": 0.4},
	"archer": {"model": "Rogue", "tex": "rogue", "show": ["2H_Crossbow"], "cape": true,
		"idle": "2H_Ranged_Aiming", "walk": "Walking_A", "atk": "2H_Ranged_Shoot", "sc": 0.38},
	"guard": {"model": "Knight", "tex": "knight", "show": ["2H_Sword"], "cape": true,
		"idle": "2H_Melee_Idle", "walk": "Walking_A", "atk": "2H_Melee_Attack_Chop", "sc": 0.44},
	"scout": {"model": "Rogue", "tex": "rogue", "show": ["Knife"], "cape": true, "horse": "Horse", "sc": 0.36},
	"knight": {"model": "Knight", "tex": "knight", "show": ["1H_Sword", "Badge_Shield"], "cape": true, "horse": "Horse_White", "sc": 0.38},
}
const FRAMES := {"idle": 1, "walk": 6, "atk": 4, "work": 4, "gath": 4}

var kk_tex := {}
var unit_meta := {}
var printed_horse := false


func _kk_texture(base: Texture2D, tex_name: String, pid: int) -> Texture2D:
	var key := "%s/%d" % [tex_name, pid]
	if kk_tex.has(key):
		return kk_tex[key]
	var img := base.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var tc: Color = D.PCOLORS[pid]
	for cell in KK_TEAM.get(tex_name, []):
		var x0: int = cell[0] * 128
		var y0: int = cell[1] * 256
		var avg := 0.0
		for y in range(0, 256, 4):
			for x in range(0, 128, 4):
				avg += img.get_pixel(x0 + x, y0 + y).get_luminance()
		avg /= 64.0 * 32.0
		for y in 256:
			for x in 128:
				var l := img.get_pixel(x0 + x, y0 + y).get_luminance()
				var k := clampf(l / maxf(avg, 0.01), 0.5, 1.5)
				img.set_pixel(x0 + x, y0 + y, Color(tc.r * k, tc.g * k, tc.b * k))
	var t := ImageTexture.create_from_image(img)
	kk_tex[key] = t
	return t


func _load_any(rel: String) -> Node3D:
	if not cache.has(rel):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(SRC_ROOT + rel), st) != OK:
			push_error("modèle introuvable : " + rel)
			return Node3D.new()
		cache[rel] = doc.generate_scene(st)
	return cache[rel].duplicate()


func _meshes(n: Node, out: Array) -> Array:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)
	return out


func _find(n: Node, cls: String):
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r = _find(c, cls)
		if r != null:
			return r
	return null


## Personnage KayKit habillé et recoloré.
func _character(def: Dictionary, pid: int, with_tool: bool) -> Node3D:
	var ch := _load_any("kaykit/characters/%s.glb" % def["model"])
	var prefix: String = def["model"].get_slice("_", 0) + "_"
	for m in _meshes(ch, []):
		var nm := String(m.name)
		var body := nm.begins_with(prefix)
		var vis: bool = (body and (def["cape"] or not nm.ends_with("_Cape"))) or nm in def["show"]
		m.visible = vis
		if vis and m.mesh != null:
			for i in m.mesh.get_surface_count():
				var mat = m.mesh.surface_get_material(i)
				if mat is BaseMaterial3D and mat.albedo_texture != null:
					var mm: BaseMaterial3D = mat.duplicate()
					mm.albedo_texture = _kk_texture(mat.albedo_texture, def["tex"], pid)
					mm.roughness = 1.0
					mm.metallic = 0.0
					m.set_surface_override_material(i, mm)
	var extra := ""
	if def.has("weapon"):
		extra = def["weapon"]
	elif with_tool and def.has("tool"):
		extra = def["tool"]
	if extra != "":
		var sk: Skeleton3D = _find(ch, "Skeleton3D")
		var ba := BoneAttachment3D.new()
		ba.bone_name = "handslot.r"
		sk.add_child(ba)
		ba.add_child(_load_any("kaykit/assets/%s.gltf" % extra))
	return ch


func _pose(n: Node, anim: String, t: float) -> void:
	var ap: AnimationPlayer = _find(n, "AnimationPlayer")
	if ap == null:
		return
	var name := anim
	if not ap.has_animation(name):
		for a in ap.get_animation_list():
			if String(a).ends_with("|" + anim) or String(a) == anim:
				name = a
	if not ap.has_animation(name):
		push_error("animation absente : " + anim)
		return
	ap.play(name)
	ap.speed_scale = 0.0
	var ln := ap.get_animation(name).length
	ap.seek(clampf(t, 0.0, 1.0) * ln, true)


## Monture : cheval Quaternius mis à l'échelle (≈ 1 case de long), cavalier assis dessus.
func _horse(def: Dictionary, pid: int, anim: String, t: float, rider_anim: String, rider_t: float) -> Node3D:
	var root := Node3D.new()
	var hs := _load_any("quaternius/%s.glb" % def["horse"])
	root.add_child(hs)
	var ab := AABB()
	var first := true
	for m in _meshes(hs, []):
		var xf := Transform3D()
		var nn: Node = m
		while nn != null and nn != hs:
			xf = nn.transform * xf
			nn = nn.get_parent()
		var b: AABB = xf * m.get_aabb()
		ab = b if first else ab.merge(b)
		first = false
	if not printed_horse:
		printed_horse = true
		print("cheval AABB : ", ab)
	_pose(hs, anim, t)
	var length := maxf(ab.size.x, ab.size.z)
	var k := 1.05 / maxf(length, 0.0001)
	hs.scale = Vector3.ONE * k
	var rider := _character(def, pid, false)
	rider.scale = Vector3.ONE * float(def["sc"])
	rider.position = Vector3(0, ab.size.y * k * 0.47, (ab.position.z + ab.size.z * 0.5) * k - 0.06)
	root.add_child(rider)
	_pose(rider, rider_anim, rider_t)
	return root


func _bake_units() -> void:
	var meta_path := OUT + "units.json"
	var f := FileAccess.open(meta_path, FileAccess.READ)
	if f != null:
		unit_meta = JSON.parse_string(f.get_as_text())
		f.close()
	for type in UNITS:
		if not (_want("units") or _want(type)):
			continue
		var def: Dictionary = UNITS[type]
		var cav := def.has("horse")
		var W := 96 if cav else 72
		var H := 96 if cav else 76
		var anims := ["idle", "walk", "atk"]
		if def.has("work"):
			anims += ["work", "gath"]
		var names := []
		for a in anims:
			for i in FRAMES[a]:
				names.append([a, i])
		names.append(["dead", 0])
		for pid in 4:
			var atlas := Image.create(W * SS * names.size(), H * SS * 2, false, Image.FORMAT_RGBA8)
			for row in 2:
				for col in names.size():
					var a: String = names[col][0]
					var fi: int = names[col][1]
					var t := float(fi) / float(FRAMES.get(a, 1)) if a != "idle" else 0.0
					var node: Node3D
					if cav:
						var hanim: String = {"idle": "Idle", "walk": "Gallop", "atk": "Attack_Headbutt", "dead": "Death"}[a]
						node = _horse(def, pid, hanim, 1.0 if a == "dead" else t, "Sit_Chair_Pose" if a != "atk" else "Sit_Chair_Pose", 0.0)
						if a == "atk":
							_pose(node.get_child(1), "1H_Melee_Attack_Slice_Diagonal", t)
							node.get_child(1).position.y += 0.0
					else:
						node = _character(def, pid, a == "work" or a == "atk")
						node.scale = Vector3.ONE * float(def["sc"])
						var an: String = def.get(a, "Death_A") if a != "dead" else "Death_A"
						_pose(node, an, 1.0 if a == "dead" else t)
					# 0 : face à l'écran (vers +X, bas-droite) ; 1 : de dos (vers -Z, haut-droite)
					node.rotation_degrees.y = 90.0 if row == 0 else 180.0
					stage.add_child(node)
					vp.size = Vector2i(W * SS, H * SS)
					cam.size = float(H) / PPU
					var ay := 0.74 if cav else 0.76
					cam.h_offset = 0.0
					cam.v_offset = (ay - 0.5) * float(H) / PPU
					for i in 3:
						await process_frame
					await RenderingServer.frame_post_draw
					var img := vp.get_texture().get_image()
					img.convert(Image.FORMAT_RGBA8)
					atlas.blit_rect(img, Rect2i(0, 0, W * SS, H * SS), Vector2i(col * W * SS, row * H * SS))
					stage.remove_child(node)
					node.queue_free()
			atlas.save_png(ProjectSettings.globalize_path(OUT + "unit_%s_%d.png" % [type, pid]))
		var fr := {}
		for i in names.size():
			var a: String = names[i][0]
			if not fr.has(a):
				fr[a] = []
			fr[a].append(i)
		unit_meta[type] = {"w": W, "h": H, "ax": W * 0.5, "ay": H * (0.74 if cav else 0.76), "frames": fr}
		print("unité : ", type)
	cam.v_offset = 0.0
	var w := FileAccess.open(meta_path, FileAccess.WRITE)
	w.store_string(JSON.stringify(unit_meta, "\t", true))
	w.close()
