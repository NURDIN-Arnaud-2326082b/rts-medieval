extends Node2D
## Calques de dessin : décors au sol (cadavres, ruines), projectiles, fantôme de placement.

const D = preload("res://scripts/data.gd")
const Art = preload("res://scripts/art.gd")

var game
var mode := "decals"
# fantôme
var ghost_type := ""
var ghost_ok := true
var ghost_origin := Vector2i.ZERO
var ghost_color := Color.WHITE
## Tracé de mur : liste de [Vector2i, état] (0 = invalide, 1 = valide, 2 = trop cher).
var ghost_tiles: Array = []


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if game == null:
		return
	match mode:
		"decals": _draw_decals()
		"fx": _draw_fx()
		"ghost": _draw_ghost()


func _draw_decals() -> void:
	var pl = game.players[game.viewer]
	for e in game.effects:
		var pt: Vector2 = e["p"]
		if pl.explored[game.tile_idx(pt)] == 0:
			continue
		var pos := D.iso(pt)
		match e["type"]:
			"corpse":
				var a := clampf(1.0 - e["t"] / 25.0, 0.0, 1.0)
				draw_set_transform(pos, 0.0, Vector2(e["dir"], 1.0))
				Art.corpse(self, e["ut"], e["color"], a)
			"rubble":
				var a2 := clampf(1.0 - e["t"] / 40.0, 0.0, 1.0)
				draw_set_transform(pos, 0.0, Vector2.ONE)
				Art.rubble(self, e["size"], a2)
			"dust":
				var f: float = e["t"] / 2.0
				draw_set_transform(pos, 0.0, Vector2.ONE)
				for i in 5:
					var o := Vector2.from_angle(i * 1.3) * (6.0 + f * 16.0)
					draw_circle(o * Vector2(1, 0.5) + Vector2(0, -4 - f * 8.0), 4.0 + f * 6.0, Color(0.6, 0.52, 0.4, 0.5 * (1.0 - f)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fx() -> void:
	var pl = game.players[game.viewer]
	for pr in game.projectiles:
		var pt: Vector2 = pr["pos"]
		if pl.vis[game.tile_idx(pt)] == 0:
			continue
		var dur: float = pr["dur"]
		var f: float = clampf(pr["t"] / dur, 0.0, 1.0)
		var arc := dur * (26.0 if pr["kind"] == "arrow" else 60.0)
		var h: float = lerpf(pr["h0"], 8.0, f) + sin(f * PI) * arc
		var pos := D.iso(pt) - Vector2(0, h)
		if pr["kind"] == "arrow":
			var f2 := minf(f + 0.06, 1.0)
			var from: Vector2 = pr["from"]
			var p2 := from.lerp(pr["pt"], f2)
			var h2: float = lerpf(pr["h0"], 8.0, f2) + sin(f2 * PI) * arc
			var pos2 := D.iso(p2) - Vector2(0, h2)
			var d := (pos2 - pos)
			if d.length() < 0.01:
				d = Vector2(1, 0)
			d = d.normalized()
			draw_line(pos - d * 6.0, pos + d * 6.0, Color(0.25, 0.17, 0.08), 1.6)
			draw_line(pos + d * 4.0, pos + d * 6.5, Color(0.85, 0.85, 0.9), 2.0)
			draw_line(pos - d * 6.0, pos - d * 4.0, Color(0.95, 0.95, 0.95), 2.4)
		else:
			draw_circle(pos, 3.5, Color(0.45, 0.43, 0.4))
			draw_circle(pos + Vector2(-1, -1), 1.5, Color(0.65, 0.63, 0.6))
			var sh := D.iso(pt)
			Art.ellipse(self, sh, 4, 2, Color(0, 0, 0, 0.25))


func _draw_ghost() -> void:
	if ghost_type == "":
		return
	if not ghost_tiles.is_empty():
		for it in ghost_tiles:
			var tt := Vector2(it[0])
			var q := PackedVector2Array([D.iso(tt), D.iso(tt + Vector2(1, 0)), D.iso(tt + Vector2(1, 1)), D.iso(tt + Vector2(0, 1))])
			var cols := [Color(0.95, 0.15, 0.1, 0.4), Color(0.2, 0.9, 0.3, 0.35), Color(0.95, 0.75, 0.15, 0.4)]
			draw_colored_polygon(q, cols[int(it[1])])
			if int(it[1]) != 0:
				draw_set_transform(D.iso(tt + Vector2(0.5, 0.5)), 0.0, Vector2.ONE)
				Art.building(self, ghost_type, ghost_color, true, 1.0, 0.0, 1.0, 1.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var sz: int = D.BUILDINGS[ghost_type]["size"]
	for y in sz:
		for x in sz:
			var t := Vector2(ghost_origin.x + x, ghost_origin.y + y)
			var pts := PackedVector2Array([D.iso(t), D.iso(t + Vector2(1, 0)), D.iso(t + Vector2(1, 1)), D.iso(t + Vector2(0, 1))])
			draw_colored_polygon(pts, Color(0.2, 0.9, 0.3, 0.35) if ghost_ok else Color(0.95, 0.15, 0.1, 0.4))
	var c := D.iso(Vector2(ghost_origin.x + sz * 0.5, ghost_origin.y + sz * 0.5))
	draw_set_transform(c, 0.0, Vector2.ONE)
	Art.building(self, ghost_type, ghost_color, true, 1.0, 0.0, 1.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
