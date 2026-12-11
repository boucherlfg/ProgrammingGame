class_name VictoryStar
extends Node2D
## A big golden star with spinning rays: the "you win" picture (no text).

var spin := 0.0
var t := 0.0


func _process(delta: float) -> void:
	spin += delta * 0.6
	t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(t * 4.0) * 0.04
	for i in 14:
		var a := spin + TAU * i / 14.0
		var pts := PackedVector2Array([
			Vector2.ZERO,
			Vector2.from_angle(a - 0.09) * 360.0 * pulse,
			Vector2.from_angle(a + 0.09) * 360.0 * pulse,
		])
		draw_colored_polygon(pts, Color(1.0, 0.9, 0.4, 0.14))
	var star := PackedVector2Array()
	for i in 10:
		var r := 120.0 if i % 2 == 0 else 52.0
		star.append(Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * r * pulse)
	draw_colored_polygon(star, Color("fdcb6e"))
	var outline := star.duplicate()
	outline.append(star[0])
	draw_polyline(outline, Color("f39c12"), 8.0, true)
	draw_circle(Vector2(-18, -22), 14.0, Color(1, 1, 1, 0.55))
