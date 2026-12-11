class_name GameWindow
extends Node2D
## A little in-game "window" holding its own room: a robot and a button to reach.
## Reaching the button scores and the button jumps elsewhere. A window can also grow its
## own set of arrow keycaps (spawn_keys), which the robot in it can step on to steer
## the robot in the next window.

const W := 460.0
const H := 220.0
const TITLE := 38.0
const KEY_SCALE := 0.47
const KEY_ORDER := ["up", "left", "down", "right"]
const KEY_LOCAL := {
	"up": Vector2(360, 108), "left": Vector2(298, 170),
	"down": Vector2(360, 170), "right": Vector2(422, 170),
}
const KEY_COLOR := {
	"up": Color("48dbfb"), "left": Color("ff6b9d"),
	"down": Color("feca57"), "right": Color("1dd1a1"),
}
const KEY_PITCH := {"up": 1.26, "left": 1.0, "down": 0.84, "right": 1.5}
const KEY_CLUSTER := Rect2(214, 28, 292, 218)   # where the button must not respawn

signal reached(count: int)
signal first_reached
signal keys_ready

var accent := Color("ff9f43")
var body_color := Color("ffeaa7")
var eye_color := Color("e17055")

var player: Player
var button: BigButton
var world: Node2D
var keys := {}                 # direction name -> ArrowKey inside this window
var count := 0
var active := false
var dragging := false
var _landed := 0
var _tilt := 0.0
var _cont: SubViewportContainer
var _flash: ColorRect
var _frame := StyleBoxFlat.new()


class MiniRoom extends Node2D:
	func _draw() -> void:
		var tile := 40.0
		for yi in 6:
			for xi in 12:
				var r := Rect2(Vector2(xi, yi) * tile, Vector2(tile, tile)).intersection(Rect2(0, 0, GameWindow.W, GameWindow.H))
				if r.size.x > 0.0 and r.size.y > 0.0:
					draw_rect(r, Color("2f2833") if (xi + yi) % 2 == 0 else Color("2a242e"))


func _ready() -> void:
	_frame.bg_color = Color("1b1620")
	_frame.border_color = accent
	_frame.set_border_width_all(4)
	_frame.set_corner_radius_all(14)
	_frame.shadow_color = Color(0, 0, 0, 0.5)
	_frame.shadow_size = 18
	_frame.shadow_offset = Vector2(0, 8)

	_cont = SubViewportContainer.new()
	_cont.stretch = true
	_cont.size = Vector2(W, H)
	_cont.position = Vector2(-W / 2.0, -(H + TITLE) / 2.0 + TITLE)
	_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cont)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(W), int(H))
	_cont.add_child(vp)
	world = MiniRoom.new()
	vp.add_child(world)

	player = Player.new()
	player.use_drive = true   # steered from outside (the keycaps in another room)
	player.max_speed = 300.0
	player.scale = Vector2(0.75, 0.75)
	player.bounds = Rect2(-8, -8, W + 16, H + 16)
	player.position = Vector2(80, H * 0.5)
	player.fx_parent = world
	player.enabled = false
	player.set_colors(body_color, accent, eye_color)
	world.add_child(player)

	button = BigButton.new()
	button.radius = 42.0
	button.show_hint = false
	button.fx_parent = world
	button.position = Vector2(150, 60)
	button.stepped.connect(_on_stepped)
	world.add_child(button)
	world.move_child(button, 0)   # draw the button underneath the robot

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.size = Vector2(W, H)
	_flash.position = _cont.position
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func activate() -> void:
	active = true
	player.enabled = true


# ------------------------------------------------------------------ geometry helpers

func title_rect() -> Rect2:
	return Rect2(position + Vector2(-W / 2.0, -(H + TITLE) / 2.0), Vector2(W, TITLE))


func body_rect() -> Rect2:
	return Rect2(position + Vector2(-W / 2.0 - 4.0, -(H + TITLE) / 2.0 - 4.0), Vector2(W + 8.0, H + TITLE + 8.0))


func to_world(p: Vector2) -> Vector2:
	## A point in the main room -> a point inside this window's room.
	return to_local(p) - _cont.position


func _key_rect(k: ArrowKey) -> Rect2:
	var half := Vector2(k.key_size, k.key_size) * 0.5 * k.scale.x
	return Rect2(k.position - half, half * 2.0)


func hit_key(p: Vector2) -> ArrowKey:
	var wp := to_world(p)
	for k in keys.values():
		if _key_rect(k).has_point(wp):
			return k
	return null


func drive_vector() -> Vector2:
	## Direction currently held on this window's keycaps.
	var h := func(n: String) -> float:
		return 1.0 if keys.has(n) and keys[n].pressed else 0.0
	return Vector2(h.call("right") - h.call("left"), h.call("down") - h.call("up"))


# ------------------------------------------------------------------ dragging

func grab() -> void:
	dragging = true
	z_index = 6
	_frame.shadow_size = 34
	_frame.shadow_offset = Vector2(0, 18)
	queue_redraw()
	Fx.sfx("pop", 0.7, -8.0)
	create_tween().tween_property(self, "scale", Vector2.ONE * 1.05, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func tilt(rel_x: float) -> void:
	_tilt = clampf(_tilt + rel_x * 0.004, -0.2, 0.2)


func drop() -> void:
	dragging = false
	z_index = 5
	_frame.shadow_size = 18
	_frame.shadow_offset = Vector2(0, 8)
	queue_redraw()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * 0.95, 0.06)
	tw.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Fx.sfx("bump", 1.5, -10.0)
	Fx.shake(0.15)
	Fx.ring(position + Vector2(0, (H + TITLE) * 0.5), accent, 150.0, 0.35, 6.0)
	Fx.burst(position + Vector2(0, (H + TITLE) * 0.5), Color(0.8, 0.85, 0.95, 0.5), 8, 140.0, 0.4, 5.0, Vector2.UP, 70.0)


# ------------------------------------------------------------------ gameplay

func _process(delta: float) -> void:
	if not active:
		return
	_tilt = lerpf(_tilt, 0.0, minf(1.0, delta * 6.0))
	rotation = lerpf(rotation, _tilt, minf(1.0, delta * 18.0))
	button.set_player_on(player.position.distance_to(button.position) < button.radius * 0.8)
	for k in keys.values():
		var r := _key_rect(k).grow(-6.0)
		k.set_player_on(r.has_point(player.position))


func _on_stepped() -> void:
	if not active:
		return
	count += 1
	queue_redraw()
	reached.emit(count)
	if count == 1:
		first_reached.emit()
	Fx.sfx("unlock", 1.4, -8.0)
	Fx.shake(0.3)
	_flash.color = Color(1, 1, 1, 0.5)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.35)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * 1.07, 0.08)
	tw.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.9).timeout
	_relocate()


func _relocate() -> void:
	var best := Vector2(150, 60)
	var best_d := -1.0
	for i in 40:
		var pos := Vector2(randf_range(60.0, W - 60.0), randf_range(55.0, H - 55.0))
		if not keys.is_empty() and KEY_CLUSTER.has_point(pos):
			continue
		var d := pos.distance_to(player.position)
		if d > best_d:
			best_d = d
			best = pos
		if d > 150.0:
			break
	button.position = best
	button.activated_once = false
	button.act = 0.0
	button.scale = Vector2.ZERO
	create_tween().tween_property(button, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Fx.sfx("pop", 1.3, -8.0)
	Fx.burst(best, accent, 14, 240.0, 0.5, 5.0, Vector2.UP, 180.0, Vector2.ZERO, world)


# ------------------------------------------------------------------ arrow keycaps inside this window

func spawn_keys() -> void:
	for i in KEY_ORDER.size():
		_spawn_key(KEY_ORDER[i], i)


func _spawn_key(dir: String, i: int) -> void:
	await get_tree().create_timer(0.35 + i * 0.15).timeout
	var key := ArrowKey.new()
	key.setup(dir, KEY_COLOR[dir], KEY_PITCH[dir])
	key.fx_parent = world
	key.position = button.position
	key.scale = Vector2.ZERO
	key.rotation = -TAU
	world.add_child(key)
	world.move_child(key, 1)   # above the button, below the robot
	keys[dir] = key
	Fx.sfx("pop", 0.7 + i * 0.15, -8.0)
	Fx.burst(button.position, KEY_COLOR[dir], 10, 240.0, 0.4, 5.0, Vector2.UP, 180.0, Vector2.ZERO, world)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(key, "position", KEY_LOCAL[dir], 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(key, "scale", Vector2.ONE * KEY_SCALE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(key, "rotation", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_land_key.bind(key, i))


func _land_key(key: ArrowKey, i: int) -> void:
	key.armed = true
	key.bounce()
	Fx.sfx("pop", 0.9 + i * 0.2, -6.0)
	Fx.shake(0.15)
	Fx.ring(key.position, key.color, 60.0, 0.4, 5.0, world)
	Fx.burst(key.position, key.color, 10, 200.0, 0.45, 4.0, Vector2.UP, 180.0, Vector2.ZERO, world)
	_landed += 1
	if _landed == KEY_ORDER.size():
		keys_ready.emit()


# ------------------------------------------------------------------ frame

func _draw() -> void:
	var total := Rect2(-W / 2.0 - 4.0, -(H + TITLE) / 2.0 - 4.0, W + 8.0, H + TITLE + 8.0)
	draw_style_box(_frame, total)
	var bar := Rect2(-W / 2.0, -(H + TITLE) / 2.0, W, TITLE)
	draw_rect(bar, accent.darkened(0.25))
	for i in 3:
		draw_circle(bar.position + Vector2(20.0 + i * 22.0, TITLE * 0.5), 7.0, [Color("ff5f56"), Color("ffbd2e"), Color("27c93f")][i])
	for gx in 3:
		for gy in 2:
			draw_circle(bar.position + Vector2(W * 0.5 - 70.0 - gx * 7.0, TITLE * 0.5 - 4.0 + gy * 8.0), 1.8, Color(1, 1, 1, 0.45))
