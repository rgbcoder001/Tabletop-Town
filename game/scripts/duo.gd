extends Node
## Two screens at once, for Android devices that have two: the board gets one of them to itself, and everything to
## read, press and choose goes on the other, the near one. Without a second screen this does nothing.
## The near screen is always Godot's own window picture (root), the far one is a SubViewport. Either can be on the
## display the app was started on, so android/SecondScreen.java shows whichever belongs on the other display.
signal changed

const Access := preload("res://scripts/access.gd")
static var it: Node = null
static var pretend := Vector2i.ZERO      # tests and --two-screens: the size of a far screen that isn't there
static var pretend_near := Vector2i.ZERO      # and of a near one, if the far screen is the window's

var active := false
var crossed := false         # the near picture is the one on the other display
var far: SubViewport
var near_px := Vector2(1280, 960)
var _java := {}              # name -> method of SecondScreen.java
var _root: Window
var _words: JavaClass         # java.lang.String
var _other := Vector2.ZERO   # the other display in pixels
var _name := ""
var _hung := false
var _look := 0.0
var _sending := false
var _fingers := {}

static func start(tree: SceneTree) -> Node:
	if it == null or not is_instance_valid(it):
		it = new()
		it.name = "Duo"
		tree.root.add_child.call_deferred(it)
		it._begin(tree.root)
	return it

static func on() -> bool:
	return it != null and is_instance_valid(it) and it.active

## Whether there is a second screen, used or not.
static func possible() -> bool:
	return it != null and is_instance_valid(it) and it._other != Vector2.ZERO

func _begin(root: Window) -> void:
	_root = root
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -100
	far = SubViewport.new()
	far.name = "Far"
	far.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	far.size_2d_override_stretch = true
	far.handle_input_locally = true
	add_child(far)
	if pretend != Vector2i.ZERO:
		_other = Vector2(pretend)
	elif OS.has_feature("android"):
		_load()
		_find()
	_settle(root)
	# Godot puts its own picture back on the app's display whenever the window changes
	root.size_changed.connect(refresh, CONNECT_DEFERRED)
	refresh.call_deferred()

## The Java part comes along as a file, so the app is built with Godot's standard template.
func _load() -> void:
	if not Engine.has_singleton("AndroidRuntime") or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	if JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < 26:
		return
	var app = Engine.get_singleton("AndroidRuntime").getActivity()
	var bytes = JavaClassWrapper.wrap("java.nio.ByteBuffer").wrap(FileAccess.get_file_as_bytes("res://android/second_screen.dex"))
	var loader = JavaClassWrapper.wrap("dalvik.system.InMemoryDexClassLoader").InMemoryDexClassLoader(bytes, app.getClassLoader())
	if loader == null:
		return
	# Godot can't hold an object of a class it doesn't know, so its methods are called one by one
	for m in loader.loadClass("org.tabletoptown.SecondScreen").getDeclaredMethods():
		_java[str(m.getName())] = m
	if _java.has("draw"):
		_words = JavaClassWrapper.wrap("java.lang.String")
		_ask("begin", [app])
		RenderingServer.frame_post_draw.connect(_send)

func _ask(what: String, with := []) -> String:
	var said = _java[what].invoke(null, with)
	return said.toString() if said else ""

## Screens come and go: a lid closes, a cable is pulled.
func _find() -> void:
	var now := Vector2.ZERO
	_name = ""
	if _java:
		var q: PackedStringArray = _ask("find").split(",", true, 3)
		if q.size() == 4:
			now = Vector2(int(q[1]), int(q[2]))
			_name = q[3]
	_other = now

func _process(d: float) -> void:
	if get_index() < get_parent().get_child_count() - 1:      # the last one hears of input first
		get_parent().move_child(self, -1)
	if _java:
		_look += d
		if _look > 1.5:
			_look = 0.0
			var was := _other
			_find()
			if was != _other:
				_settle(_root)
			elif active:
				_ask("open")      # comes back by itself after a pause
			var t := _ask("trouble")
			if t != "":
				print("Second screen: ", t)
		if active:
			_touches()

func refresh() -> void:
	_settle(_root)

## Decides which screen shows what.
func _settle(root: Window) -> void:
	var was := [active, crossed]
	var main := Vector2(root.size)
	active = _other != Vector2.ZERO and Access.duo != 1 and main.x > 1
	if active:
		# Buttons belong under the thumbs: on the squarer one of two built-in screens, but never on a television
		crossed = _shape(_other) < _shape(main) + 0.02
		if pretend != Vector2i.ZERO:
			crossed = pretend_near != Vector2i.ZERO
		elif not ["built-in", "internal", "overlay"].any(func(w): return w in _name.to_lower()):      # overlay: Android's pretend one
			crossed = false
		if Access.duo == 2:
			crossed = not crossed
	else:
		crossed = false
	var there := main if crossed else _other
	near_px = (Vector2(pretend_near) if pretend_near != Vector2i.ZERO else _other) if crossed else main
	far.size = Vector2i(there.max(Vector2(64, 64)))
	var k := minf(there.x / 1600.0, there.y / 900.0) if active else 1.0
	far.size_2d_override = Vector2i((there / k).round()) if active else far.size
	far.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	root.disable_3d = active
	if _java:
		if active:
			_ask("open")
		else:
			_ask("close")
	if was != [active, crossed] or active:
		changed.emit()
	hang()

## Puts the right picture on the app's own display. Godot hangs up the window's own again whenever its size or scale is
## set, so this is also called after every layout.
func hang() -> void:
	if DisplayServer.get_name() == "headless" or not (crossed or _hung):
		return
	_hung = crossed
	var near := _root.get_viewport_rid()
	var all := Rect2(Vector2.ZERO, _root.size)
	# The window's picture would stop when nobody sees it there
	RenderingServer.viewport_set_update_mode(near, RenderingServer.VIEWPORT_UPDATE_ALWAYS if crossed else RenderingServer.VIEWPORT_UPDATE_WHEN_VISIBLE)
	RenderingServer.viewport_attach_to_screen(far.get_viewport_rid() if not crossed else near, Rect2(), DisplayServer.INVALID_WINDOW_ID)
	RenderingServer.viewport_attach_to_screen(far.get_viewport_rid() if crossed else near, all, DisplayServer.MAIN_WINDOW_ID)

func _shape(px: Vector2) -> float:
	return maxf(px.x, px.y) / maxf(minf(px.x, px.y), 1.0)

## The far screen in steps of the stage, 1600 wide or more.
func stage() -> Vector2:
	return Vector2(far.size_2d_override)

## The part of the window's picture that the near screen shows, in pixels.
func part() -> Rect2:
	var main := Vector2(_root.size)
	if not crossed:
		return Rect2(Vector2.ZERO, main)
	var s := (near_px * minf(main.x / near_px.x, main.y / near_px.y)).floor()
	return Rect2(((main - s) / 2).floor(), s)

func _send() -> void:
	if not active or _java.is_empty():
		return
	var from: Viewport = _root if crossed else far
	var r := Rect2i(part()) if crossed else Rect2i(Vector2i.ZERO, far.size)
	# A ViewportTexture only stands for the real one, so ask the server for that
	var tex := RenderingServer.texture_get_native_handle(RenderingServer.viewport_get_texture(from.get_viewport_rid()))
	# Plain words get lost on the way, a Java one arrives
	_ask("draw", [_words.String("%d,%d,%d,%d,%d" % [tex, r.position.x, r.position.y, r.size.x, r.size.y])])

## Fingers on the other display.
func _touches() -> void:
	var t := _ask("touched").split_floats(",", false)
	for i in range(0, t.size() - 3, 4):
		var at := Vector2(t[i + 2], t[i + 3])
		if crossed:
			var r := part()
			_finger(get_window(), int(t[i]), int(t[i + 1]), r.position + at * r.size)
		else:
			_finger(far, int(t[i]), int(t[i + 1]), at * Vector2(far.size))

## Presses like a finger, and like a mouse for the first finger, as Godot does for the screen it knows.
func _finger(to: Viewport, what: int, id: int, at: Vector2) -> void:
	var was: Vector2 = _fingers.get(id, at)
	var e: InputEvent
	if what == 1:
		if was == at:
			return
		e = InputEventScreenDrag.new()
		e.relative = at - was
	else:
		e = InputEventScreenTouch.new()
		e.pressed = what == 0
		e.canceled = what == 3
	e.index = id
	e.position = at
	_fingers[id] = at
	_push(to, e)
	if id == 0:
		var m: InputEventMouse
		if what == 1:
			m = InputEventMouseMotion.new()
			m.relative = at - was
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
		else:
			if what == 0:
				var over := InputEventMouseMotion.new()
				over.position = at
				over.global_position = at
				over.device = InputEvent.DEVICE_ID_EMULATION
				_push(to, over)
			m = InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT
			m.pressed = what == 0
			m.canceled = what == 3
			m.button_mask = MOUSE_BUTTON_MASK_LEFT if what == 0 else 0
		m.position = at
		m.global_position = at
		m.device = InputEvent.DEVICE_ID_EMULATION
		_push(to, m)
	if what >= 2:
		_fingers.erase(id)

func _push(to: Viewport, e: InputEvent) -> void:
	_sending = true
	to.push_input(e)
	_sending = false

## The app's own display shows the board while the buttons are on the other one: what is pressed there is for the board.
func _input(e: InputEvent) -> void:
	if not active or not crossed or _sending or not (e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()
	_push(far, e.xformed_by(get_window().get_final_transform()))
