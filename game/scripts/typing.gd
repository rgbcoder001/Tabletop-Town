extends Control
## Letters on the screen, for names and room codes without a keyboard. A real keyboard works here too.
const Access := preload("res://scripts/access.gd")
const ROWS := ["1234567890", "QWERTYUIOP", "ASDFGHJKL-", "ZXCVBNM./:"]
var ui
var pad
var field: LineEdit
var _text := ""
var _was := ""
var _low := false
var _show: Label
var _grid: GridContainer

func _ready() -> void:
	pad.ui._stretch(self)
	set_meta("modal", true)
	set_meta("back", func(): _close(_was))
	set_meta("start", func(): _close(_text))
	set_meta("hints", func(): return [[pad.accept_button(), "Type"], [JOY_BUTTON_X, "Delete"], [JOY_BUTTON_Y, "Space"], [pad.back_button(), "Cancel"], [JOY_BUTTON_START, "Done"]])
	_was = field.text
	_text = _was
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.8)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ui._box(ui.PANEL, 16, 24))
	add_child(pc)
	pad.ui._center(pc, 1020, 560)
	var v: VBoxContainer = ui._vbox(12)
	pc.add_child(v)
	var line := PanelContainer.new()
	line.add_theme_stylebox_override("panel", ui._box(ui.DEEP, 8, 12))
	v.add_child(line)
	_show = ui._label("", 30, ui.CREAM, true)
	_show.clip_text = true
	line.add_child(_show)
	_grid = GridContainer.new()
	_grid.columns = 10
	_grid.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_grid)
	_keys()
	var bar: HBoxContainer = ui._hbox(8)
	v.add_child(bar)
	_big(bar, "abc / ABC", func():
		_low = not _low
		_keys())
	_big(bar, "Space", func(): _add(" "))
	_big(bar, "Delete", _less)
	_big(bar, "Clear", func():
		_text = ""
		_draw_text())
	_big(bar, "Paste", func():
		var t := DisplayServer.clipboard_get().strip_edges().get_slice("\n", 0)
		if t != "":
			_text = ""
			_add(t))
	_big(bar, "Cancel", func(): _close(_was))
	_big(bar, "Done", func(): _close(_text), true)
	_draw_text()

func _big(bar: Control, text: String, cb: Callable, primary := false) -> void:
	var b: Button = ui._button(text, cb, primary)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 68
	bar.add_child(b)

func _keys() -> void:
	ui._clear(_grid)
	for r in ROWS:
		for c in r:
			var k: String = c.to_lower() if _low else c
			var b: Button = ui._button(k, func(): _add(k))
			b.add_theme_font_size_override("font_size", 28)
			b.custom_minimum_size = Vector2(93, 76)
			b.size_flags_vertical = SIZE_EXPAND_FILL
			b.set_meta("letter", c)
			_grid.add_child(b)

func _add(s: String) -> void:
	_text += s
	if field.max_length > 0:
		_text = _text.left(field.max_length)
	# Names read better as "Maria" than "MARIA"
	if s.length() == 1 and _text.length() == 1 and field.max_length > 0 and not _low and s != " ":
		_low = true
		_keys.call_deferred()
	_draw_text()

func _less() -> void:
	_text = _text.left(-1)
	_draw_text()

func _draw_text() -> void:
	_show.text = _text + "_"

func extra(b: String) -> void:
	if b == "x":
		_less()
	else:
		_add(" ")

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_BACKSPACE:
			_less()
		elif e.unicode >= 32:
			_add(String.chr(e.unicode))

func _close(t: String) -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(field):
		field.text = t
		field.text_changed.emit(t)
		field.grab_focus.call_deferred()
		field.set_meta("typed", true)
		get_tree().create_timer(0.4).timeout.connect(func():
			if is_instance_valid(field):
				field.release_focus()
				field.remove_meta("typed"))
	queue_free()
