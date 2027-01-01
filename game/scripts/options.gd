extends Control
## The options, one row each. Left and right change a row; so does pressing it.
const Access := preload("res://scripts/access.gd")
const Pad := preload("res://scripts/pad.gd")
signal closed
var _a: Object = load("res://scripts/access.gd")     # by name, for the on and off switches
var ui
var _list: VBoxContainer
var _scroll: ScrollContainer
var _wait := -1           # which mini-game key is being chosen
var _page := 0
var _tabs: HBoxContainer
const PAGES := ["Seeing", "Hearing", "Controls", "Playing"]

func _ready() -> void:
	ui._stretch(self)
	name = "Options"
	set_meta("modal", true)
	set_meta("back", _close)
	_build()

func _build() -> void:
	ui._clear(self)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.85)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ui._box(ui.PANEL, 16, 24))
	add_child(pc)
	ui._center(pc, 1160, minf(ui.H - 80, 1100))
	var v: VBoxContainer = ui._vbox(14)
	pc.add_child(v)
	_tabs = ui._hbox(8)
	v.add_child(_tabs)
	var group := ButtonGroup.new()
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == _page
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 56
		b.add_theme_stylebox_override("pressed", ui._box(ui.GOLD, 9, 8))
		b.add_theme_color_override("font_pressed_color", ui.PANEL)
		b.add_theme_color_override("font_hover_pressed_color", ui.PANEL)
		b.set_meta("tab", i)
		b.pressed.connect(func():
			ui.sfx.play("click")
			_page = i
			_fill())
		_tabs.add_child(b)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	v.add_child(_scroll)
	_list = ui._vbox(8)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var done: Button = ui._button("Done", _close, true)
	done.custom_minimum_size.y = 56
	v.add_child(done)
	_fill()

func turn(by: int) -> void:
	_page = posmod(_page + by, PAGES.size())
	_build()

func _yes(k: String) -> Array:
	return [func(): return "On" if _a.get(k) else "Off", func(_by): _flip(k)]

func _flip(k: String) -> void:
	_a.set(k, not _a.get(k))

func _rows() -> Array:
	match _page:
		0: return [
			["language", "Language", "Everybody in an online room can read their own.", func(): return _language(), func(by):
				var codes: Array = [""] + ui.Lang.LIST.map(func(l): return l[0])
				Access.language = codes[posmod(codes.find(Access.language) + by, codes.size())]
				ui.Lang.follow(Access.language)],
			["text", "Text size", "Larger text needs larger windows, so less of the board shows.", func(): return ["Normal", "Large", "Largest"][Access.text_step()], func(by): Access.text = posmod(Access.text_step() + by, 3)],
			["contrast", "High contrast", "White text on black, with bright edges."] + _yes("contrast"),
			["names", "Names over cars", "Every player also has a shape of their own beside their name."] + _yes("names"),
			["calm", "Less motion", "No camera swoops, shaking, confetti or film effects."] + _yes("calm"),
			["hints", "Controller hints", "Shows which button does what while you use a controller."] + _yes("hints"),
			["quality", "Graphics", "Lighter is faster, and saves battery. Automatic finds what this device can do.", func(): return ["Automatic", "Light", "Full", "Lightest", "High"][Access.quality + 1], func(by): Access.quality = [-1, 2, 0, 3, 1][posmod([-1, 2, 0, 3, 1].find(Access.quality) + by, 5)]]] + ([] if not ui.Duo.possible() else [
				["duo", "Two screens", "The board on one screen, everything to press on the other.", func(): return ["On", "Off", "Swapped"][Access.duo], func(by): Access.duo = posmod(Access.duo + by, 3); ui.Duo.it.refresh.call_deferred()]]) + ([] if not Access.phone() or DisplayServer.screen_get_refresh_rate() < 65 else [
				["quick", "Extra smooth", "More than 60 pictures a second, if the screen can. Needs more battery and lighter graphics."] + _yes("quick")]) + ([] if Access.phone() else [
			["wide", "Full screen", "F11 does the same. The game fits every shape of screen.", func(): return "On" if Access.wide else "Off", func(_by): _flip("wide"); Access.show_window()]])
		1: return [
			["volume", "Sound volume", "Nothing in the game depends on sound.", func(): return "Off" if Access.volume == 0 else "%d of 10" % Access.volume, func(by): Access.volume = posmod(Access.volume + by, 11); ui._play_music()],
			["music", "Music", "Every style has a piece of its own.", func(): return "Off" if Access.music == 0 else "%d of 10" % Access.music, func(by): Access.music = posmod(Access.music + by, 11); ui._play_music()],
			["speak", "Read aloud", "A voice reads new cards and the highlighted button. On a controller, the View button repeats everything."] + _yes("speak"),
			["rumble", "Vibration", "Controllers and phones shake along with big moments."] + _yes("rumble")]
		2:
			var out := [["swap", "Swap accept and back", "Accept is %s now." % Pad.letter(Pad.accept_button())] + _yes("swap"),
				["hold", "Hold instead of tapping", "In the inflating mini-game, keep the button down instead of pressing it quickly."] + _yes("hold")]
			for i in 8:
				out.append(["key%d" % i, "Mini-game key for player %d" % (i + 1), "Press this, then a key. Controllers and touch need no setting up." if i == 0 else "", func(): return "Press a key..." if _wait == i else Access.key_name(i), func(_by): _wait = i])
			return out
	return [
		["speed", "Game speed", "How long the game pauses between events.", func(): return "Fast" if ui.fast else "Normal", func(_by): ui.fast = not ui.fast],
		["timing", "Mini-game timing", "Relaxed runs at 60% speed, very relaxed at 40%, on this screen only.", func(): return ["Normal", "Relaxed", "Very relaxed"][Access.timing], func(by): Access.timing = posmod(Access.timing + by, 3)],
		["tips", "Tips for new players", "Each step is explained once. Turn this off and on to see the tips again.", func(): return "On" if Access.tips else "Off", func(_by):
			Access.tips = not Access.tips
			Access.learned = []]] + ui._own_options()

func _language() -> String:
	for l in ui.Lang.LIST:
		if l[0] == ui.Lang.code:
			return l[1] + (" (automatic)" if Access.language == "" else "")
	return ""

func _fill() -> void:
	ui._clear(_list)
	for r in _rows():
		var b := Button.new()
		b.set_meta("row", r[0])
		b.custom_minimum_size.y = 74 * ui.U
		_list.add_child(b)
		var h: HBoxContainer = ui._hbox(16)
		b.add_child(h)
		h.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		h.offset_left = 20
		h.offset_right = -20
		var w: VBoxContainer = ui._vbox(0)
		w.size_flags_horizontal = SIZE_EXPAND_FILL
		w.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(w)
		w.add_child(ui._label(r[1], 20, ui.CREAM, true))
		if r[2] != "":
			w.add_child(ui._label(r[2], 15, ui.SOFT, false, true))
		var val: Label = ui._label("", 20, ui.GOLD, true)
		h.add_child(val)
		var show := func(): val.text = "<  %s  >" % r[3].call()
		show.call()
		var change := func(by: int):
			r[4].call(by)
			ui.sfx.play("click")
			ui._save_settings()
			b.accessibility_name = r[1] + ", " + r[3].call()
			Pad.say(ui.Lang.t(r[1]) + ", " + ui.Lang.t(r[3].call()), true)
			if r[0] in ["text", "contrast", "language"]:
				ui._use_theme(ui.theme_id)
				_build()
				for q in _list.get_children():
					if q.get_meta("row") == r[0]:
						q.grab_focus()
			elif r[0] == "calm":
				ui._add_film()
			if is_instance_valid(val):
				show.call()
		ui._snug.call_deferred(b)
		b.pressed.connect(func(): change.call(1))
		b.gui_input.connect(func(e):
			for d in [["ui_left", -1], ["ui_right", 1]]:
				if e.is_action_pressed(d[0]):
					b.accept_event()
					change.call(d[1]))

func _input(e: InputEvent) -> void:
	if _wait < 0 or not e is InputEventKey or not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	var k: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if k != KEY_ESCAPE:
		var other := Access.keys.find(k)
		if other >= 0:                 # two players can't share a key, so they trade
			Access.keys[other] = Access.keys[_wait]
		Access.keys[_wait] = k
		ui._save_settings()
	_wait = -1
	_fill()

func _close() -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	closed.emit()
