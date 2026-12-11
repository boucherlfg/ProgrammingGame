class_name GameWindow
extends Node2D
## A little in-game "window" holding a second room: another robot (steered with the
## arrow keys) and a button to reach. Reaching it scores and the button jumps elsewhere.

const W := 460.0
const H := 220.0
const TITLE := 38.0
const ACCENT := Color("ff9f43")

signal reached(count: int)

var player: Player
var button: BigButton
var world: Node2D
var count := 0
var active := false
var dragging := false
var _tilt := 0.0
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
		draw_rect(Rect2(0, 0, GameWindow.W, GameWindow.H), Color(0, 0, 0, 0.0))


func _ready() -> void:
	_frame.bg_color = Color("1b1620")
	_frame.border_color = ACCENT
	_frame.set_border_width_all(4)
	_frame.set_corner_radius_all(14)
	_frame.shadow_color = Color(0, 0, 0, 0.5)
	_frame.shadow_size = 18
	_frame.shadow_offset = Vector2(0, 8)

	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.size = Vector2(W, H)
	cont.position = Vector2(-W / 2.0, -(H + TITLE) / 2.0 + TITLE)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(W), int(H))
	cont.add_child(vp)
	world = MiniRoom.new()
	vp.add_child(world)

	player = Player.new()
	player.use_drive = true   # steered by the on-screen arrow keycaps
	player.max_speed = 300.0
	player.scale = Vector2(0.75, 0.75)
	player.bounds = Rect2(-8, -8, W + 16, H + 16)
	player.position = Vector2(80, H * 0.5)
	player.fx_parent = world
	player.enabled = false
	player.set_colors(Color("ffeaa7"), Color("ff9f43"), Color("e17055"))
	world.add_child(player)

	button = BigButton.new()
	button.radius = 42.0
	button.show_hint = false
	button.fx_parent = world
	button.position = Vector2(W - 90.0, H * 0.5)
	button.stepped.connect(_on_stepped)
	world.add_child(button)
	world.move_child(button, 0)   # draw the button underneath the robot

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.size = Vector2(W, H)
	_flash.position = cont.position
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func activate() -> void:
	active = true
	player.enabled = true


func title_rect() -> Rect2:
	return Rect2(position + Vector2(-W / 2.0, -(H + TITLE) / 2.0), Vector2(W, TITLE))


func body_rect() -> Rect2:
	return Rect2(position + Vector2(-W / 2.0 - 4.0, -(H + TITLE) / 2.0 - 4.0), Vector2(W + 8.0, H + TITLE + 8.0))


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
	Fx.ring(position + Vector2(0, (H + TITLE) * 0.5), ACCENT, 150.0, 0.35, 6.0)
	Fx.burst(position + Vector2(0, (H + TITLE) * 0.5), Color(0.8, 0.85, 0.95, 0.5), 8, 140.0, 0.4, 5.0, Vector2.UP, 70.0)


func _process(delta: float) -> void:
	if active:
		_tilt = lerpf(_tilt, 0.0, minf(1.0, delta * 6.0))
		rotation = lerpf(rotation, _tilt, minf(1.0, delta * 18.0))
	if active:
		button.set_player_on(player.position.distance_to(button.position) < button.radius * 0.8)


func _on_stepped() -> void:
	if not active:
		return
	count += 1
	queue_redraw()
	reached.emit(count)
	Fx.sfx("unlock", 1.4, -8.0)
	Fx.shake(0.3)
	Fx.popup_text(Vector2(W * 0.5, H * 0.4), "NICE!", ACCENT.lightened(0.3), 64, 60.0, world)
	_flash.color = Color(1, 1, 1, 0.5)
	create_tween().tween_property(_flash, "color:a", 0.0, 0.35)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * 1.07, 0.08)
	tw.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.9).timeout
	_relocate()


func _relocate() -> void:
	var pos := Vector2(W * 0.5, H * 0.5)
	for i in 30:
		pos = Vector2(randf_range(60.0, W - 60.0), randf_range(55.0, H - 55.0))
		if pos.distance_to(player.position) > 150.0:
			break
	button.position = pos
	button.activated_once = false
	button.act = 0.0
	button.scale = Vector2.ZERO
	create_tween().tween_property(button, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Fx.sfx("pop", 1.3, -8.0)
	Fx.burst(pos, ACCENT, 14, 240.0, 0.5, 5.0, Vector2.UP, 180.0, Vector2.ZERO, world)


func _draw() -> void:
	var total := Rect2(-W / 2.0 - 4.0, -(H + TITLE) / 2.0 - 4.0, W + 8.0, H + TITLE + 8.0)
	draw_style_box(_frame, total)
	var bar := Rect2(-W / 2.0, -(H + TITLE) / 2.0, W, TITLE)
	draw_rect(bar, ACCENT.darkened(0.25))
	for i in 3:
		draw_circle(bar.position + Vector2(20.0 + i * 22.0, TITLE * 0.5), 7.0, [Color("ff5f56"), Color("ffbd2e"), Color("27c93f")][i])
	for gx in 3:
		for gy in 2:
			draw_circle(bar.position + Vector2(W * 0.5 - 70.0 - gx * 7.0, TITLE * 0.5 - 4.0 + gy * 8.0), 1.8, Color(1, 1, 1, 0.45))
	var font := ThemeDB.fallback_font
	draw_string(font, bar.position + Vector2(0, TITLE * 0.5 + 8.0), "WINDOW 2", HORIZONTAL_ALIGNMENT_CENTER, W, 22, Color.WHITE)
	draw_string(font, bar.position + Vector2(0, TITLE * 0.5 + 8.0), "x %d  " % count, HORIZONTAL_ALIGNMENT_RIGHT, W, 22, Color("ffeaa7"))
