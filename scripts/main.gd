extends Control
## Builds the whole UI in code: board on top, program strip, palette, buttons.

const BLOCK := 100.0
const SAVE_PATH := "user://save.cfg"
const BASE_REWARD := 5
const PALETTE: Array[int] = [
	CommandBlock.Cmd.FORWARD, CommandBlock.Cmd.BACK,
	CommandBlock.Cmd.LEFT, CommandBlock.Cmd.RIGHT,
	CommandBlock.Cmd.TURN_LEFT, CommandBlock.Cmd.TURN_RIGHT,
]

var board: Board
var program_panel: PanelContainer
var program_flow: HFlowContainer
var play_button: Button
var reset_button: Button
var hint_label: Label
var caret: ColorRect

var blocks: Array[CommandBlock] = []   # program, in order
var ghost: CommandBlock = null          # block following the finger
var drag_cmd := -1
var running := false
var stop_requested := false
var level_idx := 0
var won := false
var run_id := 0
var money := 0
var info_label: Label
var msg_label: Label


func _ready() -> void:
	_build_ui()
	_load_money()
	_load_level(0)


func _best() -> int:
	return Levels.LIST[level_idx]["best"]


func _load_money() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		money = cf.get_value("save", "money", 0)


func _save_money() -> void:
	var cf := ConfigFile.new()
	cf.set_value("save", "money", money)
	cf.save(SAVE_PATH)


func _load_level(i: int) -> void:
	_cancel_run()
	level_idx = i
	won = false
	for b in blocks:
		b.queue_free()
	blocks.clear()
	board.load_level(Levels.LIST[i])
	msg_label.text = ""
	play_button.text = "▶  PLAY"
	_update_info()


func _update_info() -> void:
	info_label.text = "Level %d/%d · %s\nBlocks %d  (best possible: %d)        $%d" % [
		level_idx + 1, Levels.LIST.size(), Levels.LIST[level_idx]["name"], blocks.size(), _best(), money]


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1b1f27")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	info_label = _label("")
	info_label.add_theme_font_size_override("font_size", 26)
	info_label.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(info_label)
	msg_label = _label("")
	msg_label.add_theme_font_size_override("font_size", 24)
	msg_label.add_theme_color_override("font_color", Color("fdcb6e"))
	vbox.add_child(msg_label)

	board = Board.new()
	board.custom_minimum_size = Vector2(0, 460)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(board)

	vbox.add_child(_label("PROGRAM  (drag blocks here, drag out to delete)"))

	program_panel = PanelContainer.new()
	program_panel.custom_minimum_size = Vector2(0, 240)
	program_panel.add_theme_stylebox_override("panel", _panel_style(Color("2d3436")))
	vbox.add_child(program_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	program_panel.add_child(scroll)
	program_flow = HFlowContainer.new()
	program_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	program_flow.add_theme_constant_override("h_separation", 6)
	program_flow.add_theme_constant_override("v_separation", 6)
	scroll.add_child(program_flow)

	vbox.add_child(_label("COMMANDS"))
	var pal_panel := PanelContainer.new()
	pal_panel.add_theme_stylebox_override("panel", _panel_style(Color("262b33")))
	vbox.add_child(pal_panel)
	var pal := HFlowContainer.new()
	pal.add_theme_constant_override("h_separation", 6)
	pal.add_theme_constant_override("v_separation", 6)
	pal_panel.add_child(pal)
	for c in PALETTE:
		var b := CommandBlock.make(c, BLOCK)
		b.pressed.connect(_on_block_pressed)
		pal.add_child(b)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	vbox.add_child(buttons)
	reset_button = _button("Reset", Color("636e72"))
	reset_button.pressed.connect(_on_reset)
	buttons.add_child(reset_button)
	play_button = _button("▶  PLAY", Color("00b894"))
	play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_button.pressed.connect(_on_play)
	buttons.add_child(play_button)
	var clear := _button("Clear", Color("d63031"))
	clear.pressed.connect(_on_clear)
	buttons.add_child(clear)

	caret = ColorRect.new()
	caret.color = Color("fdcb6e")
	caret.size = Vector2(6, BLOCK)
	caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caret.visible = false
	add_child(caret)


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color("b2bec3"))
	return l


func _panel_style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(16)
	s.set_content_margin_all(10)
	return s


func _button(text: String, c: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 90)
	b.add_theme_font_size_override("font_size", 30)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = c if state != "pressed" else c.darkened(0.25)
		if state == "disabled":
			s.bg_color = c.darkened(0.5)
		s.set_corner_radius_all(16)
		b.add_theme_stylebox_override(state, s)
	return b


# ---------------------------------------------------------------- dragging

func _on_block_pressed(block: CommandBlock) -> void:
	if running or ghost != null:
		return
	drag_cmd = block.cmd
	if block.in_program:
		blocks.erase(block)
		program_flow.remove_child(block)
		block.queue_free()
		_update_info()
	ghost = CommandBlock.make(drag_cmd, BLOCK)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.z_index = 100
	add_child(ghost)
	_move_ghost(get_global_mouse_position())


func _input(event: InputEvent) -> void:
	if ghost == null:
		return
	if event is InputEventMouseMotion:
		_move_ghost(event.position)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_drop(event.position)


func _move_ghost(p: Vector2) -> void:
	ghost.global_position = p - ghost.size * 0.5
	if program_panel.get_global_rect().has_point(p):
		_show_caret(_insert_index(p))
	else:
		caret.visible = false


func _drop(p: Vector2) -> void:
	if program_panel.get_global_rect().has_point(p):
		msg_label.text = ""
		var idx := _insert_index(p)
		var b := CommandBlock.make(drag_cmd, BLOCK)
		b.in_program = true
		b.pressed.connect(_on_block_pressed)
		program_flow.add_child(b)
		program_flow.move_child(b, idx)
		blocks.insert(idx, b)
		_update_info()
	ghost.queue_free()
	ghost = null
	drag_cmd = -1
	caret.visible = false


func _insert_index(p: Vector2) -> int:
	for i in blocks.size():
		var r := blocks[i].get_global_rect()
		if p.y < r.position.y:
			return i
		if p.y <= r.end.y and p.x < r.get_center().x:
			return i
	return blocks.size()


func _show_caret(idx: int) -> void:
	caret.visible = true
	if blocks.is_empty():
		caret.global_position = program_panel.get_global_rect().position + Vector2(10, 10)
	elif idx < blocks.size():
		var r := blocks[idx].get_global_rect()
		caret.global_position = r.position + Vector2(-6, 0)
	else:
		var r := blocks[-1].get_global_rect()
		caret.global_position = Vector2(r.end.x + 1, r.position.y)


# ---------------------------------------------------------------- running

func _on_play() -> void:
	if won:
		_load_level((level_idx + 1) % Levels.LIST.size())
		return
	if running:
		stop_requested = true
		return
	if blocks.is_empty():
		return
	run_id += 1
	var my_run := run_id
	running = true
	stop_requested = false
	msg_label.text = ""
	play_button.text = "■  STOP"
	reset_button.disabled = true

	var rewarded := false
	while true:
		board.reset()
		var reached := await _run_program(my_run)
		if my_run != run_id:
			return  # cancelled by reset / level change
		if not reached:
			break
		if not rewarded:
			rewarded = true
			won = true
			_pay_out()
		# Level done: the robot reappears at the start and replays the program.
		await get_tree().create_timer(0.8).timeout
		if my_run != run_id:
			return

	for b in blocks:
		b.highlighted = false
	running = false
	reset_button.disabled = false
	play_button.text = "▶  PLAY"
	if not stop_requested:
		msg_label.text = "The robot didn't reach the flag. Try again!"


func _run_program(my_run: int) -> bool:
	## Runs the program once. Returns true if the robot reached the flag.
	for b in blocks:
		if stop_requested or my_run != run_id:
			return false
		b.highlighted = true
		await board.execute(b.cmd)
		if my_run != run_id:
			return false
		b.highlighted = false
		if board.at_flag():
			return true
	return false


func _pay_out() -> void:
	var last := level_idx == Levels.LIST.size() - 1
	var reward := maxi(0, BASE_REWARD + _best() - blocks.size())
	money += reward
	_save_money()
	_update_info()
	msg_label.text = "Flag reached with %d blocks (best %d)! +$%d" % [blocks.size(), _best(), reward]
	play_button.text = "AGAIN ▶" if last else "NEXT LEVEL ▶"
	reset_button.disabled = false


func _cancel_run() -> void:
	run_id += 1
	board.stop()
	running = false
	stop_requested = false
	for b in blocks:
		b.highlighted = false


func _on_reset() -> void:
	if running and not won:
		return
	_cancel_run()
	board.reset()
	won = false
	msg_label.text = ""
	play_button.text = "▶  PLAY"


func _on_clear() -> void:
	if running:
		return
	for b in blocks:
		b.queue_free()
	blocks.clear()
	_update_info()
