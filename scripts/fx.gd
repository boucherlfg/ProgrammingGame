extends Node
## Global "juice" toolkit (autoload "Fx"): procedural sound effects, particle bursts,
## rings, screen shake, hit-stop, flashes, zoom punches and popup text.

const RATE := 22050

var camera: Camera2D
var world: Node

var sounds := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _trauma := 0.0
var _flash: ColorRect
var _hitstops := 0
var _zoom_tween: Tween


class FxRing extends Node2D:
	var t := 0.0:
		set(v):
			t = v
			queue_redraw()
	var color := Color.WHITE
	var max_r := 100.0
	var width := 8.0

	func _draw() -> void:
		var r := max_r * (1.0 - pow(1.0 - t, 3.0))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, 1.0 - t), width * (1.0 - t) + 1.0, true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_build_sounds()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_trauma = maxf(0.0, _trauma - delta * 1.6)
	if camera:
		var s := _trauma * _trauma
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s * 42.0
		camera.rotation = randf_range(-1, 1) * s * 0.03


# ------------------------------------------------------------------ effects

func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func hitstop(duration := 0.07) -> void:
	_hitstops += 1
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	_hitstops -= 1
	if _hitstops <= 0:
		_hitstops = 0
		Engine.time_scale = 1.0


func flash(color: Color, duration := 0.3) -> void:
	_flash.color = color
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, duration)


func punch_zoom(amount := 0.05) -> void:
	if camera == null:
		return
	if _zoom_tween:
		_zoom_tween.kill()
	camera.zoom = Vector2.ONE * (1.0 + amount)
	_zoom_tween = create_tween()
	_zoom_tween.tween_property(camera, "zoom", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func sfx(sound: String, pitch := 1.0, volume_db := -4.0) -> void:
	if not sounds.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = sounds[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func burst(pos: Vector2, color: Color, amount := 12, speed := 220.0, life := 0.5, size := 5.0,
		dir := Vector2.UP, spread := 180.0, gravity := Vector2.ZERO, parent: Node = null) -> void:
	var w: Node = parent if parent else world
	if w == null:
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = gravity
	p.damping_min = speed * 0.5
	p.damping_max = speed
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	var g := Gradient.new()
	g.set_color(0, color)
	g.set_color(1, Color(color, 0.0))
	p.color_ramp = g
	p.z_index = 20
	w.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)


func ring(pos: Vector2, color: Color, max_radius := 120.0, duration := 0.5, width := 8.0, parent: Node = null) -> void:
	var w: Node = parent if parent else world
	if w == null:
		return
	var r := FxRing.new()
	r.position = pos
	r.color = color
	r.max_r = max_radius
	r.width = width
	r.z_index = 19
	w.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "t", 1.0, duration)
	tw.tween_callback(r.queue_free)


func popup_text(pos: Vector2, text: String, color := Color.WHITE, font_size := 48, rise := 90.0, parent: Node = null) -> void:
	var w: Node = parent if parent else world
	if w == null:
		return
	var l := Label.new()
	l.text = text
	l.size = Vector2(900, 120)
	l.position = pos - l.size * 0.5
	l.pivot_offset = l.size * 0.5
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1b1f27"))
	l.add_theme_constant_override("outline_size", 14)
	l.z_index = 50
	l.scale = Vector2(0.2, 0.2)
	w.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y - rise, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ sound synthesis

func _build_sounds() -> void:
	sounds["step"] = _stream(_synth(100, 100, 0.06, 0.5, "noise", 2.0))
	sounds["bump"] = _stream(_synth(160, 45, 0.22, 0.9, "thud", 2.0))
	sounds["press"] = _stream(_mix(_synth(110, 40, 0.4, 1.0, "thud", 1.5), _synth(900, 300, 0.06, 0.35, "square", 2.0)))
	sounds["release"] = _stream(_synth(500, 250, 0.07, 0.35, "sine", 2.0))
	sounds["pop"] = _stream(_synth(280, 880, 0.14, 0.6, "sine", 1.5))
	sounds["arrow"] = _stream(_mix(_synth(660, 660, 0.25, 0.5, "bell", 2.5), _synth(1500, 700, 0.03, 0.25, "square", 2.0)))
	var seq := PackedByteArray()
	for f in [523.0, 659.0, 784.0]:
		seq.append_array(_synth(f, f, 0.1, 0.5, "bell", 1.2))
	seq.append_array(_synth(1047.0, 1047.0, 0.45, 0.5, "bell", 2.0))
	sounds["unlock"] = _stream(seq)


func _synth(f0: float, f1: float, dur: float, vol: float, kind: String, decay: float) -> PackedByteArray:
	var n := int(dur * RATE)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := f0 * pow(f1 / f0, t)
		phase += TAU * f / float(RATE)
		var env := pow(1.0 - t, decay) * minf(1.0, float(i) / (RATE * 0.003))
		var s := 0.0
		match kind:
			"sine":
				s = sin(phase)
			"bell":
				s = sin(phase) * 0.7 + sin(phase * 2.01) * 0.3 + sin(phase * 3.2) * 0.12
			"square":
				s = 0.5 * signf(sin(phase))
			"noise":
				lp += (randf() * 2.0 - 1.0 - lp) * 0.25
				s = lp * 2.0
			"thud":
				lp += (randf() * 2.0 - 1.0 - lp) * 0.1
				s = sin(phase) * 0.9 + lp * 0.6
		buf.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	return buf


func _mix(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var n := maxi(a.size(), b.size()) / 2
	var out := PackedByteArray()
	out.resize(n * 2)
	for i in n:
		var s := 0
		if i * 2 < a.size():
			s += a.decode_s16(i * 2)
		if i * 2 < b.size():
			s += b.decode_s16(i * 2)
		out.encode_s16(i * 2, clampi(s, -32767, 32767))
	return out


func _stream(bytes: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
