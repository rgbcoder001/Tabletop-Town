extends Control
## The picture on a revealed card: a small live 3D stage for each kind of space.
## With portrait set it is a close-up of one character.
const Themes := preload("res://scripts/themes.gd")
const People := preload("res://scripts/people.gd")
const Kit := preload("res://scripts/kit.gd")
const Figure := preload("res://scripts/figure.gd")
static var tints := {}            # backdrop colors for other kinds of scene, from the game being played
const Worlds := preload("res://scripts/worlds.gd")
const Stage := preload("res://scripts/stage.gd")
const MORE := {"party": Color("ff8a5c"), "vote": Color("4a8fe0")}      # scenes without a space of their own
var type := "fun"
var player := {}
var mood := "wow"
var foe := ""              # which monster to show on a fight card
var portrait := false      # just the face, for panels

var vp: SubViewport
var kit: Kit
var stage: Node3D
var cam: Camera3D
var hero: Figure
var friend: Figure
var _t := 0.0
var _falling: Array = []   # [node, speed, spin, x, z, phase]
var _moving: Array = []    # callables run every frame with the time
var _cloud: Node3D

func set_mood(m: String) -> void:
	mood = m
	hero.set_mood(m)
	if friend:
		friend.set_mood("happy" if m == "happy" else "wow")
	_cloud.visible = m == "sad"
	if m == "happy" and _falling.is_empty():
		for i in 34:
			_drop(kit.box(stage, Vector3(0.2, 0.03, 0.13), Vector3.ZERO, Themes.cur.wheel[i % 4], 0.01), 1.6)

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	kit = Kit.new(Themes.cur)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if Themes.cur.low > 0.0 else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	texture_filter = TEXTURE_FILTER_NEAREST if Themes.cur.low > 0.0 else TEXTURE_FILTER_LINEAR
	_light()
	hero = _person(People.of(player), player.color, mood, player.get("career", {}).get("gear", ""))
	if portrait:
		hero.position = Vector3.ZERO
	else:
		_ground()
		_build()
	_weather()
	resized.connect(_fit)
	_fit()
	_process(0.0)

func _fit() -> void:
	var k := (0.5 if Themes.cur.art == "sprite" else 0.36) if Themes.cur.low > 0.0 else 1.6
	vp.size = Vector2i((size * k).max(Vector2(16, 16)))

func _draw() -> void:
	draw_texture_rect(vp.get_texture(), Rect2(Vector2.ZERO, size), false)

func _process(d: float) -> void:
	_t += d
	var push := 1.0 - exp(-_t * 2.2)        # the camera glides in when the card opens
	var sway := sin(_t * 0.55) * (0.10 if portrait else 0.13)
	var aspect := maxf(size.x, 1.0) / maxf(size.y, 1.0)
	var target := Vector3(0, 2.15, 0) if portrait else Vector3(0, 2.12, 0)
	var dist := (7.9 if portrait else 13.2 - push * 2.1) * maxf(1.0, (0.86 if portrait else 1.3) / aspect)   # narrow cards step back so nothing is cut off
	if portrait and Themes.cur.art == "pixel":
		target.y = 2.05
	var dir := Vector3(sin(sway), 0.07 if portrait else 0.2, cos(sway)).normalized()
	cam.position = target + dir * dist
	cam.basis = Basis.looking_at(-dir)
	for q in _falling:
		var k := fposmod(_t * q[1] / 7.0 + q[5], 1.0)
		q[0].position = Vector3(q[3] + sin(_t * 2.0 + q[5] * 20.0) * 0.15, 6.2 - k * 7.0, q[4])
		q[0].rotation = Vector3(_t * q[2], _t * q[2] * 0.7, q[5] * 6.0)
	for f in _moving:
		f.call(_t)
	queue_redraw()

# --- set building --------------------------------------------------------------------------

func _person(look: Dictionary, cloth: Color, m: String, hat := "") -> Figure:
	var f := Figure.new()
	var spot := Node3D.new()
	stage.add_child(spot)
	spot.add_child(f)
	f.build(kit, look, cloth, m, hat)
	f.phase = randf() * TAU
	return f

## Moves a character, whose own position is busy with hopping.
func _stand(f: Figure, p: Vector3, turn: float, s := 1.0) -> void:
	var spot: Node3D = f.get_parent()
	spot.position = p
	spot.rotation.y = turn
	spot.scale = Vector3.ONE * s

func _drop(n: Node3D, speed: float) -> void:
	_falling.append([n, speed * randf_range(0.8, 1.3), randf_range(1.5, 4.0), randf_range(-4.0, 4.0), randf_range(-2.5, 2.2), randf()])

func _light() -> void:
	cam = Stage.dress(stage, kit, _base(), type in ["later", "retire"])

func _base() -> Color:
	return MORE[type] if MORE.has(type) else tints.get(type, Color("7f9bff"))

func _ground() -> void:
	var th := Themes.cur
	var outdoors: bool = type in ["fun", "people", "home", "family", "grad", "wedding", "cross", "partner", "job", "gate", "party", "vote", "school", "promote"] or kit.th.world != "life" and type in ["work", "money", "payday", "health", "wow"]
	var col: Color = th.turf[0] if outdoors else (Color("f3dfa6") if type == "retire" else (Color("5b4358") if type == "wow" else _base().darkened(0.18)))
	var disc := CylinderMesh.new()       # a round stage with a pale lip, like a toy stand
	disc.top_radius = 7.5
	disc.bottom_radius = 7.5
	disc.height = 1.0
	disc.radial_segments = 64
	kit.put(stage, disc, Vector3(0, -0.5, -2.2), kit.mat(col, 0.0, false))
	kit.cyl(stage, 7.8, 7.8, 0.9, Vector3(0, -1.05, -2.2), th.tile, 64)
	if outdoors:
		var trees := kit.tree_meshes()
		for q in [[-4.6, -5.0, 1.5], [-3.3, -6.4, 1.2], [4.9, -5.6, 1.4], [3.6, -7.0, 1.7], [-5.8, -3.2, 1.0], [0.6, -7.6, 1.3]]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = trees[0 if q[2] < 1.45 else 1]
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * q[2]), Vector3(q[0], 0, q[1])))
			mm.set_instance_color(0, Color("ffb9d2") if th.art == "modern" and q[2] > 1.3 else col.lerp(th.leaf, 0.55).darkened(0.1))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			stage.add_child(n)

func _prop(at: Vector3, turn := 0.0, s := 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = turn
	n.scale = Vector3.ONE * s
	stage.add_child(n)
	return n

func _coin(parent: Node3D, r := 0.24) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var a := kit.cyl(n, r, r, 0.08, Vector3.ZERO, Color("ffcf3f"), 20)
	a.rotation.x = PI / 2
	a.position = Vector3.ZERO
	var b := kit.cyl(n, r * 0.66, r * 0.66, 0.11, Vector3.ZERO, Color("e8a92c"), 20)
	b.rotation.x = PI / 2
	b.position = Vector3.ZERO
	return n

func _heart(parent: Node3D, r: float, col: Color) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	for x in [-1.0, 1.0]:
		kit.ball(n, r * 0.62, Vector3(x * r * 0.43, r * 0.3, 0), col, 1.0, 0.25)
	var tip := kit.box(n, Vector3(r * 1.22, r * 1.22, r * 1.0), Vector3.ZERO, col, r * 0.3, 0.25)
	tip.position = Vector3(0, -r * 0.14, 0)
	tip.rotation.z = PI / 4
	return n

func _sign(parent: Node3D, text: String, at: Vector3, w: float, fill: Color, ink: Color) -> void:
	kit.cyl(parent, 0.07, 0.07, at.y + 0.1, Vector3(at.x, 0, at.z - 0.08), Color("8a5f3c"), 8)
	kit.box(parent, Vector3(w, 0.7, 0.14), at, fill, 0.07)
	kit.sign_text(parent, text, at + Vector3(0, 0.35, 0.09), 0.5, ink)

func _build() -> void:
	var th := Themes.cur
	var ink := Color("2c3154")
	_stand(hero, Vector3(-1.1, 0, 0.6), 0.2)
	if th.world != "life" and _adventure(th.world == "space"):
		return
	match type:
		"school":
			var board := _prop(Vector3(1.7, 0, -1.5), -0.25)
			for x in [-1.5, 1.5]:
				kit.cyl(board, 0.09, 0.09, 1.5, Vector3(x, 0, 0), Color("a86e40"), 8)
			kit.box(board, Vector3(3.9, 2.5, 0.16), Vector3(0, 1.3, 0), Color("a86e40"), 0.06)
			kit.box(board, Vector3(3.5, 2.1, 0.08), Vector3(0, 1.5, 0.08), Color("2f6b56"), 0.03)
			kit.sign_text(board, "2 + 2 = ?", Vector3(0, 2.8, 0.16), 0.72, Color("fffaf0"))
			for i in 3:
				kit.box(board, Vector3(0.3, 0.1, 0.1), Vector3(-0.6 + i * 0.5, 1.28, 0.16), [Color.WHITE, Color("ffb3d0"), Color("ffe27a")][i], 0.03)
			var desk := _prop(Vector3(1.5, 0, 0.9), -0.3)
			kit.box(desk, Vector3(1.9, 0.12, 1.0), Vector3(0, 0.95, 0), Color("e0a468"), 0.05)
			for x in [-0.8, 0.8]:
				kit.box(desk, Vector3(0.1, 0.95, 0.8), Vector3(x, 0, 0), Color("8fa3d6"), 0.03)
			for i in 4:
				kit.box(desk, Vector3(0.75, 0.13, 0.55), Vector3(-0.35, 1.07 + i * 0.13, 0), [Color("e4574c"), Color("4f7cff"), Color("ffc145"), Color("4ec9b0")][i], 0.03).rotation.y = sin(i * 2.1) * 0.25
			kit.ball(desk, 0.2, Vector3(0.5, 1.25, 0.1), Color("e4574c"))
			kit.cyl(desk, 0.02, 0.02, 0.14, Vector3(0.5, 1.42, 0.1), Color("6b452c"), 6)
			for i in 2:
				var dart := _prop(Vector3.ZERO)
				for s in [-1.0, 1.0]:
					kit.box(dart, Vector3(0.9, 0.03, 0.36), Vector3(0, 0, s * 0.16), Color.WHITE, 0.01).rotation.x = s * 0.35
				_moving.append(func(t):
					var k := fposmod(t * 0.28 + i * 0.5, 1.0)
					dart.position = Vector3(-4.6 + k * 9.2, 3.7 + sin(k * PI * 2.0 + i) * 0.7, -0.6 - i)
					dart.rotation.z = cos(k * PI * 2.0 + i) * 0.4)
		"promote":
			_honors()
		"home":
			kit.house(_prop(Vector3(1.75, 0, -1.6), -0.25), 2.0, Color("fff0d0"), Color("e4574c"))
			_sign(_prop(Vector3(1.9, 0, 1.0), -0.15), "SALE", Vector3(0, 0.95, 0), 1.35, Color("fffaf0"), Color("d8382f"))
		"retire":
			var sea := kit.cyl(stage, 9, 9, 0.1, Vector3(0, 0.0, -8.2), th.water, 48)
			sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			kit.ball(stage, 1.5, Vector3(-1.3, 2.6, -10.2), Color("ffcf70"), 1.0, 1.3)
			var villa := kit.stop_building(_prop(Vector3(2.3, 0, -2.4), -0.3, 0.72), "retire")
			villa.position = Vector3.ZERO
			kit.palm(stage, Vector3(-3.4, 0, -2.0), 1.35)
			var boat := _prop(Vector3(-3.0, 0.1, -6.0))
			kit.box(boat, Vector3(1.4, 0.35, 0.6), Vector3.ZERO, Color("e4574c"), 0.16)
			kit.roof(boat, Vector3(0.9, 1.4, 0.05), Vector3(0, 0.45, 0), Color.WHITE)
			_moving.append(func(t): boat.rotation.z = sin(t * 1.3) * 0.08; boat.position.x = -3.0 + sin(t * 0.2) * 0.8)
		"job":
			var b := _prop(Vector3(1.9, 0, -2.0), -0.3)
			kit.box(b, Vector3(3.0, 4.6, 2.2), Vector3.ZERO, Color("7f93dd"), 0.12)
			for y in 4:
				for x in 3:
					kit.box(b, Vector3(0.6, 0.55, 0.08), Vector3(-0.9 + x * 0.9, 1.35 + y * 0.8, 1.1), Color("fff0a8"), 0.04, 0.5)
			kit.box(b, Vector3(0.9, 1.1, 0.1), Vector3(0, 0, 1.1), ink, 0.05)
			_sign(_prop(Vector3(2.2, 0, 0.9), -0.15), "HIRING", Vector3(0, 1.0, 0), 1.9, Color("fffaf0"), Color("3058c8"))
			var bag := _prop(Vector3(0.35, 0, 1.3), 0.3)
			kit.box(bag, Vector3(0.95, 0.65, 0.3), Vector3.ZERO, Color("9a5b3c"), 0.09)
			kit.box(bag, Vector3(0.36, 0.14, 0.1), Vector3(0, 0.63, 0), ink, 0.04)
		"work":
			var desk := _prop(Vector3(1.5, 0, 0.1), -0.35)
			kit.box(desk, Vector3(3.0, 0.16, 1.4), Vector3(0, 1.25, 0), Color("c98a55"), 0.06)
			for x in [-1.3, 1.3]:
				kit.box(desk, Vector3(0.16, 1.25, 1.1), Vector3(x, 0, 0), Color("a86e40"), 0.05)
			kit.box(desk, Vector3(1.3, 0.9, 0.12), Vector3(0.1, 1.68, -0.2), ink, 0.08)
			kit.box(desk, Vector3(0.3, 0.3, 0.2), Vector3(0.1, 1.4, -0.25), ink, 0.05)
			var screen := kit.box(desk, Vector3(1.14, 0.74, 0.05), Vector3(0.1, 1.76, -0.12), Color("7fe8d0"), 0.03, 0.7)
			_moving.append(func(t): screen.scale.y = 1.0 if fmod(t, 3.0) > 0.12 else 0.9)
			for i in 9:
				var sheet := kit.box(desk, Vector3(0.62, 0.07, 0.8), Vector3(-1.0, 1.41 + i * 0.075, 0.1), Color("fffaf0").darkened(0.07 * (i % 2)), 0.01)
				sheet.rotation.y = sin(i * 2.3) * 0.16
			kit.cyl(desk, 0.15, 0.17, 0.32, Vector3(1.05, 1.41, 0.3), Color("e4574c"), 16)
			for i in 3:
				var steam := kit.ball(desk, 0.09, Vector3.ZERO, Color.WHITE)
				_moving.append(func(t):
					var k := fposmod(t * 0.5 + i / 3.0, 1.0)
					steam.position = Vector3(1.05 + sin(k * 6.0) * 0.07, 1.8 + k * 0.7, 0.3)
					steam.scale = Vector3.ONE * sin(k * PI))
			var clock := _prop(Vector3(1.9, 3.9, -3.0), -0.2)
			_clock(clock, 0.95, 5.0)
		"fun":
			for q in [[-3.3, -5.0, 2.6, 4.6], [3.4, -5.6, 3.0, 5.4]]:
				kit.cyl(stage, q[2], 0.0, q[3], Vector3(q[0], -0.1, q[1]), th.rock, 9)
				kit.cyl(stage, q[2] * 0.36, 0.0, q[3] * 0.36 + 0.06, Vector3(q[0], q[3] * 0.64 - 0.1, q[1]), th.snow, 9)
			var tent := kit.roof(stage, Vector3(2.4, 1.8, 2.2), Vector3(2.1, 0, -1.6), Color("ff8a4c"), -0.4)
			kit.roof(stage, Vector3(0.9, 1.1, 0.1), Vector3(2.1, 0, -1.6) + Vector3(-0.43, 0, 1.03), ink, -0.4)
			tent.name = "Tent"
			for i in 3:
				var log_ := kit.cyl(stage, 0.11, 0.11, 0.9, Vector3.ZERO, Color("8a5f3c"), 8)
				log_.position = Vector3(0.95, 0.12, 1.2)
				log_.rotation = Vector3(PI / 2, i * PI / 3, 0)
			for i in 4:
				var flame := kit.cyl(stage, 0.2, 0.0, 0.65, Vector3.ZERO, [Color("ff6b2e"), Color("ffc13d")][i % 2], 7, 1.6)
				_moving.append(func(t):
					flame.position = Vector3(0.95 + (i - 1.5) * 0.12, 0.42, 1.2 + (i % 2) * 0.1)
					flame.scale = Vector3(1, 0.8 + 0.35 * sin(t * 11.0 + i * 2.0), 1))
			var post := _prop(Vector3(-2.9, 0, -0.2), 0.2)
			_stand(hero, Vector3(-0.65, 0, 0.6), 0.15)
			_sign(post, "???", Vector3(0, 1.9, 0), 1.3, Color("ffc145"), ink)
		"health":
			var beat := _prop(Vector3(1.75, 2.5, -0.9))
			_heart(beat, 1.25, Color("ff5f74"))
			_moving.append(func(t): beat.scale = Vector3.ONE * (1.0 + 0.09 * pow(maxf(sin(t * 5.0), 0.0), 3.0)); beat.rotation.y = sin(t * 0.8) * 0.35)
			for q in [[-3.1, 3.5, -2.0, 0.6], [3.5, 4.2, -2.6, 0.5], [-0.1, 4.5, -2.8, 0.42]]:
				var plus := _prop(Vector3(q[0], q[1], q[2]), 0.0, q[3])
				for s in [Vector3(1.5, 0.5, 0.5), Vector3(0.5, 1.5, 0.5)]:
					kit.box(plus, s, Vector3(0, -s.y / 2, 0), Color.WHITE, 0.1)
				_moving.append(func(t): plus.rotation.y = t * 0.8 + q[0]; plus.position.y = q[1] + sin(t * 1.4 + q[0]) * 0.15)
			var bell := _prop(Vector3(1.3, 0.28, 1.4), 0.5)
			var bar := kit.cyl(bell, 0.07, 0.07, 1.3, Vector3.ZERO, Color("c9d2e8"), 10)
			bar.rotation.z = PI / 2
			bar.position = Vector3.ZERO
			for x in [-0.6, -0.42, 0.42, 0.6]:
				var w := kit.cyl(bell, 0.3, 0.3, 0.15, Vector3.ZERO, ink, 20)
				w.rotation.z = PI / 2
				w.position = Vector3(x, 0, 0)
		"payday", "money":
			var safe := _prop(Vector3(2.1, 0, -1.3), -0.35)
			kit.box(safe, Vector3(2.1, 2.3, 1.6), Vector3(0, 0.12, 0), Color("6f83b8"), 0.14)
			kit.box(safe, Vector3(1.7, 1.9, 0.12), Vector3(0, 0.32, 0.8), Color("8fa3d6"), 0.06)
			var dial := _prop(Vector3.ZERO)
			dial.reparent(safe, false)
			dial.position = Vector3(0, 1.27, 0.95)
			for i in 3:
				var spoke := kit.box(dial, Vector3(0.95, 0.12, 0.1), Vector3(0, -0.06, 0), th.tile, 0.04)
				spoke.rotation.z = i * PI / 3
				spoke.position = Vector3.ZERO
			kit.ball(dial, 0.19, Vector3.ZERO, Color("ffcf3f"))
			_moving.append(func(t): dial.rotation.z = sin(t * 0.9) * 2.2)
			for c in 3:
				for i in [5, 3, 4][c]:
					var bill := kit.box(stage, Vector3(0.95, 0.13, 0.5), Vector3(0.25 + c * 0.35, i * 0.135, 1.15 + c * 0.5 - (c % 2) * 0.7), Color("7cc98d").darkened(0.06 * (i % 2)), 0.03)
					bill.rotation.y = sin(i * 1.7 + c) * 0.14
			var pig := _prop(Vector3(-3.0, 0.15, 0.2), 0.7)
			kit.ball(pig, 0.68, Vector3(0, 0.75, 0), Color("ff9fb8"), 0.85).scale.z = 1.2
			var snout := kit.cyl(pig, 0.22, 0.22, 0.2, Vector3.ZERO, Color("ff85a5"), 14)
			snout.rotation.x = PI / 2
			snout.position = Vector3(0, 0.75, 0.83)
			for x in [-1.0, 1.0]:
				kit.ball(pig, 0.06, Vector3(x * 0.26, 0.98, 0.68), ink)
				kit.cyl(pig, 0.16, 0.0, 0.28, Vector3(x * 0.34, 1.2, 0.35), Color("ff85a5"), 6)
				for z in [-0.35, 0.35]:
					kit.cyl(pig, 0.13, 0.13, 0.35, Vector3(x * 0.33, 0, z), Color("ff85a5"), 10)
			for i in 20:
				_drop(_coin(stage), 2.0)
		"family":
			var pram := _prop(Vector3(1.5, 0, 0.5), -0.5)
			kit.box(pram, Vector3(1.7, 0.75, 1.0), Vector3(0, 0.55, 0), Color("ff9fc0"), 0.3)
			var hood := kit.ball(pram, 0.72, Vector3(-0.42, 1.2, 0), Color("e8709c"))
			hood.scale = Vector3(0.85, 0.95, 0.72)
			for x in [-0.55, 0.55]:
				for z in [-0.48, 0.48]:
					var w := kit.cyl(pram, 0.3, 0.3, 0.1, Vector3.ZERO, ink, 18)
					w.rotation.x = PI / 2
					w.position = Vector3(x, 0.3, z)
			kit.ball(pram, 0.34, Vector3(0.35, 1.42, 0), Color("ffdcc2"))
			for z in [-0.12, 0.12]:
				kit.ball(pram, 0.045, Vector3(0.64, 1.46, z + 0.12), ink)
			var grip := kit.cyl(pram, 0.05, 0.05, 1.0, Vector3.ZERO, ink, 8)
			grip.position = Vector3(1.15, 1.35, 0)
			grip.rotation.z = -0.9
			_moving.append(func(t): pram.rotation.z = sin(t * 2.2) * 0.04)
			for i in 4:
				var bal := _prop(Vector3(2.5 + i * 0.35, 3.0, -1.3))
				kit.ball(bal, 0.42, Vector3.ZERO, [Color("ff6b57"), Color("ffc145"), Color("4ec9b0"), Color("b48cf2")][i], 1.15)
				kit.cyl(bal, 0.015, 0.015, 2.4, Vector3(0, -2.85, 0), th.tile, 5)
				_moving.append(func(t): bal.position = Vector3(1.7 + i * 0.62, 3.1 + (i % 2) * 0.65 + sin(t * 1.3 + i) * 0.14, -1.5); bal.rotation.z = sin(t + i) * 0.08)
			kit.house(_prop(Vector3(-3.6, 0, -4.0), 0.3), 1.5, Color("fff0d0"), Color("5f86c0"))
		"grad":
			kit.stop_building(_prop(Vector3(1.3, 0, -4.2), -0.12, 1.15), "grad")
			for i in 5:
				var hat := _prop(Vector3.ZERO, 0.0, 0.62)
				kit.cyl(hat, 0.42, 0.48, 0.4, Vector3(0, -0.4, 0), ink)
				kit.box(hat, Vector3(1.35, 0.1, 1.35), Vector3.ZERO, ink, 0.03)
				kit.ball(hat, 0.1, Vector3(0, 0.14, 0), Color("ffd24d"))
				kit.cyl(hat, 0.04, 0.07, 0.5, Vector3(0.62, -0.45, 0.2), Color("ffd24d"), 6)
				_moving.append(func(t):
					var k := fposmod(t * 0.42 + i / 5.0, 1.0)
					hat.position = Vector3(-2.6 + i * 1.35, 0.6 + sin(k * PI) * 3.8, -1.2 + (i % 2) * 1.0)
					hat.rotation = Vector3(t * 2.0 + i, t * 1.3, 0))
		"wedding":
			_stand(hero, Vector3(-1.0, 0, 0.5), 0.45)
			friend = _person(People.partner(player), Color("fffaf4"), "happy")
			_stand(friend, Vector3(1.0, 0, 0.5), -0.45)
			kit.stop_building(_prop(Vector3(3.3, 0, -5.4), -0.3, 1.0), "wedding")
			for i in 21:
				var a := PI * i / 20.0
				var bloom := kit.ball(stage, 0.3, Vector3(cos(a) * 2.45, 1.9 + sin(a) * 2.3, -0.5), Color("ff8fb8") if i % 2 else Color("fff6fa"))
				_moving.append(func(t): bloom.scale = Vector3.ONE * (1.0 + 0.1 * sin(t * 2.0 + i)))
			for x in [-2.45, 2.45]:
				kit.cyl(stage, 0.13, 0.13, 1.9, Vector3(x, 0, -0.5), Color("fff6fa"), 10)
			var love := _prop(Vector3(0, 3.55, 0.3))
			_heart(love, 0.34, Color("ff5f86"))
			_moving.append(func(t): love.position.y = 3.6 + sin(t * 2.4) * 0.12; love.rotation.y = t)
		"cross":
			kit.stop_building(_prop(Vector3(1.5, 0, -3.3), -0.22, 1.12), "cross")
			var post := _prop(Vector3(-2.85, 0, -0.4), 0.2)
			_stand(hero, Vector3(-0.45, 0, 0.4), 0.15)
			_sign(post, "LONG", Vector3(0.1, 2.3, 0), 1.5, Color("ffb52e"), ink)
			_sign(post, "SHORT", Vector3(-0.1, 1.45, 0), 1.7, Color("22b8b0"), ink)
			var table := _prop(Vector3(1.9, 0, 0.9))
			kit.cyl(table, 0.1, 0.1, 1.0, Vector3.ZERO, Color("c9d2e8"), 10)
			kit.cyl(table, 0.75, 0.75, 0.1, Vector3(0, 1.0, 0), Color("e0453a"), 28)
			kit.cyl(table, 0.3, 0.42, 0.22, Vector3(-0.1, 1.1, 0), Color("c98a55"), 20)
			kit.ball(table, 0.4, Vector3(-0.1, 1.32, 0), Color("ffe0a8"), 0.42)
			kit.cyl(table, 0.12, 0.14, 0.26, Vector3(0.46, 1.1, 0.15), Color("fffaf0"), 14)
		"wow":
			kit.cyl(stage, 3.3, 0.85, 4.1, Vector3(2.2, 0, -4.4), Color("6b4a6e"), 11)
			kit.cyl(stage, 0.95, 0.8, 0.24, Vector3(2.2, 4.0, -4.4), Color("ff8a2e"), 14, 2.2)
			for i in 14:
				var blob := kit.ball(stage, 0.17, Vector3.ZERO, Color("ffc13d") if i % 2 else Color("ff6b2e"), 1.0, 2.0)
				_moving.append(func(t):
					var k := fposmod(t * 0.55 + i / 14.0, 1.0)
					blob.position = Vector3(2.2 + sin(i * 2.4) * k * 2.9, 4.2 + sin(k * PI * 0.8) * 2.0 - k * k * 2.8, -4.4 + cos(i * 2.4) * k * 2.4))
			var board := _prop(Vector3(1.8, 0, 0.7), -0.2)
			_sign(board, "WOW!", Vector3(0, 1.15, 0), 1.75, Color("ffd24d"), ink)
			for i in 3:
				var rock := kit.ball(stage, 0.3 + i * 0.12, Vector3(-3.2 + i * 0.6, 0.15, -1.6 - i * 0.8), Color("7d5a80"), 0.75)
				rock.rotation.y = i
		"partner":
			_stand(hero, Vector3(-1.25, 0, 0.9), 0.35)
			friend = _person(People.other(player), Color("7f8fd6"), "wow")
			_stand(friend, Vector3(1.25, 0, 0.9), -0.35)
			for q in [[-2.1, player.color, 0.75], [2.1, Color("7f8fd6"), PI - 0.75]]:
				var c := kit.car(_prop(Vector3(q[0], 0, -1.7), -q[2], 1.25), q[1])
				_moving.append(func(t): c.position.y = absf(sin(t * 16.0)) * 0.03)
			for side in [-1.0, 1.0]:
				kit.cyl(stage, 0.09, 0.09, 4.6, Vector3(side * 3.5, 0, -3.6), th.tile, 10)
			for x in 12:
				for y in 3:
					kit.box(stage, Vector3(0.58, 0.36, 0.1), Vector3(-3.2 + x * 0.582, 3.5 + y * 0.36, -3.6), ink if (x + y) % 2 else Color.WHITE, 0.01)
		"later":
			_clock(_prop(Vector3(1.7, 2.7, -2.0), -0.25), 1.75, 1.2)
			for i in 7:
				var mote := kit.ball(stage, 0.1 + i % 3 * 0.05, Vector3.ZERO, Color("fff0b0"), 1.0, 1.8)
				_moving.append(func(t): mote.position = Vector3(sin(i * 2.1 + t * 0.3) * 3.4, 1.2 + fposmod(i * 0.7 + t * 0.35, 4.0), -1.0 + cos(i * 1.7) * 1.3))
		"party", "gate":
			Stage.bunting(stage, kit, 3.6, -1.6)
			var table := _prop(Vector3(1.5, 0, 0.3), -0.1)
			kit.cyl(table, 0.12, 0.2, 1.1, Vector3.ZERO, Color("a86e40"), 10)
			kit.cyl(table, 1.25, 1.25, 0.12, Vector3(0, 1.1, 0), Color("fffaf0"), 32)
			for i in 3:
				kit.cyl(table, 0.62 - i * 0.17, 0.62 - i * 0.17, 0.34, Vector3(-0.2, 1.22 + i * 0.34, 0), [Color("ff9fc0"), Color("fff6ea"), Color("ff9fc0")][i], 24)
			kit.cyl(table, 0.04, 0.04, 0.3, Vector3(-0.2, 2.24, 0), th.tile, 6)
			var flame := kit.ball(table, 0.08, Vector3(-0.2, 2.62, 0), Color("ffc13d"), 1.5, 2.0)
			_moving.append(func(t): flame.scale = Vector3.ONE * (1.0 + 0.2 * sin(t * 12.0)))
			for i in 2:
				kit.cyl(table, 0.12, 0.15, 0.36, Vector3(0.6 + i * 0.3, 1.22, 0.35 - i * 0.4), [Color("4ec9b0"), Color("ffc145")][i], 14)
			for i in 3:
				var bal := _prop(Vector3.ZERO)
				kit.ball(bal, 0.42, Vector3.ZERO, [Color("ff6b57"), Color("ffc145"), Color("b48cf2")][i], 1.15)
				kit.cyl(bal, 0.015, 0.015, 2.6, Vector3(0, -3.0, 0), th.tile, 5)
				_moving.append(func(t): bal.position = Vector3(-3.3 + i * 0.55, 3.1 + (i % 2) * 0.6 + sin(t * 1.3 + i) * 0.14, -1.0))
			kit.house(_prop(Vector3(2.9, 0, -4.6), -0.3), 1.7, Color("ffe0d8"), Color("e8a13c"))
		"vote":
			kit.stop_building(_prop(Vector3(1.6, 0, -4.6), -0.15, 1.1), "grad")
			var ballot := _prop(Vector3(1.6, 0, 0.3), -0.25)
			for x in [-0.7, 0.7]:
				for z in [-0.35, 0.35]:
					kit.cyl(ballot, 0.07, 0.07, 0.9, Vector3(x, 0, z), Color("a86e40"), 8)
			kit.box(ballot, Vector3(1.9, 0.12, 1.2), Vector3(0, 0.9, 0), Color("c98a55"), 0.05)
			kit.box(ballot, Vector3(1.4, 1.15, 0.9), Vector3(0, 1.02, 0), Color("4f7cff"), 0.1)
			kit.box(ballot, Vector3(0.9, 0.05, 0.16), Vector3(0, 2.15, 0), ink, 0.02)
			kit.sign_text(ballot, "VOTE", Vector3(0, 1.6, 0.47), 0.5, Color.WHITE)
			for i in 2:
				var slip := kit.box(ballot, Vector3(0.62, 0.8, 0.05), Vector3.ZERO, Color("fffaf0"), 0.02)
				_moving.append(func(t):
					var k := fposmod(t * 0.4 + i * 0.5, 1.0)
					slip.position = Vector3(sin(k * 9.0) * 0.1 * (1.0 - k), 4.3 - k * 2.6, 0)
					slip.visible = k < 0.97)
			Stage.bunting(stage, kit, 3.6, -2.0)
		_:      # people
			_stand(hero, Vector3(-1.25, 0, 0.6), 0.4)
			friend = _person(People.other(player), Color("7f8fd6"), "calm")
			friend.wave = true
			_stand(friend, Vector3(1.3, 0, 0.5), -0.4)
			kit.house(_prop(Vector3(-3.3, 0, -3.8), 0.3), 1.55, Color("fff0d0"), Color("5f86c0"))
			kit.house(_prop(Vector3(3.2, 0, -4.4), -0.3), 1.7, Color("ffe0d8"), Color("e8a13c"))
			var lamp := _prop(Vector3(-3.0, 0, -0.3))
			kit.cyl(lamp, 0.07, 0.1, 3.1, Vector3.ZERO, ink, 10)
			kit.ball(lamp, 0.27, Vector3(0, 3.3, 0), Color("fff0b0"), 1.0, 1.2)

func _clock(n: Node3D, r: float, speed: float) -> void:
	var th := Themes.cur
	for q in [[r, 0.25, Color("8a5f3c"), 0.0], [r * 0.87, 0.3, th.tile, 0.03]]:
		var c := kit.cyl(n, q[0], q[0], q[1], Vector3.ZERO, q[2], 40)
		c.rotation.x = PI / 2
		c.position = Vector3(0, 0, q[3])
	for i in 12:
		var a := i * TAU / 12
		var tick := kit.box(n, Vector3(0.07 * r, (0.2 if i % 3 == 0 else 0.11) * r, 0.05), Vector3.ZERO, Color("2c3154"), 0.01)
		tick.position = Vector3(sin(a), cos(a), 0) * r * 0.72 + Vector3(0, 0, 0.2)
		tick.rotation.z = -a
	for q in [[0.62, 0.06, 1.0], [0.42, 0.1, 1.0 / 12.0]]:
		var hand := Node3D.new()
		hand.position.z = 0.24
		n.add_child(hand)
		kit.box(hand, Vector3(q[1] * r, q[0] * r, 0.05), Vector3.ZERO, Color("2c3154"), 0.01)
		_moving.append(func(t): hand.rotation.z = (t * speed + 2.0) * q[2] * (1.0 if type == "later" else -1.0))
	kit.ball(n, 0.1 * r, Vector3(0, 0, 0.27), Color("e4574c"))

## A little rain cloud that only turns up when things go wrong.
func _weather() -> void:
	_cloud = Node3D.new()
	_cloud.visible = mood == "sad"
	hero.get_parent().add_child(_cloud)
	for q in [[-0.5, 0.0, 0.42], [0.0, 0.16, 0.56], [0.52, 0.0, 0.44], [0.1, -0.1, 0.45]]:
		kit.ball(_cloud, q[2], Vector3(q[0], 4.35 + q[1], 0.1), Color("8f9ac2"))
	for i in 9:
		var drop := kit.cyl(_cloud, 0.045, 0.0, 0.2, Vector3.ZERO, Color("6fb8f0"), 6)
		_moving.append(func(t): drop.position = Vector3(-0.7 + i * 0.175, 4.1 - fposmod(t * 1.6 + i * 0.37, 1.0) * 1.9, 0.5 + (i % 3) * 0.35))


# --- adventure scenes ------------------------------------------------------------------------

func _spark(i: int, col: Color) -> void:
	var s := kit.ball(stage, 0.09 + i % 3 * 0.03, Vector3.ZERO, col, 1.0, 2.0)
	_moving.append(func(t): s.position = Vector3(sin(i * 2.1) * 3.4, 0.6 + fposmod(i * 0.61 + t * 0.55, 4.6), -1.4 + cos(i * 1.7) * 1.6))

## The new rank: the building everybody stops at, a podium and rising sparks.
func _honors() -> void:
	kit.stop_building(_prop(Vector3(1.7, 0, -3.8), -0.2, 1.05), "promote")
	kit.cyl(stage, 1.35, 1.25, 0.35, Vector3(-1.1, 0, 0.6), Color("ffcf3f"), 28)
	_stand(hero, Vector3(-1.1, 0.35, 0.6), 0.2)
	for i in 3:
		var up := _prop(Vector3(1.9, 1.0 + i * 0.75, 0.2), -0.2)
		for s in [-1.0, 1.0]:
			var bar := kit.box(up, Vector3(0.85, 0.24, 0.2), Vector3.ZERO, Color("ffcf3f"), 0.06, 0.4)
			bar.position = Vector3(s * 0.32, 0, 0)
			bar.rotation.z = -s * 0.75
		_moving.append(func(t): up.scale = Vector3.ONE * (1.0 + 0.14 * sin(t * 4.0 - i * 0.9)))
	for i in 12:
		_spark(i, Color("fff0a8"))

func _chest(at: Vector3, turn: float, space: bool) -> void:
	var n := _prop(at, turn)
	var shell := Color("8a5f3c") if not space else Color("dfe4f4")
	var band := Color("ffcf3f") if not space else Color("4f7cff")
	kit.box(n, Vector3(2.5, 1.15, 1.5), Vector3.ZERO, shell, 0.1)
	for x in [-0.95, 0.95]:
		kit.box(n, Vector3(0.24, 1.2, 1.56), Vector3(x, 0, 0), band, 0.05)
	kit.box(n, Vector3(0.42, 0.5, 0.14), Vector3(0, 0.62, 0.76), band, 0.06)
	kit.ball(n, 1.0, Vector3(0, 1.0, 0), Color("ffcf3f"), 0.42, 0.25).scale = Vector3(1.05, 0.42, 0.62)
	for i in 9:
		var c := _coin(n)
		c.position = Vector3(sin(i * 2.4) * 0.85, 1.32 + (i % 3) * 0.1, cos(i * 2.4) * 0.45)
		c.rotation = Vector3(i, i * 1.7, 0)
	var lid := Node3D.new()
	n.add_child(lid)
	lid.position = Vector3(0, 1.15, -0.7)
	lid.rotation.x = -1.15
	kit.box(lid, Vector3(2.5, 0.55, 1.5), Vector3(0, 0, 0.72), shell, 0.2)
	for x in [-0.95, 0.95]:
		kit.box(lid, Vector3(0.24, 0.6, 1.56), Vector3(x, 0, 0.72), band, 0.08)
	_moving.append(func(t): lid.rotation.x = -1.15 + sin(t * 2.0) * 0.05)

## Returns false when the everyday scene will do; its buildings and cars already fit the world.
func _adventure(space: bool) -> bool:
	var ink := Color("2c3154")
	match type:
		"work":
			_stand(hero, Vector3(-1.75, 0, 1.1), 0.75, 0.86)
			var spot := _prop(Vector3(1.5, 0, -0.9), -0.45, 1.02)
			if kit.th.sprites:
				var card: Node3D = preload("res://scripts/pixels.gd").new()
				spot.add_child(card)
				card.setup(Vector2i(96, 96), 5.4, 2.3, kit.th, true)
				card.root.rotation.y = -0.35
				Worlds.monster(kit, card.root, foe)
			else:
				Worlds.monster(kit, spot, foe)
			_moving.append(func(t):
				spot.scale = Vector3(1.02 - sin(t * 3.4) * 0.03, 1.02 + sin(t * 3.4) * 0.045, 1.02)
				spot.position.x = 1.5 - 0.35 * pow(maxf(sin(t * 1.3), 0.0), 8.0))
			if space:
				for x in [-3.3, 3.6]:
					var lamp := kit.ball(stage, 0.34, Vector3(x, 4.1, -2.4), Color("ff3f3f"), 1.0, 2.4)
					_moving.append(func(t): lamp.scale = Vector3.ONE * (0.75 + 0.45 * absf(sin(t * 3.0))))
			else:
				Worlds.landmark(kit, _prop(Vector3(-3.6, 0, -5.2), 0.2, 0.75), "stones")
		"job":
			var b := _prop(Vector3(1.7, 0, -0.6), -0.25)
			if space:
				kit.cyl(b, 0.75, 0.55, 0.5, Vector3.ZERO, Color("dfe4f4"), 20)
				var globe := _prop(Vector3.ZERO)
				globe.reparent(b, false)
				globe.position = Vector3(0, 2.5, 0)
				kit.ball(globe, 1.15, Vector3.ZERO, Color("5fc8ff"), 1.0, 0.5)
				for i in 5:
					kit.ball(globe, 0.42, Vector3(sin(i * 2.5) * 0.85, -0.5 + i * 0.25, cos(i * 2.5) * 0.85), Color("8fe8b0"), 0.8, 0.5)
				_moving.append(func(t): globe.rotation.y = t * 0.6; globe.position.y = 2.5 + sin(t * 1.5) * 0.1)
				for i in 3:
					kit.box(b, Vector3(1.25, 0.36, 0.06), Vector3(1.75, 1.4 + i * 0.62, 0.4), [Color("ffc145"), Color("8fe8ff"), Color("ff8fb8")][i], 0.04, 0.6)
			else:
				for x in [-1.5, 1.5]:
					kit.cyl(b, 0.13, 0.13, 3.9, Vector3(x, 0, 0), Color("6b452c"), 8)
				kit.box(b, Vector3(3.3, 2.3, 0.18), Vector3(0, 1.2, 0), Color("a8714a"), 0.05)
				kit.roof(b, Vector3(4.0, 0.8, 1.0), Vector3(0, 3.55, 0), Color("9a4238"))
				for i in 6:
					var note := kit.box(b, Vector3(0.72, 0.84, 0.05), Vector3(-1.0 + i % 3 * 1.0, 1.4 + i / 3 * 1.0, 0.12), Color("fff3d6").darkened(0.05 * (i % 2)), 0.02)
					note.rotation.z = sin(i * 2.7) * 0.12
					kit.ball(b, 0.07, Vector3(-1.0 + i % 3 * 1.0, 2.18 + i / 3 * 1.0, 0.18), Color("e4574c"))
				for s in [-1.0, 1.0]:
					var sword := kit.box(b, Vector3(0.13, 1.3, 0.05), Vector3.ZERO, Color("dfe4f4"), 0.02)
					sword.position = Vector3(0, 2.3, 0.24)
					sword.rotation.z = s * 0.8
		"money", "payday":
			_chest(Vector3(1.5, 0, 0.0), -0.35, space)
			if type == "payday":
				if space:
					kit.stop_building(_prop(Vector3(2.4, 0, -5.2), -0.3, 0.95), "cross")
				else:
					Worlds.landmark(kit, _prop(Vector3(2.2, 0, -5.4), -0.25, 1.0), "castle")
				for i in 18:
					_drop(_coin(stage), 2.0)
			else:
				Worlds.landmark(kit, _prop(Vector3(2.8, 0, -5.0), 0.0, 0.8), "crystal" if space else "mushroom")
				for i in 8:
					_spark(i, Color("ffe27a"))
		"health":
			if space:      # a healing pod
				var pod := _prop(Vector3(1.8, 0, -0.7), -0.3)
				kit.cyl(pod, 1.15, 1.0, 0.5, Vector3.ZERO, Color("dfe4f4"), 24)
				kit.cyl(pod, 1.0, 1.1, 0.4, Vector3(0, 3.5, 0), Color("dfe4f4"), 24)
				for i in 4:
					var ring := kit.cyl(pod, 0.9, 0.9, 0.1, Vector3.ZERO, Color("7ff0d8"), 24, 1.4)
					_moving.append(func(t): ring.position = Vector3(0, 0.6 + fposmod(t * 0.7 + i * 0.72, 2.9), 0))
			else:          # a spring with a little waterfall
				kit.cyl(stage, 2.0, 1.85, 0.34, Vector3(1.7, 0, -0.5), Color("b9b4c4"), 22)
				kit.cyl(stage, 1.7, 1.7, 0.06, Vector3(1.7, 0.32, -0.5), Color("6fd8f0"), 26, 0.35)
				for q in [[0.9, 1.5], [2.1, 2.3], [2.9, 1.2]]:
					kit.box(stage, Vector3(1.1, q[1], 0.9), Vector3(q[0], 0, -2.3), Color("9a93a8"), 0.22)
				kit.box(stage, Vector3(0.6, 2.1, 0.14), Vector3(2.0, 0.3, -1.75), Color("a8ecff"), 0.06, 0.4)
				for i in 4:
					var puff := kit.ball(stage, 0.24, Vector3.ZERO, Color.WHITE, 0.8, 0.3)
					_moving.append(func(t):
						var k := fposmod(t * 0.3 + i / 4.0, 1.0)
						puff.position = Vector3(0.9 + i * 0.5, 0.5 + k * 1.9, -0.3)
						puff.scale = Vector3.ONE * sin(k * PI))
			var beat := _prop(Vector3(1.75, 2.3 if space else 3.5, -0.6))
			_heart(beat, 0.62, Color("ff5f74"))
			_moving.append(func(t): beat.scale = Vector3.ONE * (1.0 + 0.09 * pow(maxf(sin(t * 5.0), 0.0), 3.0)); beat.rotation.y = sin(t * 0.8) * 0.35)
			for i in 9:
				_spark(i, Color("b8ffd0"))
		"home":
			kit.stop_building(_prop(Vector3(2.0, 0, -3.2), -0.25, 0.82), "retire")
			_sign(_prop(Vector3(1.9, 0, 1.0), -0.15), "SALE", Vector3(0, 0.95, 0), 1.35, Color("fffaf0"), Color("d8382f"))
		"family":
			_stand(hero, Vector3(-1.3, 0, 0.6), 0.4)
			friend = _person(People.other(player, 2), Color("8f7fd6"), "happy", "antenna" if space else "feather")
			friend.wave = true
			_stand(friend, Vector3(1.2, 0, 0.5), -0.4, 0.9)
			var pet := _prop(Vector3(2.9, 0, 1.1), -0.5, 0.42)
			Worlds.monster(kit, pet, "robot" if space else "jelly")
			_moving.append(func(t): pet.position.y = absf(sin(t * 4.0)) * 0.35)
			kit.house(_prop(Vector3(-3.3, 0, -3.8), 0.3), 1.6, Color("fff0d0"), Color("5f86c0"))
			if space:
				Worlds.rocket(kit, _prop(Vector3(3.2, 0, -4.2)), 1.1, Color("ff8a4c"))
			else:
				Worlds.landmark(kit, _prop(Vector3(3.2, 0, -4.6), 0.0, 0.85), "mushroom")
		"grad":
			kit.stop_building(_prop(Vector3(1.5, 0, -3.7), -0.15, 1.15), "grad")
			for i in 14:
				_spark(i, [Color("ffe27a"), Color("8fe8ff")][i % 2])
		"promote":
			_honors()
		"fun":
			if not space:
				return false
			var planet := _prop(Vector3(2.0, 3.5, -4.6), 0.0, 1.0)
			kit.ball(planet, 1.7, Vector3.ZERO, Color("ff9f5a"), 1.0, 0.25)
			for i in 3:
				var band := kit.cyl(planet, 1.66 - i * 0.16, 1.66 - i * 0.16, 0.16, Vector3(0, [0.1, 0.6, -0.55][i], 0), Color("ffcf8a"), 32, 0.25)
				band.scale = Vector3(1.03, 1, 1.03)
			var halo := TorusMesh.new()
			halo.inner_radius = 2.2
			halo.outer_radius = 2.9
			var ring := kit.put(planet, halo, Vector3.ZERO, kit.mat(Color("e8d8ff"), 0.4))
			ring.scale = Vector3(1, 0.12, 1)
			planet.rotation = Vector3(0.35, 0, 0.35)
			Worlds.landmark(kit, _prop(Vector3(1.7, 0, -0.9), 0.3, 0.62), "crystal")
			Worlds.landmark(kit, _prop(Vector3(-3.9, 0, -4.4), 0.0, 0.7), "saucer")
			for i in 8:
				_spark(i, Color("d8b8ff"))
		"wow":
			if space:      # the black hole
				var hole := _prop(Vector3(1.7, 3.0, -3.4))
				hole.rotation = Vector3(1.05, 0, 0.3)
				kit.ball(hole, 1.15, Vector3.ZERO, Color("05030c"))
				var swirl := Node3D.new()
				hole.add_child(swirl)
				for i in 90:
					var a := i * 0.42
					var r := 1.4 + i * 0.019
					kit.ball(swirl, 0.15 - i * 0.0008, Vector3(cos(a) * r, sin(i * 5.1) * 0.05, sin(a) * r), Color("ff9f5a").lerp(Color("8a5aff"), i / 90.0), 1.0, 1.8)
				_moving.append(func(t): swirl.rotation.y = -t * 1.5)
				var lost := Worlds.rocket(kit, _prop(Vector3.ZERO), 0.34, Color("e4574c"))
				_moving.append(func(t): lost.position = Vector3(1.7 + cos(t * 0.9) * 2.5, 3.0 + sin(t * 0.9) * 1.5, -2.2); lost.rotation.z = t * 1.4)
			else:          # the dragon
				_stand(hero, Vector3(-1.9, 0, 1.2), 0.75, 0.84)
				var lair := _prop(Vector3(1.1, 0, -1.9), -0.5, 1.0)
				if kit.th.sprites:
					var card: Node3D = preload("res://scripts/pixels.gd").new()
					lair.add_child(card)
					card.setup(Vector2i(128, 112), 6.2, 2.6, kit.th, true)
					card.root.rotation.y = -0.35
					Worlds.monster(kit, card.root, "dragon")
				else:
					Worlds.monster(kit, lair, "dragon")
				_moving.append(func(t): lair.scale.y = 1.0 + sin(t * 2.2) * 0.03)
				for i in 14:
					var fire := kit.ball(stage, 0.2, Vector3.ZERO, Color("ffc13d") if i % 2 else Color("ff6b2e"), 1.0, 2.2)
					_moving.append(func(t):
						var k := fposmod(t * 0.9 + i / 14.0, 1.0)
						fire.position = Vector3(0.35 - k * 2.9, 3.6 - k * 0.7 + sin(i * 3.0) * k * 0.45, -0.3 + k * 0.5 + cos(i * 2.0) * k * 0.4)
						fire.scale = Vector3.ONE * (0.5 + k * 1.5) * (1.0 - k * k) * clampf(sin(t * 0.8) * 4.0, 0.0, 1.0))
				Worlds.landmark(kit, _prop(Vector3(-3.7, 0, -5.6), 0.0, 0.8), "castle")
		_:
			return false
	return true
