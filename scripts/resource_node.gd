extends Node2D
## Ressource naturelle : arbre, mine d'or, carrière, baies.

const D = preload("res://scripts/data.gd")
const Art = preload("res://scripts/art.gd")

var game
var id := 0
var kind := "resource"
var type := ""
var pid := -1
var tx := 0
var ty := 0
var size := 1
var center := Vector2.ZERO
var amount := 100.0
var max_amount := 100.0
var dead := false
var variant := 0
var selected := false
var sel_color := Color.WHITE
var st := {"hp": 1.0, "am": 0.0, "ap": 0.0, "cls": []}
var hp := 1.0
var last_k := -1
## Instant jusqu'auquel la ressource est ignorée (un villageois n'a pas pu l'atteindre).
var blocked_until := 0.0


func setup(g, t: String, x: int, y: int) -> void:
	game = g
	type = t
	tx = x
	ty = y
	center = Vector2(x + 0.5, y + 0.5)
	amount = D.RES_AMOUNT[t]
	max_amount = amount
	variant = int(absf(sin(x * 12.9898 + y * 78.233) * 43758.5453)) % 97
	position = D.iso(center)
	if t == "tree":
		var s := 0.85 + (variant % 5) * 0.08
		scale = Vector2(s if variant % 2 == 0 else -s, s)


var p: Vector2:
	get:
		return center


func max_hp() -> float:
	return 1.0


func refresh() -> void:
	var k := int(amount / max_amount * 8.0)
	if k != last_k:
		last_k = k
		queue_redraw()


func set_selected(v: bool, col := Color.WHITE) -> void:
	selected = v
	sel_color = col
	queue_redraw()


func _draw() -> void:
	if selected:
		var pts := PackedVector2Array([Art.P(-0.5, -0.5, 0), Art.P(0.5, -0.5, 0), Art.P(0.5, 0.5, 0), Art.P(-0.5, 0.5, 0), Art.P(-0.5, -0.5, 0)])
		draw_polyline(pts, sel_color, 1.5, true)
	Art.resource(self, type, variant, amount / max_amount)
