extends Control
const Access := preload("res://scripts/access.gd")
## Choose who you are: 64 people on the left, changes to skin, hair color and hairstyle on the right.
## The opener fills in ui, who, tint and title, adds this on top, and waits for done.
signal done(who)
const Cast := preload("res://scripts/cast.gd")
const Themes := preload("res://scripts/themes.gd")
const SceneArt := preload("res://scripts/scene_art.gd")
const Kit := preload("res://scripts/kit.gd")
const Figure := preload("res://scripts/figure.gd")

static var _sheets := {}         # style and page -> pictures of 32 people, made once

var ui                           # main.gd, for its labels and buttons
var who := [0, 0, 0, 0]
var tint := Color.WHITE
var title := ""
var _page := 0
var _grid: GridContainer
var _side: VBoxContainer
var _face
var _was: Array

func _ready() -> void:
	_was = who.duplicate()
	ui._stretch(self)
	set_meta("modal", true)
	set_meta("back", func(): _close(_was))
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.82)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", ui._box(ui.PANEL, 16, 22))
	add_child(box)
	ui._center(box, 1520, 840)
	var cols: HBoxContainer = ui._hbox(26)
	box.add_child(cols)
	var left: VBoxContainer = ui._vbox(12)
	cols.add_child(left)
	var head: HBoxContainer = ui._hbox(10)
	left.add_child(head)
	head.add_child(ui._label(title, 30, ui.CREAM, true))
	head.add_child(ui._spacer())
	var group := ButtonGroup.new()
	_page = 0 if who[0] < Cast.MEN else 1
	for i in 2:
		var b := Button.new()
		b.text = ["Men", "Women"][i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == _page
		b.custom_minimum_size = Vector2(130, 44)
		b.add_theme_stylebox_override("pressed", ui._box(tint, 9, 6))
		b.add_theme_color_override("font_pressed_color", Color("20223c"))
		b.set_meta("page", i)
		b.pressed.connect(func():
			ui.sfx.play("click")
			_page = i
			_people())
		head.add_child(b)
	_grid = GridContainer.new()
	_grid.columns = 8
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.custom_minimum_size = Vector2(976, 720)
	left.add_child(_grid)
	_side = ui._vbox(9)
	_side.size_flags_horizontal = SIZE_EXPAND_FILL
	cols.add_child(_side)
	_people()
	_changes()

## The shoulder buttons of a controller go from the men to the women and back.
func turn(_by: int) -> void:
	ui.sfx.play("click")
	_page = 1 - _page
	for b in find_children("*", "Button", true, false):
		if b.has_meta("page"):
			b.set_pressed_no_signal(b.get_meta("page") == _page)
	_people()

## Draws 32 people once and cuts the picture into tiles.
func _sheet(page: int) -> Texture2D:
	var key := "%s%d" % [Themes.cur.id, page]
	if _sheets.has(key):
		return _sheets[key]
	var kit := Kit.new(Themes.cur)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(8 * 128, 4 * 148)
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4 * 4.1
	vp.add_child(cam)
	cam.position = Vector3(0, 0, 20)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff4e6")
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var wide := 4.1 * 128 / 148.0
	for i in 32:
		var spot := Node3D.new()
		spot.position = Vector3((i % 8 - 3.5) * wide, (1.5 - i / 8) * 4.1 - 1.98, 0)
		vp.add_child(spot)
		var f := Figure.new()
		spot.add_child(f)
		f.build(kit, Cast.look(Cast.plain(page * 32 + i)), Color("8fb0e8") if i % 2 else Color("f0b48c"), "calm")
		f.scale = Vector3.ONE * 0.96
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for k in 4:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		vp.queue_free()
		return null
	await RenderingServer.frame_post_draw
	var tex := ImageTexture.create_from_image(vp.get_texture().get_image())
	_sheets[key] = tex
	vp.queue_free()
	return tex

func _people() -> void:
	ui._clear(_grid)
	var page := _page
	var tiles := []
	for i in 32:
		var id := page * 32 + i
		var b := Button.new()
		b.custom_minimum_size = Vector2(115, 174)
		b.set_meta("person", id)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, ui._box(ui.DEEP if st == "normal" else ui.RAISED, 10, 4, 4 if id == who[0] else 0, tint))
		var pic := TextureRect.new()
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		pic.position = Vector2(4, 4)
		pic.size = Vector2(107, 136)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		b.add_child(pic)
		tiles.append(pic)
		var l: Label = ui._label(Cast.ROWS[id][0], 16 if ui.U < 1.3 else 15, ui.CREAM, id == who[0])
		l.clip_text = true
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, 143)
		l.size = Vector2(115, 26)
		b.add_child(l)
		b.pressed.connect(func():
			ui.sfx.play("click")
			who = Cast.plain(id)
			_people()
			_changes())
		_grid.add_child(b)
	var tex: Texture2D = await _sheet(page)
	if tex == null or page != _page:
		return
	for i in 32:
		if is_instance_valid(tiles[i]):
			var cut := AtlasTexture.new()
			cut.atlas = tex
			cut.region = Rect2(i % 8 * 128, i / 8 * 148, 128, 148)
			tiles[i].texture = cut

func _swatches(head: String, colors: Array, names: Array, at: int, key: String) -> void:
	var l: Label = ui._label(head + ": " + names[who[at]], 17, ui.CREAM, true)
	_side.add_child(l)
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_side.add_child(g)
	for i in colors.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(50, 36)
		b.tooltip_text = names[i]
		b.set_meta("say", names[i])
		b.set_meta(key, i)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, ui._box(colors[i] if st == "normal" else colors[i].lightened(0.12), 8, 2, 4 if who[at] == i else 0, tint if tint.get_luminance() - colors[i].get_luminance() > 0.15 else ui.CREAM))
		b.pressed.connect(func(): _change(at, i))
		g.add_child(b)

func _change(at: int, v: int) -> void:
	ui.sfx.play("click")
	who[at] = v
	_changes()

func _changes() -> void:
	ui._clear(_side)
	_face = SceneArt.new()
	_face.type = "fun"
	_face.player = {"id": 0, "who": who, "color": tint}
	_face.mood = "calm"
	_face.portrait = true
	_face.custom_minimum_size = Vector2(0, 330 - 250 * (ui.U - 1.0))
	_side.add_child(_face)
	_swatches("Skin", Cast.SKINS, Cast.SKIN_NAMES, 1, "skin")
	_swatches("Hair color", Cast.HAIRS, Cast.HAIR_NAMES, 2, "hair")
	var row: HBoxContainer = ui._hbox(8)
	_side.add_child(row)
	var n := Cast.STYLES.size()
	var prev: Button = ui._button("<", func(): _change(3, (who[3] + n - 1) % n))
	prev.custom_minimum_size = Vector2(52, 46)
	prev.set_meta("style", -1)
	row.add_child(prev)
	var name_of: Label = ui._label("Hair: " + Cast.STYLES[who[3]], 17, ui.CREAM, true)
	name_of.size_flags_horizontal = SIZE_EXPAND_FILL
	name_of.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(name_of)
	var next: Button = ui._button(">", func(): _change(3, (who[3] + 1) % n))
	next.custom_minimum_size = Vector2(52, 46)
	next.set_meta("style", 1)
	row.add_child(next)
	_side.add_child(ui._spacer())
	var bar: HBoxContainer = ui._hbox(10)
	_side.add_child(bar)
	var back: Button = ui._button("Cancel", func(): _close(_was))
	back.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(back)
	var ok: Button = ui._button("That's me", func(): _close(who), true)
	ok.size_flags_horizontal = SIZE_EXPAND_FILL
	ok.size_flags_stretch_ratio = 2.0
	bar.add_child(ok)

func _close(w: Array) -> void:
	if is_queued_for_deletion():
		return
	done.emit(w)
	queue_free()
