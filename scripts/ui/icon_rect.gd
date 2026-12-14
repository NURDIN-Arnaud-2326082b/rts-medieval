extends Control
## Petite icône dessinée (ressources, population…).

const Art = preload("res://scripts/art.gd")

var kind := "res"
var id := "food"
var col := Color.WHITE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	Art.icon(self, kind, id, col, size * 0.5, minf(size.x, size.y))
