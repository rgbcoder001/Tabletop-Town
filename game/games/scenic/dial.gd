extends Control
const Access := preload("res://scripts/access.gd")
## A brass 3D compass with two needles: spin once, get two different numbers.
const Themes := preload("res://scripts/themes.gd")
const Kit := preload("res://scripts/kit.gd")
const HUES := [Color("ff6b57"), Color("2f7f9e")]
signal ticked
var needles := [-1.9, 0.6]      # screen angles; 0 points right
var numbers := [0, 0]
var spinning := false
var vp: SubViewport
var _last := 0
var _arms: Array[Node3D] = []
var _discs: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []

func angle_of(n: int) -> float:
	return -PI / 2 + (n - 0.5) * TAU / 6

func _ready() -> void:
	var th := Themes.cur
	var pixel: bool = th.low > 0.0
	var kit := Kit.new(th)
	texture_filter = TEXTURE_FILTER_NEAREST if pixel else TEXTURE_FILTER_LINEAR
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if pixel else Viewport.MSAA_4X
	vp.size = Vector2i(custom_minimum_size * (0.6 if pixel else 2.0))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var cam := Camera3D.new()
	cam.fov = 26
	root.add_child(cam)
	var dir := Vector3(0, 1.0, 0.62).normalized()
	cam.position = Vector3(0, 0.2, 0.05) + dir * 17.6
	cam.basis = Basis.looking_at(-dir)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.6, 0)
	var soft := Color("fff2ea") if th.art != "retro" else Color("cbb8ff")
	Access.shine(sun, th.sun, 0.95, soft.srgb_to_linear() * 0.5)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	root.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = soft
	e.ambient_light_energy = 0.5
	we.environment = e
	root.add_child(we)
	var brass := Color("e0a83e")
	kit.cyl(root, 3.7, 3.8, 0.7, Vector3.ZERO, brass, 56)
	var rim := TorusMesh.new()
	rim.inner_radius = 3.35
	rim.outer_radius = 3.85
	rim.rings = 56
	kit.put(root, rim, Vector3(0, 0.75, 0), kit.mat(brass.lightened(0.12)))
	kit.cyl(root, 3.4, 3.4, 0.06, Vector3(0, 0.69, 0), Color("fff3dc"), 56)
	for n in range(1, 7):
		var a := angle_of(n)
		var edge := a + TAU / 12
		var line := kit.box(root, Vector3(1.1, 0.06, 0.08), Vector3.ZERO, Color("b89a62"), 0.01)
		line.position = Vector3(cos(edge), 0, sin(edge)) * 2.7 + Vector3(0, 0.77, 0)
		line.rotation.y = -edge
		var disc := kit.cyl(root, 0.66, 0.6, 0.3, Vector3.ZERO, Color("fff3dc"), 28)
		_discs.append(disc)
		var l := kit.sign_text(root, str(n), Vector3.ZERO, 1.15, Color("2a3157"))
		l.rotation.x = -PI / 2
		l.font = get_theme_default_font()
		_labels.append(l)
	for i in 2:
		var arm := Node3D.new()
		arm.position.y = 1.25 - i * 0.2
		root.add_child(arm)
		for q in [[0.3, 2.1, 1.0, HUES[i]], [0.3, 0.9, -1.0, (HUES[i] as Color).darkened(0.35)]]:
			var tip := kit.cyl(arm, q[0], 0.0, q[1], Vector3.ZERO, q[3], 4)
			tip.rotation.z = -q[2] * PI / 2
			tip.position = Vector3(q[2] * q[1] / 2, 0, 0)
		_arms.append(arm)
	kit.cyl(root, 0.34, 0.3, 0.75, Vector3(0, 0.75, 0), brass, 20)
	kit.ball(root, 0.3, Vector3(0, 1.5, 0), brass.lightened(0.2), 0.6)
	_settle()

func spin_to(a: int, b: int, speed := 1.0) -> void:
	numbers = [a, b]
	spinning = true
	_settle()
	var t := create_tween().set_parallel()
	for i in 2:
		needles[i] = fposmod(needles[i], TAU)
		var goal: float = angle_of(numbers[i]) + TAU * (4 if i == 0 else -3)
		t.tween_method(func(v): _set_needle(i, v), needles[i], goal, (1.3 + i * 0.35) * speed).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await t.finished
	spinning = false
	_settle()

func _set_needle(i: int, v: float) -> void:
	needles[i] = v
	_arms[i].rotation.y = -v
	var k := int(floor((needles[0] + PI / 2) / (TAU / 6)))
	if k != _last:
		_last = k
		ticked.emit()

## The chosen numbers rise out of the face in their needle's color.
func _settle() -> void:
	for i in 2:
		_arms[i].rotation.y = -needles[i]
	for n in 6:
		var who := -1 if spinning else numbers.find(n + 1)
		var at_p := Vector3(cos(angle_of(n + 1)), 0, sin(angle_of(n + 1))) * 2.62
		_discs[n].visible = who >= 0
		_discs[n].position = at_p + Vector3(0, 0.9, 0)
		if who >= 0:
			var m := _discs[n].material_override.duplicate() as StandardMaterial3D
			m.albedo_color = HUES[who]
			_discs[n].material_override = m
		_labels[n].position = at_p + Vector3(0, 1.1 if who >= 0 else 0.8, 0)
		_labels[n].modulate = Color.WHITE if who >= 0 else Color("2a3157")

## The numbers the needles really point at.
func shows() -> Array:
	return _arms.map(func(arm):
		var d: Vector3 = arm.global_basis.x
		return int(fposmod(atan2(d.z, d.x) + PI / 2, TAU) / (TAU / 6)) + 1)

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var s := minf(size.x / vp.size.x, size.y / vp.size.y) * Vector2(vp.size)
	draw_texture_rect(vp.get_texture(), Rect2((size - s) / 2, s), false)
