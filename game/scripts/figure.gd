extends Node3D
## A 3D character about 3.4 tall, facing +z: sculpted head and hair with a painted face,
## or built from little cubes in the pixel theme. Call set_mood to change expression.
const People := preload("res://scripts/people.gd")
const Kit := preload("res://scripts/kit.gd")
const Pixels := preload("res://scripts/pixels.gd")
const Worlds := preload("res://scripts/worlds.gd")
const HEAD_Y := 2.5
const CUBE := 0.172

var kit: Kit
var look := {}
var cloth := Color.WHITE
var mood := "calm"
var phase := 0.0
var wave := false              # greet with one arm
var _face: Control
var _face_vp: SubViewport
var _head: Node3D
var _arms: Array[Node3D] = []
var _cubes: MeshInstance3D
var _t := 0.0
var _blink := 2.0
var _shut := false
var _hop := 0.0
var _hat := ""

var _inner: Node3D             # the figure being drawn, when this one is a flat sprite

func build(k: Kit, l: Dictionary, c: Color, m: String, hat := "", solid := false) -> void:
	kit = k
	look = l
	cloth = c
	mood = m
	_hat = hat
	if kit.th.sprites and not solid:
		var flat := Pixels.new()
		add_child(flat)
		flat.setup(Vector2i(72, 84), 5.3, 2.28, kit.th, true)
		_inner = get_script().new()
		flat.root.add_child(_inner)
		flat.root.rotation.y = 0.16
		_inner.build(k, l, c, m, hat, true)
		return
	if kit.th.art == "pixel":
		_cubes = MeshInstance3D.new()
		add_child(_cubes)
		_carve()
		if hat != "":
			_head = Node3D.new()
			_head.position = Vector3(0, HEAD_Y, -0.35)
			_cubes.add_child(_head)
			Worlds.gear(kit, _head, hat, cloth)
	else:
		_body()
		_sculpt_head()
		if hat != "":
			Worlds.gear(kit, _head, hat, cloth)

func set_mood(m: String) -> void:
	mood = m
	if _inner:
		_inner.set_mood(m)
		return
	_hop = 1.0 if m == "happy" else 0.0
	if _cubes:
		_carve()
	else:
		_paint()

func _process(d: float) -> void:
	if _inner:
		_inner.wave = wave
		return
	_t += d
	_hop = maxf(_hop - d * 0.9, 0.0)
	position.y = absf(sin(_hop * PI * 3.0)) * 0.45 * _hop
	var breathe := sin(_t * 2.1 + phase)
	if _cubes:
		_cubes.rotation.y = sin(_t * 0.9 + phase) * 0.22
		_cubes.scale.y = 1.0 + breathe * 0.012
		return
	_head.position.y = HEAD_Y + breathe * 0.02
	var ease_k := 1.0 - exp(-d * 7.0)
	var nod := Vector3(0.12 if mood == "sad" else (-0.08 if mood == "happy" else 0.0), sin(_t * 0.7 + phase) * 0.13, sin(_t * 1.1 + phase) * 0.05 + (0.1 if mood == "happy" else 0.0))
	_head.rotation = _head.rotation.lerp(nod, ease_k)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var lift := 0.28 + breathe * 0.03
		if mood == "happy":
			lift = 2.0 + sin(_t * 9.0 + i) * 0.2
		elif mood == "wow":
			lift = 1.15
		elif mood == "sad":
			lift = 0.1
		if wave and i == 1 and mood != "sad":
			lift = 2.0 + sin(_t * 8.0) * 0.25
		_arms[i].rotation.z = lerpf(_arms[i].rotation.z, side * lift, ease_k)
	_blink -= d
	if _blink < 0.0:
		_shut = not _shut
		_blink = 0.11 if _shut else randf_range(1.8, 4.5)
		_paint()

# --- sculpted -------------------------------------------------------------------------------

func _capsule(parent: Node3D, r: float, h: float, pos: Vector3, col: Color) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 5
	return kit.put(parent, c, pos, kit.mat(col))

func _body() -> void:
	var legs := Color("39406b")
	for x in [-0.24, 0.24]:
		_capsule(self, 0.2, 0.85, Vector3(x, 0.45, 0), legs)
		kit.box(self, Vector3(0.4, 0.26, 0.6), Vector3(x, 0, 0.08), Color("fff6ea") if look.cut != 2 else Color("8a4b38"), 0.12)
	kit.cyl(self, 0.56, 0.33, 1.0, Vector3(0, 0.68, 0), cloth, 24)
	kit.cyl(self, 0.585, 0.56, 0.1, Vector3(0, 0.66, 0), cloth.darkened(0.22), 24)
	kit.cyl(self, 0.15, 0.15, 0.3, Vector3(0, 1.55, 0), look.skin.darkened(0.1), 14)
	# A pale collar
	var collar := TorusMesh.new()
	collar.inner_radius = 0.2
	collar.outer_radius = 0.37
	kit.put(self, collar, Vector3(0, 1.63, 0), kit.mat(Color("fffaf0")))
	kit.ball(self, 0.07, Vector3(0, 1.38, 0.41), Color("fffaf0"))
	kit.ball(self, 0.07, Vector3(0, 1.12, 0.47), Color("fffaf0"))
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.34, 1.5, 0)
		arm.rotation.z = side * 0.28
		add_child(arm)
		_capsule(arm, 0.145, 0.85, Vector3(0, -0.36, 0), cloth.darkened(0.06))
		kit.ball(arm, 0.155, Vector3(0, -0.84, 0), look.skin)
		_arms.append(arm)

## Round on top and narrower at the chin.
func _shape(p: Vector3) -> Vector3:
	var taper := 0.40 if kit.th.art == "retro" else 0.24
	var t := clampf(-p.y, 0.0, 1.0)
	return Vector3(p.x * (1.0 - taper * t * t), p.y * 0.97, p.z * (0.96 - taper * 0.5 * t * t))

func _sculpt_head() -> void:
	_head = Node3D.new()
	_head.position.y = HEAD_Y
	add_child(_head)
	var skin := kit.mat(look.skin).duplicate() as StandardMaterial3D
	skin.disable_receive_shadows = true
	kit.put(_head, _skull(1.0, false), Vector3.ZERO, skin)
	for x in [-0.97, 0.97]:
		kit.ball(_head, 0.17, Vector3(x, -0.12, 0.0), look.skin)
	var cone := kit.ball(_head, 0.055, Vector3(0, -0.24, 0.965), look.skin.darkened(0.07))
	cone.material_override = kit.mat(look.skin.darkened(0.07), 0.0, false)
	_face_mask()
	_hair()
	# Hair and noses would throw blotches over the painted face
	for n in _head.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ghost := kit.ball(_head, 1.1, Vector3.ZERO, look.hair)      # one clean shadow for the whole head
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	ghost.position = Vector3(0, 0.05, -0.1)

## The head itself, or a cap of hair around it with a jagged fringe.
func _skull(r: float, hair: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 72 if hair else 36
	var down := 16
	for i in around + 1:
		var lon := TAU * i / around           # 0 is straight ahead
		var front := absf(angle_difference(lon, 0.0))
		var low := -PI / 2
		if hair:
			var edge: Array = EDGES.get(look.cut, [0.36, -0.95])
			low = lerpf(edge[0], edge[1], smoothstep(0.95, 1.5, front))
			var near := 1.0 - smoothstep(0.9, 1.3, front)
			match look.cut:
				0, 22: low += 0.24 * (absf(fposmod(lon * 2.6 + 0.4, 1.0) * 2.0 - 1.0) * 2.0 - 1.0) * (1.0 - smoothstep(1.2, 2.0, front))
				1, 5, 11, 18, 20: low += (0.34 * smoothstep(-0.3, 0.75, angle_difference(0.0, lon)) - 0.17) * (1.0 - smoothstep(0.8, 1.3, front))
				2: low += 0.15 * (absf(fposmod(lon * 2.0, 1.0) * 2.0 - 1.0) * 2.0 - 1.0) * (1.0 - smoothstep(1.2, 2.0, front)) + 0.05
				3: low -= 0.07 * near + 0.035 * sin(lon * 22.0) * near
				7, 10, 13: low += 0.05 * sin(lon * 17.0)
				8, 19, 23: low -= 0.62 * smoothstep(0.05, 0.85, front) * near       # parted in the middle
				14, 15: low += 0.025 * sin(lon * 26.0) * near
		for j in down + 1:
			var lat := lerpf(PI / 2, low, float(j) / down)
			var d := Vector3(sin(lon) * cos(lat), sin(lat), cos(lon) * cos(lat))
			st.set_normal(d)
			# Tips flick outward a little
			var puff := 1.0 + (0.05 * pow(float(j) / down, 5.0) if hair else 0.0)
			st.add_vertex(_shape(d) * r * puff)
	for i in around:
		for j in down:
			var a := i * (down + 1) + j
			var b := a + down + 1
			for q in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(q)
	return st.commit()

## Where each hairstyle ends: at the forehead, and at the sides and back. Angles above the middle of the head.
const EDGES := {4: [0.56, -0.25], 5: [0.44, -0.3], 6: [0.58, -0.3], 7: [0.46, -0.25], 8: [0.60, -0.5], 9: [0.60, -0.25], 10: [0.46, -0.6],
	11: [0.40, -1.0], 13: [0.52, -0.6], 14: [0.20, -1.0], 15: [0.20, -1.0], 16: [0.56, -0.75], 17: [0.56, -0.7], 18: [0.42, -0.95], 19: [0.62, -0.9],
	20: [0.42, -0.95], 21: [0.54, -0.95], 22: [0.34, -0.45], 23: [0.60, -1.0]}
## Hair this tall would stick out of a hat.
const TALL := [6, 9, 10, 16, 17]

## A string of balls, for braids and curls. Sizes run from a to b.
func _string(from: Vector3, to: Vector3, n: int, a: float, b: float, tint: Color, sway := 0.0) -> void:
	for i in n:
		var k := float(i) / maxf(n - 1, 1)
		kit.ball(_head, lerpf(a, b, k), from.lerp(to, k) + Vector3(sin(i * 2.4) * sway, 0, cos(i * 2.4) * sway), tint if i % 2 == 0 else tint.darkened(0.07), 1.0 if sway > 0.0 else 0.8)

## Long hair down the back, as a flattened drop.
func _mane(y: float, tall: float, tint: Color) -> void:
	var back := kit.ball(_head, 0.95, Vector3(0, y, -0.42), tint.darkened(0.12), tall)
	back.scale = Vector3(1.08, 1.0, 0.62)

func _hair() -> void:
	if look.cut == 12:
		return
	var m := kit.mat(look.hair).duplicate() as StandardMaterial3D
	m.disable_receive_shadows = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	kit.put(_head, _skull(1.035 if look.cut == 4 else 1.10, true), Vector3.ZERO, m)
	var tint: Color = look.hair
	if look.cut in TALL and _hat in ["helmet", "pointy", "feather", "brim", "hood"]:
		return
	match look.cut:
		0:      # spikes swept up and back
			for q in [[0.0, 0.75, 0.9], [-0.6, 0.6, 0.72], [0.6, 0.6, 0.75], [-1.15, 0.35, 0.62], [1.15, 0.35, 0.62], [PI, 0.7, 0.85], [2.3, 0.45, 0.7], [-2.3, 0.45, 0.7], [PI, 0.05, 0.6], [1.75, 0.0, 0.5], [-1.75, 0.0, 0.5]]:
				var d := Vector3(sin(q[0]) * cos(q[1]), sin(q[1]), cos(q[0]) * cos(q[1]) - 0.15).normalized()
				var spike := kit.cyl(_head, 0.42, 0.0, q[2], Vector3.ZERO, tint, 7)
				spike.position = d * (0.92 + q[2] * 0.35)
				spike.quaternion = Quaternion(Vector3.UP, (d + Vector3(0, 0.25, -0.12)).normalized())
		1:      # long and loose
			var back := kit.ball(_head, 0.95, Vector3(0, -0.72, -0.42), tint.darkened(0.12), 1.25)
			back.scale = Vector3(1.08, 1.0, 0.62)
			for x in [-1.0, 1.0]:
				var lock := _capsule(_head, 0.19, 1.5, Vector3(x * 0.98, -0.62, 0.22), tint)
				lock.rotation.z = x * 0.07
		2:      # short, with a band in their color
			var band := TorusMesh.new()
			band.inner_radius = 1.06
			band.outer_radius = 1.2
			var b := kit.put(_head, band, Vector3(0, 0.45, 0.0), kit.mat(cloth))
			b.scale = Vector3(0.93, 1.5, 0.9)
			b.rotation.x = -0.16
			for q in [[-0.5, 0.95], [0.1, 1.1], [0.6, 0.9]]:
				var tuft := kit.ball(_head, 0.34, Vector3(q[0], q[1], -0.05), tint)
				tuft.scale = Vector3(1.2, 0.8, 1.2)
		4, 5, 22:
			if look.cut == 5:      # combed over to one side
				for q in [[-0.42, 0.86, 0.3], [-0.05, 0.95, 0.28], [0.34, 0.9, 0.2], [-0.2, 0.96, -0.1], [0.25, 0.96, -0.15]]:
					var wave_of := kit.ball(_head, 0.4, Vector3(q[0], q[1], q[2]), tint)
					wave_of.scale = Vector3(1.25, 0.75, 1.3)
					wave_of.rotation.z = -0.25
		6:      # brushed up and back from the forehead
			for q in [[-0.52, 0.72, 0.5, 0.36], [-0.27, 0.9, 0.5, 0.42], [0.0, 0.97, 0.5, 0.45], [0.27, 0.95, 0.5, 0.43], [0.52, 0.76, 0.5, 0.36], [-0.3, 0.95, 0.1, 0.46], [0.3, 1.0, 0.1, 0.46], [0.0, 0.98, -0.3, 0.5]]:
				var puff := kit.ball(_head, q[3], Vector3(q[0], q[1], q[2]), tint)
				puff.scale = Vector3(1.0, 1.05, 1.25)
				puff.rotation.x = -0.35
		7:      # a cap of short curls
			for i in 34:
				var a := i * 2.39996
				var h := 1.0 - i / 34.0 * 0.78
				var r := sqrt(1.0 - h * h)
				var d := Vector3(sin(a) * r, h, cos(a) * r)
				if d.z > 0.72 and d.y < 0.5:
					continue
				kit.ball(_head, 0.235 + 0.03 * sin(i * 1.7), d * 1.06, tint if i % 3 else tint.lightened(0.06))
		8:
			pass       # the parted cap is all there is to it
		9:
			kit.ball(_head, 0.4, Vector3(0, 1.12, -0.5), tint)
			kit.cyl(_head, 0.24, 0.24, 0.1, Vector3(0, 0.98, -0.42), cloth, 14)
		10:     # a big round cloud, set back so the face stays clear
			kit.ball(_head, 1.36, Vector3(0, 0.62, -0.42), tint)
			for i in 46:
				var a := i * 2.39996
				var h := 1.0 - i / 46.0 * 1.5
				var r := sqrt(maxf(1.0 - h * h, 0.0))
				var at_p := Vector3(0, 0.62, -0.42) + Vector3(sin(a) * r, h, cos(a) * r) * 1.28
				if at_p.z > 0.45 and at_p.y < 1.05:
					continue
				kit.ball(_head, 0.24, at_p, tint if i % 3 else tint.lightened(0.05))
		11:     # waves that rest on the shoulders
			_mane(-0.55, 1.05, tint)
			for x in [-1.0, 1.0]:
				_string(Vector3(x * 1.0, 0.15, 0.2), Vector3(x * 0.95, -1.05, 0.15), 5, 0.24, 0.27, tint, 0.05)
		13:     # locs all around
			for i in 19:
				var a := lerpf(0.85, TAU - 0.85, i / 18.0)
				var loc := _capsule(_head, 0.115, 1.25 + 0.15 * sin(i * 2.1), Vector3(sin(a) * 1.07, -0.35, cos(a) * 1.0), tint if i % 2 else tint.lightened(0.07))
				loc.rotation = Vector3(-cos(a) * 0.08, 0, sin(a) * 0.1)
			for i in 9:
				var a := i * TAU / 9
				kit.ball(_head, 0.24, Vector3(sin(a) * 0.6, 0.86, cos(a) * 0.55), tint).scale = Vector3(1.3, 0.8, 1.3)
		14:     # long and straight under blunt bangs
			_mane(-0.8, 1.35, tint)
			for x in [-1.0, 1.0]:
				_capsule(_head, 0.2, 1.9, Vector3(x * 0.98, -0.78, 0.2), tint)
		15:     # a bob that curls in at the chin
			_mane(-0.38, 0.85, tint)
			for x in [-1.0, 1.0]:
				var side := kit.ball(_head, 0.42, Vector3(x * 0.86, -0.5, 0.12), tint, 1.25)
				side.scale = Vector3(0.62, 1.0, 1.1)
				side.rotation.z = x * 0.16
		16:     # a ponytail swinging to one side
			kit.cyl(_head, 0.24, 0.24, 0.16, Vector3(0.1, 1.0, -0.55), cloth, 14)
			kit.ball(_head, 0.36, Vector3(0.15, 1.2, -0.68), tint)
			_string(Vector3(0.45, 1.1, -0.85), Vector3(1.3, -0.55, -0.7), 7, 0.36, 0.2, tint)
			for x in [-1.0, 1.0]:
				_capsule(_head, 0.08, 0.8, Vector3(x * 1.0, -0.2, 0.36), tint)
		17:
			kit.ball(_head, 0.5, Vector3(0, 1.38, -0.15), tint, 0.85)
			var tie := TorusMesh.new()
			tie.inner_radius = 0.26
			tie.outer_radius = 0.42
			kit.put(_head, tie, Vector3(0, 1.06, -0.13), kit.mat(cloth))
			for x in [-1.0, 1.0]:
				_capsule(_head, 0.08, 0.9, Vector3(x * 1.0, -0.22, 0.36), tint)
		18:     # one braid over the shoulder
			_mane(-0.3, 0.7, tint)
			_string(Vector3(1.0, -0.35, 0.3), Vector3(0.82, -1.65, 0.5), 7, 0.27, 0.17, tint)
			kit.ball(_head, 0.14, Vector3(0.81, -1.68, 0.5), cloth)
			kit.ball(_head, 0.13, Vector3(0.8, -1.86, 0.5), tint)
		19:
			for x in [-1.0, 1.0]:
				_string(Vector3(x * 1.05, -0.3, 0.15), Vector3(x * 1.0, -1.5, 0.35), 7, 0.25, 0.16, tint)
				kit.ball(_head, 0.14, Vector3(x * 1.0, -1.54, 0.35), cloth)
				kit.ball(_head, 0.13, Vector3(x * 1.0, -1.72, 0.35), tint)
		20:     # long curls
			_mane(-0.6, 1.1, tint)
			for x in [-1.0, 1.0]:
				_string(Vector3(x * 1.05, 0.3, 0.1), Vector3(x * 1.02, -1.3, 0.28), 8, 0.28, 0.25, tint, 0.09)
				_string(Vector3(x * 0.85, 0.5, -0.5), Vector3(x * 0.85, -1.4, -0.45), 8, 0.32, 0.28, tint, 0.09)
		21:     # the top tied back, the rest down
			_mane(-0.75, 1.3, tint)
			for x in [-1.0, 1.0]:
				_capsule(_head, 0.17, 1.6, Vector3(x * 0.98, -0.66, 0.1), tint)
				var bow := kit.cyl(_head, 0.24, 0.06, 0.36, Vector3.ZERO, cloth, 10)
				bow.position = Vector3(0.62 + x * 0.2, 0.98, 0.1)
				bow.rotation.z = x * PI / 2 - 0.5
			kit.ball(_head, 0.11, Vector3(0.62, 0.98, 0.14), cloth.darkened(0.2))
		23:     # waves to the jaw
			_mane(-0.38, 0.85, tint)
			for x in [-1.0, 1.0]:
				_string(Vector3(x * 0.99, 0.2, 0.28), Vector3(x * 0.92, -0.72, 0.22), 4, 0.24, 0.29, tint, 0.04)
		_:      # two bunches with bows
			for x in [-1.0, 1.0]:
				var bunch := kit.ball(_head, 0.44, Vector3(x * 1.32, -0.38, -0.15), tint, 1.7)
				bunch.rotation.z = x * 0.22
				for s in [-1.0, 1.0]:
					var bow := kit.cyl(_head, 0.2, 0.05, 0.3, Vector3.ZERO, cloth, 10)
					bow.position = Vector3(x * 1.13 + s * 0.17, 0.36, 0.14)
					bow.rotation.z = s * PI / 2
				kit.ball(_head, 0.1, Vector3(x * 1.13, 0.36, 0.16), cloth.darkened(0.2))

## A thin mask just above the skin that carries the painted features.
func _face_mask() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for j in n + 1:
		for i in n + 1:
			var x := lerpf(-0.86, 0.86, float(i) / n)
			var y := lerpf(0.60, -0.90, float(j) / n)
			var z := sqrt(maxf(1.0 - x * x - y * y, 0.0))
			var d := Vector3(x, y, z).normalized()
			st.set_normal(d)
			st.set_uv(Vector2(x * 0.5 + 0.5, 0.5 - y * 0.5))
			st.add_vertex(_shape(d) * 1.012)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for q in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(q)
	_face_vp = SubViewport.new()
	_face_vp.size = Vector2i(512, 512)
	_face_vp.transparent_bg = true
	_face_vp.msaa_2d = Viewport.MSAA_4X
	_face_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_face = Control.new()
	_face.draw.connect(func(): People.face(_face, Vector2(256, 262), 512.0 / 84.0, look, mood, kit.th.art, _shut))
	_face_vp.add_child(_face)
	add_child(_face_vp)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _face_vp.get_texture()
	var mask := kit.put(_head, st.commit(), Vector3.ZERO, m)
	mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _paint() -> void:
	_face.queue_redraw()
	_face_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

# --- cubes -----------------------------------------------------------------------------------------

## Turns the pixel sprite into a solid figure: every pixel becomes a row of cubes.
func _carve() -> void:
	var rows := People.BODY.duplicate()
	var hair := People.hair_rows(look.cut)
	for r in hair:
		rows[r] = hair[r]
	match mood:
		"happy":
			for r in [7, 9]:
				rows[r] = rows[r].replace("E", "S").replace("W", "S")
			rows[8] = rows[8].replace("W", "E")
			rows[10] = rows[10].substr(0, 7) + "MM" + rows[10].substr(9)
		"wow":
			rows[9] = rows[9].substr(0, 7) + "MM" + rows[9].substr(9)
			rows[10] = rows[10].substr(0, 7) + "MM" + rows[10].substr(9)
		"sad":
			rows[7] = rows[7].replace("E", "S")
			rows[10] = rows[10].substr(0, 7) + "EE" + rows[10].substr(9)
	var pal := {"H": look.hair, "h": look.hair.darkened(0.2), "L": look.hair.lightened(0.45), "S": look.skin, "E": look.eye.darkened(0.5), "W": Color.WHITE,
		"P": Color("f79a9a"), "M": Color("a8323e"), "C": cloth, "c": cloth.darkened(0.25), "B": Color("7a4b32")}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in rows.size():
		for x in 16:
			var k: String = rows[y][x]
			if k == ".":
				continue
			if k == "K":     # outlines vanish in 3D, except where they fill a gap between parts
				var inside: bool = x > 0 and x < 15 and rows[y].substr(0, x).strip_edges().trim_prefix(".").replace(".", "").replace("K", "") != "" and rows[y].substr(x + 1).replace(".", "").replace("K", "") != ""
				if not inside or y > 16:
					continue
				k = "c" if y > 11 else "S"
			var off := (x - 7.5) / 8.0
			var deep := (4.6 if y < 12 else 2.4) * sqrt(maxf(1.0 - off * off * 0.9, 0.1)) * (1.0 if y > 1 else 0.8)
			var at_p := Vector3((x - 7.5) * CUBE, (19.5 - y) * CUBE, 0)
			if y < 12 and not k in ["H", "h", "L", "C", "c"]:
				_cube(st, at_p + Vector3(0, 0, deep * 0.25 * CUBE), Vector3(CUBE, CUBE, deep * 0.5 * CUBE + 0.02), pal[k])
				_cube(st, at_p - Vector3(0, 0, deep * 0.25 * CUBE), Vector3(CUBE, CUBE, deep * 0.5 * CUBE), look.hair.darkened(0.1))
			else:
				# The fringe stands proud of the face
				var extra := 0.14 if y < 12 else 0.0
				_cube(st, at_p + Vector3(0, 0, extra / 2), Vector3(CUBE, CUBE, deep * CUBE + extra), pal[k])
	_cubes.mesh = st.commit()
	var m := StandardMaterial3D.new()
	kit.style(m)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_cubes.material_override = m

static func _cube(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	for axis in 3:
		for dir in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = dir
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = s[(axis + 1) % 3] / 2
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = s[(axis + 2) % 3] / 2 * dir
			var o: Vector3 = c + n * s / 2
			for p in [o - u - v, o + u + v, o + u - v, o - u - v, o - u + v, o + u + v]:
				st.set_color(col)
				st.set_normal(n)
				st.add_vertex(p)
