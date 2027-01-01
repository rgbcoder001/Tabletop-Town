extends RefCounted
## The 3D toy box: theme-aware materials plus every model on the board, built from
## rounded boxes, cylinders and spheres. All models stand on y = 0.
const People := preload("res://scripts/people.gd")
const Pixels := preload("res://scripts/pixels.gd")
const Worlds := preload("res://scripts/worlds.gd")
var th: Dictionary
var spinning: Array = []      # [node, axis, speed]: windmills, the lighthouse lamp
var _mats := {}
static var _meshes := {}      # only through _known() and _learn(): boards are built on a second thread
static var _lock := Mutex.new()
var _trees := []

func _init(theme: Dictionary) -> void:
	th = theme

# --- materials --------------------------------------------------------------------------

static func _known(key: String) -> Mesh:
	_lock.lock()
	var m: Mesh = _meshes.get(key)
	_lock.unlock()
	return m

static func _learn(key: String, m: Mesh) -> Mesh:
	_lock.lock()
	_meshes[key] = m
	_lock.unlock()
	return m

## A mesh that remembers its own shape. Asking the graphics card for it from a second thread costs a frame each time.
static func solid(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.set_meta("arrays", arr)
	return m

static func _arrays(m: Mesh) -> Array:
	_lock.lock()      # two boards can be under construction at once
	if not m.has_meta("arrays"):
		m.set_meta("arrays", _shape_of(m))
	var arr: Array = m.get_meta("arrays")
	_lock.unlock()
	return arr

## Corners, normals and triangles of Godot's simple shapes, worked out here for the same reason.
static func _shape_of(m: Mesh) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	if m is CylinderMesh:
		var k: int = m.radial_segments
		var slope: float = (m.bottom_radius - m.top_radius) / m.height
		for i in k + 1:
			var d := Vector3(sin(i * TAU / k), 0, cos(i * TAU / k))
			for top in 2:
				v.append(d * (m.top_radius if top else m.bottom_radius) + Vector3(0, m.height * (top - 0.5), 0))
				n.append((d + Vector3(0, slope, 0)).normalized())
			if i < k:
				idx.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
		for top in 2:
			var r: float = m.top_radius if top else m.bottom_radius
			if r < 0.02 or not (m.cap_top if top else m.cap_bottom):
				continue
			var o := v.size()
			for i in k:
				v.append(Vector3(sin(i * TAU / k) * r, m.height * (top - 0.5), cos(i * TAU / k) * r))
				n.append(Vector3(0, top * 2 - 1, 0))
			for i in range(1, k - 1):
				idx.append_array([o, o + i + 1, o + i] if top else [o, o + i, o + i + 1])
	elif m is SphereMesh and not m.is_hemisphere:
		var k: int = m.radial_segments
		var rows: int = m.rings + 1
		for a in rows + 1:
			for i in k + 1:
				var d := Vector3(sin(a * PI / rows) * sin(i * TAU / k), cos(a * PI / rows), sin(a * PI / rows) * cos(i * TAU / k))
				v.append(d * Vector3(m.radius, m.height / 2, m.radius))
				n.append((d / Vector3(m.radius, m.height / 2, m.radius)).normalized())
		for a in rows:
			for i in k:
				var q := a * (k + 1) + i
				idx.append_array([q, q + k + 1, q + 1, q + 1, q + k + 1, q + k + 2])
		idx.reverse()
	elif m is PrismMesh and m.left_to_right == 0.5:
		var s: Vector3 = m.size / 2
		var f := [Vector3(-s.x, -s.y, s.z), Vector3(s.x, -s.y, s.z), Vector3(0, s.y, s.z)]
		var b := f.map(func(p): return p - Vector3(0, 0, s.z * 2))
		for face in [[f[0], f[2], f[1]], [b[1], b[2], b[0]], [f[1], f[2], b[2], b[1]], [b[0], b[2], f[2], f[0]], [f[0], f[1], b[1], b[0]]]:
			var o := v.size()
			var up: Vector3 = (face[2] - face[0]).cross(face[1] - face[0]).normalized()
			for p in face:
				v.append(p)
				n.append(up)
			for i in range(1, face.size() - 1):
				idx.append_array([o, o + i, o + i + 1])
	else:
		return m.surface_get_arrays(0)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_INDEX] = idx
	return out

## Joins everything under `root` that never moves into a few large meshes, one per material and area.
## Nodes in `moving`, and all they contain, stay as they are. Far fewer things to draw, same picture.
static func combine(root: Node3D, moving: Array, area := 27.0) -> void:
	var stay := {}
	for n in moving:
		stay[n] = true
	var groups := {}
	var todo := [[root, Transform3D()]]
	while not todo.is_empty():
		var q: Array = todo.pop_back()
		for n in q[0].get_children():
			if stay.has(n) or not n is Node3D or not n.visible:
				continue
			var at: Transform3D = q[1] * n.transform
			if n.get_child_count() > 0:
				todo.append([n, at])
			if n.get_class() != "MeshInstance3D" or n.get_script() or n.mesh.get_surface_count() != 1 or at.basis.determinant() <= 0.0:
				continue
			var m := n.material_override as StandardMaterial3D
			if m == null or m.vertex_color_use_as_albedo or m.albedo_texture and not m.uv1_triplanar:      # these need more than a shape
				continue
			var mid: Vector3 = at.origin if n.mesh is PrimitiveMesh else at * n.mesh.get_aabb().get_center()
			var key := [m, n.cast_shadow, roundi(mid.x / area), roundi(mid.z / area)]
			if not groups.has(key):
				groups[key] = []
			groups[key].append([n, at])
	var shapes := {}
	for key in groups:
		if groups[key].size() < 2:
			continue
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var idx := PackedVector3Array()      # corner numbers, three to a vector: whole arrays shift at once that way
		for q in groups[key]:
			var mesh: Mesh = q[0].mesh
			if not shapes.has(mesh):
				var arr := _arrays(mesh)
				var order = arr[Mesh.ARRAY_INDEX]
				if order == null or order.is_empty():
					order = PackedInt32Array(range(arr[Mesh.ARRAY_VERTEX].size()))
				shapes[mesh] = [arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], PackedFloat32Array(Array(order)).to_byte_array().to_vector3_array()]
			var s: Array = shapes[mesh]
			var at: Transform3D = q[1]
			idx.append_array(Transform3D(Basis(), Vector3.ONE * v.size()) * (s[2] as PackedVector3Array))
			v.append_array(at * (s[0] as PackedVector3Array))
			nn.append_array(Transform3D(at.basis.inverse().transposed().orthonormalized() if at.basis.is_conformal() else at.basis.inverse().transposed(), Vector3.ZERO) * (s[1] as PackedVector3Array))
			if q[0].get_child_count() > 0:
				q[0].mesh = null
			else:
				q[0].free()
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = nn
		out[Mesh.ARRAY_INDEX] = PackedInt32Array(Array(idx.to_byte_array().to_float32_array()))
		var one := ArrayMesh.new()
		one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		var all := MeshInstance3D.new()
		all.mesh = one
		all.material_override = key[0]
		all.cast_shadow = key[1]
		root.add_child(all)

func mat(col: Color, glow := 0.0, outline := true) -> StandardMaterial3D:
	var key := "%s %.1f %s" % [col.to_html(), glow, outline]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	style(m, outline)
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m

## How light falls on things in this theme.
func style(m: StandardMaterial3D, outline := true) -> void:
	match th.art:
		"retro":
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_TOON
			m.roughness = 0.35
			if outline:
				m.next_pass = ink()
		"modern":
			m.roughness = 0.6
			m.rim_enabled = true
			m.rim = 0.35
			m.rim_tint = 0.6
		"pixel":
			m.roughness = 1.0
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		"sprite":
			m.roughness = 1.0
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		"hd2d":  # every surface is pixelled, but real light falls on it
			m.roughness = 0.85
			m.metallic_specular = 0.25
			m.albedo_texture = Pixels.grain()
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.62
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_:       # glossy molded plastic
			m.roughness = 0.38
			m.clearcoat_enabled = true
			m.clearcoat = 0.35
			m.clearcoat_roughness = 0.25

func ink() -> StandardMaterial3D:
	if not _mats.has("ink"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = th.ink
		m.cull_mode = BaseMaterial3D.CULL_FRONT
		m.grow = true
		m.grow_amount = 0.055
		_mats["ink"] = m
	return _mats["ink"]

# --- shapes -------------------------------------------------------------------------------

func put(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	parent.add_child(n)
	return n

## A box with soft edges. pos is the middle of its underside.
func box(parent: Node3D, s: Vector3, pos: Vector3, col: Color, r := 0.1, glow := 0.0) -> MeshInstance3D:
	return put(parent, round_box(s, r), pos + Vector3(0, s.y / 2, 0), mat(col, glow))

func cyl(parent: Node3D, bottom: float, top: float, h: float, pos: Vector3, col: Color, sides := 20, glow := 0.0) -> MeshInstance3D:
	var key := "c%.2f %.2f %.2f %d" % [bottom, top, h, sides]
	var was := _known(key)
	if not was:
		var c := CylinderMesh.new()
		c.bottom_radius = bottom
		c.top_radius = top
		c.height = h
		c.radial_segments = sides
		c.rings = 1
		was = _learn(key, c)
	return put(parent, was, pos + Vector3(0, h / 2, 0), mat(col, glow))

func ball(parent: Node3D, r: float, pos: Vector3, col: Color, squash := 1.0, glow := 0.0) -> MeshInstance3D:
	var key := "s%.2f %.2f" % [r, squash]
	var was := _known(key)
	if not was:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2 * squash
		s.radial_segments = 20
		s.rings = 10
		was = _learn(key, s)
	return put(parent, was, pos, mat(col, glow))

func roof(parent: Node3D, s: Vector3, pos: Vector3, col: Color, turn := 0.0) -> MeshInstance3D:
	var key := "r%v" % s
	var was := _known(key)
	if not was:
		var p := PrismMesh.new()
		p.size = s
		was = _learn(key, p)
	var n := put(parent, was, pos + Vector3(0, s.y / 2, 0), mat(col))
	n.rotation.y = turn
	return n

## Eight rounded corners stretched apart, so every face stays flat.
static func round_box(s: Vector3, r: float) -> ArrayMesh:
	r = minf(r, minf(s.x, minf(s.y, s.z)) * 0.5)
	var key := "b%v %.2f" % [s, r]
	var was := _known(key)
	if was:
		return was
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var idx := PackedInt32Array()
	var in_half := s / 2 - Vector3(r, r, r)
	var n := 3
	var wide := 4 * (n + 1)
	for hemi in 2:
		for a in n + 1:
			var lat := PI / 2 - (hemi * (PI / 2) + a * PI / 2 / n)
			for q in 4:
				for b in n + 1:
					var lon := q * PI / 2 + b * PI / 2 / n
					var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
					var side := Vector3([1, -1, -1, 1][q], 1 if hemi == 0 else -1, [1, 1, -1, -1][q])
					v.append(in_half * side + d * r)
					nn.append(d)
	for row in 2 * (n + 1) - 1:
		for k in wide:
			var a := row * wide + k
			var b := row * wide + (k + 1) % wide
			idx.append_array([a, b, a + wide, b, b + wide, a + wide])
	for cap in 2:
		var o := 0 if cap == 0 else (2 * n + 1) * wide
		var c := [o, o + n + 1, o + 2 * (n + 1), o + 3 * (n + 1)]
		idx.append_array([c[0], c[2], c[1], c[0], c[3], c[2]] if cap == 0 else [c[0], c[1], c[2], c[0], c[2], c[3]])
	idx.reverse()      # Godot draws clockwise triangles
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = idx
	return _learn(key, solid(arr))

func sign_text(parent: Node3D, text: String, pos: Vector3, px: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = px / 64.0
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	parent.add_child(l)
	return l

# --- buildings ------------------------------------------------------------------------------

func house(parent: Node3D, s: float, wall: Color, top: Color) -> Node3D:
	if th.get("world", "life") != "life":
		return Worlds.house(self, parent, s, wall, top)
	var n := Node3D.new()
	parent.add_child(n)
	box(n, Vector3(1.7, 1.15, 1.35), Vector3.ZERO, wall)
	roof(n, Vector3(2.1, 0.95, 1.7), Vector3(0, 1.1, 0), top)
	box(n, Vector3(0.28, 0.8, 0.28), Vector3(0.5, 1.4, -0.2), wall.darkened(0.25), 0.04)
	box(n, Vector3(0.34, 0.62, 0.08), Vector3(0, 0, 0.67), top.darkened(0.35), 0.03)
	for x in [-0.52, 0.52]:
		box(n, Vector3(0.34, 0.34, 0.08), Vector3(x, 0.48, 0.67), Color("ffe9a0"), 0.03, 0.5)
	n.scale = Vector3.ONE * s
	return n

## The building beside each stop sign.
func stop_building(parent: Node3D, kind: String) -> Node3D:
	if th.get("world", "life") != "life":
		return Worlds.stop_building(self, parent, kind)
	var n := Node3D.new()
	parent.add_child(n)
	var cream := Color("fff3dc")
	match kind:
		"grad":
			var brick := Color("c96a4a")
			box(n, Vector3(5.0, 2.0, 2.2), Vector3.ZERO, brick)
			for x in [-1.9, 1.9]:
				roof(n, Vector3(1.9, 1.0, 2.6), Vector3(x, 1.95, 0), Color("6b4a8a"))
			box(n, Vector3(1.5, 3.6, 1.7), Vector3(0, 0, 0.35), brick.lightened(0.12))
			cyl(n, 1.15, 0.0, 1.5, Vector3(0, 3.55, 0.35), Color("6b4a8a"), 4).rotation.y = PI / 4
			cyl(n, 0.48, 0.48, 0.1, Vector3(0, 2.85, 1.2), cream).rotation.x = PI / 2
			for i in 4:
				cyl(n, 0.12, 0.12, 1.5, Vector3(-0.75 + i * 0.5, 0, 1.5), cream, 10)
			box(n, Vector3(2.1, 0.25, 0.8), Vector3(0, 1.5, 1.4), cream, 0.05)
			for x in [-1.9, -1.15, 1.15, 1.9]:
				box(n, Vector3(0.38, 0.6, 0.08), Vector3(x, 0.8, 1.1), Color("ffe9a0"), 0.03, 0.5)
			# A mortarboard hat the size of a car
			var hat := Node3D.new()
			hat.position = Vector3(3.5, 0, 1.6)
			n.add_child(hat)
			cyl(hat, 0.5, 0.55, 0.5, Vector3.ZERO, Color("2c3154"))
			var board := box(hat, Vector3(1.5, 0.1, 1.5), Vector3(0, 0.5, 0), Color("2c3154"), 0.04)
			board.rotation.y = 0.5
			ball(hat, 0.14, Vector3(0, 0.66, 0), Color("ffd24d"))
		"wedding":
			box(n, Vector3(2.4, 1.9, 3.2), Vector3.ZERO, Color("fffaf4"))
			roof(n, Vector3(2.9, 1.5, 3.6), Vector3(0, 1.85, 0), Color("e8839f"))
			box(n, Vector3(1.1, 3.3, 1.1), Vector3(0, 0, 1.6), Color("fffaf4"))
			cyl(n, 0.9, 0.0, 1.9, Vector3(0, 3.25, 1.6), Color("e8839f"), 4).rotation.y = PI / 4
			box(n, Vector3(0.6, 1.1, 0.1), Vector3(0, 0, 2.15), Color("9a5b3c"), 0.04)
			cyl(n, 0.3, 0.3, 0.1, Vector3(0, 2.3, 2.12), Color("ffd24d"), 16, 0.4).rotation.x = PI / 2
			var arch := Node3D.new()      # flower arch
			arch.position = Vector3(2.9, 0, 1.6)
			n.add_child(arch)
			for i in 13:
				var a := PI * i / 12.0
				ball(arch, 0.27, Vector3(cos(a) * 1.1, 0.9 + sin(a) * 1.1, 0), Color("ff8fb8") if i % 2 else Color("fff6fa"))
			for x in [-1.1, 1.1]:
				cyl(arch, 0.1, 0.1, 0.9, Vector3(x, 0, 0), Color("fff6fa"), 8)
		"promote":      # an office tower with a gold star on the roof
			for q in [[-1.3, 2.6, 1.7], [0.6, 4.2, 2.0]]:
				box(n, Vector3(q[2], q[1], 1.7), Vector3(q[0], 0, 0), Color("7f93dd"), 0.1)
				for y in int(q[1] / 0.75):
					for x in [-0.45, 0.0, 0.45]:
						box(n, Vector3(0.32, 0.42, 0.08), Vector3(q[0] + x, 0.35 + y * 0.75, 0.84), Color("ffe9a0"), 0.03, 0.5)
			for i in 5:
				var ray := cyl(n, 0.24, 0.0, 0.8, Vector3.ZERO, Color("ffd24d"), 4, 0.6)
				var a := i * TAU / 5 + PI / 2
				ray.position = Vector3(0.6 + cos(a) * 0.42, 5.1 + sin(a) * 0.42, 0)
				ray.rotation.z = a - PI / 2
			ball(n, 0.34, Vector3(0.6, 5.1, 0), Color("ffd24d"), 1.0, 0.6)
			for x in [-2.5, 2.3]:
				palm(n, Vector3(x, 0, 1.3), 0.8)
		"cross":
			box(n, Vector3(4.4, 1.5, 2.1), Vector3.ZERO, Color("dfe8f2"), 0.35)
			box(n, Vector3(4.6, 0.3, 2.3), Vector3(0, 1.35, 0), Color("e0453a"), 0.14)
			box(n, Vector3(4.5, 0.22, 2.2), Vector3(0, 0.28, 0), Color("e0453a"), 0.1)
			for i in 4:
				box(n, Vector3(0.75, 0.6, 0.1), Vector3(-1.5 + i * 1.0, 0.65, 1.04), Color("9be8f2"), 0.05, 0.4)
			cyl(n, 0.12, 0.12, 3.6, Vector3(1.9, 0, 1.3), Color("8d98b5"), 10)
			box(n, Vector3(2.3, 0.85, 0.3), Vector3(1.5, 3.0, 1.3), Color("2c3154"), 0.12)
			sign_text(n, "DINER", Vector3(1.5, 3.42, 1.47), 0.62, Color("ffd24d"))
			cyl(n, 0.34, 0.5, 0.7, Vector3(-1.4, 1.6, 0), Color("c98a55"), 14)       # a pie
			ball(n, 0.52, Vector3(-1.4, 2.3, 0), Color("ffe0a8"), 0.5)
		_:
			box(n, Vector3(3.6, 1.7, 2.4), Vector3.ZERO, cream)
			box(n, Vector3(1.9, 1.3, 1.9), Vector3(-0.5, 1.6, -0.1), cream)
			roof(n, Vector3(2.4, 1.0, 2.3), Vector3(-0.5, 2.85, -0.1), Color("3f86a8"))
			roof(n, Vector3(1.9, 0.8, 2.8), Vector3(1.25, 1.65, 0), Color("3f86a8"))
			box(n, Vector3(3.9, 0.16, 1.3), Vector3(0, 0, 1.7), Color("c98a55"), 0.05)
			for x in [-1.1, 0.0, 1.1]:
				box(n, Vector3(0.5, 0.65, 0.08), Vector3(x, 0.6, 1.2), Color("ffe9a0"), 0.03, 0.7)
			for x in [-2.6, 2.7]:
				palm(n, Vector3(x, 0, 1.2), 1.0)
			cyl(n, 0.06, 0.06, 1.5, Vector3(1.3, 0, 2.9), cream, 8)
			cyl(n, 1.0, 0.05, 0.5, Vector3(1.3, 1.4, 2.9), Color("ff6b57"), 10)
	return n

func palm(parent: Node3D, pos: Vector3, s: float) -> void:
	for i in 5:
		cyl(parent, 0.15 * s, 0.11 * s, 0.5 * s, pos + Vector3(i * i * 0.025, i * 0.45, 0) * s, Color("b98a5a"), 8)
	for i in 7:
		var leaf := box(parent, Vector3(1.25, 0.07, 0.34) * s, Vector3.ZERO, Color("3fa866"), 0.03)
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 7)
		leaf.basis = Basis(Vector3.UP, i * TAU / 7) * Basis(Vector3.BACK, -0.5)
		leaf.position = pos + Vector3(0.4, 2.25, 0) * s + d * 0.55 * s + Vector3(0, -0.22 * s, 0)

## The ten neighborhoods' landmarks.
func landmark(parent: Node3D, kind: String) -> Node3D:
	var far := Worlds.landmark(self, parent, kind)
	if far:
		return far
	var n := Node3D.new()
	parent.add_child(n)
	var cream := Color("fff3dc")
	var wood := Color("a8714a")
	var red := Color("e4574c")
	match kind:
		"harbor":
			cyl(n, 2.9, 2.9, 0.12, Vector3(0, 0, 0), Color("4fb3d9"), 28)
			cyl(n, 3.15, 3.15, 0.08, Vector3(0, 0, 0), Color("f2dca0"), 28)
			box(n, Vector3(0.6, 0.3, 3.0), Vector3(-1.9, 0.05, 1.2), wood, 0.05)
			for q in [[-0.5, -0.9, red], [0.9, 0.3, cream], [0.0, 1.5, Color("35538f")]]:
				var b := Node3D.new()
				b.position = Vector3(q[0], 0.1, q[1])
				b.rotation.y = q[0] * 0.5
				n.add_child(b)
				box(b, Vector3(1.5, 0.4, 0.65), Vector3.ZERO, q[2], 0.19)
				cyl(b, 0.05, 0.05, 2.0, Vector3(0, 0.3, 0), wood, 6)
				var sail := roof(b, Vector3(1.1, 1.5, 0.06), Vector3(0.05, 0.6, 0), Color.WHITE if q[2] != cream else red)
				sail.scale.x = 0.8
		"towers":
			for q in [[-1.7, 0.3, 2.6], [-0.6, -0.5, 4.2], [0.6, 0.2, 5.4], [1.7, -0.3, 3.4], [0.0, 1.3, 1.8]]:
				var c := Color("c9784f").lightened(q[2] * 0.05)
				box(n, Vector3(1.05, q[2], 1.05), Vector3(q[0], 0, q[1]), c)
				for y in int(q[2] / 0.55) - 1:
					for x in [-0.25, 0.25]:
						box(n, Vector3(0.26, 0.28, 0.06), Vector3(q[0] + x, 0.4 + y * 0.55, q[1] + 0.52), Color("ffe08a"), 0.02, 0.6)
				cyl(n, 0.5, 0.35, 0.25, Vector3(q[0], q[2] - 0.05, q[1]), Color("6fb8a8"), 12)
		"windmill":
			for q in [[-1.3, 0.3, 0.85], [1.3, -0.3, 1.15]]:
				var s: float = q[2]
				var b := Node3D.new()
				b.position = Vector3(q[0], 0, q[1])
				b.scale = Vector3.ONE * s
				n.add_child(b)
				cyl(b, 0.95, 0.6, 2.8, Vector3.ZERO, cream, 10)
				cyl(b, 0.78, 0.0, 0.8, Vector3(0, 2.75, 0), red, 10)
				box(b, Vector3(0.45, 0.8, 0.1), Vector3(0, 0, 0.9), wood, 0.03)
				var hub := Node3D.new()
				hub.position = Vector3(0, 2.6, 0.85)
				b.add_child(hub)
				ball(hub, 0.17, Vector3.ZERO, wood)
				for i in 4:
					var arm := Node3D.new()
					arm.rotation.z = i * PI / 2
					hub.add_child(arm)
					box(arm, Vector3(0.09, 1.9, 0.07), Vector3.ZERO, wood, 0.02)
					box(arm, Vector3(0.5, 1.4, 0.04), Vector3(0.24, 0.45, 0), red if i % 2 else Color.WHITE, 0.02)
				spinning.append([hub, Vector3.BACK, 0.9])
		"lantern":
			for i in 3:
				var x := -1.9 + i * 1.9
				box(n, Vector3(1.5, 1.0, 1.1), Vector3(x, 0, 0), Color("8a5aa8"))
				roof(n, Vector3(1.9, 0.6, 1.6), Vector3(x, 1.35, 0), [red, Color("ffc145"), Color("2fb0a5")][i])
				for s in [-0.65, 0.65]:
					cyl(n, 0.06, 0.06, 1.4, Vector3(x + s, 0, 0.6), wood, 6)
			for side in [-2.9, 2.9]:
				cyl(n, 0.09, 0.09, 3.1, Vector3(side, 0, 0.9), wood, 8)
			for i in 9:
				var k := i / 8.0
				ball(n, 0.26, Vector3(lerpf(-2.8, 2.8, k), 2.9 - sin(k * PI) * 0.8, 0.9), Color("ffb347") if i % 2 else Color("ff6f5a"), 1.0, 1.6)
		"dome":
			cyl(n, 1.9, 1.9, 1.5, Vector3.ZERO, cream, 28)
			cyl(n, 2.05, 2.05, 0.2, Vector3(0, 1.4, 0), Color("c9d2e8"), 28)
			ball(n, 1.85, Vector3(0, 1.5, 0), Color("6a8fe0"))
			var tube := cyl(n, 0.34, 0.42, 2.6, Vector3.ZERO, Color("2c3154"), 14)
			tube.position = Vector3(0.7, 3.2, 0.7)
			tube.rotation = Vector3(0.6, 0.0, -0.7)
			box(n, Vector3(0.7, 1.0, 0.12), Vector3(0, 0, 1.87), wood, 0.05)
		"cactus":
			for q in [[-1.5, 0.3, 0.8], [0.1, -0.2, 1.3], [1.6, 0.5, 0.7]]:
				var s: float = q[2]
				var b := Node3D.new()
				b.position = Vector3(q[0], 0, q[1])
				b.scale = Vector3.ONE * s
				n.add_child(b)
				var g := Color("2f9c63")
				box(b, Vector3(0.6, 2.7, 0.6), Vector3.ZERO, g, 0.28)
				for d in [-1, 1]:
					box(b, Vector3(0.75, 0.38, 0.38), Vector3(d * 0.5, 1.0 + d * 0.2, 0), g, 0.18)
					box(b, Vector3(0.38, 0.95, 0.38), Vector3(d * 0.82, 1.05 + d * 0.2, 0), g, 0.18)
				ball(b, 0.2, Vector3(0, 2.75, 0), Color("ff6f9d"))
			ball(n, 0.55, Vector3(0.9, 0.2, 1.4), Color("d79a5b"), 0.7)
			ball(n, 0.35, Vector3(-0.6, 0.15, 1.5), Color("c9874a"), 0.7)
		"pines":
			for q in [[-1.6, 0.4, 1.0], [-0.4, -0.5, 1.5], [0.9, 0.3, 1.2], [2.0, -0.3, 0.85], [0.1, 1.3, 0.8]]:
				var s: float = q[2]
				var p := Vector3(q[0], 0, q[1])
				cyl(n, 0.16 * s, 0.14 * s, 0.6 * s, p, wood, 8)
				for k in 3:
					cyl(n, (0.95 - k * 0.22) * s, 0.02, 1.15 * s, p + Vector3(0, 0.45 + k * 0.68, 0) * s, Color("1f7a5a").lightened(k * 0.1), 10)
		"billboard":
			for x in [-1.5, 1.5]:
				cyl(n, 0.13, 0.13, 2.0, Vector3(x, 0, 0), Color("5b6688"), 8)
			box(n, Vector3(4.4, 2.3, 0.3), Vector3(0, 1.7, 0), Color("2c3154"), 0.1)
			box(n, Vector3(4.0, 1.9, 0.1), Vector3(0, 1.9, 0.16), Color("ff7d66"), 0.04)
			sign_text(n, "WISH YOU", Vector3(0, 3.25, 0.24), 0.55, cream)
			sign_text(n, "WERE HERE", Vector3(0, 2.55, 0.24), 0.55, Color("ffe14d"))
			for x in [-1.4, 0.0, 1.4]:
				ball(n, 0.15, Vector3(x, 4.1, 0.3), Color("fff2b0"), 1.0, 1.5)
		"orchard":
			for q in [[-1.7, 0.2, 0.9], [0, -0.5, 1.25], [1.7, 0.3, 0.95], [-0.5, 1.4, 0.7]]:
				var s: float = q[2]
				var p := Vector3(q[0], 0, q[1])
				cyl(n, 0.2 * s, 0.15 * s, 1.1 * s, p, wood, 8)
				ball(n, 0.95 * s, p + Vector3(0, 1.6 * s, 0), Color("4fae62"))
				for i in 9:
					var d := Vector3(sin(i * 2.4) * cos(i * 0.9), sin(i * 1.7) * 0.7, absf(cos(i * 2.4))).normalized()
					ball(n, 0.13 * s, p + Vector3(0, 1.6 * s, 0) + d * 0.93 * s, Color("ff4f45"))
		"lighthouse":
			cyl(n, 1.9, 1.5, 0.6, Vector3.ZERO, Color("9aa3b5"), 9)
			for i in 5:
				cyl(n, 0.95 - i * 0.1, 0.86 - i * 0.1, 0.9, Vector3(0, 0.5 + i * 0.88, 0), red if i % 2 else Color("fffaf0"), 20)
			cyl(n, 0.75, 0.75, 0.14, Vector3(0, 4.9, 0), Color("2c3154"), 20)
			cyl(n, 0.4, 0.4, 0.65, Vector3(0, 5.0, 0), Color("fff0a0"), 14, 2.5)
			cyl(n, 0.62, 0.0, 0.6, Vector3(0, 5.6, 0), red, 16)
			var lamp := Node3D.new()
			lamp.position.y = 5.3
			n.add_child(lamp)
			var spot := SpotLight3D.new()
			spot.spot_range = 18
			spot.spot_angle = 22
			spot.light_energy = 6
			spot.light_color = Color("fff0b0")
			spot.rotation.x = -0.35
			lamp.add_child(spot)
			spinning.append([lamp, Vector3.UP, 0.8])
	return n

# --- pieces ------------------------------------------------------------------------------------

## A peg person: round head, hair and a body in their color.
func peg(parent: Node3D, pos: Vector3, look: Dictionary, cloth: Color, s := 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	cyl(n, 0.17, 0.11, 0.38, Vector3.ZERO, cloth, 12)
	ball(n, 0.19, Vector3(0, 0.5, 0), look.skin)
	if look.cut == 10:
		ball(n, 0.27, Vector3(-0.09, 0.6, 0), look.hair)
	elif look.cut != 12:
		ball(n, 0.205, Vector3(-0.045, 0.555, 0), look.hair, 0.82)
	if look.cut in [1, 11, 13, 14, 18, 19, 20, 21]:      # long hair down the back
		ball(n, 0.16, Vector3(-0.13, 0.37, 0), look.hair, 1.4)
	elif look.cut in [9, 16, 17]:
		ball(n, 0.09, Vector3(-0.12, 0.76, 0), look.hair)
	for z in [-0.07, 0.07]:
		ball(n, 0.028, Vector3(0.178, 0.5, z), Color("20223c"))
	return n

## An open-top car facing +x with room for six. A different body for each theme.
func car(parent: Node3D, col: Color) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var dark := Color("23253d")
	var chrome := Color("e8ecf5")
	if th.get("world", "life") == "life":
		match th.art:
			"retro":      # long-nosed wedge with a spoiler
				box(n, Vector3(2.5, 0.34, 1.06), Vector3(0, 0.2, 0), col, 0.13)
				box(n, Vector3(1.0, 0.18, 0.94), Vector3(0.72, 0.5, 0), col, 0.08)
				box(n, Vector3(0.3, 0.05, 1.08), Vector3(-1.15, 0.84, 0), col.darkened(0.3), 0.02)
				for z in [-0.4, 0.4]:
					box(n, Vector3(0.08, 0.32, 0.08), Vector3(-1.15, 0.53, z), dark, 0.02)
				box(n, Vector3(2.52, 0.07, 1.08), Vector3(0, 0.33, 0), Color.WHITE, 0.03)
			"modern":     # a round pastel bubble
				box(n, Vector3(2.15, 0.52, 1.12), Vector3(0, 0.2, 0), col.lightened(0.1), 0.25)
				box(n, Vector3(2.2, 0.24, 1.16), Vector3(0, 0.2, 0), Color("fdfeff"), 0.11)
				box(n, Vector3(0.62, 0.3, 1.04), Vector3(0.7, 0.48, 0), col.lightened(0.1), 0.15)
			_:            # a station wagon with fins and luggage
				box(n, Vector3(2.35, 0.44, 1.1), Vector3(0, 0.2, 0), col, 0.15)
				box(n, Vector3(0.78, 0.2, 1.0), Vector3(0.74, 0.55, 0), col, 0.09)
				box(n, Vector3(2.1, 0.1, 1.14), Vector3(0, 0.34, 0), Color.WHITE, 0.04)
				for z in [-0.49, 0.49]:
					box(n, Vector3(0.6, 0.3, 0.1), Vector3(-0.9, 0.52, z), col.darkened(0.12), 0.05)
				box(n, Vector3(0.24, 0.32, 0.6), Vector3(-1.13, 0.5, 0), Color("a8714a"), 0.06)
		box(n, Vector3(1.35, 0.06, 0.84), Vector3(-0.28, 0.6 if th.art != "retro" else 0.5, 0), dark, 0.02)
		var glass := box(n, Vector3(0.05, 0.36, 0.94), Vector3(0.4, 0.66, 0), Color("bfeaff"), 0.02)
		glass.rotation.z = 0.35
		for z in [-0.34, 0.34]:
			ball(n, 0.1, Vector3(1.12 if th.art != "modern" else 1.03, 0.46, z), Color("fff2b0"), 1.0, 1.2)
		box(n, Vector3(0.12, 0.12, 1.02), Vector3(1.2 if th.art == "retro" else 1.12, 0.17, 0), chrome, 0.05)
	else:
		n.set_meta("seat", Worlds.car(self, n, col))
	var wheels := []
	for x in [-0.74, 0.74]:
		for z in [-0.53, 0.53]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.27, z)
			n.add_child(w)
			var tire := cyl(w, 0.27, 0.27, 0.2, Vector3.ZERO, dark, 16)
			tire.position = Vector3.ZERO
			tire.rotation.x = PI / 2
			var cap := cyl(w, 0.15, 0.15, 0.23, Vector3.ZERO, chrome, 14)
			cap.position = Vector3.ZERO
			cap.rotation.x = PI / 2
			box(w, Vector3(0.22, 0.05, 0.25), Vector3(0, -0.025, 0), dark, 0.01)
			wheels.append(w)
	n.set_meta("wheels", wheels)
	var seats := Node3D.new()
	seats.name = "Seats"
	n.add_child(seats)
	return n

## Puts the driver, partner and children in their seats.
func fill_seats(car_node: Node3D, p: Dictionary) -> void:
	var seats: Node3D = car_node.get_node("Seats")
	for c in seats.get_children():
		seats.remove_child(c)
		c.queue_free()
	var y: float = car_node.get_meta("seat", 0.52 if th.art == "retro" else 0.62)
	peg(seats, Vector3(0.16, y, -0.22), People.of(p), p.color.lightened(0.25))
	if p.get("married", false):
		peg(seats, Vector3(0.16, y, 0.22), People.partner(p), Color("fff6ee"))
	for i in mini(p.get("kids", 0), 4):
		peg(seats, Vector3(-0.28 - 0.42 * (i / 2), y, -0.22 + 0.44 * (i % 2)), People.child(p, i), [Color("ffd24d"), Color("7fd0e8"), Color("ff9fc0"), Color("9fe08a")][i], 0.78)

## One tree per theme, as a single mesh so hundreds can be drawn at once.
func tree_meshes() -> Array:
	if _trees.is_empty():
		_trees = _tree_meshes()
	return _trees

func _tree_meshes() -> Array:
	var out := []
	if th.sprites:
		for kind in 2:
			var flat := ArrayMesh.new()
			var pics := Pixels.tree(kind)
			for i in 2:
				var q := QuadMesh.new()
				q.size = Vector2(1.9, 2.375)
				q.center_offset = Vector3(0, 1.14, 0.0 if i == 0 else 0.03)
				var m := StandardMaterial3D.new()
				m.albedo_texture = pics[i]
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
				m.billboard_keep_scale = true
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if th.art == "sprite" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
				m.roughness = 1.0
				m.backlight_enabled = th.art == "hd2d"
				m.backlight = Color(0.35, 0.3, 0.2)
				m.vertex_color_use_as_albedo = i == 1
				m.vertex_color_is_srgb = true
				_merge(flat, [[q, Vector3.ZERO]], m)
			out.append(flat)
		return out
	for kind in 2:
		var st := ArrayMesh.new()
		var trunk := CylinderMesh.new()
		trunk.bottom_radius = 0.14
		trunk.top_radius = 0.1
		trunk.height = 0.7
		trunk.radial_segments = 8
		_merge(st, [[trunk, Vector3(0, 0.35, 0)]], mat(Color("8a5f3c") if th.art != "modern" else Color("8d7a98")))
		var parts := []
		if th.art == "pixel":
			for q in ([[Vector3(1.3, 0.55, 1.3), 0.6], [Vector3(1.6, 0.6, 1.6), 1.05], [Vector3(0.9, 0.5, 0.9), 1.6]] if kind == 0 else [[Vector3(1.4, 0.5, 1.4), 0.5], [Vector3(1.05, 0.5, 1.05), 0.95], [Vector3(0.7, 0.5, 0.7), 1.4], [Vector3(0.3, 0.45, 0.3), 1.85]]):
				parts.append([round_box(q[0], 0.06), Vector3(0, q[1] + q[0].y / 2, 0)])
		elif kind == 0 and th.art != "retro" or kind == 1 and th.art == "modern":
			for q in [[0.62, Vector3(0, 1.25, 0)], [0.45, Vector3(0.42, 1.0, 0.1)], [0.45, Vector3(-0.4, 1.02, -0.1)], [0.4, Vector3(0.05, 1.05, 0.42)]]:
				var s := SphereMesh.new()
				s.radius = q[0]
				s.height = q[0] * 2
				s.radial_segments = 14
				s.rings = 7
				parts.append([s, q[1]])
		else:
			for k in 3:
				var c := CylinderMesh.new()
				c.bottom_radius = 0.72 - k * 0.17
				c.top_radius = 0.01
				c.height = 0.9
				c.radial_segments = 9
				c.rings = 1
				parts.append([c, Vector3(0, 0.85 + k * 0.5, 0)])
		var leaf := StandardMaterial3D.new()
		style(leaf)
		leaf.vertex_color_use_as_albedo = true
		leaf.vertex_color_is_srgb = true
		_merge(st, parts, leaf)
		out.append(st)
	return out

func _merge(into: ArrayMesh, parts: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in parts:
		st.append_from(q[0], 0, Transform3D(Basis(), q[1]))
	st.commit(into)
	into.surface_set_material(into.get_surface_count() - 1, m)
