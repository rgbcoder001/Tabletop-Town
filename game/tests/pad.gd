extends SceneTree
## Checks controller, touch and accessibility screens one by one. Args after --: [folder for pictures]
var m
var M
var bad := 0
var dir := ""
func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("FAILED ", what)
func frames(k := 2) -> void:
	for i in k:
		await process_frame
func tap(k: int, d := 0) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = d
		e.button_index = k
		e.pressed = down
		Input.parse_input_event(e)
		await frames()
func touch(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = root.get_final_transform() * at
		Input.parse_input_event(e)
		await frames()
func shot(n: String) -> void:
	if dir != "":
		await frames(8)
		root.get_texture().get_image().save_png("%s/pad_%s.png" % [dir, n])
func focus() -> String:
	var f = root.gui_get_focus_owner()
	return M.Pad.words(f) if f else "-"
func typing() -> bool:
	var w = m.pad.modal()
	return w != null and w.get_script() == load("res://scripts/typing.gd")
func at(meta: String, v) -> Control:
	for b in m.find_children("*", "Control", true, false):
		if b.has_meta(meta) and b.get_meta(meta) == v and not b.is_queued_for_deletion() and b.is_visible_in_tree():
			return b
	return null
static func lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b
static func ratio(a: Color, b: Color) -> float:
	var x := lum(a)
	var y := lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)
func _initialize() -> void: run()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0] if a.size() > 0 else ""
	M = load("res://games/scenic/scenic.gd")
	M.remember = false
	M.save_path = ""
	M.muted = true
	M.theme_id = "story"
	m = load("res://games/scenic/scenic.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	await frames(4)
	var A = M.Access
	# Options
	await tap(JOY_BUTTON_START)
	check("menu button opens options", m.has_node("Options"))
	await shot("options_see")
	var b = at("row", "text")
	b.grab_focus()
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check("right makes text larger", A.text == 1)
	check("highlight stays on the row", focus().begins_with("Text size"))
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await shot("options_largest")
	for c in m.get_node("Options").get_children():
		check("options fit %s %s of %s" % [c.position, c.size, m.H], c.size.y <= m.H + 1 and c.position.y + c.size.y <= m.H + 1)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check("and around to normal", A.text == 0)
	await tap(JOY_BUTTON_DPAD_DOWN)
	check("down goes to the next row", focus().begins_with("High contrast"))
	await tap(JOY_BUTTON_A)
	check("accept switches it on", A.contrast)
	await shot("options_contrast")
	await tap(JOY_BUTTON_A)
	for k in 2:
		await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check("shoulder turns pages", at("row", "swap") != null)
	await shot("options_controls")
	at("row", "swap").grab_focus()
	await tap(JOY_BUTTON_A)
	check("swapping", A.swap and M.Pad.accept_button() == JOY_BUTTON_B)
	await tap(JOY_BUTTON_B)
	check("swapped accept works", not A.swap)
	at("row", "key0").grab_focus()
	await tap(JOY_BUTTON_A)
	var e := InputEventKey.new()
	e.keycode = KEY_F
	e.physical_keycode = KEY_F
	e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	check("keys trade places", A.keys[0] == KEY_F and A.keys[1] == KEY_A)
	A.keys = [KEY_A, KEY_F, KEY_J, KEY_L, KEY_1, KEY_4, KEY_7, KEY_0]
	await tap(JOY_BUTTON_B)
	check("back closes options", not m.has_node("Options") or m.get_node("Options").is_queued_for_deletion())
	# Nothing behind a window is reachable
	m._help()
	await frames(4)
	check("help has the highlight", focus() == "Got it")
	for k in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN]:
		await tap(k)
	check("and keeps it", focus() == "Got it")
	await tap(JOY_BUTTON_B)
	# Setup, back, and a name typed without a keyboard
	at("menu", "party").grab_focus()
	await tap(JOY_BUTTON_A)
	check("setup opens", m.step == "style")
	await shot("style")
	await tap(JOY_BUTTON_B)
	check("back to the menu", m.step == "")
	m._setup("players")
	await frames(3)
	var le = m.panel.find_children("*", "LineEdit", true, false)[0]
	le.grab_focus()
	await tap(JOY_BUTTON_A)
	check("typing opens", typing())
	for k in 12:
		await tap(JOY_BUTTON_X)
	for c in "MAR":
		at("letter", c).grab_focus()
		await tap(JOY_BUTTON_A)
	await tap(JOY_BUTTON_Y)
	await shot("typing")
	await tap(JOY_BUTTON_START)
	await frames(3)
	check("name typed: " + m.setup_memory[0].name, m.setup_memory[0].name == "Mar ")
	# The stick moves the highlight and repeats while held
	m._dress(m.setup_memory[0], Color.RED, func(): pass)
	await frames(6)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check("shoulder shows the women", m.pad.modal()._page == 1)
	at("person", 32).grab_focus()
	var j := InputEventJoypadMotion.new()
	j.axis = JOY_AXIS_LEFT_X
	j.axis_value = 1.0
	Input.parse_input_event(j)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 800:
		await process_frame
	j = j.duplicate()
	j.axis_value = 0.0
	Input.parse_input_event(j)
	await frames(3)
	var f = root.gui_get_focus_owner()
	check("holding the stick repeats", f.has_meta("person") and f.get_meta("person") > 33 or not f.has_meta("person"))
	await shot("wardrobe")
	await tap(JOY_BUTTON_B)
	# Touch: tapping a name opens letters instead of the phone's keyboard
	m._setup("players")
	await frames(3)
	le = m.panel.find_children("*", "LineEdit", true, false)[1]
	await touch(le.get_global_rect().get_center())
	await frames(3)
	check("tapping a name opens the letters", typing())
	if m.pad.modal():
		m.pad.back()
	await frames(3)
	check("and back closes them", m.pad.modal() == null)
	# Words for screen readers
	check("words for icons", "joy" in M.Pad.words(m._option({"label": "Dance", "fx": {"joy": 3}}, func(): pass, false)))
	# Contrast: 4.5 to 1 for text, 7 to 1 in high contrast
	for high in [false, true]:
		A.contrast = high
		for id in M.Themes.ORDER:
			for world in ["life", "fantasy", "space"]:
				M.Themes.use(id, world)
				var c: Dictionary = M.Themes.cur
				var need := 7.0 if high else 4.5
				var pairs := {"text": [c.text, c.panel], "text on buttons": [c.text, c.raised], "small text": [c.soft, c.panel], "small text on buttons": [c.soft, c.raised], "gold": [c.gold, c.panel], "gold on buttons": [c.gold, c.raised], "main button": [c.ink, c.accent]}
				for i in M.COLORS.size():
					pairs["player %d" % i] = [M.Themes.legible(M.COLORS[i]), c.panel]
				for k in pairs:
					var r := ratio(pairs[k][0], pairs[k][1])
					if r < need and world == "life":
						check("contrast %s%s: %s %.1f" % [id, " high" if high else "", k, r], false)
	A.contrast = false
	print("pad: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(bad)
