extends Control
## The table every game is played on. It looks after everything games have in common: windows and
## buttons, styles, players and their characters, controllers, options, saved games and online rooms.
## A game is a script that extends this one and fills in the hooks below. games.gd lists the games,
## hub.gd is the Choose a game screen, and ADDING_GAMES.md explains how to write one.
const Games := preload("res://scripts/games.gd")
const IconView := preload("res://scripts/icon_view.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Themes := preload("res://scripts/themes.gd")
const Pixels := preload("res://scripts/pixels.gd")
const SceneArt := preload("res://scripts/scene_art.gd")
const People := preload("res://scripts/people.gd")
const Cast := preload("res://scripts/cast.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")
const Net := preload("res://scripts/net.gd")
const Access := preload("res://scripts/access.gd")
const Pad := preload("res://scripts/pad.gd")
const Options := preload("res://scripts/options.gd")
const Marks := preload("res://scripts/marks.gd")
const Talk := preload("res://scripts/talk.gd")
const Tips := preload("res://scripts/tips.gd")
const History := preload("res://scripts/history.gd")
const Scrapbook := preload("res://scripts/scrapbook.gd")
const Music := preload("res://scripts/music.gd")
const Lang := preload("res://scripts/lang.gd")
const Duo := preload("res://scripts/duo.gd")
static var INK: Color
static var DEEP: Color
static var PANEL: Color
static var RAISED: Color
static var CREAM: Color
static var SOFT: Color
static var CORAL: Color
static var GOLD: Color
const COLORS := [Color("ff7a66"), Color("4cc9b0"), Color("ffc145"), Color("b48cf2"), Color("5b9dff"), Color("ff93cf"), Color("a5d64a"), Color("d9e2f2")]
const NAMES := ["Sam", "Robin", "Juniper", "Ziggy", "Hazel", "Milo", "Pepper", "Otis"]
static var setup_memory := []
static var fast := false
static var muted := false
static var theme_id := ""
static var save_path := "user://journey.save"      # tests use their own file, or none
static var last_game := ""          # where the highlight starts on the Choose a game screen
static var _read := {}               # games whose own settings have been read
static var remember := true      # tests turn this off so they never touch saved settings
## The line to an online room, or null. Lives beside this scene and outlasts it.
static var net = null
static var device_key := ""          # secret; who this computer is to online rooms
static var my_people := []           # the players on this computer when playing online
static var last_code := ""
static var room_port := Net.RoomServer.PORT
static var room_secret := 0          # keeps the host's code the same from day to day
var g
var sfx
var hud: HBoxContainer
var panel: Control
var bold: FontVariation
var holder: Control
var bg: ColorRect
var shade: TextureRect
var pad                           # controllers, highlight, hints and reading aloud
var talk                          # quick phrases, in an online room
var tips                          # for somebody's first games
var on_back := Callable()         # what Back does on this screen; nothing set means the pause menu
var U := 1.0                      # text size on this screen
var _tall := 310.0
var _made := 1.0                  # V when what is in the panel was put there
var V := 1.0                      # how much taller the panels are for it
var step := ""                    # which setup screen is open
const STYLE_NOTES := {"story": "Soft colors, rounded toys and warm light.", "retro": "Bold ink, sunset colors and an old tape.", "modern": "Pastel skies, pink trees and clean light.",
	"pixel": "Little cube people on a low-resolution 3D map.", "sprite": "Flat 2D sprites and tiles, like a 16-bit cartridge.", "hd2d": "Pixel sprites in a real 3D diorama with soft focus."}
# --- screens of every shape -----------------------------------------------------------------------------
# Everything is laid out on a stage 1600 wide, in the middle of the screen, and H high: 900 on a 16:9 or
# wider screen, more on a squarer one (1200 at 4:3). `full` is the whole screen seen from that stage.
var H := 900.0
var full := Rect2(0, 0, 1600, 900)
var view := full                 # the room for the board: full, or the whole far screen if there are two
var page: Control                 # a 1600 x 900 sheet in the middle, for the results
static var cutout := Vector4.ZERO      # tests pretend: notch sizes left, top, right, bottom in pixels

## Fits the stage to the window. Notches and rounded corners stay clear of buttons, not of the picture.
func _screen() -> void:
	var win := get_window()
	var px := Vector2(win.size)
	var two: bool = Duo.on()
	if px.x < 1 or px.y < 1:
		return
	var cut := cutout
	if Access.phone():
		var safe := Rect2(DisplayServer.get_display_safe_area()).intersection(Rect2(win.position, px))
		if safe.size.x > px.x * 0.5 and safe.size.y > px.y * 0.5:
			safe.position -= Vector2(win.position)
			cut = Vector4(safe.position.x, safe.position.y, px.x - safe.end.x, px.y - safe.end.y)
	if two and Duo.it.crossed:      # only part of the picture goes to the other display
		var part: Rect2 = Duo.it.part()
		cut = Vector4(part.position.x, part.position.y, px.x - part.end.x, px.y - part.end.y)
	var room := px - Vector2(cut.x + cut.z, cut.y + cut.w)
	win.content_scale_size = Vector2i((Vector2(1600, 900) * px / room).round())
	var k := minf(room.x / 1600.0, room.y / 900.0)      # pixels for one step of the stage
	H = room.y / k
	position = Vector2((cut.x + maxf(room.x / k - 1600, 0) * k / 2) / k, cut.y / k)
	size = Vector2(1600, H)
	full = Rect2(-position, px / k)
	if two and Duo.it.crossed:
		full = Rect2(Vector2(cut.x, cut.y) / k - position, room / k)
	view = Rect2(Vector2.ZERO, Duo.it.stage()) if two else full
	var made := _made
	_size(U, _tall)
	_refit(made)
	for c in find_children("*", "Control", true, false):
		if c.has_meta("full"):
			_stretch(c)
		if c.has_meta("tall"):      # a window made for a taller screen
			var h := minf(c.get_meta("tall"), maxf(H - 80, c.get_combined_minimum_size().y))
			c.offset_top = -h / 2
			c.offset_bottom = h / 2
	if is_instance_valid(page):
		page.position.y = (H - 900) / 2
	if two:
		Duo.it.hang()

## A second screen came or went while something was open: what is in the panel was made for other heights.
func _refit(made: float) -> void:
	if panel.get_child_count() == 0 or is_equal_approx(made, V):
		return
	_made = made
	var s := minf(V / made, 1.0)
	panel.scale = Vector2(s, s)
	panel.position.x = 800 * (1 - s)

## Spreads something over the whole screen, from `top` down, and keeps it so when the screen changes.
func _stretch(c: Control, top := -1.0) -> void:
	if top >= 0.0 or not c.has_meta("full"):
		c.set_meta("full", top)
	top = c.get_meta("full")
	var at := full.position if top < 0.0 else Vector2(full.position.x, top)
	var up := c.get_parent()
	while up != self and up is Control:
		at -= up.position
		up = up.get_parent()
	c.position = at
	c.size = Vector2(full.size.x, full.size.y if top < 0.0 else full.end.y - top)

## The board lives on the far screen if there is one, else behind the panels.
func _split() -> void:
	if not is_instance_valid(holder):
		return
	var to: Node = Duo.it.far if Duo.on() else self
	if holder.get_parent() != to:
		holder.get_parent().remove_child(holder)
		to.add_child(holder)
		if to == self:
			move_child(holder, 1)
		holder.position = Vector2.ZERO
		bg.visible = holder.get_child_count() == 0 or to != self

func _exit_tree() -> void:
	if is_instance_valid(holder) and not is_ancestor_of(holder):
		holder.queue_free()

## How far down the board can be seen before the panels begin.
func _open_sky() -> float:
	return view.size.y if Duo.on() else panel.position.y - full.position.y

## Keeps a window in the middle of the screen, as large as asked if there is room.
func _center(c: Control, w: float, h: float) -> void:
	w = minf(w, 1560)
	c.set_anchors_preset(PRESET_CENTER)
	c.offset_left = -w / 2
	c.offset_right = w / 2
	c.offset_top = -h / 2
	c.offset_bottom = h / 2
	c.set_meta("tall", h)

func _ready() -> void:
	_load_settings()
	Lang.follow(Access.language if remember or Access.language != "" else "en")      # tests read English
	Lang.keep(NAMES + Cast.ROWS.map(func(r): return r[0]))
	set_anchors_preset(PRESET_TOP_LEFT)
	bold = FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	bg = ColorRect.new()
	add_child(bg)
	_stretch(bg)
	_new_sfx()
	Duo.start(get_tree())
	holder = Control.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	_stretch(holder)
	_split()
	Duo.it.changed.connect(_split)
	Duo.it.changed.connect(_screen)
	# A soft backdrop for panels that put text straight on the board
	shade = TextureRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	hud = HBoxContainer.new()
	hud.position = Vector2(12, 8)
	hud.size = Vector2(1420, 68)
	hud.add_theme_constant_override("separation", 8)
	add_child(hud)
	panel = Control.new()
	panel.size.x = 1600
	add_child(panel)
	_screen()
	get_viewport().size_changed.connect(_screen)
	_use_theme(theme_id)
	_build()
	_resized()
	pad = Pad.new()
	pad.ui = self
	add_child(pad)
	tips = Tips.new()
	tips.ui = self
	add_child(tips)
	get_tree().quit_on_go_back = false      # Android's Back button goes back instead
	if net:
		_join_scene()
	else:
		_menu()

func _new_sfx() -> void:
	sfx = Sfx.new()
	sfx.muted = muted
	add_child(sfx)

func _use_theme(id: String) -> void:
	theme_id = id
	Themes.use(id, _world())
	var t := Themes.cur
	INK = t.ink
	DEEP = t.deep
	PANEL = t.panel
	RAISED = t.raised
	CREAM = t.text
	SOFT = t.soft
	CORAL = t.accent
	GOLD = t.gold
	bold.base_font = ThemeDB.fallback_font
	bold.variation_transform = Transform2D(Vector2(1, t.slant), Vector2(0, 1), Vector2.ZERO)
	bg.color = t.bg
	if is_instance_valid(shade):
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.16, 1.0])
		ramp.colors = PackedColorArray([Color(t.bg, 0.0), Color(t.bg, 0.9), Color(t.bg, 0.96)])
		var gt := GradientTexture2D.new()
		gt.gradient = ramp
		gt.fill_to = Vector2(0, 1)
		gt.width = 8
		gt.height = 340
		shade.texture = gt
	_size(Access.text_size())
	theme = _make_theme()
	_add_film()
	_play_music()

func _play_music() -> void:
	if not muted and DisplayServer.get_name() != "headless":
		Music.of(get_tree()).play(Themes.cur.id)

## Larger text needs taller panels. They grow upward over the board.
## tall: how many steps of height this screen needs, if more than the panels' own 310.
func _size(k: float, tall := 310.0) -> void:
	U = k
	V = k
	_tall = tall
	if is_instance_valid(panel):
		panel.scale = Vector2.ONE
		panel.position.x = 0
	var y := H - 310 * V
	if Duo.on():      # no board behind the panels: they use the room, in the middle below the scores
		V = maxf(minf(1.9, (H - 130) / tall), minf(k, H / tall))
		y = maxf((110 + H - tall * V) / 2, 0) + (tall - 310) * V
	_made = V
	if is_instance_valid(panel):
		panel.position.y = y
		panel.size.y = 310 * V
	if is_instance_valid(shade):
		shade.position = Vector2(full.position.x, H - 340 * V)
		shade.size = Vector2(full.size.x, full.end.y - shade.position.y)
		shade.modulate.a = 0.0 if Duo.on() else 1.0
	_resized()

## The 90s theme gets grain, faint scanlines and color fringing, like an old tape.
func _add_film() -> void:
	if has_node("Film"):
		var old := $Film
		remove_child(old)
		old.queue_free()
	if Themes.cur.art != "retro" or Access.calm:
		return
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	c.r = texture(screen, SCREEN_UV + vec2(px.x * 0.8, 0.0)).r;
	c.b = texture(screen, SCREEN_UV - vec2(px.x * 0.8, 0.0)).b;
	float n = fract(sin(dot(floor(UV * vec2(800.0, 450.0)) + floor(mod(TIME, 10.0) * 12.0), vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * 0.045;
	c *= 0.975 + 0.025 * sin(UV.y * 900.0 * 2.094);
	c *= 1.0 - 0.16 * dot(UV - 0.5, UV - 0.5) * 2.0;
	COLOR = vec4(c, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var f := ColorRect.new()
	f.name = "Film"
	f.material = m
	f.z_index = 100
	f.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(f)
	_stretch(f)

## The app was called The Scenic Route at first. Its settings and saved games come along, once.
static func _move_in(to: String) -> void:
	var from := to.path_join("../The Scenic Route").simplify_path()
	if not DirAccess.dir_exists_absolute(from):
		return
	for f in DirAccess.get_files_at(from):
		if (f.ends_with(".save") or f == "settings.cfg") and not f.begins_with("test-") and not FileAccess.file_exists(to.path_join(f)):
			DirAccess.copy_absolute(from.path_join(f), to.path_join(f))

func _load_settings() -> void:
	var own := ConfigFile.new()      # a game's own settings are read when it is first opened
	if remember and not _read.has(_id()) and own.load("user://settings.cfg") == OK:
		_load_own(own)
	_read[_id()] = true
	if theme_id != "":
		return
	if remember and not FileAccess.file_exists("user://settings.cfg"):
		_move_in(OS.get_user_data_dir())
	theme_id = "story"
	var c := ConfigFile.new()
	if remember and c.load("user://settings.cfg") == OK:
		theme_id = c.get_value("look", "theme", "story")
		last_game = c.get_value("app", "last", "")
		fast = c.get_value("game", "fast", false)
		muted = c.get_value("game", "muted", false)
		var was = c.get_value("players", "seats", [])
		if setup_memory.is_empty() and was is Array and was.size() == NAMES.size():
			setup_memory = was
		device_key = c.get_value("online", "key", "")
		my_people = c.get_value("online", "people", [])
		last_code = c.get_value("online", "code", "")
		room_secret = c.get_value("online", "room", 0)
		server_at = c.get_value("online", "server", "")
		Access.recall(c.get_value("access", "all", {}))
		if Access.wide:
			Access.show_window()
		if muted:                # from before there was a volume
			Access.volume = 0
			muted = false

func _save_settings() -> void:
	if not remember or OS.get_cmdline_user_args().has("second"):
		return
	var c := ConfigFile.new()
	c.load("user://settings.cfg")      # other games keep theirs
	c.set_value("app", "last", last_game)
	c.set_value("look", "theme", theme_id)
	_store_own(c)
	for k in [["fast", fast], ["muted", muted]]:
		c.set_value("game", k[0], k[1])
	c.set_value("players", "seats", setup_memory)
	for k in [["key", device_key], ["people", my_people], ["code", last_code], ["room", room_secret], ["server", server_at]]:
		c.set_value("online", k[0], k[1])
	c.set_value("access", "all", Access.store())
	c.save("user://settings.cfg")

# --- saving power ---
var _quiet := 0.0
func _process(d: float) -> void:
	if get_tree().get_processed_tweens().size() > 0 or get_tree().has_group("raw") and not get_tree().get_nodes_in_group("raw").is_empty() or _moving():
		_quiet = 0.0
	_quiet += d
	var most := Access.most_frames()
	if _quiet > 4.0 and (Access.timed or Access.quality >= 0 or _quiet > 15.0):
		most = 30 if Access.tier() < 2 else 60      # only the scenery sways; nobody sees the difference
	if not get_window().has_focus() and not Access.phone():
		most = 30
	if Engine.max_fps != most and not steady and DisplayServer.get_name() != "headless":
		Engine.max_fps = most
static var steady := false       # tests and measurements want every frame

func _input(_e: InputEvent) -> void:
	_quiet = 0.0
	if Engine.max_fps == 30:
		Engine.max_fps = Access.most_frames()

# --- small building blocks --------------------------------------------------
func _box(col: Color, radius := 10, pad := 12, border := 0, border_col := Color.WHITE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(radius * Themes.cur.radius / 10.0))
	s.set_content_margin_all(pad)
	s.set_border_width_all(border)
	s.border_color = border_col
	return s

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = roundi(18 * U)
	t.set_color("font_color", "Label", CREAM)
	for st in [["normal", RAISED], ["hover", RAISED.lightened(0.12)], ["pressed", RAISED.darkened(0.2)], ["disabled", PANEL.lerp(RAISED, 0.35)]]:
		t.set_stylebox(st[0], "Button", _box(st[1], 9, 9, 2 if Themes.cur.edge.a > 0 else 0, Themes.cur.edge))
	t.set_stylebox("focus", "Button", _focus())
	t.set_color("font_color", "Button", CREAM)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", CREAM)
	t.set_color("caret_color", "LineEdit", CREAM)
	t.set_color("font_disabled_color", "Button", Color(SOFT, 0.6))
	t.set_stylebox("normal", "LineEdit", _box(DEEP, 8, 9))
	t.set_stylebox("focus", "LineEdit", _focus())
	t.set_color("font_color", "LineEdit", CREAM)
	return t

func _focus() -> StyleBoxFlat:
	var s := _box(Color.TRANSPARENT, 9, 9, 3, GOLD if not Themes.cur.light else CORAL.darkened(0.25))
	s.draw_center = false
	return s

func _label(text: String, px := 18, col := CREAM, heavy := false, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	px = maxi(roundi(px * U), 15)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Themes.legible(col))
	if heavy and px >= 28 and Themes.cur.art == "sprite":      # headings in chunky letters
		l.add_theme_font_override("font", Pixels.font())
		l.add_theme_font_size_override("font_size", px / 8 * 8)
	elif heavy:
		l.add_theme_font_override("font", bold)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

## A line of a life story, for the results and the scrapbook.
func _story_line(who: String, part, px: int) -> Label:
	var l := _label(Lang.tale(who, part), px, CREAM, false, true)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l

func _button(text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	if primary:
		for st in [["normal", CORAL], ["hover", CORAL.lightened(0.15)], ["pressed", CORAL.darkened(0.15)]]:
			b.add_theme_stylebox_override(st[0], _box(st[1], 9, 11))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, INK)
		b.add_theme_font_override("font", bold)
		b.add_theme_font_size_override("font_size", roundi(20 * U))
		b.set_meta("primary", true)
	b.pressed.connect(func():
		sfx.play("click")
		cb.call())
	return b

func _vbox(sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	return v

func _hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	return h

func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c

func _wait(t: float) -> void:
	var tw := create_tween()
	tw.tween_interval(t * _pace())
	await tw.finished

func _pace() -> float:
	if _behind():
		return 0.01
	return 0.35 if fast else 1.0

func _clear(n: Node) -> void:
	if n == panel:
		panel.scale = Vector2.ONE
		panel.position.x = 0
		_made = V
	if n == panel and is_instance_valid(shade):
		shade.visible = false
		on_back = Callable()
		if U != Access.text_size() or _tall != 310.0:
			_size(Access.text_size())
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _place(c: Control, r: Rect2, parent: Node = null) -> Control:
	if parent == null:
		r = Rect2(r.position.x, r.position.y * V, r.size.x, r.size.y * V)
	(parent if parent else panel).add_child(c)
	c.position = r.position
	c.size = r.size
	if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF or c is Button or c is PanelContainer:
		_snug.call_deferred(c, r.size)
	return c

## Longer words, larger letters or another language can need more room than a box has. Then the letters in
## it get smaller, a little at a time, and never smaller than people can read.
func _snug(c, room := Vector2.ZERO) -> void:      # untyped: it may be gone by now
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	if c is Label or c is Button and c.text != "":
		for k in 12:
			if c.get_minimum_size().x <= room.x + 1 or not _smaller(c):
				break
		c.size = room
		return
	_fit_width(c, room if room != Vector2.ZERO else c.size)      # before it is drawn at all
	await get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree() or c.get_child_count() == 0 or not c.get_child(0) is Control:
		return
	if room == Vector2.ZERO:
		room = c.size
	_fit_width(c, room)      # and what came in later
	var v: Control = c.get_child(0)
	var free := _inside(c, room)
	var all := v.find_children("*", "Label", true, false).filter(func(l): return l.visible)
	for l in all:      # one long word can't wrap
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			var longest := 0.0
			for w in Lang.t(l.text).split(" "):
				longest = maxf(longest, l.get_theme_font("font").get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
			if longest > free.x:
				_smaller(l, free.x / longest)
	for k in 6:
		await get_tree().process_frame
		if not is_instance_valid(c) or not c.is_inside_tree():
			return
		if v.get_combined_minimum_size().y <= free.y + 1:
			if c is PanelContainer and v.get_combined_minimum_size().x <= free.x + 1:
				c.size = room      # only now: a box that was ever too tall stays so
			break
		for l in all:
			if is_instance_valid(l):
				_smaller(l)

## The room inside a box, without its edges.
func _inside(c: Control, room: Vector2) -> Vector2:
	var v: Control = c.get_child(0)
	if c is PanelContainer:
		return room - c.get_theme_stylebox("panel").get_minimum_size()
	return room - Vector2(maxf(v.offset_left, 0) + maxf(-v.offset_right, 0), maxf(v.offset_top, 0) + maxf(-v.offset_bottom, 0))

func _fit_width(c: Control, room: Vector2) -> void:
	if c.get_child_count() == 0 or not c.get_child(0) is Control:
		return
	var v: Control = c.get_child(0)
	var free := _inside(c, room)
	for k in 60:      # too wide: whatever makes it so, the longest words first
		if v.get_combined_minimum_size().x <= free.x + 1:
			break
		var here := _wide_ones(v)
		here.sort_custom(func(a, b): return a.get_minimum_size().x > b.get_minimum_size().x)
		if not here.any(func(l): return l.get_theme_font_size("font_size") > 0.6 * l.get_meta("px", 0) and _smaller(l)):
			break

## The labels that decide how wide this is: of lines below each other only the widest counts.
func _wide_ones(c: Node) -> Array:
	if c is Label:
		return [c] if c.visible and c.autowrap_mode == TextServer.AUTOWRAP_OFF and not c.clip_text else []
	var inside := c.get_children().filter(func(q): return q is Control and q.visible and not q.is_queued_for_deletion())
	if c is VBoxContainer and not inside.is_empty():
		return _wide_ones(inside.reduce(func(a, b): return a if a.get_combined_minimum_size().x >= b.get_combined_minimum_size().x else b))
	var out := []
	for q in inside:
		out.append_array(_wide_ones(q))
	return out

func _smaller(c: Control, by := 0.0) -> bool:
	var px := c.get_theme_font_size("font_size")
	if not c.has_meta("px"):
		c.set_meta("px", px)
	var to := maxi(int(px * by) if by > 0 else px - 1, 11)
	if to >= px:
		return false
	if c.get_theme_font("font") == Pixels.font():      # chunky letters only look right in steps of 8
		if to < 24:
			c.add_theme_font_override("font", bold)
		else:
			to = to / 8 * 8
	c.add_theme_font_size_override("font_size", to)
	return true

func _card(r: Rect2, col := PANEL, edge := Color.TRANSPARENT) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := _box(col, 12, 14)
	if Themes.cur.edge.a > 0:
		sb.set_border_width_all(2)
		sb.border_color = Themes.cur.edge
	if edge.a > 0:
		sb.border_width_top = 6
		sb.border_color = edge
	pc.add_theme_stylebox_override("panel", sb)
	var v := _vbox()
	pc.add_child(v)
	_place(pc, r)
	return v

## Opens the options. Screens that can be drawn again are, so changes show at once.
func _options() -> void:
	if has_node("Options"):
		return
	var o := Options.new()
	o.ui = self
	o.closed.connect(func():
		if g == null and not has_node("Pause"):
			if step == "":
				_menu()
			elif step == "online":
				_online()
			elif step == "lobby":
				_lobby()
			else:
				_setup(step))
	add_child(o)

func _seats() -> void:
	for i in range(setup_memory.size(), NAMES.size()):
		setup_memory.append({"name": NAMES[i], "kind": "human" if i < 2 else "off"})
	for i in setup_memory.size():
		setup_memory[i].who = Cast.tidy(setup_memory[i].get("who"), People.SEATS[i])

## Opens the character chooser for a seat: a dictionary with a name and who they look like.
## Anybody who hasn't typed a name of their own takes the character's name.
func _dress(seat: Dictionary, tint: Color, then: Callable) -> void:
	var w := Wardrobe.new()
	w.ui = self
	w.who = seat.who.duplicate()
	w.tint = tint
	w.title = "Who is %s?" % seat.name if seat.name.strip_edges() != "" else "Who are you?"
	add_child(w)
	w.done.connect(func(who: Array):
		if seat.name.strip_edges() == "" or seat.name == Cast.ROWS[seat.who[0]][0]:
			seat.name = Cast.ROWS[who[0]][0]
		seat.who = who
		_save_settings()
		then.call())

## A small picture of somebody that opens the chooser.
func _portrait(seat: Dictionary, tint: Color, px: Vector2, then: Callable) -> Button:
	var b := _button("", func(): _dress(seat, tint, then))
	b.custom_minimum_size = px
	b.tooltip_text = "Change character"
	b.set_meta("dress", true)
	for st in [["normal", 2], ["hover", 4], ["pressed", 4]]:
		b.add_theme_stylebox_override(st[0], _box(DEEP, 8, 0, st[1], tint))
	var f := _mugshot(seat.who, tint)
	f.position = Vector2(3, 3)
	f.size = px - Vector2(6, 6)
	b.add_child(f)
	return b

func _mugshot(who: Array, tint: Color, mood := "calm") -> Control:
	var f := SceneArt.new()
	f.type = "fun"
	f.player = {"id": 0, "who": who, "color": tint}
	f.mood = mood
	f.portrait = true
	return f

## A big button with a heading and a few lines of text.
func _tile(r: Rect2, head: String, text: String, cb: Callable, tint := CORAL, info := {}) -> Button:
	var b := _button("", cb)
	for st in [["normal", PANEL, 3], ["hover", RAISED, 5], ["pressed", RAISED, 5]]:
		b.add_theme_stylebox_override(st[0], _box(st[1], 12, 14, st[2], tint))
	var v := _vbox(6)
	b.add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	v.add_child(_label(head, info.get("px", 28), CREAM, true, true))
	v.add_child(_label(text, 18, SOFT, false, true))
	_place(b, r)
	return b

## One question per screen: how it looks, what it's about, who plays, how long it takes.
func _setup(which: String) -> void:
	var same := step == which
	step = which
	_use_theme(theme_id)
	_backdrop()
	_clear(panel)
	shade.visible = true
	var list := _steps()
	var at := list.map(func(s): return s[0]).find(which)
	var ask: String = list[at][1]
	_place(_label(ask, 32, CREAM, true), Rect2(40, 8, 760, 44))
	var note: String = list[at][2]
	_place(_label(note, 18 if U < 1.3 else 15, SOFT), Rect2(44, 54, 900, 28))
	var nav := _hbox(10)
	nav.alignment = BoxContainer.ALIGNMENT_END
	_place(nav, Rect2(900, 14, 660, 52))
	nav.add_child(_label("Step %d of %d" % [at + 1, list.size()], 18, SOFT))
	var back := _button("Back", func():
		if at == 0:
			_use_theme(theme_id)
			if net:
				_lobby()
			else:
				_menu()
		else:
			_setup(list[at - 1][0]))
	back.custom_minimum_size = Vector2(120, 48)
	nav.add_child(back)
	on_back = func(): back.pressed.emit()
	var last: bool = at == list.size() - 1
	var onward := func(): _setup(list[at + 1][0])
	if last:
		onward = _start_game if net == null else _lobby
	var go := _button("Next" if not last else (start_word if net == null else "Done"), onward, true)
	go.custom_minimum_size = Vector2(190, 48)
	nav.add_child(go)
	var group := ButtonGroup.new()
	match which:
		"style":
			for i in Themes.ORDER.size():
				var id: String = Themes.ORDER[i]
				var info: Dictionary = Themes.all()[id]
				_choice(group, Rect2(40 + i * 255.0, 94, 245, 192), info.name, STYLE_NOTES[id], ["theme", id], id == theme_id, func():
					theme_id = id
					_save_settings()
					_setup("style"), info)
		"players":
			_who(go)
		_:
			_fill_step(which, group)
	if not same:          # otherwise the highlight stays on what was just chosen
		go.grab_focus()

func _choice(group: ButtonGroup, r: Rect2, head: String, text: String, id: Array, on: bool, cb: Callable, look: Dictionary) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = on
	b.set_meta("setup", id)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _box(look.panel if st == "normal" else look.raised, 12, 12, 6 if "pressed" in st else 2, look.accent))
	var v := _vbox(4)
	b.add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
	var top := _hbox(8)
	v.add_child(top)
	var h := _label(head, 24, CREAM, true)
	h.add_theme_color_override("font_color", look.text)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(h)
	var t := _label(text, 17, SOFT, false, true)
	t.add_theme_color_override("font_color", look.text.lerp(look.soft, 0.6))
	v.add_child(t)
	if on:
		v.add_child(_spacer())
		var mark := _label("Chosen", 16, CREAM, true)
		mark.add_theme_color_override("font_color", look.gold)
		v.add_child(mark)
	b.pressed.connect(func():
		sfx.play("click")
		cb.call())
	_place(b, r)

func _who(start_btn: Button) -> void:
	start_btn.disabled = not _enough(_count())
	for i in COLORS.size():
		var v := _card(Rect2(40 + i % 4 * 383.0, 90 + i / 4 * 104, 371, 98), PANEL, COLORS[i])
		v.get_parent().get_theme_stylebox("panel").set_content_margin_all(9)
		var line := _hbox(9)
		v.add_child(line)
		line.add_child(_portrait(setup_memory[i], COLORS[i], Vector2(70, 78), func(): _setup("players")))
		v = _vbox(6)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(v)
		var le := LineEdit.new()
		le.text = setup_memory[i].name
		le.max_length = 12
		le.add_theme_stylebox_override("normal", _box(DEEP, 7, 4))
		le.custom_minimum_size.y = 34
		le.text_changed.connect(func(t): setup_memory[i].name = t)
		v.add_child(le)
		var row := _hbox(5)
		v.add_child(row)
		var group := ButtonGroup.new()
		for kind in [["human", "Player"], ["bot", "Computer"], ["off", "Empty"]]:
			var b := Button.new()
			b.text = kind[1]
			b.add_theme_font_size_override("font_size", mini(roundi(16 * U), 18))
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = setup_memory[i].kind == kind[0]
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 36
			for st in ["normal", "hover"]:
				b.add_theme_stylebox_override(st, _box(RAISED if st == "normal" else RAISED.lightened(0.12), 8, 3))
			b.add_theme_stylebox_override("pressed", _box(COLORS[i], 8, 3))
			b.add_theme_color_override("font_pressed_color", Color("20223c"))
			b.pressed.connect(func():
				setup_memory[i].kind = kind[0]
				sfx.play("click")
				start_btn.disabled = not _enough(_count()))
			row.add_child(b)

func _keep() -> void:
	if net:
		_keep_online()
		return
	if save_path == "":
		return
	var f := FileAccess.open(_slot(_save_key()), FileAccess.WRITE)
	if f:
		f.store_var(g.save().merged(_tag()))

## The game is finished, so there is nothing left to continue.
func _forget() -> void:
	if net:
		_finished_online()
		return
	if save_path != "" and FileAccess.file_exists(_slot(_save_key())):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_slot(_save_key())))

func _count() -> int:
	if net:
		return net.lobby.get("seats", []).size()
	return setup_memory.filter(func(s): return s.kind != "off").size()

func _overlay(w: float, h: float) -> Array:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.78)
	add_child(dim)
	_stretch(dim)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(PANEL, 16, 28))
	dim.add_child(pc)
	_center(pc, minf(w * lerpf(1.0, U, 0.8), 1500), minf(h * U, H - 60))
	var all := _vbox(14)
	pc.add_child(all)
	var roll := ScrollContainer.new()
	roll.size_flags_vertical = SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.follow_focus = true
	all.add_child(roll)
	var v := _vbox(12)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_EXPAND_FILL
	roll.add_child(v)
	dim.set_meta("modal", true)
	dim.set_meta("back", dim.queue_free)
	# The button that closes it stays in view below long text
	(func():
		if is_instance_valid(v) and v.get_child_count() > 1 and v.get_child(-1) is Button and v.get_child(-1).has_meta("primary"):
			var last := v.get_child(-1)
			last.reparent(all)
			last.grab_focus()).call_deferred()
	return [dim, v]

func _pause() -> void:
	if has_node("Pause"):
		return
	var o := _overlay(420, 400 if net == null else 460)
	o[0].name = "Pause"
	var v: VBoxContainer = o[1]
	v.add_child(_label(pause_head, 32, CREAM, true))
	var resume := _button(pause_go, o[0].queue_free, true)
	v.add_child(resume)
	v.add_child(_button("Options", _options))
	v.add_child(_button("How to play", _help))
	if net:
		v.add_child(_button("Say something", func():
			o[0].free()
			talk.open()))
		v.add_child(_button("Leave (you can come back)", _leave_room))
	else:
		v.add_child(_button("Save and leave" if save_path != "" and _can_save() else "Leave this game", func(): get_tree().reload_current_scene()))
	resume.grab_focus()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F11:
		var now := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		Access.wide = not now
		Access.show_window()
		_save_settings()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_T and net and pad.modal() == null:
		talk.open()

# --- game loop -------------------------------------------------------------------
func _start_game() -> void:
	var cfg := []
	for i in COLORS.size():
		var s: Dictionary = setup_memory[i]
		if s.kind != "off":
			var nm: String = s.name.strip_edges()
			cfg.append({"name": nm if nm != "" else NAMES[i], "bot": s.kind == "bot", "color": COLORS[i], "who": s.who})
	_save_settings()
	g = _new_game()
	g.setup(cfg, randi())
	_play()

## The people in front of this screen.
func _humans() -> Array:
	return g.players.filter(func(p): return not p.bot and _mine(p))

func _curtain(p: Dictionary, what: String) -> void:
	_idle(p)
	if _humans().size() < 2:
		return
	_clear(panel)
	var v := _card(Rect2(450, 40, 700, 220), PANEL, p.color)
	v.add_child(_spacer())
	var a := _label("Pass to " + p.name, 40, p.color, true)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := _label(what + ". No peeking, everyone else.", 18, SOFT)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	v.add_child(_spacer())
	var btn := _button("I'm %s" % p.name, func(): pass, true)
	v.add_child(btn)
	btn.grab_focus()
	await _press(btn)
	Pad.claim(p)

# --- playing online ----------------------------------------------------------------------------
# net.gd explains the idea: the same game runs everywhere and only choices travel.
func _mine(p: Dictionary) -> bool:
	return net == null or net.mine(p.id)

## This device already answered later moments, so it is replaying what it missed.
func _behind() -> bool:
	return net != null and g != null and net.behind()

func _answered_next(p: Dictionary) -> bool:
	return net != null and not net.answer("%d:%d:%d" % [net.run, net.turn, net.step + 1], p.id).is_empty()

func _pick_of(v, at: int, n: int) -> int:
	return v[at] if v is Array and v.size() > at and v[at] is int and v[at] >= 0 and v[at] < n else 0

signal never
var _leaving := false         # this scene is about to be replaced, so its game must stand still
func _tick() -> void:
	await get_tree().process_frame
	if _leaving or net == null:
		await never

## Waits for a button, unless the game has moved on without this player.
func _press(b: Button) -> void:
	if net == null:
		await b.pressed
		return
	var hit := [false]
	b.pressed.connect(func(): hit[0] = true)
	while not hit[0] and not _behind():
		await _tick()

## Lets this device's player press something, sends it, and waits until everybody has it.
func _ours(p: Dictionary, b: Button, value: Callable, computer: Callable, use: Callable) -> void:
	var at: String = net.next()
	var hit := [false]
	b.pressed.connect(func():
		if not hit[0]:
			hit[0] = true
			net.pick(at, p.id, value.call()))
	await _answers(at, [p], func(_p): return computer.call(), func(_p, v): use.call(v))

## Everybody decides at once. ask(p) runs for the players here, one after another, and returns
## their answer. use(p, v) is then called for everybody, in seat order.
func _together(ask: Callable, computer: Callable, use: Callable) -> void:
	var at: String = net.next()
	var folks: Array = g.players.filter(func(p): return not p.bot)
	for p in folks:
		if _mine(p) and net.answer(at, p.id).is_empty() and not _behind():
			var v = await ask.call(p)
			net.pick(at, p.id, v)
	var got := {}
	_idle()
	if folks.any(func(p): return net.answer(at, p.id).is_empty()):
		_clear(panel)
	await _answers(at, folks, computer, func(p, v): got[p.id] = v)
	for p in folks:
		use.call(p, got[p.id])

## Calls use(player, answer) for each answer as it arrives, in the order everybody else gets them.
## The host's computer answers for people who have been gone for a while, or when the host says so.
func _answers(at: String, folks: Array, computer: Callable, use: Callable, show := true) -> void:
	var left := folks.duplicate()
	var used := 0
	var since := Time.get_ticks_msec()
	var note: Control
	var told := ""
	while not left.is_empty():
		var all: Array = net.inbox.get(at, [])
		while used < all.size():
			for p in left:
				if p.id == all[used][0]:
					left.erase(p)
					use.call(p, all[used][1])
					break
			used += 1
		if left.is_empty():
			break
		var now := Time.get_ticks_msec()
		for p in left:
			if net.host and not net.mine(p.id) and not p.bot and (net.away_for(p.id) > PATIENCE or _stand_in.get(p.id, "") == at) and not _asked_for.has([at, p.id]):
				_asked_for[[at, p.id]] = true
				var luck: int = g.rng.state      # asking for advice must not change what happens next
				var v = computer.call(p)
				g.rng.state = luck
				net.pick(at, p.id, v)
		# Who is everybody waiting for?
		var far := left.filter(func(p): return not net.mine(p.id) and not p.bot)
		var text := ""
		if show and not far.is_empty() and far.size() == left.size() and now - since > 700 and not _behind():
			text = ", ".join(far.map(func(p): return p.name + (" (connection lost)" if net.away(p.id) else ""))) if far.size() < 4 else "%d people" % far.size()
		if text != told or (note and not is_instance_valid(note)):
			told = text
			if is_instance_valid(note):
				note.queue_free()
			note = _waiting(text, far, at) if text != "" else null
		await _tick()
	if is_instance_valid(note):
		note.queue_free()

static var PATIENCE := 45000       # ms before the computer plays for somebody who lost their connection
var _stand_in := {}           # player id -> the moment the host let the computer answer for them
var _asked_for := {}
var _over := false            # the scores are up
var _note_right := 0.0        # where the waiting note goes: 0 for the middle, else its right edge
var _note_up := 74.0          # and how far its top is above the bottom of the screen
## A strip that says who is still thinking. The host can let the computer decide for them.
func _waiting(text: String, far: Array, at: String) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Waiting"
	pc.add_theme_stylebox_override("panel", _box(PANEL, 10, 6, 2, GOLD))
	var row := _hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(row)
	row.add_child(_label("Waiting for " + text, 19, CREAM, true))
	if net.host:
		var b := _button("Let the computer decide", func():
			for p in far:
				_stand_in[p.id] = at)
		b.visible = false
		row.add_child(b)
		var t := create_tween().bind_node(b)
		t.tween_interval(0.1 if far.all(func(p): return net.away(p.id)) else 20.0)
		t.tween_callback(func(): b.visible = true)
	add_child(pc)
	var put := func(w: float): pc.position = Vector2(800 - w / 2 if _note_right == 0.0 else _note_right - w, H - _note_up)
	pc.resized.connect(func(): put.call(pc.size.x))
	put.call(pc.get_combined_minimum_size().x)
	return pc

## Every save is a moment all devices share. The host's copy goes out, the others compare theirs.
func _keep_online() -> void:
	if _leaving:
		return
	net.turn += 1
	net.step = 0
	net.tidy()
	_asked_for = {}
	var mine: Dictionary = g.save()
	_prints[net.turn] = _print_of(mine)
	if net.host:
		net.tell_snap({"game": mine, "seats": net.seats, "which": _id(), "terms": _terms()})
		if save_path != "":
			var f := FileAccess.open(slot_of(_id(), "-online"), FileAccess.WRITE)
			if f:
				f.store_var({"game": mine, "seats": net.seats, "which": _id(), "terms": _terms(), "progress": _progress(), "people": _seat_people(), "run": net.run, "secret": room_secret if net.server else 0, "where": "" if net.server else net.where, "code": net.code})
	else:
		_compare()

var _prints := {}             # moment -> fingerprint of our game then
## The same game has the same fingerprint. Fractions may differ in the last digits between machines.
static func _print_of(v) -> int:
	return hash(_plain(v))

static func _plain(v):
	if v is float:
		return snappedf(v, 0.001)
	if v is Array:
		return v.map(func(x): return _plain(x))
	if v is Dictionary:
		var out := []
		for k in v:
			out.append([str(k), _plain(v[k])])
		out.sort_custom(func(a, b): return a[0] < b[0])
		return out
	return str(v)

func _compare() -> void:
	if _leaving or net.host or g == null or net.snap.get("run", -1) != net.run or not _prints.has(net.snap.turn):
		return
	if _prints[net.snap.turn] != _print_of(net.snap.game):
		var told := []
		for k in net.snap.game:
			if net.turn == net.snap.turn and _print_of(g.save().get(k)) != _print_of(net.snap.game[k]):
				told.append(k)
				if k == "players" and fast:
					for i in g.players.size():
						for q in g.players[i]:
							if _print_of(g.players[i][q]) != _print_of(net.snap.game.players[i].get(q)):
								print("DRIFT player ", i, " ", q, ": ", g.players[i][q], " / host ", net.snap.game.players[i].get(q))
		push_warning("This game drifted from the host's at %d:%d (%s). Starting over from the host's copy." % [net.run, net.snap.turn, ", ".join(told)])
		drifted += 1
		_enter_game()

static var drifted := 0
func _seat_people() -> Array:
	return g.players.map(func(p): return {"name": p.name, "who": p.who, "bot": p.bot})

func _finished_online() -> void:
	net.over = net.run
	if net.host:
		var l: Dictionary = net.lobby.duplicate()
		l.playing = false
		l.over = net.run
		net.tell_lobby(l)
		if save_path != "" and FileAccess.file_exists(slot_of(_id(), "-online")):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_of(_id(), "-online")))

func _leave_room() -> void:
	_leaving = true
	if net:
		net.leave()
		net = null
	get_tree().reload_current_scene()

## Steps into the host's game at the last shared moment. Answers given since then are replayed.
func _enter_game() -> void:
	_leaving = true
	net.run = net.snap.run
	_go(net.snap.which)

func _wire() -> void:
	talk = Talk.new()
	talk.ui = self
	add_child(talk)
	net.changed.connect(_net_changed)
	net.snapped.connect(_maybe_enter)
	net.returned.connect(func():
		if _leaving:
			return
		net.tell_people(my_people)
		if not net.host and g and net.snap.get("turn", -1) > net.turn and net.snap.get("run", -1) == net.run and (net.lobby.get("playing", false) or net.lobby.get("over", 0) == net.run):
			_enter_game()          # we missed answers that nobody keeps any more
		elif not net.host and g and not net.lobby.get("playing", false) and net.lobby.get("over", 0) != net.run and not _over:
			get_tree().reload_current_scene()      # the host opened the room again
		else:
			_maybe_enter())
	net.refused.connect(_sorry)

func _maybe_enter() -> void:
	if _leaving:
		return
	if not net.host and net.lobby.get("playing", false) and net.snap.get("run", -1) != net.run and net.snap.get("seats", []).has(net.me):
		_enter_game()
	else:
		_compare()

## The scene starts while a room is open: into the game if there is one for us, else the lobby.
func _join_scene() -> void:
	_wire()
	_seats()
	if _follow():
		return
	if net.host and not saved_game.is_empty():
		_use_terms(saved_game.terms)
		_use_theme(theme_id)
	if net.snap.get("which", "") == _id() and net.snap.get("run", -1) == net.run and net.run > net.over and (net.lobby.get("playing", false) or net.lobby.get("over", 0) == net.run) and net.snap.seats.has(net.me):
		var s: Dictionary = net.snap
		_use_terms(s.terms)
		net.seats = s.seats
		net.turn = s.turn - 1
		net.step = 0
		g = _new_game()
		g.restore(s.game.duplicate(true))
		_play()
	else:
		_arrive()

# --- rooms: opening, joining and waiting in the lobby -----------------------------------------------
static var computers := 0            # extra computer players in our room
static var saved_game := {}          # the online game we are about to continue
static var server_at := ""           # a server of our own, instead of this computer
static var typed_address := ""       # the host's address on the internet, if the router won't say
var _redraw := false
func _my_people() -> void:
	if my_people.is_empty():
		var who: Array = Cast.plain(randi() % Cast.ROWS.size())      # so friends don't all start as Sam
		my_people = [{"name": Cast.ROWS[who[0]][0], "who": who}]
	for p in my_people:
		p.who = Cast.tidy(p.get("who"))

func _online(message := "") -> void:
	step = "online"
	_seats()
	_my_people()
	_clear(panel)
	shade.visible = true
	_place(_label("Play online", 32, CREAM, true), Rect2(40, 8, 500, 44))
	_place(_label(message if message != "" else "Who's playing on this computer? Then host a room, or join one with a code.", 18, GOLD if message != "" else SOFT), Rect2(44, 54, 1100, 28))
	var back := _button("Back", _menu)
	on_back = _menu
	_place(back, Rect2(1440, 14, 120, 48))
	for i in mini(my_people.size() + 1, 4):
		var at := Rect2(40 + i * 383.0, 90, 371, 98)
		if i == my_people.size():
			var add := _button("Add another player here", func():
				var who: Array = Cast.plain(People.SEATS[my_people.size()])
				my_people.append({"name": Cast.ROWS[who[0]][0], "who": who})
				_online())
			add.set_meta("add", true)
			_place(add, at)
			break
		var v := _card(at, PANEL, COLORS[i])
		v.get_parent().get_theme_stylebox("panel").set_content_margin_all(9)
		var line := _hbox(9)
		v.add_child(line)
		line.add_child(_portrait(my_people[i], COLORS[i], Vector2(70, 78), _online))
		var side := _vbox(6)
		side.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(side)
		var le := LineEdit.new()
		le.text = my_people[i].name
		le.max_length = 12
		le.set_meta("my_name", i)
		le.add_theme_stylebox_override("normal", _box(DEEP, 7, 4))
		le.custom_minimum_size.y = 34
		le.text_changed.connect(func(t): my_people[i].name = t)
		side.add_child(le)
		if my_people.size() > 1:
			var off := _button("Not playing", func():
				my_people.remove_at(i)
				_online())
			side.add_child(off)
	var kept := _peek_online()
	var host_it := _tile(Rect2(40, 196, 371, 100), "Host a room", "Friends join with your code.", func(): _host({}), CORAL, {"px": 24})
	host_it.set_meta("online", "host")
	var x := 423.0
	if not kept.is_empty():
		var go_on := _tile(Rect2(x, 196, 371, 100), "Continue our game", "%s, with %s" % [kept.progress if _id() != "" else Games.of(kept.which).name, ", ".join(kept.people.map(func(p): return p.name)).left(60)], func(): _host(kept), CORAL, {"px": 24})
		go_on.set_meta("online", "continue")
		x += 383
	var box := _card(Rect2(x, 196, 1560 - x, 100), PANEL, CORAL)
	var row := _hbox(12)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(row)
	row.add_child(_label("Join a room", 24, CREAM, true))
	var field := LineEdit.new()
	field.placeholder_text = "Type or paste the code"
	field.text = last_code
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.size_flags_vertical = SIZE_SHRINK_CENTER
	field.custom_minimum_size.y = 50
	field.add_theme_font_size_override("font_size", roundi(24 * U))
	field.add_theme_stylebox_override("normal", _box(DEEP, 8, 8))
	field.set_meta("code", true)
	row.add_child(field)
	var join := _button("Join", func(): _join(field.text), true)
	join.custom_minimum_size = Vector2(120, 50)
	join.size_flags_vertical = SIZE_SHRINK_CENTER
	join.set_meta("online", "join")
	field.text_submitted.connect(func(_t): _join(field.text))
	row.add_child(join)
	host_it.grab_focus()

func _peek_online() -> Dictionary:
	return read_online(_id())

static func read_online(id: String) -> Dictionary:
	var path := slot_of(id, "-online")
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = f.get_var() if f else null
	if not d is Dictionary or not d.has("game") or not d.has("people") or not d.has("seats"):
		return {}
	if d.has("mode") and not d.has("terms"):      # from before there was more than one game
		d.merge({"which": "scenic", "progress": "%s, round %d" % [d.mode.capitalize(), d.game.round_no + 1], "terms": {"mode": d.mode, "story": d.game.story_id, "lands": d.game.lands, "theme": d.theme, "minigames": d.minigames}})
	return d if d.has("terms") and Games.has(d.get("which", "")) else {}

## Where a game keeps something: "user://journey.save" for the first game's Classic mode, and so on.
static func slot_of(id: String, what := "") -> String:
	if save_path == "" or not Games.has(id):
		return ""
	return save_path.get_basename().trim_suffix("journey") + (Games.of(id).file if Games.of(id).file != "journey" or "journey" in save_path else "") + what + ".save"

func _new_net() -> void:
	for p in my_people:
		p.name = p.name.strip_edges().left(12)
		if p.name == "":
			p.name = Cast.ROWS[p.who[0]][0]
	if device_key.length() < 16:
		device_key = Crypto.new().generate_random_bytes(16).hex_encode()
	_save_settings()
	net = Net.new()
	# "./play.sh -- second" is somebody else, to try a room with two windows on one computer
	net.use_key(device_key + ("second" if OS.get_cmdline_user_args().has("second") else ""))
	get_tree().root.add_child(net)
	_wire()

func _host(kept: Dictionary) -> void:
	_new_net()
	saved_game = kept
	computers = 0
	if room_secret == 0:
		room_secret = randi_range(1, (1 << 24) - 1)
		_save_settings()
	if not kept.is_empty():
		_use_terms(kept.terms)
		net.run = kept.get("run", 0)
		_use_theme(theme_id)
	if server_at != "":
		net.open_on(Net.unpack(server_at + "/X").where, kept.get("code", "") if kept.get("where", "") != "" else "")
	elif not net.open_here(room_secret, remember, room_port):
		net.leave()
		net = null
		_online("This computer wouldn't open a room. Is another game using it?")
		return
	if net.server:
		room_port = net.server.port
	if kept.get("which", _id()) != _id():
		_go(kept.which)
	else:
		_lobby()

func _join(text: String) -> void:
	var to := Net.unpack(text)
	if to.is_empty():
		_online("That doesn't look like a room code. It has 12 letters and numbers.")
		return
	last_code = text.strip_edges().to_upper() if not "/" in text else text.strip_edges()
	_new_net()
	net.join(to.where, to.code)
	_lobby()

func _sorry(why: String) -> void:
	net.leave()
	net = null
	var text: String = {"code": "No open room has that code. Ask the host to check it.", "full": "That room is full.", "version": "Your game and the host's are different versions. Both need the same copy.",
		"busy": "Too many tries. Wait a minute, then try again.", "taken": "Somebody else has a room with that name."}.get(why, "The room said no.")
	if g:
		get_tree().reload_current_scene()
	else:
		_online(text)

func _net_changed() -> void:
	if net == null or _leaving or _follow():
		return
	if net.host and net.state == "in" and not net.lobby.get("playing", false):
		_seat_everybody()
	if step == "lobby" and not _redraw:
		_redraw = true
		(func():
			_redraw = false
			if step == "lobby" and net:
				_lobby()).call_deferred()
	var bar := get_node_or_null("Line")
	if g and net.state == "lost" and bar == null:
		var pc := PanelContainer.new()
		pc.name = "Line"
		pc.add_theme_stylebox_override("panel", _box(CORAL, 10, 8))
		var l := _label("Connection lost. Trying to get back in...", 19, INK, true)
		pc.add_child(l)
		pc.position = Vector2(590, 152)
		add_child(pc)
	elif bar and net.state == "in":
		bar.queue_free()

## The host decides who sits where: devices in the order they came, then computers.
func _seat_everybody() -> void:
	var list := []
	if saved_game.is_empty():
		var order: Array = net.lobby.get("seats", []).map(func(q): return q.owner)
		for id in [net.me] + order + net.online:
			if id == "" or not net.online.has(id) or list.any(func(q): return q.owner == id):
				continue
			for p in (my_people if id == net.me else net.people.get(id, [])):
				if list.size() < _most() and p is Dictionary:
					var who := Cast.tidy(p.get("who"))
					var nm: String = str(p.get("name", "")).strip_edges().left(12)
					Lang.keep([nm])
					list.append({"owner": id, "name": nm if nm != "" else Cast.ROWS[who[0]][0], "who": who})
		computers = clampi(computers, 0, _most() - list.size())
		for k in computers:
			var who: Array = Cast.plain((list.size() * 23 + 9) % Cast.ROWS.size())
			list.append({"owner": "", "name": Cast.ROWS[who[0]][0], "who": who})
	else:
		for i in saved_game.people.size():
			list.append({"owner": saved_game.seats[i], "name": saved_game.people[i].name, "who": saved_game.people[i].who})
	var l := {"seats": list, "which": _id(), "terms": _terms(), "playing": false, "over": net.over, "saved": not saved_game.is_empty()}
	if str(l) != str(net.lobby):
		if list.size() > net.lobby.get("seats", []).size() and g == null:
			sfx.play("good")
		net.tell_lobby(l)

## The code to read out to friends, and a line about whether it works.
func _room_code() -> Array:
	if net.server == null:
		return [net.where.trim_prefix("ws://").trim_suffix(":%d" % Net.RoomServer.PORT) + "/" + net.code, "Friends anywhere can join with this code, as long as the server is running."]
	var home := Net.home_address()
	var near := Net.pack(home, net.server.port, room_secret) if home != "" else ""
	var far: String = typed_address if typed_address != "" else net.router.address
	if far != "":
		return [Net.pack(far, net.server.port, room_secret), ("Friends anywhere can join with this code." if net.router.state == "open" else "This code works once your router lets port %d through." % net.server.port) + (" On your own Wi-Fi, use %s." % near if near != "" else "")]
	var vpn := Net.vpn_address()
	if vpn != "" and net.router.state == "closed":
		return [Net.pack(vpn, net.server.port, room_secret), "This code works for friends on your private network." + (" On your own Wi-Fi, use %s." % near if near != "" else "")]
	if net.router.state == "trying":
		return [near, "Asking your router to let friends in. This takes a few seconds..."]
	return [near if near != "" else Net.pack("127.0.0.1", net.server.port, room_secret), "This code only works on your own Wi-Fi so far. To let friends in from far away, click \"Friends can't join?\""]

func _lobby() -> void:
	step = "lobby"
	if net.host and net.state == "in":
		_seat_everybody()
	_backdrop()
	_clear(panel)
	shade.visible = true
	var nav := _hbox(10)
	nav.alignment = BoxContainer.ALIGNMENT_END
	_place(nav, Rect2(760, 2, 800, 48))
	var leave := _button("Leave", _leave_room)
	on_back = func(): leave.grab_focus()      # Back alone shouldn't throw anybody out of a room
	leave.custom_minimum_size = Vector2(100, 48)
	if net.state == "in" and net.online.size() > 1:
		var hi := _button("Say", talk.open)
		hi.custom_minimum_size = Vector2(70, 48)
		hi.set_meta("online", "say")
		nav.add_child(hi)
	if net.state != "in":
		nav.add_child(leave)
		_place(_label("Calling the room...", 32, CREAM, true), Rect2(40, 8, 700, 44))
		_place(_label("Still trying. Check the code, and ask the host if their room is open and their computer lets friends in." if net.tries > 1 else "One moment.", 18, SOFT), Rect2(44, 54, 1000, 28))
		return
	var l: Dictionary = net.lobby
	var seats: Array = l.get("seats", [])
	if net.host:
		var c := _room_code()
		var line := _hbox(12)
		_place(line, Rect2(40, 4, 860, 50))
		line.add_child(_label("Room code", 20, SOFT))
		var shown := _label(c[0], 34 if c[0].length() < 20 else 22, GOLD, true)
		shown.set_meta("room_code", true)
		line.add_child(shown)
		var copy := _button("Copy", func(): pass)
		copy.pressed.connect(func():
			DisplayServer.clipboard_set(c[0])
			copy.text = "Copied")
		copy.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(copy)
		_place(_label(c[1], 16, SOFT), Rect2(44, 58, 1080, 26))
		if net.server:
			var help := _button("Friends can't join?", _door)
			help.custom_minimum_size.y = 48
			nav.add_child(help)
		nav.add_child(leave)
		var go := _button("Start" if saved_game.is_empty() else "Continue", _start_online, true)
		if _id() == "":
			go.text = "Choose a game"
		go.set_meta("online", "start")
		go.custom_minimum_size = Vector2(150, 48)
		go.disabled = not _enough(seats.size()) and _id() != ""
		nav.add_child(go)
		go.grab_focus()
	else:
		nav.add_child(leave)
		_place(_label("You're in the room" + (": " + _info().name if _id() != "" else ""), 32, CREAM, true), Rect2(40, 8, 700, 44))
		var mine_here := seats.any(func(q): return q.owner == net.me)
		_place(_label("A game is being played without you. You can join the next one." if l.get("playing", false) else (("The host starts when everybody is here." if l.get("which", "") != "" else "The host is choosing a game.") if mine_here else ("All %d places are taken." % _most() if seats.size() >= _most() else "Finding you a seat...")), 18, SOFT), Rect2(44, 54, 900, 28))
	# What we're playing
	if not seats.is_empty() and _id() != "" and l.get("which", "") == _id():
		var about := _about(l.terms)
		var tag := _hbox(12)
		tag.alignment = BoxContainer.ALIGNMENT_END
		_place(tag, Rect2(900, 54, 660, 34))
		tag.add_child(_label(about, 17, CREAM, true))
		if net.host and saved_game.is_empty():
			var change := _button("Change", func(): _setup(_steps()[0][0]))
			change.set_meta("online", "change")
			change.custom_minimum_size.y = 30
			change.add_theme_font_size_override("font_size", roundi(15 * U))
			for st in ["normal", "hover", "pressed"]:
				change.add_theme_stylebox_override(st, _box(RAISED, 7, 3))
			tag.add_child(change)
			if Games.list.size() > 1:
				var other := _button("Change game", _hub)
				other.set_meta("online", "game")
				other.custom_minimum_size.y = 30
				other.add_theme_font_size_override("font_size", roundi(15 * U))
				for st in ["normal", "hover", "pressed"]:
					other.add_theme_stylebox_override(st, _box(RAISED, 7, 3))
				tag.add_child(other)
	for i in _most():
		var at := Rect2(40 + i % 4 * 383.0, 94 + i / 4 * 102, 371, 96)
		if i >= seats.size():
			if net.host and saved_game.is_empty() and i == seats.size():
				var add := _button("Add a computer player", func():
					computers += 1
					_net_changed())
				add.set_meta("online", "computer")
				_place(add, at)
			elif i == seats.size() or i > seats.size():
				var hole := _card(at, Color(PANEL, 0.5))
				hole.add_child(_label("Empty", 17, SOFT))
			continue
		var q: Dictionary = seats[i]
		var v := _card(at, PANEL, COLORS[i])
		v.get_parent().get_theme_stylebox("panel").set_content_margin_all(8)
		var row := _hbox(10)
		v.add_child(row)
		var ours: int = seats.slice(0, i).filter(func(o): return o.owner == net.me).size()
		if q.owner == net.me and not l.get("saved", false) and ours < my_people.size():
			row.add_child(_portrait(my_people[ours], COLORS[i], Vector2(70, 76), func():
				net.tell_people(my_people)
				_net_changed()))
		else:
			var f := _mugshot(q.who, COLORS[i])
			f.custom_minimum_size = Vector2(70, 76)
			row.add_child(f)
		var side := _vbox(0)
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(side)
		side.add_child(_label(q.name, 21, COLORS[i], true))
		var here: bool = net.online.has(q.owner)
		side.add_child(_label("Computer" if q.owner == "" else ("You" if q.owner == net.me else ("Host" if q.owner == net.owner_id else ("Here" if here else "Not here yet"))), 16, SOFT if here or q.owner == "" else GOLD))
		if q.owner == "" and net.host and saved_game.is_empty():
			var off := _button("Remove", func():
				computers -= 1
				_net_changed())
			off.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(off)

func _start_online() -> void:
	_seat_everybody()
	var l: Dictionary = net.lobby.duplicate(true)
	l.playing = true
	net.tell_lobby(l)
	net.run += 1
	net.turn = -1
	net.step = 0
	net.inbox = {}
	net.seats = l.seats.map(func(q): return q.owner)
	if saved_game.is_empty():
		var cfg := []
		for i in l.seats.size():
			cfg.append({"name": l.seats[i].name, "bot": l.seats[i].owner == "", "color": COLORS[i], "who": l.seats[i].who})
		g = _new_game()
		g.setup(cfg, randi())
	else:
		g = _new_game()
		g.restore(saved_game.game)
		saved_game = {}
	_play()

## What to do when the router stays shut.
func _door() -> void:
	var o := _overlay(1000, 690)
	var v: VBoxContainer = o[1]
	v.add_child(_label("When friends can't join", 32, CREAM, true))
	var port: int = net.server.port
	v.add_child(_label("Your friends need nothing special. Only your computer has to let them in, and one of these is enough.", 18, SOFT, false, true))
	v.add_child(_label("1. Check this computer's firewall", 21, CREAM, true))
	v.add_child(_label("It must allow TCP port %d. On this kind of Linux: sudo ufw allow %d/tcp" % [port, port] if OS.get_name() == "Linux" else "It must allow Tabletop Town, or TCP port %d." % port, 17, SOFT, false, true))
	v.add_child(_label("2. Open the port on your router", 21, CREAM, true))
	v.add_child(_label(("Your router opened it by itself." if net.router.state == "open" else "Your router didn't do it by itself.") + " On its settings page, forward TCP port %d to %s. Then type your internet address here; a page like whatismyip.com shows it." % [port, Net.home_address()], 17, SOFT, false, true))
	var row := _hbox(10)
	v.add_child(row)
	var field := LineEdit.new()
	field.placeholder_text = "Your internet address, like 203.0.113.7"
	field.text = typed_address if typed_address != "" else net.router.address
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(field)
	var said := _label("", 16, GOLD)
	row.add_child(_button("Use it", func():
		var t := field.text.strip_edges()
		if t != "" and (not Net.is_ip(t) or Net.is_private(t)):
			said.text = "That isn't an internet address."
			return
		typed_address = t
		o[0].queue_free()
		_lobby()))
	row.add_child(_button("Ask the router again", func():
		typed_address = ""
		net.open_router()
		o[0].queue_free()
		_lobby()))
	v.add_child(said)
	v.add_child(_label("3. Or share a private network", 21, CREAM, true))
	v.add_child(_label("With Tailscale (free) on your computer and theirs, no router changes are needed. The room code changes by itself once it's running." + (" It's running now." if Net.vpn_address() != "" else ""), 17, SOFT, false, true))
	v.add_child(_label("4. Or use a server", 21, CREAM, true))
	v.add_child(_label("Run server.sh on a computer everybody can reach, then type its address.", 17, SOFT, false, true))
	var row2 := _hbox(10)
	v.add_child(row2)
	var place := LineEdit.new()
	place.placeholder_text = "play.example.com"
	place.text = server_at
	place.size_flags_horizontal = SIZE_EXPAND_FILL
	row2.add_child(place)
	row2.add_child(_button("Use this server", func():
		var t := place.text.strip_edges().trim_suffix("/")
		if t != "" and Net.unpack(t + "/X").is_empty():
			said.text = "That isn't an address."
			return
		server_at = t
		_save_settings()
		net.leave()
		net = null
		_host(saved_game)
		o[0].queue_free()))
	v.add_child(_spacer())
	var b := _button("Back to the room", o[0].queue_free, true)
	v.add_child(b)
	b.grab_focus()


# --- what a game fills in -------------------------------------------------------------------------------

var start_word := "Start"          # the last button before a game begins
var pause_head := "Paused"
var pause_go := "Keep playing"

## This game's id in games.gd. The Choose a game screen has none.
func _id() -> String:
	return ""

func _info() -> Dictionary:
	return Games.of(_id())

## Called once, when the screen is ready: put the board or the cards into holder.
func _build() -> void:
	pass

## The screen or the text size changed, so the panels cover more or less of the board: see panel.position.y and H.
func _resized() -> void:
	pass

## What is behind the menus, the setup screens and the lobby.
func _backdrop() -> void:
	pass

## Nobody is choosing anything now, or only player p is.
func _idle(_p = null) -> void:
	pass

## Something on the table is moving, so every frame counts.
func _moving() -> bool:
	return false

## The landscape a style should fit: life, fantasy or space.
func _world() -> String:
	return "life"

## A new, empty set of rules. It needs: players (dictionaries with at least id, name, bot, color and who),
## rng, setup(players, seed), save() -> Dictionary, restore(Dictionary) and is_over().
func _new_game():
	return null

## Play g from where it stands until it is over, call _keep() at every turn and _forget() at the end.
func _play() -> void:
	pass

func _help() -> void:
	pass

## Everything the host chooses for a game. It travels to everybody in an online room.
func _terms() -> Dictionary:
	return {"theme": theme_id}

func _use_terms(d: Dictionary) -> void:
	theme_id = d.theme

## Those choices in a few words, for the lobby.
func _about(terms: Dictionary) -> String:
	return Themes.all()[terms.theme].name

## How far the game has come, for the Continue button.
func _progress() -> String:
	return ""

## Setup screens: [id, question, a line about it]. "style" and "players" are made here, the rest in _fill_step.
func _steps() -> Array:
	return [STYLE_STEP] if net else [STYLE_STEP, _players_step()]

func _fill_step(_which: String, _group: ButtonGroup) -> void:
	pass

func _load_own(_c: ConfigFile) -> void:
	pass

func _store_own(_c: ConfigFile) -> void:
	pass

## Rows for the Playing page of the options, like the ones in options.gd.
func _own_options() -> Array:
	return []

func _can_save() -> bool:
	return true

## Games with several modes can keep a saved game for each.
func _save_key() -> String:
	return ""

func _slot(which: String) -> String:
	return slot_of(_id(), which)

## Kept beside the game itself, for continuing it.
func _tag() -> Dictionary:
	return {"terms": _terms(), "progress": _progress()}

func _peek(which: String) -> Dictionary:
	var path := _slot(which)
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = f.get_var() if f else null
	return d if d is Dictionary and d.has("terms") else {}

func _resume(which: String) -> void:
	var d := _peek(which)
	_use_terms(d.terms)
	g = _new_game()
	g.restore(d)
	_play()

const STYLE_STEP := ["style", "Choose a style", "A style changes how everything looks. The rules stay the same."]

func _players_step() -> Array:
	return ["players", "Who's coming?", "%d to %d people or computers share this screen. Pick a face to choose a character." % [_info().least, _most()]]

func _most() -> int:
	return _info().get("most", 8)

func _enough(n: int) -> bool:
	return n >= _info().get("least", 2) and n <= _most()

# --- shared screens ---------------------------------------------------------------------------------------

## A game's first screen. Games with more to offer draw their own.
func _menu() -> void:
	step = ""
	_backdrop()
	_clear(panel)
	shade.visible = true
	_seats()
	_title(_info().name, Games.APP)
	on_back = _hub
	var x := 40.0
	var saved := _peek(_save_key())
	if not saved.is_empty():
		_tile(Rect2(x, 30, 370, 250), "Continue", "%s\n%s" % [", ".join(saved.players.map(func(p): return p.name)), saved.progress], _resume.bind(_save_key())).set_meta("menu", "continue")
		x += 386
	_tile(Rect2(x, 30, 430, 250), "New game", _info().about, func(): _setup(_steps()[0][0])).set_meta("menu", "new")
	_tile(Rect2(x + 446, 30, 300, 250), "Play online", "Everyone at home on their own computer. Host a room or join with a code.", _online).set_meta("menu", "online")
	_side(x + 762)
	for b in panel.get_children():
		if b.has_meta("menu"):
			b.grab_focus()
			break

## A big heading above the panels, with a small line over it.
func _title(text: String, over: String) -> void:
	for t in [[text, 72, 14, Vector2(44, 10 - 102 * U)], [over, 24, 10, Vector2(48, 10 - 126 * U)]]:
		var l := _label(t[0], t[1], CREAM, true)
		l.add_theme_color_override("font_color", Color("fff6e6"))
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", t[2])
		if t[1] > 30:
			l.add_theme_color_override("font_shadow_color", INK)
			l.add_theme_constant_override("shadow_offset_x", 4)
			l.add_theme_constant_override("shadow_offset_y", 5)
		l.position = t[3]
		panel.add_child(l)

## The small buttons at the right of a game's menu.
func _side(x: float) -> void:
	var side := _vbox(10)
	for q in [["How to play", _help], ["Options", _options], ["All games", _hub]]:
		var b := _button(q[0], q[1])
		b.size_flags_vertical = SIZE_EXPAND_FILL
		side.add_child(b)
	_place(side, Rect2(x, 30, minf(1560 - x, 300), 250))

## Keeps a finished game for the scrapbook. results: every player, best first, as history.gd describes them.
func _record(mode_name: String, story_name: String, results: Array) -> void:
	if not "journey" in save_path and History.path == "user://history.save":       # a test
		return
	History.add({"key": "%s %d" % [g.rng.seed, results.size()], "game": _id(), "when": int(Time.get_unix_time_from_system()), "mode": mode_name, "story": story_name, "players": results})

func _scrapbook() -> void:
	var s := Scrapbook.new()
	s.ui = self
	add_child(s)

## A button that stays down while its page is open.
func _tab(text: String, group: ButtonGroup, down: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = down
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 56
	b.add_theme_stylebox_override("pressed", _box(GOLD if text != "" else RAISED, 9, 8, 0 if text != "" else 3, GOLD))
	if text != "":
		b.add_theme_color_override("font_pressed_color", PANEL)
		b.add_theme_color_override("font_hover_pressed_color", PANEL)
	b.pressed.connect(func():
		sfx.play("click")
		cb.call())
	return b

## An empty screen in the current style, for the results. They go on `page`.
func _fresh_page() -> void:
	_over = true
	on_back = Callable()
	pad.strip = null
	_clear(self)
	_new_sfx()
	pad = Pad.new()
	pad.ui = self
	add_child(pad)
	if net:
		talk = Talk.new()
		talk.ui = self
		add_child(talk)
	tips = Tips.new()
	tips.ui = self
	add_child(tips)
	bg = ColorRect.new()
	bg.color = Themes.cur.bg
	add_child(bg)
	_stretch(bg)
	page = Control.new()
	page.size = Vector2(1600, 900)
	page.position.y = (H - 900) / 2
	page.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(page)
	_add_film()

# --- between games --------------------------------------------------------------------------------------------

## Opens another game, or the Choose a game screen for "". An online room stays open meanwhile.
func _go(which: String) -> void:
	_leaving = true
	if which == _id():
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file.call_deferred(Games.scene(which))

func _hub() -> void:
	saved_game = {}
	_go("")

## In a room, everybody goes where the host goes. True if we are on our way.
func _follow() -> bool:
	if net.host or _over:
		return false
	var to: String = net.lobby.get("which", "")
	if to == "" or to == _id() or not Games.has(to):
		return false
	_go(to)
	return true

## What to show on arriving in a room that isn't playing.
func _arrive() -> void:
	_lobby()
