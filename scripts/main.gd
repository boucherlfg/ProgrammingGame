extends Control
## Builds the whole UI in code: board on top, program strip, palette, buttons,
## plus a modal editor for user-defined functions.

const BLOCK := 100.0
const SAVE_PATH := "user://save.cfg"
const REPEAT_COUNT := 3
const BASE_SPEED := 0.7
const UPGRADES: Array[Dictionary] = [
	{"id": "speed", "name": "Robot speed", "desc": "The robot moves faster", "max": 5, "cost": 10, "growth": 1.8},
	{"id": "coin", "name": "Coin value", "desc": "+$1 for every coin", "max": 5, "cost": 15, "growth": 1.8},
	{"id": "slots", "name": "Function slots", "desc": "+1 function you can create", "max": 4, "cost": 25, "growth": 2.0},
	{"id": "repeat", "name": "Repeat block", "desc": "Unlocks a block that repeats the next block x3", "max": 1, "cost": 40, "growth": 1.0},
]
const FUNC_BASE := CommandBlock.FUNC_BASE
const PRIMITIVES: Array[int] = [
	CommandBlock.Cmd.FORWARD, CommandBlock.Cmd.BACK,
	CommandBlock.Cmd.LEFT, CommandBlock.Cmd.RIGHT,
	CommandBlock.Cmd.TURN_LEFT, CommandBlock.Cmd.TURN_RIGHT,
]


## A drop zone holding an ordered list of blocks (the main program, or a function body).
class Strip:
	var panel: Control
	var flow: HFlowContainer
	var blocks: Array[CommandBlock] = []


var board: Board
var program: Strip
var blocks: Array[CommandBlock]        # alias of program.blocks
var palette_flow: HFlowContainer
var play_button: Button
var reset_button: Button
var info_label: Label
var prev_button: Button
var next_button: Button
var msg_label: Label
var caret: ColorRect

# Function editor
var editor: Control
var editor_title: Label
var editor_name: LineEdit
var editor_body: Strip
var editor_palette: HFlowContainer
var editor_confirm: Button
var editing_index := -1                 # -1 = creating a new function

# Persistent data
var functions: Array[Dictionary] = []   # [{ "name": String, "cmds": Array[int] }]
var money := 0
var total_earned := 0                    # lifetime coins earned; unlocks levels
var upgrades := {}                       # upgrade id -> level bought

# Shop overlay
var shop: Control
var shop_title: Label
var shop_rows: VBoxContainer

# Drag state
var ghost: CommandBlock = null
var drag_cmd := -1
var drag_start := Vector2.ZERO
var drag_edit_index := -1               # >= 0 if the drag began on a palette function block

# Run state
var level_idx := 0
var won := false
var running := false
var stop_requested := false
var run_id := 0


func _ready() -> void:
	_build_ui()
	board.coin_collected.connect(_on_coin_collected)
	_load_data()
	_apply_upgrades()
	_rebuild_palette()
	_load_level(0)


# ---------------------------------------------------------------- data

func _best() -> int:
	return Levels.LIST[level_idx]["best"]


func _load_data() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	money = cf.get_value("save", "money", 0)
	total_earned = maxi(int(cf.get_value("save", "total_earned", 0)), money)
	var up: Dictionary = cf.get_value("save", "upgrades", {})
	for k in up:
		upgrades[str(k)] = int(up[k])
	functions.clear()
	for f in cf.get_value("save", "functions", []):
		var cmds: Array[int] = []
		for c in f["cmds"]:
			cmds.append(int(c))
		functions.append({"name": str(f["name"]), "cmds": cmds})


func _save_data() -> void:
	var cf := ConfigFile.new()
	cf.set_value("save", "money", money)
	cf.set_value("save", "total_earned", total_earned)
	cf.set_value("save", "functions", functions)
	cf.set_value("save", "upgrades", upgrades)
	cf.save(SAVE_PATH)


# ---------------------------------------------------------------- upgrades & shop

func _lvl(id: String) -> int:
	return upgrades.get(id, 0)


func _cost(u: Dictionary) -> int:
	return int(round(u["cost"] * pow(u["growth"], _lvl(u["id"]))))


func _coin_value() -> int:
	return (1 + _lvl("coin")) * int(Levels.LIST[level_idx]["coin_mult"])


func _is_unlocked(i: int) -> bool:
	return total_earned >= int(Levels.LIST[i]["unlock"])


func _go_to_level(delta: int) -> void:
	var ni := level_idx + delta
	if ni >= 0 and ni < Levels.LIST.size() and _is_unlocked(ni):
		_load_level(ni)


func _update_play_label() -> void:
	if not won:
		return
	var ni := level_idx + 1
	if ni >= Levels.LIST.size():
		play_button.text = "LAST LEVEL"
	elif _is_unlocked(ni):
		play_button.text = "NEXT LEVEL ▶"
	else:
		play_button.text = "NEXT: $%d more" % (int(Levels.LIST[ni]["unlock"]) - total_earned)


func _function_slots() -> int:
	return 1 + _lvl("slots")


func _apply_upgrades() -> void:
	board.speed = BASE_SPEED * pow(0.8, _lvl("speed"))


func _open_shop() -> void:
	_refresh_shop()
	shop.visible = true
	_relayout_overlay(shop)


func _relayout_overlay(overlay: Control) -> void:
	## Overlays start hidden, so their size can be stale until the window is resized.
	## Force a full-screen layout now and again next frame.
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _refresh_shop() -> void:
	shop_title.text = "Shop        $%d" % money
	_clear_children(shop_rows)
	for u in UPGRADES:
		var lvl := _lvl(u["id"])
		var maxed := lvl >= int(u["max"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		shop_rows.add_child(row)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.custom_minimum_size = Vector2(380, 0)   # gives the wrapped description a width
		row.add_child(text)
		var name_l := _label("%s  (%d/%d)" % [u["name"], lvl, u["max"]])
		name_l.add_theme_font_size_override("font_size", 26)
		name_l.add_theme_color_override("font_color", Color.WHITE)
		text.add_child(name_l)
		var desc := _label(u["desc"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(desc)
		var buy := _button("MAX" if maxed else "$%d" % _cost(u), Color("00b894"))
		buy.custom_minimum_size = Vector2(150, 80)
		buy.disabled = maxed or money < _cost(u)
		buy.pressed.connect(_buy.bind(u))
		row.add_child(buy)


func _buy(u: Dictionary) -> void:
	var cost := _cost(u)
	if money < cost or _lvl(u["id"]) >= int(u["max"]):
		return
	money -= cost
	upgrades[u["id"]] = _lvl(u["id"]) + 1
	_save_data()
	_apply_upgrades()
	_rebuild_palette()
	_update_info()
	_refresh_shop()


# ---------------------------------------------------------------- level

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
	var t := "Level %d/%d · %s\nBlocks %d (best %d)    Coin $%d    You: $%d" % [
		level_idx + 1, Levels.LIST.size(), Levels.LIST[level_idx]["name"],
		blocks.size(), _best(), _coin_value(), money]
	var ni := level_idx + 1
	if ni < Levels.LIST.size() and not _is_unlocked(ni):
		t += "\nNext level unlocks at $%d earned (now $%d)" % [int(Levels.LIST[ni]["unlock"]), total_earned]
	info_label.text = t
	prev_button.disabled = level_idx == 0
	next_button.disabled = ni >= Levels.LIST.size() or not _is_unlocked(ni)


# ---------------------------------------------------------------- UI construction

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
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)
	prev_button = _button("<", Color("636e72"))
	prev_button.custom_minimum_size = Vector2(70, 80)
	prev_button.pressed.connect(_go_to_level.bind(-1))
	header.add_child(prev_button)
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info_label)
	next_button = _button(">", Color("636e72"))
	next_button.custom_minimum_size = Vector2(70, 80)
	next_button.pressed.connect(_go_to_level.bind(1))
	header.add_child(next_button)
	msg_label = _label("")
	msg_label.add_theme_font_size_override("font_size", 24)
	msg_label.add_theme_color_override("font_color", Color("fdcb6e"))
	vbox.add_child(msg_label)

	board = Board.new()
	board.custom_minimum_size = Vector2(0, 400)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(board)

	vbox.add_child(_label("PROGRAM  (drag blocks here, drag out to delete)"))
	program = _make_strip(220)
	blocks = program.blocks
	vbox.add_child(program.panel)

	vbox.add_child(_label("COMMANDS  (tap a function to edit it)"))
	var pal_panel := PanelContainer.new()
	pal_panel.add_theme_stylebox_override("panel", _panel_style(Color("262b33")))
	vbox.add_child(pal_panel)
	palette_flow = HFlowContainer.new()
	palette_flow.add_theme_constant_override("h_separation", 6)
	palette_flow.add_theme_constant_override("v_separation", 6)
	pal_panel.add_child(palette_flow)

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
	var shop_button := _button("Shop", Color("f39c12"))
	shop_button.pressed.connect(_open_shop)
	buttons.add_child(shop_button)
	for b in [reset_button, clear, shop_button]:
		b.custom_minimum_size = Vector2(120, 90)
		b.add_theme_font_size_override("font_size", 26)

	_build_editor()
	_build_shop()

	# Caret is added last so it draws above the editor overlay too.
	caret = ColorRect.new()
	caret.color = Color("fdcb6e")
	caret.size = Vector2(6, BLOCK)
	caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caret.visible = false
	add_child(caret)


func _build_editor() -> void:
	editor = Control.new()
	editor.set_anchors_preset(Control.PRESET_FULL_RECT)
	editor.visible = false
	add_child(editor)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	editor.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	editor.add_child(margin)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("1e2430")))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	editor_title = _label("New function")
	editor_title.add_theme_font_size_override("font_size", 32)
	editor_title.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(editor_title)

	editor_name = LineEdit.new()
	editor_name.placeholder_text = "Function name"
	editor_name.max_length = 8
	editor_name.custom_minimum_size = Vector2(0, 70)
	editor_name.add_theme_font_size_override("font_size", 30)
	v.add_child(editor_name)
	if OS.has_feature("web"):
		# The web virtual keyboard doesn't deliver text on some phones, so use the
		# browser's own prompt dialog instead when the field is tapped.
		editor_name.editable = false
		editor_name.gui_input.connect(_on_name_gui_input)

	v.add_child(_label("BODY  (drag blocks here)"))
	editor_body = _make_strip(220)
	v.add_child(editor_body.panel)

	v.add_child(_label("BLOCKS"))
	var pp := PanelContainer.new()
	pp.add_theme_stylebox_override("panel", _panel_style(Color("262b33")))
	v.add_child(pp)
	editor_palette = HFlowContainer.new()
	editor_palette.add_theme_constant_override("h_separation", 6)
	editor_palette.add_theme_constant_override("v_separation", 6)
	pp.add_child(editor_palette)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var cancel := _button("Cancel", Color("636e72"))
	cancel.pressed.connect(_close_editor)
	row.add_child(cancel)
	editor_confirm = _button("CREATE", Color("8e44ad"))
	editor_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor_confirm.pressed.connect(_confirm_editor)
	row.add_child(editor_confirm)


func _build_shop() -> void:
	shop = Control.new()
	shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.visible = false
	add_child(shop)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	shop.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop.add_child(margin)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("1e2430")))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	shop_title = _label("Shop")
	shop_title.add_theme_font_size_override("font_size", 34)
	shop_title.add_theme_color_override("font_color", Color("f9ca24"))
	v.add_child(shop_title)
	shop_rows = VBoxContainer.new()
	shop_rows.add_theme_constant_override("separation", 14)
	v.add_child(shop_rows)
	var close := _button("Close", Color("636e72"))
	close.pressed.connect(func(): shop.visible = false)
	v.add_child(close)


func _on_name_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var res = JavaScriptBridge.eval("window.prompt('Function name (max 8 characters)', %s)" % JSON.stringify(editor_name.text))
		if res != null:
			editor_name.text = str(res).strip_edges().left(8)


func _make_strip(min_height: float) -> Strip:
	var s := Strip.new()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, min_height)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("2d3436")))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	scroll.add_child(flow)
	s.panel = panel
	s.flow = flow
	return s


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


# ---------------------------------------------------------------- blocks & palettes

func _make_block(cmd: int, interactive := true) -> CommandBlock:
	var b := CommandBlock.make(cmd, BLOCK)
	if cmd >= FUNC_BASE:
		b.title = functions[cmd - FUNC_BASE]["name"]
	if interactive:
		b.pressed.connect(_on_block_pressed)
	return b


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _rebuild_palette() -> void:
	_clear_children(palette_flow)
	for c in PRIMITIVES:
		palette_flow.add_child(_make_block(c))
	if _lvl("repeat") > 0:
		palette_flow.add_child(_make_block(CommandBlock.Cmd.REPEAT))
	for i in functions.size():
		var b := _make_block(FUNC_BASE + i)
		b.set_meta("edit_index", i)   # a tap (press + release without moving) opens the editor
		palette_flow.add_child(b)
	var add := Button.new()
	add.text = "+\nFUNCTION"
	add.custom_minimum_size = Vector2(BLOCK, BLOCK)
	add.add_theme_font_size_override("font_size", 16)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = CommandBlock.FUNC_COLOR.lightened(0.3)
	st.set_border_width_all(4)
	st.set_corner_radius_all(14)
	for state in ["normal", "hover", "pressed", "disabled"]:
		add.add_theme_stylebox_override(state, st)
	add.pressed.connect(_open_editor.bind(-1))
	palette_flow.add_child(add)


func _rebuild_editor_palette() -> void:
	_clear_children(editor_palette)
	for c in PRIMITIVES:
		editor_palette.add_child(_make_block(c))
	if _lvl("repeat") > 0:
		editor_palette.add_child(_make_block(CommandBlock.Cmd.REPEAT))
	# A function may only call functions created before it, so there are never cycles.
	var limit := functions.size() if editing_index < 0 else editing_index
	for i in limit:
		editor_palette.add_child(_make_block(FUNC_BASE + i))


# ---------------------------------------------------------------- function editor

func _open_editor(index: int) -> void:
	if running:
		msg_label.text = "Press Reset before editing functions."
		return
	if index < 0 and functions.size() >= _function_slots():
		msg_label.text = "No free function slots. Buy more in the shop."
		return
	editing_index = index
	for b in editor_body.blocks:
		b.queue_free()
	editor_body.blocks.clear()
	_clear_children(editor_body.flow)
	if index < 0:
		editor_title.text = "New function"
		editor_name.text = "func%d" % (functions.size() + 1)
		editor_confirm.text = "CREATE"
	else:
		editor_title.text = "Edit function"
		editor_name.text = functions[index]["name"]
		editor_confirm.text = "SAVE"
		for c in functions[index]["cmds"]:
			var b := _make_block(int(c))
			b.strip = editor_body
			editor_body.flow.add_child(b)
			editor_body.blocks.append(b)
	_rebuild_editor_palette()
	editor.visible = true
	_relayout_overlay(editor)


func _close_editor() -> void:
	editor.visible = false
	caret.visible = false


func _confirm_editor() -> void:
	var fname := editor_name.text.strip_edges()
	if fname.is_empty() or editor_body.blocks.is_empty():
		editor_title.text = "Needs a name and at least one block"
		return
	var cmds: Array[int] = []
	for b in editor_body.blocks:
		cmds.append(b.cmd)
	var data := {"name": fname, "cmds": cmds}
	if editing_index < 0:
		functions.append(data)
	else:
		functions[editing_index] = data
	_save_data()
	_rebuild_palette()
	# Refresh function blocks already placed in the program.
	for b in blocks:
		if b.cmd >= FUNC_BASE:
			b.title = functions[b.cmd - FUNC_BASE]["name"]
			b.queue_redraw()
	_close_editor()


# ---------------------------------------------------------------- dragging

func _on_block_pressed(block: CommandBlock) -> void:
	if running or ghost != null:
		return
	drag_cmd = block.cmd
	drag_edit_index = block.get_meta("edit_index", -1)
	drag_start = get_global_mouse_position()
	if block.strip != null:
		var s: Strip = block.strip
		s.blocks.erase(block)
		s.flow.remove_child(block)
		block.queue_free()
		_update_info()
	ghost = _make_block(drag_cmd, false)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.modulate = Color(1, 1, 1, 0.85)
	ghost.z_index = 100
	add_child(ghost)
	_move_ghost(drag_start)


func _input(event: InputEvent) -> void:
	if ghost == null:
		return
	if event is InputEventMouseMotion:
		_move_ghost(event.position)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_drop(event.position)


func _strip_at(p: Vector2) -> Strip:
	var s: Strip = editor_body if editor.visible else program
	if s.panel.get_global_rect().has_point(p):
		return s
	return null


func _move_ghost(p: Vector2) -> void:
	ghost.global_position = p - ghost.size * 0.5
	var s := _strip_at(p)
	if s != null:
		_show_caret(s, _insert_index(s, p))
	else:
		caret.visible = false


func _drop(p: Vector2) -> void:
	var tapped := drag_edit_index >= 0 and (p - drag_start).length() < 16.0
	var s := _strip_at(p)
	var edit := drag_edit_index
	if not tapped and s != null:
		msg_label.text = ""
		var idx := _insert_index(s, p)
		var b := _make_block(drag_cmd)
		b.strip = s
		s.flow.add_child(b)
		s.flow.move_child(b, idx)
		s.blocks.insert(idx, b)
		_update_info()
	ghost.queue_free()
	ghost = null
	drag_cmd = -1
	drag_edit_index = -1
	caret.visible = false
	if tapped:
		_open_editor(edit)


func _insert_index(s: Strip, p: Vector2) -> int:
	for i in s.blocks.size():
		var r := s.blocks[i].get_global_rect()
		if p.y < r.position.y:
			return i
		if p.y <= r.end.y and p.x < r.get_center().x:
			return i
	return s.blocks.size()


func _show_caret(s: Strip, idx: int) -> void:
	caret.visible = true
	if s.blocks.is_empty():
		caret.global_position = s.panel.get_global_rect().position + Vector2(10, 10)
	elif idx < s.blocks.size():
		var r := s.blocks[idx].get_global_rect()
		caret.global_position = r.position + Vector2(-6, 0)
	else:
		var r := s.blocks[-1].get_global_rect()
		caret.global_position = Vector2(r.end.x + 1, r.position.y)


# ---------------------------------------------------------------- running

func _expand_cmds(cmds: Array) -> Array[int]:
	## Flattens blocks into primitive commands (functions and repeats expand recursively).
	var out: Array[int] = []
	var i := 0
	while i < cmds.size():
		var c := int(cmds[i])
		if c == CommandBlock.Cmd.REPEAT:
			if i + 1 < cmds.size():
				var inner := _expand_cmds([cmds[i + 1]])
				for r in REPEAT_COUNT:
					out.append_array(inner)
			i += 2
			continue
		if c >= FUNC_BASE:
			out.append_array(_expand_cmds(functions[c - FUNC_BASE]["cmds"]))
		else:
			out.append(c)
		i += 1
	return out


func _compile() -> Array:
	## The program as [primitive, [blocks to highlight]] steps.
	var steps := []
	var i := 0
	while i < blocks.size():
		var b := blocks[i]
		if b.cmd == CommandBlock.Cmd.REPEAT:
			if i + 1 < blocks.size():
				var nb := blocks[i + 1]
				var inner := _expand_cmds([nb.cmd])
				for r in REPEAT_COUNT:
					for c in inner:
						steps.append([c, [b, nb]])
			i += 2
		else:
			for c in _expand_cmds([b.cmd]):
				steps.append([c, [b]])
			i += 1
	return steps


func _set_highlight(list: Array) -> void:
	for b in blocks:
		b.highlighted = b in list


func _on_coin_collected() -> void:
	var v := _coin_value()
	money += v
	total_earned += v
	_save_data()
	_update_info()
	_update_play_label()
	if shop.visible:
		_refresh_shop()


func _on_play() -> void:
	if won:
		# Keep replaying until the next level is unlocked, then move on.
		if level_idx + 1 < Levels.LIST.size() and _is_unlocked(level_idx + 1):
			_load_level(level_idx + 1)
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

	while true:
		board.reset()
		var reached := await _run_program(my_run)
		if my_run != run_id:
			return  # cancelled by reset / level change
		if not reached:
			break
		won = true
		_finish_level()  # coins are re-collected on every replay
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
	for step in _compile():
		_set_highlight(step[1])
		if stop_requested or my_run != run_id:
			return false
		await board.execute(step[0])
		if my_run != run_id:
			return false
		if board.at_flag():
			_set_highlight([])
			return true
	_set_highlight([])
	return false


func _finish_level() -> void:
	msg_label.text = "Flag reached with %d blocks (best %d)!" % [blocks.size(), _best()]
	_update_play_label()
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
