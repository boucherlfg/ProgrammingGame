class_name ArrowKey
extends Node2D
## A big diegetic keycap mirroring one keyboard arrow. Presses when the real key is
## held or when the character stands on it.

var dir_name := "up"
var color := Color.WHITE
var key_size := 120.0
var pitch := 1.0
var armed := false
var fx_parent: Node = null

var depth := 0.0
var depth_vel := 0.0
var key_held := false
var player_on := false
var pressed := false
var flash := 0.0

var _side := StyleBoxFlat.new()
var _cap := StyleBoxFlat.new()


func setup(dir: String, c: Color, p: float) -> void:
	dir_name = dir
	color = c
	pitch = p
	_side.bg_color = c.darkened(0.5)
	_side.set_corner_radius_all(22)
	_cap.bg_color = c
	_cap.set_corner_radius_all(22)
	_cap.border_color = c.lightened(0.35)
	_cap.set_border_width_all(4)


func set_key_held(b: bool) -> void:
	key_held = b
	_refresh()


func set_player_on(b: bool) -> void:
	player_on = b
	_refresh()


func bounce() -> void:
	depth_vel += 6.0


func _refresh() -> void:
	if not armed:
		return
	var now := key_held or player_on
	if now == pressed:
		return
	pressed = now
	if pressed:
		depth_vel += 6.0
		flash = 1.0
		Fx.sfx("arrow", pitch)
		Fx.shake(0.12)
		var k := scale.x
		Fx.ring(global_position, color, 110.0 * k, 0.4, 7.0 * k + 1.0, fx_parent)
		Fx.burst(global_position, color, 12, 280.0 * k, 0.45, 5.0, Vector2.UP, 180.0, Vector2.ZERO, fx_parent)
	else:
		Fx.sfx("release", pitch)


func _process(delta: float) -> void:
	depth_vel += ((1.0 if pressed else 0.0) - depth) * 320.0 * delta - depth_vel * 14.0 * delta
	depth += depth_vel * delta
	flash = move_toward(flash, 0.0, delta * 3.0)
	queue_redraw()


func _draw() -> void:
	var s := key_size
	var lift := maxf(0.0, 20.0 * (1.0 - depth))
	if pressed or flash > 0.0:
		var a := maxf(flash, 0.35 if pressed else 0.0)
		for i in 3:
			draw_rect(Rect2(-s / 2 - 10 - i * 10, -s / 2 - 10 - i * 10, s + 20 + i * 20, s + 20 + i * 20), Color(color, 0.12 * a), true)
	draw_rect(Rect2(-s / 2 + 4, -s / 2 + 12, s, s), Color(0, 0, 0, 0.35))
	draw_style_box(_side, Rect2(-s / 2, -s / 2, s, s))
	draw_style_box(_cap, Rect2(-s / 2, -s / 2 - lift, s, s))
	if flash > 0.0:
		draw_rect(Rect2(-s / 2, -s / 2 - lift, s, s), Color(1, 1, 1, flash * 0.5), true)

	var angle := {"up": 0.0, "right": PI * 0.5, "down": PI, "left": PI * 1.5}[dir_name] as float
	var pts := PackedVector2Array([
		Vector2(0, -s * 0.28), Vector2(s * 0.26, 0), Vector2(s * 0.1, 0), Vector2(s * 0.1, s * 0.26),
		Vector2(-s * 0.1, s * 0.26), Vector2(-s * 0.1, 0), Vector2(-s * 0.26, 0)])
	for i in pts.size():
		pts[i] = pts[i].rotated(angle) + Vector2(0, -lift + 2)
	draw_colored_polygon(pts, Color(1, 1, 1, 0.92))
