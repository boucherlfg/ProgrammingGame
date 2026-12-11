class_name CommandBlock
extends Control
## A square command block. Draws its own icon so no art assets are needed.

signal pressed(block: CommandBlock)

enum Cmd { FORWARD, BACK, LEFT, RIGHT, TURN_LEFT, TURN_RIGHT, REPEAT }

const FUNC_BASE := 100  # cmd ids >= this are user functions (index = cmd - FUNC_BASE)
const FUNC_COLOR := Color("8e44ad")

const LABELS := {
	Cmd.FORWARD: "FORWARD",
	Cmd.BACK: "BACK",
	Cmd.LEFT: "LEFT",
	Cmd.RIGHT: "RIGHT",
	Cmd.TURN_LEFT: "TURN L",
	Cmd.TURN_RIGHT: "TURN R",
	Cmd.REPEAT: "REPEAT",
}

const COLORS := {
	Cmd.FORWARD: Color("2e86de"),
	Cmd.BACK: Color("2e86de"),
	Cmd.LEFT: Color("10ac84"),
	Cmd.RIGHT: Color("10ac84"),
	Cmd.TURN_LEFT: Color("ee8c2b"),
	Cmd.TURN_RIGHT: Color("ee8c2b"),
	Cmd.REPEAT: Color("d63031"),
}

var cmd: int = Cmd.FORWARD
var title := ""          # label for function blocks
var strip = null         # the Strip this block sits in (null = palette)
var highlighted := false:
	set(v):
		highlighted = v
		queue_redraw()

var _style := StyleBoxFlat.new()


static func make(command: int, block_size: float) -> CommandBlock:
	var b := CommandBlock.new()
	b.cmd = command
	b.custom_minimum_size = Vector2(block_size, block_size)
	b.size = Vector2(block_size, block_size)
	return b


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_style.set_corner_radius_all(14)
	_style.set_border_width_all(4)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit(self)
		accept_event()


func _draw() -> void:
	var base: Color = COLORS.get(cmd, FUNC_COLOR)
	_style.bg_color = base
	_style.border_color = Color.WHITE if highlighted else base.lightened(0.35)
	if highlighted:
		_style.set_border_width_all(8)
	else:
		_style.set_border_width_all(4)
	draw_style_box(_style, Rect2(Vector2.ZERO, size))

	var c := Vector2(size.x * 0.5, size.y * 0.40)
	var r := size.x * 0.22
	match cmd:
		Cmd.FORWARD: _draw_arrow(c, r, 0.0)
		Cmd.RIGHT: _draw_arrow(c, r, PI * 0.5)
		Cmd.BACK: _draw_arrow(c, r, PI)
		Cmd.LEFT: _draw_arrow(c, r, PI * 1.5)
		Cmd.TURN_RIGHT: _draw_turn(c, r, 1.0)
		Cmd.TURN_LEFT: _draw_turn(c, r, -1.0)
		Cmd.REPEAT:
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.56), "next x3",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.x * 0.2), Color.WHITE)
		_:
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.56), "f( )",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.x * 0.3), Color.WHITE)

	var font := ThemeDB.fallback_font
	var fs := int(size.x * 0.15)
	draw_string(font, Vector2(0, size.y * 0.87), LABELS.get(cmd, title),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color.WHITE)


func _draw_arrow(c: Vector2, r: float, angle: float) -> void:
	var pts := PackedVector2Array([
		Vector2(0, -r * 1.2), Vector2(r * 0.95, 0), Vector2(r * 0.38, 0),
		Vector2(r * 0.38, r * 1.1), Vector2(-r * 0.38, r * 1.1),
		Vector2(-r * 0.38, 0), Vector2(-r * 0.95, 0),
	])
	for i in pts.size():
		pts[i] = c + pts[i].rotated(angle)
	draw_colored_polygon(pts, Color.WHITE)


func _draw_turn(c: Vector2, r: float, sx: float) -> void:
	# Arc with an arrow head; sx = -1 mirrors it for a left turn.
	var a0 := -PI * 0.85
	var a1 := PI * 0.1
	var pts := PackedVector2Array()
	for i in 21:
		var a := lerpf(a0, a1, i / 20.0)
		pts.append(c + Vector2(cos(a) * sx, sin(a)) * r)
	draw_polyline(pts, Color.WHITE, size.x * 0.07, true)
	var e := Vector2(cos(a1) * sx, sin(a1)) * r
	var n := Vector2(cos(a1) * sx, sin(a1))
	var t := Vector2(-sin(a1) * sx, cos(a1))
	draw_colored_polygon(PackedVector2Array([
		c + e + t * r * 0.8, c + e + n * r * 0.5, c + e - n * r * 0.5,
	]), Color.WHITE)
