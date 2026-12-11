extends Node2D
## The room: floor, the big button, the player, and the arrow keys that appear.

const ROOM := Rect2(70, 70, 1140, 580)
const KEY_ORDER := ["up", "left", "down", "right"]
const KEY_POS := {
	"up": Vector2(980, 406), "left": Vector2(846, 540),
	"down": Vector2(980, 540), "right": Vector2(1114, 540),
}
const KEY_COLOR := {
	"up": Color("48dbfb"), "left": Color("ff6b9d"),
	"down": Color("feca57"), "right": Color("1dd1a1"),
}
const KEY_PITCH := {"up": 1.26, "left": 1.0, "down": 0.84, "right": 1.5}

var player: Player
var button: BigButton
var camera: Camera2D
var hint: Label
var arrows := {}
var unlocked := false
var landed := 0
var win: GameWindow
var dragging_win := false
var drag_off := Vector2.ZERO
var ptr_key: ArrowKey = null


func _ready() -> void:
	camera = Camera2D.new()
	camera.position = Vector2(640, 360)
	add_child(camera)
	Fx.camera = camera
	Fx.world = self

	_add_motes()

	button = BigButton.new()
	button.position = Vector2(220, 520)
	button.activated.connect(_on_unlocked)
	add_child(button)

	player = Player.new()
	player.position = Vector2(640, 330)
	player.bounds = ROOM
	player.z_index = 2
	add_child(player)

	var layer := CanvasLayer.new()
	add_child(layer)
	hint = Label.new()
	hint.text = "WASD to move"
	hint.size = Vector2(1280, 60)
	hint.position = Vector2(0, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 34)
	hint.add_theme_color_override("font_color", Color("dfe6e9"))
	hint.add_theme_color_override("font_outline_color", Color("0c0e14"))
	hint.add_theme_constant_override("outline_size", 10)
	layer.add_child(hint)


func _add_motes() -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, 360)
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(570, 290)
	p.direction = Vector2.UP
	p.spread = 40.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 18.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = Color(0.7, 0.8, 1.0, 0.18)
	add_child(p)


func _set_hint(text: String) -> void:
	hint.text = text
	hint.modulate.a = 0.0
	create_tween().tween_property(hint, "modulate:a", 1.0, 0.4)


func _process(_delta: float) -> void:
	if player.has_moved and hint.text == "WASD to move" and not unlocked:
		_set_hint("Walk to the big red button")

	button.set_player_on(player.position.distance_to(button.position) < button.radius * 0.75)
	for k in arrows:
		var a: ArrowKey = arrows[k]
		var rect := Rect2(a.position - Vector2(a.key_size, a.key_size) * 0.5, Vector2(a.key_size, a.key_size)).grow(-12.0)
		a.set_player_on(rect.has_point(player.position))
	if win:
		var held := func(n: String) -> float:
			return 1.0 if arrows.has(n) and arrows[n].pressed else 0.0
		win.player.drive = Vector2(held.call("right") - held.call("left"), held.call("down") - held.call("up"))


func _key_rect(a: ArrowKey) -> Rect2:
	return Rect2(a.position - Vector2(a.key_size, a.key_size) * 0.5, Vector2(a.key_size, a.key_size))


func _input(event: InputEvent) -> void:
	# Mouse / touch: drag the window by its title bar, or hold a keycap down.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := get_global_mouse_position()
		if event.pressed:
			if win and win.active and win.title_rect().has_point(p):
				dragging_win = true
				drag_off = win.position - p
				win.grab()
				return
			if win and win.body_rect().has_point(p):
				return
			for k in arrows:
				if _key_rect(arrows[k]).has_point(p):
					ptr_key = arrows[k]
					ptr_key.set_key_held(true)
					break
		else:
			if dragging_win:
				dragging_win = false
				win.drop()
			if ptr_key:
				ptr_key.set_key_held(false)
				ptr_key = null
	elif event is InputEventMouseMotion and dragging_win:
		var half := Vector2(GameWindow.W, GameWindow.H + GameWindow.TITLE) * 0.5 + Vector2(8, 8)
		win.position = (get_global_mouse_position() + drag_off).clamp(ROOM.position + half, ROOM.end - half)
		win.tilt(event.relative.x)


func _on_unlocked() -> void:
	unlocked = true
	Fx.hitstop(0.1)
	Fx.flash(Color(1, 1, 1, 0.55), 0.4)
	Fx.shake(0.7)
	Fx.punch_zoom(0.06)
	Fx.sfx("unlock", 1.0, -2.0)
	Fx.ring(button.position, Color("7bed9f"), 440.0, 0.8, 16.0)
	Fx.ring(button.position, Color("ffffff"), 280.0, 0.55, 10.0)
	for c in [Color("ff6b9d"), Color("48dbfb"), Color("feca57"), Color("1dd1a1")]:
		Fx.burst(button.position, c, 24, 520.0, 0.9, 8.0, Vector2.UP, 180.0, Vector2(0, 400))
	Fx.popup_text(Vector2(640, 250), "ARROWS UNLOCKED!", Color("fdcb6e"), 76)
	for i in KEY_ORDER.size():
		_spawn_arrow(KEY_ORDER[i], i)


func _spawn_arrow(dir: String, i: int) -> void:
	await get_tree().create_timer(0.4 + i * 0.17).timeout
	var key := ArrowKey.new()
	key.setup(dir, KEY_COLOR[dir], KEY_PITCH[dir])
	key.position = button.position
	key.scale = Vector2.ZERO
	key.rotation = -TAU
	key.z_index = 1
	add_child(key)
	arrows[dir] = key
	Fx.sfx("pop", 0.7 + i * 0.15, -8.0)
	Fx.burst(button.position, KEY_COLOR[dir], 10, 260.0, 0.4, 5.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(key, "position", KEY_POS[dir], 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(key, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(key, "rotation", 0.0, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_land.bind(key, i))


func _land(key: ArrowKey, i: int) -> void:
	key.armed = true
	key.bounce()
	Fx.sfx("pop", 0.9 + i * 0.2)
	Fx.shake(0.25)
	Fx.ring(key.position, key.color, 120.0, 0.45, 8.0)
	Fx.burst(key.position, key.color, 16, 320.0, 0.5, 6.0)
	landed += 1
	if landed == KEY_ORDER.size():
		_open_window()


func _open_window() -> void:
	win = GameWindow.new()
	win.position = Vector2(960, 205)
	win.scale = Vector2.ZERO
	win.rotation = 0.35
	win.z_index = 5
	add_child(win)
	Fx.sfx("unlock", 0.8, -2.0)
	Fx.flash(Color(1, 0.8, 0.4, 0.35), 0.35)
	Fx.shake(0.5)
	Fx.ring(win.position, Color("ff9f43"), 360.0, 0.6, 12.0)
	Fx.burst(win.position, Color("ff9f43"), 28, 500.0, 0.8, 7.0, Vector2.UP, 180.0, Vector2(0, 300))
	Fx.popup_text(Vector2(640, 330), "A NEW WINDOW!", Color("ff9f43"), 64)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(win, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(win, "rotation", 0.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(win.activate)
	win.reached.connect(func(_n: int) -> void: _set_hint("Drag the window by its title bar!"))
	_set_hint("Stand on the arrow keys to steer the other robot")


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("0c0e14"))
	draw_rect(ROOM.grow(22), Color("3b4256"))
	draw_rect(ROOM.grow(10), Color("2a3042"))
	var tile := 60.0
	for yi in 10:
		for xi in 19:
			var r := Rect2(ROOM.position + Vector2(xi, yi) * tile, Vector2(tile, tile)).intersection(ROOM)
			if r.size.x > 0.0 and r.size.y > 0.0:
				draw_rect(r, Color("232838") if (xi + yi) % 2 == 0 else Color("1f2432"))
	# Soft vignette along the room edges.
	var dark := Color(0, 0, 0, 0.45)
	var clear := Color(0, 0, 0, 0.0)
	var x0 := ROOM.position.x
	var y0 := ROOM.position.y
	var x1 := ROOM.end.x
	var y1 := ROOM.end.y
	var d := 90.0
	draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x0 + d, y0), Vector2(x0 + d, y1), Vector2(x0, y1)]), PackedColorArray([dark, clear, clear, dark]))
	draw_polygon(PackedVector2Array([Vector2(x1 - d, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x1 - d, y1)]), PackedColorArray([clear, dark, dark, clear]))
	draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + d), Vector2(x0, y0 + d)]), PackedColorArray([dark, dark, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(x0, y1 - d), Vector2(x1, y1 - d), Vector2(x1, y1), Vector2(x0, y1)]), PackedColorArray([clear, clear, dark, dark]))
