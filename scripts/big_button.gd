class_name BigButton
extends Node2D
## The big diegetic floor button. Step on it to unlock the arrow keys.

signal activated
signal stepped   # every time someone steps onto it

var radius := 95.0
var show_hint := true
var fx_parent: Node = null
var depth := 0.0          # 0 = raised, 1 = fully pressed (springs, so it overshoots)
var depth_vel := 0.0
var pressed := false
var gone := false
var activated_once := false
var act := 0.0            # 0 = red, 1 = green
var flash := 0.0
var t := 0.0


func set_player_on(on: bool) -> void:
	if gone or on == pressed:
		return
	pressed = on
	if on:
		_on_press()
	else:
		Fx.sfx("release", 0.8)


func _on_press() -> void:
	stepped.emit()
	depth_vel += 7.0
	flash = 1.0
	Fx.sfx("press")
	Fx.shake(0.3)
	_ring(global_position, Color("ff6b81") if not activated_once else Color("7bed9f"), radius * 2.0, 0.5, 10.0)
	_burst(global_position, Color("ffa502"), 18, 320.0, 0.55, 6.0)
	if not activated_once:
		activated_once = true
		create_tween().tween_property(self, "act", 1.0, 0.5)
		await get_tree().create_timer(0.15).timeout
		activated.emit()


func vanish() -> void:
	## Pop out of existence once it has been pressed.
	if gone:
		return
	gone = true
	pressed = false
	Fx.sfx("pop", 0.6, -6.0)
	_burst(global_position, Color("ffa502"), 14, 260.0, 0.45, 5.0)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * 1.15, 0.08)
	tw.tween_property(self, "scale", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: visible = false)


func _burst(pos: Vector2, color: Color, amount := 12, speed := 220.0, life := 0.5, size := 5.0) -> void:
	Fx.burst(pos, color, amount, speed, life, size, Vector2.UP, 180.0, Vector2.ZERO, fx_parent)


func _ring(pos: Vector2, color: Color, max_radius := 120.0, duration := 0.5, width := 8.0) -> void:
	Fx.ring(pos, color, max_radius, duration, width, fx_parent)


func _process(delta: float) -> void:
	t += delta
	depth_vel += ((1.0 if pressed else 0.0) - depth) * 300.0 * delta - depth_vel * 14.0 * delta
	depth += depth_vel * delta
	flash = move_toward(flash, 0.0, delta * 3.5)
	queue_redraw()


func _draw() -> void:
	var col := Color("ff4757").lerp(Color("2ed573"), act)
	var pulse := 0.5 + 0.5 * sin(t * 3.0)

	if not activated_once:
		for i in 3:
			draw_circle(Vector2.ZERO, radius + 18.0 + i * 16.0 + pulse * 10.0, Color(col, 0.07))
	draw_circle(Vector2(0, 10), radius + 16.0, Color(0, 0, 0, 0.4))
	draw_circle(Vector2.ZERO, radius + 16.0, Color("2d3436"))
	for i in 24:
		var a0 := TAU * i / 24.0
		var c := Color("fdcb6e") if i % 2 == 0 else Color("2d3436")
		draw_arc(Vector2.ZERO, radius + 8.0, a0, a0 + TAU / 24.0, 6, c, 14.0)
	draw_circle(Vector2.ZERO, radius * 0.9, Color("14161c"))

	var lift := maxf(0.0, 24.0 * (1.0 - depth))
	var r := radius * 0.82
	var side := col.darkened(0.45)
	draw_circle(Vector2.ZERO, r, side)
	draw_rect(Rect2(-r, -lift, r * 2.0, lift), side)
	draw_circle(Vector2(0, -lift), r, col)
	draw_circle(Vector2(0, -lift), r * 0.78, col.lightened(0.12))
	draw_arc(Vector2(0, -lift), r * 0.62, PI * 1.15, PI * 1.65, 14, Color(1, 1, 1, 0.45), 7.0, true)
	if flash > 0.0:
		draw_circle(Vector2(0, -lift), r, Color(1, 1, 1, flash * 0.6))

	if not activated_once and show_hint:
		var bob := sin(t * 4.0) * 7.0
		var y := -radius - 44.0 + bob
		draw_colored_polygon(PackedVector2Array([Vector2(-16, y), Vector2(16, y), Vector2(0, y + 20)]), Color.WHITE)
