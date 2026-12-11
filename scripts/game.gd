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
var arrows := {}
var unlocked := false
var landed := 0
var win2: GameWindow
var win3: GameWindow
var win4: GameWindow
var won := false
var windows: Array[GameWindow] = []
var drag_win: GameWindow = null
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


func _process(_delta: float) -> void:
	button.set_player_on(player.position.distance_to(button.position) < button.radius * 0.75)
	for k in arrows:
		var a: ArrowKey = arrows[k]
		var rect := Rect2(a.position - Vector2(a.key_size, a.key_size) * 0.5, Vector2(a.key_size, a.key_size)).grow(-12.0)
		a.set_player_on(rect.has_point(player.position))
	if win2:
		win2.player.drive = _drive_from(arrows)
	if win3 and win2:
		win3.player.drive = win2.drive_vector()
	if win4 and win3:
		win4.player.drive = win3.drive_vector()


func _drive_from(keys: Dictionary) -> Vector2:
	var h := func(n: String) -> float:
		return 1.0 if keys.has(n) and keys[n].pressed else 0.0
	return Vector2(h.call("right") - h.call("left"), h.call("down") - h.call("up"))


func _key_rect(a: ArrowKey) -> Rect2:
	return Rect2(a.position - Vector2(a.key_size, a.key_size) * 0.5, Vector2(a.key_size, a.key_size))


func _input(event: InputEvent) -> void:
	# Mouse / touch: drag a window by its title bar, or hold a keycap down.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := get_global_mouse_position()
		if event.pressed:
			for i in range(windows.size() - 1, -1, -1):
				var w := windows[i]
				if w.active and w.title_rect().has_point(p):
					drag_win = w
					drag_off = w.position - p
					w.grab()
					return
				if w.body_rect().has_point(p):
					var k := w.hit_key(p)
					if k:
						ptr_key = k
						k.set_key_held(true)
					return
			for k in arrows:
				if _key_rect(arrows[k]).has_point(p):
					ptr_key = arrows[k]
					ptr_key.set_key_held(true)
					break
		else:
			if drag_win:
				drag_win.drop()
				drag_win = null
			if ptr_key:
				ptr_key.set_key_held(false)
				ptr_key = null
	elif event is InputEventMouseMotion and drag_win:
		var half := Vector2(GameWindow.W, GameWindow.H + GameWindow.TITLE) * 0.5 + Vector2(8, 8)
		drag_win.position = (get_global_mouse_position() + drag_off).clamp(ROOM.position + half, ROOM.end - half)
		drag_win.tilt(event.relative.x)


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
	for i in KEY_ORDER.size():
		_spawn_arrow(KEY_ORDER[i], i)
	await get_tree().create_timer(0.3).timeout
	button.vanish()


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
	win2 = _make_window(Vector2(960, 205), Color("ff9f43"), Color("ffeaa7"), Color("e17055"))
	win2.first_reached.connect(_on_win2_first_reached)


func _on_win2_first_reached() -> void:
	# The second robot reached its button: arrows appear in ITS window,
	# and once they have landed a third window opens.
	win2.keys_ready.connect(_open_third_window, CONNECT_ONE_SHOT)
	win2.spawn_keys()


func _open_third_window() -> void:
	win3 = _make_window(Vector2(370, 205), Color("1dd1a1"), Color("c8f7e4"), Color("10ac84"))
	win3.first_reached.connect(_on_win3_first_reached)


func _on_win3_first_reached() -> void:
	# Same again: keycaps grow in window 3, then a fourth window opens.
	win3.keys_ready.connect(_open_fourth_window, CONNECT_ONE_SHOT)
	win3.spawn_keys()


func _open_fourth_window() -> void:
	win4 = _make_window(Vector2(420, 470), Color("ff6b9d"), Color("ffd6e7"), Color("e84393"))
	win4.first_reached.connect(_on_victory)


func _all_robots() -> Array[Player]:
	var out: Array[Player] = [player]
	for w in windows:
		out.append(w.player)
	return out


func _on_victory() -> void:
	if won:
		return
	won = true
	Fx.hitstop(0.15)
	Fx.flash(Color(1, 0.95, 0.7, 0.85), 0.9)
	Fx.shake(1.0)
	Fx.punch_zoom(0.1)
	Fx.sfx("unlock", 1.0, 0.0)
	Fx.ring(Vector2(640, 330), Color("fdcb6e"), 700.0, 1.0, 22.0)
	Fx.ring(Vector2(640, 330), Color.WHITE, 480.0, 0.7, 14.0)

	var star := VictoryStar.new()
	star.position = Vector2(640, 330)
	star.z_index = 30
	star.scale = Vector2.ZERO
	add_child(star)
	create_tween().tween_property(star, "scale", Vector2.ONE, 1.0).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	for w in windows:
		var tw := create_tween().set_loops(8)
		tw.tween_property(w, "scale", Vector2.ONE * 1.05, 0.25)
		tw.tween_property(w, "scale", Vector2.ONE, 0.25)

	# Fireworks, confetti and happy robots for a few seconds.
	var colors := [Color("ff6b9d"), Color("48dbfb"), Color("feca57"), Color("1dd1a1"), Color("ff9f43"), Color.WHITE]
	for i in 18:
		await get_tree().create_timer(0.28).timeout
		var pos := Vector2(randf_range(ROOM.position.x + 80, ROOM.end.x - 80), randf_range(ROOM.position.y + 60, ROOM.end.y - 160))
		var c: Color = colors[randi() % colors.size()]
		Fx.ring(pos, c, 160.0, 0.5, 8.0)
		Fx.burst(pos, c, 34, 480.0, 0.9, 7.0, Vector2.UP, 180.0, Vector2(0, 260))
		Fx.sfx("pop", randf_range(0.9, 1.6), -4.0)
		Fx.shake(0.12)
		Fx.burst(Vector2(ROOM.position.x + 20, ROOM.end.y - 10), colors[randi() % colors.size()], 18, 800.0, 1.2, 8.0, Vector2(1, -1.4).normalized(), 25.0, Vector2(0, 700))
		Fx.burst(Vector2(ROOM.end.x - 20, ROOM.end.y - 10), colors[randi() % colors.size()], 18, 800.0, 1.2, 8.0, Vector2(-1, -1.4).normalized(), 25.0, Vector2(0, 700))
		for r in _all_robots():
			r.sq_vel = -9.0


func _make_window(pos: Vector2, accent: Color, body: Color, eyes: Color) -> GameWindow:
	var w := GameWindow.new()
	w.accent = accent
	w.body_color = body
	w.eye_color = eyes
	w.position = pos
	w.scale = Vector2.ZERO
	w.rotation = 0.35
	w.z_index = 5
	add_child(w)
	windows.append(w)
	Fx.sfx("unlock", 0.8, -2.0)
	Fx.flash(Color(accent, 0.35), 0.35)
	Fx.shake(0.5)
	Fx.ring(pos, accent, 360.0, 0.6, 12.0)
	Fx.burst(pos, accent, 28, 500.0, 0.8, 7.0, Vector2.UP, 180.0, Vector2(0, 300))
	var tw := create_tween().set_parallel(true)
	tw.tween_property(w, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(w, "rotation", 0.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(w.activate)
	return w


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
