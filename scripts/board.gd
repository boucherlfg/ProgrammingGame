class_name Board
extends Control
## The play field: a grid with the robot on it. Executes one command at a time.

const GRID := 7
const START_CELL := Vector2(3, 3)
const DIRS := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]  # up, right, down, left

var cell := START_CELL      # logical cell (integer coords)
var rpos := START_CELL      # animated position, in cell units
var face := 0               # 0=up 1=right 2=down 3=left
var rang := 0.0             # animated rotation (radians)
var trail: Array[Vector2] = [START_CELL]
var speed := 0.35


func _process(_delta: float) -> void:
	queue_redraw()


func reset() -> void:
	cell = START_CELL
	rpos = START_CELL
	face = 0
	rang = 0.0
	trail = [START_CELL]


func execute(cmd: int) -> void:
	match cmd:
		CommandBlock.Cmd.FORWARD: await _move(face)
		CommandBlock.Cmd.BACK: await _move((face + 2) % 4)
		CommandBlock.Cmd.LEFT: await _move((face + 3) % 4)
		CommandBlock.Cmd.RIGHT: await _move((face + 1) % 4)
		CommandBlock.Cmd.TURN_LEFT: await _turn(-1)
		CommandBlock.Cmd.TURN_RIGHT: await _turn(1)


func _move(dir: int) -> void:
	var target: Vector2 = cell + DIRS[dir]
	if target.x < 0 or target.y < 0 or target.x >= GRID or target.y >= GRID:
		# Bump into the wall.
		var t := create_tween()
		t.tween_property(self, "rpos", cell + DIRS[dir] * 0.2, speed * 0.25)
		t.tween_property(self, "rpos", cell, speed * 0.25)
		await t.finished
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "rpos", target, speed)
	await tw.finished
	cell = target
	trail.append(cell)


func _turn(dir: int) -> void:
	face = (face + dir + 4) % 4
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "rang", rang + dir * PI * 0.5, speed)
	await tw.finished


func _draw() -> void:
	var cs := minf(size.x, size.y) / GRID
	var origin := (size - Vector2(cs, cs) * GRID) * 0.5
	draw_rect(Rect2(origin, Vector2(cs, cs) * GRID), Color("1e272e"))
	for y in GRID:
		for x in GRID:
			var col := Color("2f3640") if (x + y) % 2 == 0 else Color("353b48")
			draw_rect(Rect2(origin + Vector2(x, y) * cs, Vector2(cs, cs)).grow(-1), col)

	# Trail
	if trail.size() > 1:
		var pts := PackedVector2Array()
		for p in trail:
			pts.append(origin + (p + Vector2(0.5, 0.5)) * cs)
		draw_polyline(pts, Color(0.3, 0.8, 1.0, 0.35), cs * 0.12, true)

	# Robot
	var center := origin + (rpos + Vector2(0.5, 0.5)) * cs
	draw_set_transform(center, rang, Vector2.ONE)
	var s := cs * 0.36
	var body := StyleBoxFlat.new()
	body.bg_color = Color("dfe6e9")
	body.border_color = Color("636e72")
	body.set_border_width_all(int(cs * 0.04))
	body.set_corner_radius_all(int(cs * 0.12))
	draw_style_box(body, Rect2(Vector2(-s, -s), Vector2(s, s) * 2.0))
	# Eyes (robot faces "up" at rotation 0)
	draw_circle(Vector2(-s * 0.4, -s * 0.35), s * 0.2, Color("0984e3"))
	draw_circle(Vector2(s * 0.4, -s * 0.35), s * 0.2, Color("0984e3"))
	# Nose / direction marker
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -s * 1.35), Vector2(s * 0.45, -s * 0.95), Vector2(-s * 0.45, -s * 0.95),
	]), Color("d63031"))
	# Antenna-free "mouth" to tell front from back
	draw_rect(Rect2(Vector2(-s * 0.45, s * 0.2), Vector2(s * 0.9, s * 0.18)), Color("b2bec3"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
