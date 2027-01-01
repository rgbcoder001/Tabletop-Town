extends Node
## Controllers, focus, button hints, rumble and reading aloud, for every screen at once.
## Screens only need ordinary buttons. A screen on top of others has the meta "modal" (and "back",
## a Callable), and main.on_back says what Back does everywhere else.
const Lang := preload("res://scripts/lang.gd")
const Access := preload("res://scripts/access.gd")
const Typing := preload("res://scripts/typing.gd")
const Themes := preload("res://scripts/themes.gd")

static var how := "keys"          # what was used last: keys, mouse, touch or pad
static var device := -1           # the last controller, or -1
static var claims := {}           # player id -> the controller they used on their own turn, or -1
static var seen := {}             # controllers that have sent anything

var ui                            # main.gd
var strip: Control
var _spot := Vector2.INF          # where the highlight was, to find it again when a screen is rebuilt
var _root_was: Node
var _dir := ""
var _again := 0.0
var _awake := true
var _said := {}
var _told := ""
var _look := 0.0
var _down := {}                   # pad buttons held, so that release reaches the same place

const STEER := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_cancel"]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	# The pad is read here instead, with repeat, so the built-in handling must not act as well
	for a in STEER + ["ui_focus_next", "ui_focus_prev", "ui_select"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				InputMap.action_erase_event(a, e)
	strip = Strip.new()
	strip.pad = self
	strip.z_index = 90
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size = Vector2(1600, 900)
	(func():
		if is_instance_valid(strip):
			ui.add_child(strip)).call_deferred()
	get_viewport().gui_focus_changed.connect(_focused)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: _awake = DisplayServer.get_name() == "headless"
		NOTIFICATION_APPLICATION_FOCUS_IN: _awake = true
		NOTIFICATION_WM_GO_BACK_REQUEST: back()

# --- which controller, and what its buttons are called ----------------------------------------------

static func brand(d := device) -> String:
	var n := Input.get_joy_name(d).to_lower() if d >= 0 else ""
	for w in ["nintendo", "switch", "joy-con", "joycon"]:
		if w in n:
			return "nintendo"
	for w in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"]:
		if w in n:
			return "sony"
	return "xbox"

## Nintendo prints A on the right, where the others have B.
static func accept_button(d := device) -> int:
	return JOY_BUTTON_B if (brand(d) == "nintendo") != Access.swap else JOY_BUTTON_A

static func back_button(d := device) -> int:
	return JOY_BUTTON_A if accept_button(d) == JOY_BUTTON_B else JOY_BUTTON_B

static func letter(b: int, d := device) -> String:
	match b:
		JOY_BUTTON_LEFT_SHOULDER: return "L1" if brand(d) == "sony" else ("L" if brand(d) == "nintendo" else "LB")
		JOY_BUTTON_RIGHT_SHOULDER: return "R1" if brand(d) == "sony" else ("R" if brand(d) == "nintendo" else "RB")
		JOY_BUTTON_RIGHT_STICK: return "R" if brand(d) == "nintendo" else "R3" if brand(d) == "sony" else "RS"
		JOY_BUTTON_START: return "+" if brand(d) == "nintendo" else "Menu"
	var at := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y].find(b)
	return {"xbox": ["A", "B", "X", "Y"], "nintendo": ["B", "A", "Y", "X"], "sony": ["Cross", "Circle", "Square", "Triangle"]}[brand(d)][at] if at >= 0 else "?"

static func claim(p: Dictionary) -> void:
	claims[p.id] = device if how == "pad" else -1

static func buzz(strong: float, secs := 0.18) -> void:
	if Access.rumble and how == "pad" and device >= 0:
		Input.start_joy_vibration(device, strong * 0.6, strong, secs)
	elif Access.rumble and how == "touch" and strong > 0.3:
		Input.vibrate_handheld(int(secs * 200))

# --- pressing ------------------------------------------------------------------------------------------

func modal() -> Control:
	for i in range(ui.get_child_count() - 1, -1, -1):
		var c = ui.get_child(i)
		if c is Control and c.has_meta("modal") and not c.is_queued_for_deletion():
			return c
	return null

## A mini-game listens to the controls itself.
func _raw() -> bool:
	return modal() == null and get_tree().get_first_node_in_group("raw") != null

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		how = "keys"
	elif e is InputEventScreenTouch and e.pressed:
		how = "touch"
	elif e is InputEventMouseButton and e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION:
		how = "mouse"
	elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		seen[e.device] = true
		how = "pad"
		device = e.device
	if not e is InputEventJoypadButton:
		if e.is_action_pressed("ui_cancel") and not e.is_echo():
			back()
			get_viewport().set_input_as_handled()
		return
	if not _awake:
		get_viewport().set_input_as_handled()
		return
	seen[e.device] = true
	if e.pressed:
		how = "pad"
		device = e.device
	if e.button_index == JOY_BUTTON_START:
		if e.pressed:
			_start()
		get_viewport().set_input_as_handled()
		return
	if _raw():
		return
	get_viewport().set_input_as_handled()
	if e.button_index == accept_button(e.device):
		var f := get_viewport().gui_get_focus_owner()
		if f is LineEdit and e.pressed:
			type(f)
		elif e.pressed or _down.has(e.device):
			_send("ui_accept", e.pressed)
		if e.pressed:
			_down[e.device] = true
		else:
			_down.erase(e.device)
	elif e.pressed:
		match e.button_index:
			JOY_BUTTON_LEFT_SHOULDER: _turn(-1)
			JOY_BUTTON_RIGHT_SHOULDER: _turn(1)
			JOY_BUTTON_Y: _extra("y")
			JOY_BUTTON_X: _extra("x")
			JOY_BUTTON_BACK: tell_all()
			JOY_BUTTON_RIGHT_STICK:
				if ui.net and ui.talk and modal() == null:
					ui.talk.open()
			_:
				if e.button_index == back_button(e.device):
					back()

func _send(action: String, pressed: bool) -> void:
	var a := InputEventAction.new()
	a.action = action
	a.pressed = pressed
	get_viewport().push_input(a)

func back() -> void:
	var m := modal()
	if m:
		if m.has_meta("back"):
			m.get_meta("back").call()
		elif ui.g:
			ui._pause()
	elif ui.on_back.is_valid():
		ui.on_back.call()
	elif ui.g and not ui.g.is_over():
		ui._pause()

func _start() -> void:
	var m := modal()
	if m and m.has_meta("start"):
		m.get_meta("start").call()
	elif m and m.has_meta("back"):
		m.get_meta("back").call()
	elif ui.g and not ui.g.is_over():
		ui._pause()
	elif ui.g == null:
		ui._options()

## Shoulder buttons turn pages where there are any.
func _turn(by: int) -> void:
	var m := modal()
	if m and m.has_method("turn"):
		m.turn(by)

func _extra(b: String) -> void:
	var m := modal()
	if m and m.has_method("extra"):
		m.extra(b)
	elif b == "y":          # straight to the main button of this screen
		for q in _stops(m if m else ui):
			if q.has_meta("primary"):
				q.grab_focus()
				return

func type(f: LineEdit) -> void:
	var t := Typing.new()
	t.ui = ui
	t.pad = self
	t.field = f
	ui.add_child(t)

# --- the highlight ---------------------------------------------------------------------------------------

## Everything that can be highlighted, in reading order.
func _stops(root: Node) -> Array:
	var out := []
	for c in root.find_children("*", "Control", true, false):
		if (c is BaseButton or c is LineEdit) and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not c.is_queued_for_deletion() and not (c is BaseButton and c.disabled):
			out.append(c)
	return out

func _process(d: float) -> void:
	var top := modal()
	# Nothing behind a window can be reached with the keyboard or a controller
	for c in ui.get_children():
		if c is Control and c != strip:
			var want := Control.FOCUS_BEHAVIOR_DISABLED if top and c != top else Control.FOCUS_BEHAVIOR_INHERITED
			if c.focus_behavior_recursive != want:
				c.focus_behavior_recursive = want
	# The highlight skips buttons that can't be pressed; otherwise it would land there and bounce back
	for b in ui.find_children("*", "BaseButton", true, false):
		if b.disabled and b.focus_mode == Control.FOCUS_ALL:
			b.set_meta("skipped", true)
			b.focus_mode = Control.FOCUS_NONE
		elif not b.disabled and b.has_meta("skipped"):
			b.remove_meta("skipped")
			b.focus_mode = Control.FOCUS_ALL
	_steer(d)
	if _raw():
		return
	var root: Node = top if top else ui
	var f := get_viewport().gui_get_focus_owner()
	if f and is_instance_valid(f) and root.is_ancestor_of(f) and f.is_visible_in_tree() and not (f is BaseButton and f.disabled):
		_spot = f.get_global_rect().get_center()
		_root_was = root
		if f is LineEdit and how == "touch" and not f.has_meta("typed"):
			f.set_meta("typed", true)
			type(f)
	else:
		var best: Control
		var near := INF
		for c in _stops(root):
			if c.has_meta("quiet"):
				continue
			var far: float = c.get_global_rect().get_center().distance_to(_spot) if _root_was == root and _spot != Vector2.INF else (0.0 if c.has_meta("primary") else 1.0)
			if far < near:
				near = far
				best = c
		if best:
			best.grab_focus()
	_look -= d
	if _look <= 0.0:
		_look = 0.25
		_describe(root)

func _axis(a: int) -> float:
	var v := 0.0
	for p in seen:
		var q := Input.get_joy_axis(p, a)
		if absf(q) > absf(v):
			v = q
	return v

func _held(b: int) -> bool:
	return seen.keys().any(func(p): return Input.is_joy_button_pressed(p, b))

## Stick and D-pad move the highlight one step, then repeat while held.
func _steer(d: float) -> void:
	var v := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	var to := ""
	if _held(JOY_BUTTON_DPAD_UP): to = "ui_up"
	elif _held(JOY_BUTTON_DPAD_DOWN): to = "ui_down"
	elif _held(JOY_BUTTON_DPAD_LEFT): to = "ui_left"
	elif _held(JOY_BUTTON_DPAD_RIGHT): to = "ui_right"
	elif v.length() > (0.55 if _dir == "" else 0.4):
		to = ("ui_right" if v.x > 0 else "ui_left") if absf(v.x) > absf(v.y) else ("ui_down" if v.y > 0 else "ui_up")
	if not _awake or _raw():
		to = ""
	if to != _dir:
		_dir = to
		_again = 0.42
		if to != "":
			_step(to)
	elif to != "":
		_again -= d / maxf(Engine.time_scale, 0.01)
		if _again <= 0.0:
			_again = 0.12
			_step(to)
	var roll := _axis(JOY_AXIS_RIGHT_Y)
	var top := modal()
	if top and absf(roll) > 0.3:
		for s in top.find_children("*", "ScrollContainer", true, false):
			s.scroll_vertical += int(roll * d * 900.0)

func _step(to: String) -> void:
	_send(to, true)
	_send(to, false)

# --- words ---------------------------------------------------------------------------------------------------

const THINGS := {"money": "money", "joy": "joy", "bonds": "bonds", "health": "health", "fame": "fame", "energy": "energy", "xp": "experience"}

## The words on something, with names for the pictures of joy, health and so on.
static func words(n: Node) -> String:
	if n is LineEdit:
		return (n.text if n.text != "" else Lang.t(n.placeholder_text)) + ", " + Lang.t("text box")
	var out := []
	if n is Button and n.text != "":
		out.append(Lang.t(n.text))
	elif n.has_meta("say"):
		out.append(Lang.t(n.get_meta("say")))
	for c in n.get_children():
		if c.is_queued_for_deletion() or c is CanvasItem and not c.visible:
			continue
		if c is Label:
			out.append((Lang.t(c.text) if c.can_auto_translate() else c.text))
		elif "kind" in c and "tint" in c and THINGS.has(c.kind):
			out.append(Lang.t(THINGS[c.kind]))
		else:
			var w := words(c)
			if w != "":
				out.append(w)
	return " ".join(out.filter(func(x): return x != ""))

func _focused(f: Control) -> void:
	if f is BaseButton and f.text == "" and f.accessibility_name == "":      # for the system's own screen reader
		f.accessibility_name = words(f)
	if Access.speak:
		say(_state(f), true)

func _state(f: Control) -> String:
	var s := words(f)
	if f is Button and f.toggle_mode:
		s += ", " + Lang.t("chosen") if f.button_pressed else ""
	return s

static func say(t: String, now := false) -> void:
	if not Access.speak or t.strip_edges() == "" or DisplayServer.get_name() == "headless":
		return
	var v := PackedStringArray()
	for l in {"es": ["es", "en"], "fil": ["fil", "tl", "es", "en"]}.get(Lang.code, ["en"]):      # a Spanish voice reads Filipino better than an English one
		if v.is_empty():
			v = DisplayServer.tts_get_voices_for_language(l)
	if v.is_empty():
		return
	DisplayServer.tts_speak(t.replace("$", {"es": "dinero ", "fil": "pera "}.get(Lang.code, "money ")), v[0], 30 + Access.volume * 7, 1.0, 1.05, 0, now)

## Lines of text on this screen that aren't part of a button.
func _lines(root: Node, out := []) -> Array:
	for c in root.get_children():
		if c is BaseButton or c == strip or c.is_queued_for_deletion() or c is CanvasItem and not c.visible or root == ui and c == ui.hud:
			continue
		if c is Label:
			if c.text.length() > 1:
				out.append((Lang.t(c.text) if c.can_auto_translate() else c.text))
		elif c is HBoxContainer:
			var w := words(c)
			if w != "" and c.find_children("*", "BaseButton", true, false).is_empty():
				out.append(w)
			else:
				_lines(c, out)
		else:
			_lines(c, out)
	return out

## Reads what is new on the screen, then the highlighted button again.
func _describe(root: Node) -> void:
	if not Access.speak:
		return
	var now := {}
	var fresh := []
	for l in _lines(root):
		now[l] = true
		if not _said.has(l):
			fresh.append(l)
	_said = now
	if fresh.is_empty():
		return
	_told = ". ".join(fresh)
	say(_told, true)
	var f := get_viewport().gui_get_focus_owner()
	if f:
		say(_state(f))

## The View button reads everything again, scores included.
func tell_all() -> void:
	var out := _lines(modal() if modal() else ui)
	if ui.g and is_instance_valid(ui.hud):
		out.append_array(ui.hud.get_children().map(func(c): return words(c)))
	say(". ".join(out), true)

# --- hints -----------------------------------------------------------------------------------------------------

func hints() -> Array:
	var ok := accept_button()
	var no := back_button()
	var m := modal()
	if m and m.has_meta("hints"):
		return m.get_meta("hints").call()
	var out := [[ok, "Choose"]]
	if m and m.has_meta("back") or m == null and ui.on_back.is_valid():
		out.append([no, "Back"])
	elif ui.g:
		out.append([JOY_BUTTON_START, "Pause"])
	if ui.net and m == null and ui.net.state == "in":
		out.append([JOY_BUTTON_RIGHT_STICK, "Say"])
	if m and m.has_method("turn"):
		out.append([JOY_BUTTON_LEFT_SHOULDER, ""])
		out.append([JOY_BUTTON_RIGHT_SHOULDER, "Page"])
	if ui.g == null and m == null:
		out.append([JOY_BUTTON_START, "Options"])
	return out

## Draws a controller button the way it looks on the pad. Returns how wide it was.
static func glyph(ci: CanvasItem, font: Font, at: Vector2, b: int, r: float, fill: Color, ink: Color) -> float:
	if b < 0 or b > JOY_BUTTON_Y:
		var s := letter(b)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 1.15)).x + r
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(int(r * 0.5))
		ci.draw_style_box(sb, Rect2(at - Vector2(0, r * 0.85), Vector2(w, r * 1.7)))
		ci.draw_string(font, at + Vector2(r * 0.5, r * 0.42), s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 1.15), ink)
		return w
	var c := at + Vector2(r, 0)
	ci.draw_circle(c, r, fill, true, -1, true)
	if brand() == "sony":
		var k := r * 0.46
		match b:
			JOY_BUTTON_A:
				ci.draw_line(c - Vector2(k, k), c + Vector2(k, k), ink, 2.5, true)
				ci.draw_line(c - Vector2(k, -k), c + Vector2(k, -k), ink, 2.5, true)
			JOY_BUTTON_B: ci.draw_arc(c, k * 1.15, 0, TAU, 24, ink, 2.5, true)
			JOY_BUTTON_X: ci.draw_rect(Rect2(c - Vector2(k, k), Vector2(k, k) * 2), ink, false, 2.5)
			JOY_BUTTON_Y: ci.draw_polyline(PackedVector2Array([c + Vector2(0, -k * 1.2), c + Vector2(k * 1.1, k * 0.8), c + Vector2(-k * 1.1, k * 0.8), c + Vector2(0, -k * 1.2)]), ink, 2.5, true)
	else:
		ci.draw_string(font, Vector2(c.x - r, c.y + r * 0.45), letter(b), HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.25), ink)
	return r * 2

class Strip extends Control:
	var pad
	var spot := Rect2()
	func _process(_d: float) -> void:
		visible = Access.hints and pad.how == "pad" and not pad._raw()
		if visible:
			queue_redraw()
	func _draw() -> void:
		var th := Themes.cur
		var font: Font = pad.ui.bold
		var px := int(17 * Access.text_size())
		var r := px * 0.68
		var list: Array = pad.hints().map(func(h): return [h[0], Lang.t(h[1])])
		var w := 14.0
		for h in list:
			w += (r * 2 if h[0] <= JOY_BUTTON_Y else font.get_string_size(pad.letter(h[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 1.15)).x + r) + 7
			if h[1] != "":
				w += font.get_string_size(h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 18
		var high := r * 2 + 10
		spot = Rect2(1592 - w, 2, w, high)
		if pad.ui.g and pad.modal() == null and not pad.ui.g.is_over():      # below the scores, unless cards are there
			spot.position.y = 110
			for c in pad.ui.panel.get_children() if is_instance_valid(pad.ui.panel) else []:
				if c is Control and not c is ColorRect and c.visible and Rect2(c.global_position - pad.ui.position, c.size).intersects(spot):
					return
		elif pad.ui.g and pad.modal() != null and not pad.modal().has_meta("back"):      # a card over the board: keep clear of the scores
			spot.position.y = pad.ui.H - 2 - high
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(th.panel, 0.94)
		sb.set_corner_radius_all(10)
		sb.border_color = th.soft
		sb.set_border_width_all(1)
		draw_style_box(sb, spot)
		var at := Vector2(spot.position.x + 10, spot.get_center().y)
		for h in list:
			at.x += pad.glyph(self, font, at, h[0], r, th.text, th.panel) + 7
			if h[1] != "":
				draw_string(font, at + Vector2(0, px * 0.36), h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, th.text)
				at.x += font.get_string_size(h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 18
