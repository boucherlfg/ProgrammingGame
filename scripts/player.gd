class_name Player
extends Node2D
## The one character. Moves with WASD and is full of squash, stretch, dust and sound.

var radius := 30.0
var max_speed := 430.0
var keys: Array[int] = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]  # left, right, up, down
var enabled := true
var use_drive := false          # take direction from `drive` instead of the keyboard
var drive := Vector2.ZERO
var fx_parent: Node = null
var eye_color := Color("74b9ff")
const ACCEL := 3400.0
const FRICTION := 3000.0
const STEP_DIST := 80.0

var bounds := Rect2()
var vel := Vector2.ZERO
var look := Vector2.DOWN
var sq := 0.0            # squash amount (+ wide/short, - tall/thin), driven by a spring
var sq_vel := 0.0
var walk_t := 0.0
var step_dist := 0.0
var bump_cd := 0.0
var ant := Vector2.ZERO  # antenna tip offset, springy
var ant_vel := Vector2.ZERO
var blink := 0.0
var blink_in := 2.0
var was_moving := false
var prev_dir := Vector2.ZERO
var has_moved := false

var _body := StyleBoxFlat.new()
var _face := StyleBoxFlat.new()
var _foot := StyleBoxFlat.new()


func _init() -> void:
	_body.bg_color = Color("dfe6e9")
	_body.border_color = Color("74b9ff")
	_body.set_border_width_all(5)
	_body.set_corner_radius_all(18)
	_face.bg_color = Color("1e272e")
	_face.set_corner_radius_all(12)
	_foot.bg_color = Color("636e72")
	_foot.set_corner_radius_all(6)


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if enabled and use_drive:
		dir = drive
	elif enabled:
		dir = Vector2(
			float(Input.is_physical_key_pressed(keys[1])) - float(Input.is_physical_key_pressed(keys[0])),
			float(Input.is_physical_key_pressed(keys[3])) - float(Input.is_physical_key_pressed(keys[2])))
	if dir.length() > 1.0:
		dir = dir.normalized()

	if dir != Vector2.ZERO:
		if prev_dir != Vector2.ZERO and dir.dot(prev_dir) < -0.5 and vel.length() > 150.0:
			_skid()
		vel = vel.move_toward(dir * max_speed, ACCEL * delta)
		look = look.lerp(dir, minf(1.0, delta * 14.0))
	else:
		vel = vel.move_toward(Vector2.ZERO, FRICTION * delta)
	prev_dir = dir

	var speed := vel.length()
	var moving := speed > 40.0
	if moving and not was_moving:
		_start_moving()
	elif was_moving and not moving:
		_stop_moving()
	was_moving = moving

	position += vel * delta
	bump_cd = maxf(0.0, bump_cd - delta)
	_collide()

	if moving:
		has_moved = true
		walk_t += delta * (6.0 + speed * 0.012)
		step_dist += speed * delta
		if step_dist >= STEP_DIST:
			step_dist -= STEP_DIST
			_step()

	# Springs: body squash and antenna.
	sq_vel += (-sq * 420.0 - sq_vel * 17.0) * delta
	sq += sq_vel * delta
	ant_vel += ((-vel * 0.045 - ant) * 520.0 - ant_vel * 13.0) * delta
	ant += ant_vel * delta

	blink_in -= delta
	if blink_in <= 0.0:
		blink = 0.12
		blink_in = randf_range(1.5, 4.0)
	blink = maxf(0.0, blink - delta)
	queue_redraw()


func set_colors(body: Color, border: Color, eyes: Color) -> void:
	_body.bg_color = body
	_body.border_color = border
	eye_color = eyes


func _burst(pos: Vector2, color: Color, amount := 12, speed := 220.0, life := 0.5, size := 5.0,
		dir := Vector2.UP, spread := 180.0) -> void:
	Fx.burst(pos, color, amount, speed, life, size, dir, spread, Vector2.ZERO, fx_parent)


func _feet() -> Vector2:
	return global_position + Vector2(0, radius * 0.9)


func _start_moving() -> void:
	sq_vel -= 3.5
	_burst(_feet(), Color(0.8, 0.85, 0.95, 0.5), 6, 90.0, 0.4, 5.0, Vector2.UP, 70.0)


func _stop_moving() -> void:
	sq_vel += 3.0


func _skid() -> void:
	Fx.sfx("step", 0.7, -8.0)
	sq_vel += 4.0
	_burst(_feet(), Color(0.8, 0.85, 0.95, 0.6), 10, 150.0, 0.45, 6.0, -vel.normalized(), 50.0)


func _step() -> void:
	Fx.sfx("step", randf_range(0.85, 1.25), -13.0)
	sq_vel += 1.8
	_burst(_feet(), Color(0.8, 0.85, 0.95, 0.35), 3, 60.0, 0.35, 4.0, Vector2.UP, 90.0)


func _collide() -> void:
	var lo := bounds.position + Vector2(radius, radius)
	var hi := bounds.end - Vector2(radius, radius)
	var hit := Vector2.ZERO
	var impact := 0.0
	if position.x < lo.x:
		position.x = lo.x
		impact = maxf(impact, -vel.x)
		hit.x = 1.0
		vel.x = maxf(vel.x, 0.0)
	elif position.x > hi.x:
		position.x = hi.x
		impact = maxf(impact, vel.x)
		hit.x = -1.0
		vel.x = minf(vel.x, 0.0)
	if position.y < lo.y:
		position.y = lo.y
		impact = maxf(impact, -vel.y)
		hit.y = 1.0
		vel.y = maxf(vel.y, 0.0)
	elif position.y > hi.y:
		position.y = hi.y
		impact = maxf(impact, vel.y)
		hit.y = -1.0
		vel.y = minf(vel.y, 0.0)
	if impact > 160.0 and bump_cd <= 0.0:
		_bump(hit.normalized(), impact)


func _bump(normal: Vector2, impact: float) -> void:
	bump_cd = 0.25
	Fx.sfx("bump", randf_range(0.95, 1.1))
	Fx.shake(clampf(impact / max_speed * 0.5, 0.15, 0.5))
	sq_vel += 7.0
	vel += normal * 110.0
	_burst(global_position - normal * radius, Color(0.8, 0.85, 0.95, 0.7), 8, 170.0, 0.4, 6.0, normal, 60.0)


func _draw() -> void:
	var speed := vel.length()
	var k := clampf(speed / max_speed, 0.0, 1.0)
	var bob := -absf(sin(walk_t)) * 9.0 * k
	var sx := 1.0 + sq - k * 0.04
	var sy := 1.0 - sq + k * 0.05
	var lean := clampf(vel.x / max_speed, -1.0, 1.0) * 0.12

	# Shadow (shrinks as the body hops up).
	draw_set_transform(Vector2(0, radius * 0.98), 0.0, Vector2(1.0 + bob * 0.015, 0.32))
	draw_circle(Vector2.ZERO, radius * 0.95, Color(0, 0, 0, 0.38))

	# Body is scaled around its centre, then shifted so the feet stay planted.
	draw_set_transform(Vector2(0, bob + radius * (1.0 - sy)), lean, Vector2(sx, sy))
	var lift_a := maxf(0.0, sin(walk_t)) * 7.0 * k
	var lift_b := maxf(0.0, -sin(walk_t)) * 7.0 * k
	draw_style_box(_foot, Rect2(-24, radius - 8 - lift_a, 18, 14))
	draw_style_box(_foot, Rect2(6, radius - 8 - lift_b, 18, 14))

	var half := radius * 0.95
	draw_line(Vector2(0, -half), Vector2(ant.x, -half - 18.0 + ant.y), Color("b2bec3"), 4.0, true)
	draw_circle(Vector2(ant.x, -half - 18.0 + ant.y), 7.0, Color("ff7675"))

	draw_style_box(_body, Rect2(-half, -half, half * 2.0, half * 2.0))
	draw_style_box(_face, Rect2(-21, -15, 42, 28))
	var eye := Vector2(look.x * 5.0, look.y * 4.0)
	for ex in [-10.0, 10.0]:
		var c := Vector2(ex, -1.0) + eye
		if blink > 0.0:
			draw_line(c + Vector2(-5, 0), c + Vector2(5, 0), eye_color, 3.0, true)
		else:
			draw_circle(c, 5.5, eye_color)
			draw_circle(c + Vector2(1.5, -1.5), 1.8, Color.WHITE)
