extends RefCounted
## What stands in the two adventure worlds: buildings, landmarks, wagons, rovers and
## monsters. kit.gd asks here first and falls back to the everyday models.
const DARK := Color("2c3154")
const STONE := Color("b9b4c4")
const WOOD := Color("8a5f3c")
const GLOW := Color("ffe9a0")
const GOLD := Color("ffcf3f")
const HULL := Color("eef1fb")

static func _node(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	return n

# --- shared pieces ------------------------------------------------------------------------

## A round tower with battlements or a pointed roof.
static func _tower(k, n: Node3D, r: float, h: float, at: Vector3, wall: Color, top: Color, pointed := true) -> void:
	k.cyl(n, r * 1.08, r, h, at, wall, 14)
	if pointed:
		k.cyl(n, r * 1.35, 0.0, r * 2.4, at + Vector3(0, h, 0), top, 14)
		k.ball(n, r * 0.16, at + Vector3(0, h + r * 2.45, 0), GOLD)
	else:
		k.cyl(n, r * 1.2, r * 1.2, 0.3, at + Vector3(0, h, 0), wall, 14)
		for i in 7:
			var a := i * TAU / 7
			k.box(n, Vector3(0.3, 0.34, 0.3), at + Vector3(cos(a) * r, h + 0.28, sin(a) * r), wall, 0.04)
	for i in int(h / 1.3):
		k.box(n, Vector3(0.22, 0.42, 0.1), at + Vector3(0, 0.7 + i * 1.3, r * 1.02), GLOW, 0.03, 0.7)

static func _flag(k, n: Node3D, at: Vector3, col: Color) -> void:
	k.cyl(n, 0.05, 0.05, 1.3, at, WOOD, 6)
	k.box(n, Vector3(0.8, 0.45, 0.05), at + Vector3(0.42, 0.8, 0), col, 0.02)

static func _dome(k, n: Node3D, r: float, at: Vector3, col: Color) -> void:
	k.cyl(n, r * 1.06, r * 1.06, r * 0.28, at, HULL, 24)
	k.ball(n, r, at + Vector3(0, r * 0.25, 0), col)
	k.box(n, Vector3(r * 0.5, r * 0.62, r * 0.3), at + Vector3(0, 0, r * 0.95), HULL, 0.08)
	k.box(n, Vector3(r * 0.3, r * 0.44, 0.06), at + Vector3(0, 0.02, r * 1.11), DARK, 0.03)

static func rocket(k, parent: Node3D, s: float, col: Color) -> Node3D:
	var n := _node(parent)
	k.cyl(n, 0.62, 0.7, 2.2, Vector3(0, 0.5, 0), HULL, 18)
	k.cyl(n, 0.7, 0.0, 1.5, Vector3(0, 2.7, 0), col, 18)
	k.cyl(n, 0.72, 0.72, 0.16, Vector3(0, 2.0, 0), col, 18)
	var eye: MeshInstance3D = k.cyl(n, 0.3, 0.3, 0.1, Vector3.ZERO, Color("8fe8ff"), 16, 0.8)
	eye.rotation.x = PI / 2
	eye.position = Vector3(0, 1.65, 0.68)
	for i in 3:
		var fin: MeshInstance3D = k.box(n, Vector3(0.9, 1.1, 0.14), Vector3.ZERO, col, 0.05)
		var a := i * TAU / 3 + PI / 2
		fin.position = Vector3(cos(a) * 0.8, 0.55, sin(a) * 0.8)
		fin.rotation.y = -a
	n.scale = Vector3.ONE * s
	return n

# --- houses, landmarks and stop signs ---------------------------------------------------------

static func house(k, parent: Node3D, s: float, wall: Color, top: Color) -> Node3D:
	var n := _node(parent)
	if k.th.world == "fantasy":      # timber frame and a tall thatched roof
		k.box(n, Vector3(1.6, 0.95, 1.35), Vector3.ZERO, wall)
		for x in [-0.74, 0.0, 0.74]:
			k.box(n, Vector3(0.11, 0.95, 0.08), Vector3(x, 0, 0.67), WOOD, 0.02)
		k.roof(n, Vector3(2.2, 1.5, 1.8), Vector3(0, 0.9, 0), top.lerp(Color("c9a256"), 0.45))
		k.box(n, Vector3(0.36, 0.6, 0.1), Vector3(-0.37, 0, 0.68), WOOD.darkened(0.2), 0.04)
		k.box(n, Vector3(0.32, 0.32, 0.1), Vector3(0.38, 0.4, 0.66), GLOW, 0.03, 0.6)
		k.box(n, Vector3(0.3, 1.0, 0.3), Vector3(0.55, 1.1, -0.2), STONE, 0.05)
	else:
		_dome(k, n, 0.95, Vector3.ZERO, top.lerp(Color("bfeaff"), 0.45))
		k.cyl(n, 0.03, 0.03, 0.8, Vector3(-0.5, 0.9, 0), HULL, 6)
		k.ball(n, 0.1, Vector3(-0.5, 1.75, 0), Color("ff6b57"), 1.0, 1.2)
		k.box(n, Vector3(0.7, 0.5, 0.6), Vector3(1.05, 0, 0.1), wall, 0.1)
	n.scale = Vector3.ONE * s
	return n

static func landmark(k, parent: Node3D, kind: String) -> Node3D:
	var n := _node(parent)
	match kind:
		"castle":
			k.box(n, Vector3(3.2, 1.7, 2.2), Vector3.ZERO, STONE, 0.06)
			for x in [-1.7, 1.7]:
				_tower(k, n, 0.62, 3.0, Vector3(x, 0, 0.9), STONE, Color("5b6fb8"))
			_tower(k, n, 0.85, 4.2, Vector3(0, 0, -0.5), STONE.lightened(0.1), Color("5b6fb8"))
			k.box(n, Vector3(0.9, 1.15, 0.12), Vector3(0, 0, 1.1), WOOD, 0.05)
			_flag(k, n, Vector3(0, 6.1, -0.5), Color("e4574c"))
		"mushroom":
			for q in [[-1.5, 0.4, 1.0, "e4574c"], [0.3, -0.5, 1.5, "b06ad0"], [1.8, 0.4, 0.9, "ff9f43"], [0.2, 1.4, 0.55, "4fb3d9"]]:
				var s: float = q[2]
				var at := Vector3(q[0], 0, q[1])
				k.cyl(n, 0.4 * s, 0.28 * s, 1.6 * s, at, Color("fff3dc"), 14)
				k.ball(n, 1.1 * s, at + Vector3(0, 1.6 * s, 0), Color(q[3]), 0.62)
				for i in 6:
					var a := i * TAU / 6
					k.ball(n, 0.15 * s, at + Vector3(cos(a) * 0.72 * s, 2.08 * s, sin(a) * 0.72 * s), Color("fff8ee"), 1.0, 0.3)
		"stones":
			for i in 7:
				var a := i * TAU / 7 + 0.2
				var h := 2.0 + (i * 37 % 10) * 0.12
				var st: MeshInstance3D = k.box(n, Vector3(0.75, h, 0.5), Vector3(cos(a) * 2.1, 0, sin(a) * 2.1), STONE if k.th.world == "fantasy" else DARK, 0.1)
				st.rotation.y = -a + PI / 2
				st.rotation.z = sin(i * 3.0) * 0.07
			k.ball(n, 0.4, Vector3(0, 1.3, 0), Color("8fe8ff"), 1.0, 2.0)
			k.cyl(n, 1.0, 0.85, 0.5, Vector3.ZERO, STONE, 9)
		"crystal":
			for q in [[0.0, 0.0, 3.6, 0.0, "a98bff"], [-1.2, 0.4, 2.3, 0.3, "6fd8ff"], [1.2, 0.3, 2.6, -0.28, "ff8fd0"], [-0.4, 1.2, 1.5, 0.15, "a98bff"], [0.7, -1.0, 2.0, -0.15, "6fd8ff"]]:
				var c := _node(n)
				c.position = Vector3(q[0], 0, q[1])
				c.rotation.z = q[3]
				k.cyl(c, 0.34, 0.52, q[2] * 0.68, Vector3.ZERO, Color(q[4]), 6, 0.35)
				k.cyl(c, 0.52, 0.0, q[2] * 0.32, Vector3(0, q[2] * 0.68, 0), Color(q[4]).lightened(0.25), 6, 0.5)
		"wizard":
			for i in 4:
				k.cyl(n, 1.0 - i * 0.14, 0.9 - i * 0.14, 1.25, Vector3(sin(i * 1.3) * 0.16, i * 1.2, 0), Color("8d7fb8").lightened(i * 0.05), 10)
				k.box(n, Vector3(0.26, 0.45, 0.14), Vector3(sin(i * 1.3) * 0.16, 0.45 + i * 1.2, 0.9 - i * 0.14), GLOW, 0.03, 0.8)
			k.cyl(n, 1.05, 0.0, 2.2, Vector3(0.1, 4.8, 0), Color("3f4f9f"), 10)
			var ring := _node(n)
			ring.position.y = 5.0
			for i in 3:
				var a := i * TAU / 3
				k.ball(ring, 0.24, Vector3(cos(a) * 1.9, sin(i * 2.0) * 0.3, sin(a) * 1.9), Color("8fe8ff"), 1.0, 2.0)
			k.spinning.append([ring, Vector3.UP, 0.9])
		"rocket":
			k.cyl(n, 2.3, 2.1, 0.35, Vector3.ZERO, Color("8a90a8"), 20)
			rocket(k, n, 1.15, Color("e4574c")).position.y = 0.35
			for x in [-1.7]:
				k.box(n, Vector3(0.35, 4.4, 0.35), Vector3(x, 0.3, 0), Color("ffc145"), 0.04)
				for y in [1.2, 2.5, 3.8]:
					k.box(n, Vector3(1.1, 0.14, 0.24), Vector3(x + 0.6, y, 0), Color("ffc145"), 0.03)
		"domes":
			_dome(k, n, 1.5, Vector3(-0.5, 0, -0.3), Color("8fd8ff"))
			_dome(k, n, 0.95, Vector3(1.6, 0, 0.5), Color("ffb3d0"))
			_dome(k, n, 0.75, Vector3(-1.9, 0, 1.0), Color("b9f0c0"))
			k.cyl(n, 0.16, 0.12, 3.9, Vector3(0.7, 0, -1.3), HULL, 10)
			k.ball(n, 0.55, Vector3(0.7, 4.1, -1.3), Color("ffd24d"), 0.6, 0.8)
		"dish":
			k.cyl(n, 1.1, 0.7, 1.5, Vector3.ZERO, HULL, 12)
			var head := _node(n)
			head.position.y = 1.9
			var bowl: MeshInstance3D = k.cyl(head, 0.5, 2.1, 0.8, Vector3.ZERO, HULL.darkened(0.08), 28)
			bowl.rotation.x = 0.8
			bowl.position = Vector3(0, 0.75, 0.6)
			k.ball(head, 0.24, Vector3(0, 1.75, 1.75), Color("ff6b57"), 1.0, 1.4)
			var arm: MeshInstance3D = k.cyl(head, 0.06, 0.06, 1.5, Vector3.ZERO, DARK, 6)
			arm.rotation.x = 0.8
			arm.position = Vector3(0, 1.2, 1.2)
			k.spinning.append([head, Vector3.UP, 0.25])
		"saucer":
			for i in 3:
				var a := i * TAU / 3
				var leg: MeshInstance3D = k.cyl(n, 0.1, 0.1, 1.5, Vector3.ZERO, HULL, 6)
				leg.position = Vector3(cos(a) * 1.1, 0.65, sin(a) * 1.1)
			var top := _node(n)
			top.position.y = 1.5
			k.ball(top, 2.2, Vector3.ZERO, Color("c3c9e0"), 0.28)
			k.ball(top, 1.0, Vector3(0, 0.35, 0), Color("8fe8c0"), 0.9, 0.5)
			for i in 10:
				var a := i * TAU / 10
				k.ball(top, 0.17, Vector3(cos(a) * 1.95, 0.1, sin(a) * 1.95), [Color("ffd24d"), Color("ff6b9a")][i % 2], 1.0, 1.6)
			k.spinning.append([top, Vector3.UP, 0.7])
		_:
			n.queue_free()
			parent.remove_child(n)
			return null
	return n

static func stop_building(k, parent: Node3D, kind: String) -> Node3D:
	var n := _node(parent)
	if k.th.world == "fantasy":
		match kind:
			"grad":      # the adventurers' guild
				k.box(n, Vector3(4.4, 2.0, 2.4), Vector3.ZERO, Color("e8d3ac"), 0.05)
				for x in [-2.0, -0.7, 0.7, 2.0]:
					k.box(n, Vector3(0.18, 2.0, 0.1), Vector3(x, 0, 1.2), WOOD, 0.03)
				k.roof(n, Vector3(5.2, 2.2, 3.0), Vector3(0, 1.9, 0), Color("9a4238"))
				k.box(n, Vector3(0.95, 1.35, 0.12), Vector3(0, 0, 1.22), WOOD.darkened(0.25), 0.05)
				k.cyl(n, 0.6, 0.6, 0.12, Vector3(0, 2.1, 1.5), Color("4f7cff"), 20).rotation.x = PI / 2
				for s in [-1.0, 1.0]:      # crossed swords over the door
					var blade: MeshInstance3D = k.box(n, Vector3(0.14, 1.9, 0.06), Vector3.ZERO, HULL, 0.02)
					blade.position = Vector3(0, 2.15, 1.66)
					blade.rotation.z = s * 0.8
				for x in [-2.6, 2.6]:
					_flag(k, n, Vector3(x, 1.9, 1.0), Color("ffc145"))
			"wedding":      # the silver tree
				k.cyl(n, 2.1, 2.0, 0.3, Vector3.ZERO, STONE, 18)
				k.cyl(n, 0.42, 0.26, 2.2, Vector3(0, 0.2, 0), Color("dfe3f0"), 10)
				for q in [[0.0, 3.2, 0.0, 1.15], [-0.95, 2.7, 0.2, 0.8], [0.95, 2.75, -0.1, 0.85], [0.1, 2.6, 0.75, 0.75]]:
					k.ball(n, q[3], Vector3(q[0], q[1], q[2]), Color("d5e6f7"), 0.9, 0.15)
				for i in 12:
					var a := i * 2.4
					k.ball(n, 0.11, Vector3(cos(a) * (0.7 + i % 3 * 0.35), 2.2 + i % 5 * 0.36, sin(a) * 0.9 + 0.2), Color("fff0a8"), 1.0, 2.0)
			"promote":      # a shrine with a great statue
				for i in 3:
					k.box(n, Vector3(4.2 - i * 0.8, 0.3, 3.0 - i * 0.7), Vector3(0, i * 0.3, 0), STONE.darkened(i * 0.04), 0.05)
				for x in [-1.4, 1.4]:
					k.cyl(n, 0.24, 0.2, 2.9, Vector3(x, 0.9, 0), HULL, 12)
				k.box(n, Vector3(3.9, 0.35, 1.1), Vector3(0, 3.8, 0), HULL, 0.06)
				k.roof(n, Vector3(4.1, 0.9, 1.2), Vector3(0, 4.15, 0), Color("5b6fb8"))
				k.cyl(n, 0.45, 0.3, 1.3, Vector3(0, 0.9, 0), GOLD, 14)
				k.ball(n, 0.36, Vector3(0, 2.5, 0), GOLD)
				var halo := TorusMesh.new()
				halo.inner_radius = 0.55
				halo.outer_radius = 0.7
				k.put(n, halo, Vector3(0, 2.5, -0.2), k.mat(Color("8fe8ff"), 1.8)).rotation.x = PI / 2
			"cross":      # the inn
				k.box(n, Vector3(3.6, 1.6, 2.2), Vector3.ZERO, STONE, 0.08)
				k.box(n, Vector3(3.9, 1.4, 2.5), Vector3(0, 1.55, 0), Color("e8d3ac"), 0.05)
				for x in [-1.8, -0.6, 0.6, 1.8]:
					k.box(n, Vector3(0.16, 1.4, 0.1), Vector3(x, 1.55, 1.25), WOOD, 0.03)
				k.roof(n, Vector3(4.6, 1.7, 3.0), Vector3(0, 2.9, 0), Color("4f7a5a"))
				for x in [-1.2, 1.2]:
					k.box(n, Vector3(0.6, 0.6, 0.1), Vector3(x, 1.9, 1.26), GLOW, 0.04, 0.9)
					k.box(n, Vector3(0.6, 0.6, 0.1), Vector3(x, 0.6, 1.11), GLOW, 0.04, 0.9)
				k.cyl(n, 0.1, 0.1, 2.9, Vector3(2.6, 0, 1.3), WOOD, 8)
				k.box(n, Vector3(1.2, 0.8, 0.14), Vector3(2.6, 1.9, 1.3), WOOD.lightened(0.15), 0.05)
				k.sign_text(n, "INN", Vector3(2.6, 2.3, 1.4), 0.6, GLOW)
				k.cyl(n, 0.42, 0.42, 0.8, Vector3(-2.3, 0, 1.3), WOOD, 12)
			_:      # the last castle
				k.box(n, Vector3(5.0, 2.0, 2.6), Vector3.ZERO, Color("d8d3e4"), 0.06)
				for x in [-2.5, 2.5]:
					_tower(k, n, 0.75, 3.6, Vector3(x, 0, 1.0), Color("d8d3e4"), Color("c8404a"))
				_tower(k, n, 1.15, 5.4, Vector3(0, 0, -0.6), HULL, Color("c8404a"))
				k.box(n, Vector3(1.3, 1.6, 0.14), Vector3(0, 0, 1.3), WOOD, 0.05)
				for x in [-1.3, 1.3]:
					_flag(k, n, Vector3(x, 2.0, 1.0), GOLD)
		return n
	match kind:
		"grad":      # the academy
			_dome(k, n, 1.7, Vector3(0, 0, 0), Color("6f8fe8"))
			for x in [-2.3, 2.3]:
				k.box(n, Vector3(1.7, 1.5, 1.8), Vector3(x, 0, 0), HULL, 0.25)
				k.box(n, Vector3(1.2, 0.5, 0.1), Vector3(x, 0.7, 0.9), Color("8fe8ff"), 0.05, 0.6)
			rocket(k, n, 0.5, Color("ff8a4c")).position = Vector3(0, 2.0, 0)
		"wedding":      # two ships meeting under a ring of lights
			for s in [-1.0, 1.0]:
				var ship := rocket(k, n, 0.95, Color("ff8fb8") if s > 0 else Color("8fb8ff"))
				ship.rotation.z = s * PI / 2
				ship.position = Vector3(s * 3.6, 1.6, 0)
			k.cyl(n, 0.25, 0.4, 1.4, Vector3.ZERO, HULL, 10)
			for i in 16:
				var a := i * TAU / 16
				k.ball(n, 0.2, Vector3(0, 1.6 + sin(a) * 1.6, cos(a) * 1.6), Color("ffb3d0") if i % 2 else GLOW, 1.0, 1.2)
		"promote":      # a launch gantry with a star on top
			k.cyl(n, 1.9, 1.5, 0.5, Vector3.ZERO, Color("8a90a8"), 16)
			for i in 3:
				k.cyl(n, 1.0 - i * 0.22, 0.9 - i * 0.22, 1.1, Vector3(0, 0.5 + i * 1.1, 0), HULL if i % 2 else Color("5b6fd8"), 14)
			for i in 5:
				var a := i * TAU / 5 + PI / 2
				var ray: MeshInstance3D = k.cyl(n, 0.3, 0.0, 1.0, Vector3.ZERO, GOLD, 4, 0.9)
				ray.position = Vector3(cos(a) * 0.55, 4.7 + sin(a) * 0.55, 0)
				ray.rotation.z = a - PI / 2
			k.ball(n, 0.42, Vector3(0, 4.7, 0), GOLD, 1.0, 0.9)
		"cross":      # a landed space station
			k.cyl(n, 0.55, 0.45, 2.6, Vector3.ZERO, HULL, 12)
			var wheel := _node(n)
			wheel.position.y = 2.7
			var ring := TorusMesh.new()
			ring.inner_radius = 1.5
			ring.outer_radius = 2.1
			k.put(wheel, ring, Vector3.ZERO, k.mat(HULL))
			for i in 4:
				k.box(wheel, Vector3(3.2, 0.16, 0.24), Vector3(0, -0.08, 0), Color("8a90a8"), 0.04).rotation.y = i * PI / 4
			for i in 10:
				var a := i * TAU / 10
				k.ball(wheel, 0.14, Vector3(cos(a) * 2.08, 0, sin(a) * 2.08), Color("8fe8ff"), 1.0, 1.6)
			k.ball(wheel, 0.75, Vector3(0, 0.1, 0), Color("ff8a4c"))
			k.spinning.append([wheel, Vector3.UP, 0.4])
		_:      # the new colony, with a garden under glass
			_dome(k, n, 2.0, Vector3(-0.3, 0, -0.2), Color("9fe8b0"))
			_dome(k, n, 1.0, Vector3(2.5, 0, 0.5), Color("ffcf8a"))
			for i in 5:
				k.ball(n, 0.36, Vector3(-1.4 + i * 0.55, 2.35 - absf(i - 2) * 0.25, 1.0), Color("3fa35a"))
			rocket(k, n, 0.7, Color("e4574c")).position = Vector3(-3.0, 0, 0.6)
	return n

# --- getting around -----------------------------------------------------------------------------

## A wooden wagon or a six-wheeled rover. Same seats as the cars.
static func car(k, n: Node3D, col: Color) -> float:
	if k.th.world == "fantasy":
		k.box(n, Vector3(2.2, 0.42, 1.0), Vector3(0, 0.26, 0), Color("a8714a"), 0.06)
		for z in [-0.5, 0.5]:
			k.box(n, Vector3(2.3, 0.12, 0.1), Vector3(0, 0.64, z), col, 0.03)
			k.box(n, Vector3(2.24, 0.14, 0.06), Vector3(0, 0.38, z * 1.03), col, 0.02)
		k.box(n, Vector3(0.12, 0.5, 1.0), Vector3(-1.08, 0.5, 0), col, 0.04)
		k.cyl(n, 0.04, 0.04, 1.5, Vector3(-1.05, 0.6, 0), WOOD, 6)
		var pennant: MeshInstance3D = k.box(n, Vector3(0.62, 0.4, 0.04), Vector3(-1.38, 1.62, 0), col, 0.02)
		pennant.name = "Pennant"
		k.ball(n, 0.13, Vector3(1.12, 0.78, 0.38), Color("fff0b0"), 1.2, 1.6)      # lantern
		# A small round steed out in front
		k.ball(n, 0.36, Vector3(1.75, 0.48, 0), Color("fffaf0"), 0.9)
		k.ball(n, 0.2, Vector3(2.1, 0.68, 0), Color("6a5a78"))
		for x in [1.6, 1.9]:
			for z in [-0.14, 0.14]:
				k.cyl(n, 0.06, 0.06, 0.3, Vector3(x, 0, z), Color("6a5a78"), 6)
	else:
		k.box(n, Vector3(2.3, 0.4, 1.0), Vector3(0, 0.3, 0), HULL, 0.17)
		k.box(n, Vector3(2.34, 0.14, 1.04), Vector3(0, 0.34, 0), col, 0.06)
		k.box(n, Vector3(0.7, 0.24, 0.94), Vector3(0.76, 0.6, 0), col, 0.11)
		k.cyl(n, 0.03, 0.03, 0.8, Vector3(-1.0, 0.6, 0.3), HULL, 6)
		k.ball(n, 0.1, Vector3(-1.0, 1.45, 0.3), Color("ff6b57"), 1.0, 1.6)
		var dish: MeshInstance3D = k.cyl(n, 0.08, 0.34, 0.16, Vector3.ZERO, HULL, 16)
		dish.position = Vector3(-1.0, 0.95, -0.25)
		dish.rotation.z = 0.6
	return 0.62

## Monsters about 3 tall, facing +z: jelly, shroom, golem, dragon, robot, blob.
static func monster(k, parent: Node3D, kind: String) -> Node3D:
	var n := _node(parent)
	var eye := func(at: Vector3, r: float):
		k.ball(n, r, at, Color.WHITE)
		k.ball(n, r * 0.55, at + Vector3(0, -r * 0.1, r * 0.62), Color("20223c"))
	match kind:
		"jelly":
			k.ball(n, 1.35, Vector3(0, 1.05, 0), Color("6fd88a"), 0.86, 0.1)
			k.ball(n, 0.28, Vector3(-0.55, 1.95, 0.55), Color("e8fff0"), 1.0, 0.3)
			for x in [-0.42, 0.42]:
				eye.call(Vector3(x, 1.25, 1.12), 0.26)
			k.box(n, Vector3(0.7, 0.12, 0.1), Vector3(0, 0.72, 1.3), Color("20223c"), 0.05)
			for i in 3:
				k.ball(n, 0.3, Vector3(-1.2 + i * 1.2, 0.18, 0.9 - absf(i - 1) * 0.5), Color("5cc278"), 0.7)
		"shroom":
			k.cyl(n, 0.85, 0.72, 1.9, Vector3.ZERO, Color("fff0d8"), 18)
			k.ball(n, 1.55, Vector3(0, 2.5, -0.1), Color("c8404a"), 0.66)
			for q in [[-0.8, 3.1, 0.65], [0.3, 3.35, 0.5], [0.95, 2.9, 0.8], [-0.15, 2.75, 1.38]]:
				k.ball(n, 0.26, Vector3(q[0], q[1], q[2]), Color("fff8ee"))
			for x in [-0.3, 0.3]:
				eye.call(Vector3(x, 0.95, 0.74), 0.22)
				var brow: MeshInstance3D = k.box(n, Vector3(0.42, 0.1, 0.12), Vector3.ZERO, Color("20223c"), 0.03)
				brow.position = Vector3(x, 1.25, 0.9)
				brow.rotation.z = -x * 1.3
			k.cyl(n, 0.05, 0.05, 2.1, Vector3(1.25, 0, 0.7), WOOD, 6)
			for x in [-0.16, 0.0, 0.16]:
				k.cyl(n, 0.04, 0.02, 0.5, Vector3(1.25 + x, 2.05, 0.7), HULL, 5)
		"golem":
			var rock := Color("8f8aa0")
			k.box(n, Vector3(1.9, 1.7, 1.2), Vector3(0, 0.9, 0), rock, 0.22)
			k.box(n, Vector3(1.0, 0.85, 0.95), Vector3(0, 2.55, 0.15), rock.lightened(0.1), 0.16)
			for x in [-1.0, 1.0]:
				k.box(n, Vector3(0.62, 0.95, 0.7), Vector3(x * 0.55, 0, 0), rock.darkened(0.12), 0.14)
				k.box(n, Vector3(0.68, 1.1, 0.75), Vector3(x * 1.4, 1.5, 0.05), rock.darkened(0.06), 0.18)
				k.box(n, Vector3(0.82, 0.9, 0.9), Vector3(x * 1.5, 0.6, 0.2), rock.lightened(0.05), 0.2)
				k.ball(n, 0.13, Vector3(x * 0.24, 3.0, 0.62), Color("ffb02e"), 1.0, 2.2)
			k.ball(n, 0.3, Vector3(0, 1.9, 0.55), Color("ffb02e"), 1.0, 1.6)
			for q in [[-0.7, 2.62, 0.2], [0.6, 3.4, -0.1], [1.5, 2.6, 0.0]]:
				k.ball(n, 0.3, Vector3(q[0], q[1], q[2]), Color("5fa85a"), 0.5)
		"dragon":
			var skin := Color("7a4bd0")
			k.ball(n, 1.35, Vector3(0, 1.35, -0.6), skin, 0.95)
			k.ball(n, 1.0, Vector3(0, 1.15, 0.05), Color("f2d08a"), 1.0)
			for i in 5:
				k.ball(n, 0.62 - i * 0.05, Vector3(-0.05, 2.1 + i * 0.36, 0.0 + i * 0.16), skin)
			k.ball(n, 0.68, Vector3(-0.05, 3.9, 0.85), skin.lightened(0.08), 0.85)
			k.box(n, Vector3(0.8, 0.5, 0.9), Vector3(-0.05, 3.5, 1.35), skin.lightened(0.08), 0.2)
			for x in [-1.0, 1.0]:
				eye.call(Vector3(x * 0.34 - 0.05, 4.15, 1.3), 0.2)
				k.cyl(n, 0.17, 0.0, 0.85, Vector3(x * 0.34 - 0.05, 4.35, 0.5), Color("fff0d0"), 8).rotation.x = -0.5
				k.ball(n, 0.07, Vector3(x * 0.2 - 0.05, 3.9, 1.82), Color("20223c"))
				var wing := _node(n)
				wing.position = Vector3(x * 0.9, 2.2, -0.8)
				wing.rotation.z = -x * 0.35
				for i in 3:
					var bone: MeshInstance3D = k.cyl(wing, 0.5, 0.0, 2.2 - i * 0.35, Vector3.ZERO, Color("b58af0") if i % 2 else skin, 3)
					bone.scale.z = 0.14
					bone.position = Vector3(x * (0.5 + i * 0.52), 0.75 - i * 0.28, 0)
					bone.rotation.z = -x * (0.35 + i * 0.35)
				wing.name = "WingL" if x < 0 else "WingR"
			for i in 5:
				k.ball(n, 0.5 - i * 0.08, Vector3(1.0 + i * 0.5, 0.45, -1.3 - i * 0.12), skin)
			k.cyl(n, 0.35, 0.0, 0.7, Vector3(3.3, 0.3, -1.9), Color("ffb02e"), 6).rotation.z = -1.2
		"robot":
			k.box(n, Vector3(1.6, 1.5, 1.1), Vector3(0, 0.8, 0), HULL.darkened(0.08), 0.2)
			k.box(n, Vector3(1.9, 1.15, 1.2), Vector3(0, 2.45, 0), HULL, 0.28)
			k.box(n, Vector3(1.5, 0.66, 0.1), Vector3(0, 2.68, 0.6), DARK, 0.08)
			for x in [-1.0, 1.0]:
				k.ball(n, 0.17, Vector3(x * 0.36, 3.0, 0.66), Color("ff5a4a"), 1.0, 2.4)
				k.cyl(n, 0.28, 0.32, 0.8, Vector3(x * 0.5, 0, 0), DARK, 12)
				var arm: MeshInstance3D = k.cyl(n, 0.16, 0.16, 1.3, Vector3.ZERO, Color("8a90a8"), 10)
				arm.position = Vector3(x * 1.15, 1.7, 0.3)
				arm.rotation = Vector3(-0.7, 0, x * 0.3)
				k.ball(n, 0.32, Vector3(x * 1.35, 1.25, 0.85), Color("ffb02e"))
			k.cyl(n, 0.04, 0.04, 0.6, Vector3(0, 3.6, 0), DARK, 6)
			k.ball(n, 0.16, Vector3(0, 4.3, 0), Color("ff5a4a"), 1.0, 2.0)
			k.ball(n, 0.24, Vector3(0, 1.65, 0.56), Color("8fe8ff"), 1.0, 1.4)
		_:      # a many-armed blob from the deep
			k.ball(n, 1.2, Vector3(0, 2.1, 0), Color("e0609a"), 1.05)
			eye.call(Vector3(0, 2.3, 0.95), 0.5)
			for x in [-0.72, 0.72]:
				eye.call(Vector3(x, 2.85, 0.68), 0.22)
			for i in 6:
				var a := i * TAU / 6 + 0.3
				for j in 5:
					k.ball(n, 0.34 - j * 0.045, Vector3(cos(a) * (0.7 + j * 0.28), 1.15 - j * 0.26 + j * j * 0.045, sin(a) * (0.7 + j * 0.28)), Color("c24a86").lightened(j * 0.06))
			for q in [[-0.7, 2.0, 0.9], [0.6, 1.6, 0.95], [0.9, 2.3, 0.5]]:
				k.ball(n, 0.13, Vector3(q[0], q[1], q[2]), Color("ffc0e0"))
	return n

## Headgear that shows a class at a glance. head is the middle of a head about 1 in radius.
static func gear(k, head: Node3D, kind: String, cloth: Color) -> void:
	match kind:
		"helmet":
			k.ball(head, 1.2, Vector3(0, 0.62, -0.16), Color("c9d2e8"), 0.72)
			k.box(head, Vector3(0.24, 0.34, 1.7), Vector3(0, 1.3, -0.2), cloth, 0.1)
			k.cyl(head, 1.24, 1.22, 0.16, Vector3(0, 0.56, -0.12), Color("9aa6c8"), 24)
		"pointy":
			k.cyl(head, 1.75, 1.6, 0.14, Vector3(0, 0.62, 0), cloth.darkened(0.25), 28)
			k.cyl(head, 1.02, 0.45, 1.0, Vector3(0, 0.7, 0), cloth.darkened(0.15), 20)
			var tip: MeshInstance3D = k.cyl(head, 0.46, 0.0, 1.0, Vector3.ZERO, cloth.darkened(0.15), 16)
			tip.position = Vector3(0.16, 2.1, -0.1)
			tip.rotation.z = -0.4
			k.cyl(head, 1.05, 0.98, 0.2, Vector3(0, 0.74, 0), GOLD, 24)
		"feather":
			k.ball(head, 1.18, Vector3(0, 0.74, -0.14), cloth.darkened(0.25), 0.62)
			k.cyl(head, 1.28, 1.2, 0.14, Vector3(0, 0.62, -0.06), cloth.darkened(0.35), 24)
			var plume: MeshInstance3D = k.ball(head, 0.6, Vector3(0.95, 1.35, -0.2), Color("fff6ea"), 1.6)
			plume.scale = Vector3(0.35, 1.0, 0.16)
			plume.rotation.z = -0.5
		"flowers":
			for i in 11:
				var a := i * TAU / 11
				k.ball(head, 0.2, Vector3(cos(a) * 1.1, 0.62, sin(a) * 1.05), [Color("ffb3d0"), Color("fff6ea"), Color("8fd88a")][i % 3], 0.9)
		"brim":
			k.cyl(head, 1.85, 1.8, 0.12, Vector3(0, 0.6, 0), Color("b98350"), 28)
			k.cyl(head, 1.02, 0.85, 0.7, Vector3(0, 0.68, 0), Color("b98350"), 22)
			k.cyl(head, 1.05, 1.03, 0.18, Vector3(0, 0.72, 0), cloth, 22)
		"hood":
			var h: MeshInstance3D = k.ball(head, 1.3, Vector3(0, 0.2, -0.5), cloth.darkened(0.45), 1.05)
			h.scale = Vector3(1.0, 1.0, 0.92)
			k.cyl(head, 0.5, 0.0, 0.9, Vector3(0, 1.0, -0.6), cloth.darkened(0.45), 12).rotation.x = -0.9
		"goggles":
			k.cyl(head, 1.18, 1.18, 0.2, Vector3(0, 0.5, 0), DARK, 24)
			for x in [-0.4, 0.4]:
				var g: MeshInstance3D = k.cyl(head, 0.34, 0.34, 0.22, Vector3.ZERO, GOLD, 16)
				g.position = Vector3(x, 0.64, 1.06)
				g.rotation.x = PI / 2 - 0.25
				k.ball(head, 0.25, Vector3(x, 0.66, 1.1), Color("8fe8ff"), 1.0, 0.6)
		"antenna":
			k.cyl(head, 1.16, 1.16, 0.14, Vector3(0, 0.55, 0), HULL, 24)
			for x in [-0.7, 0.7]:
				k.cyl(head, 0.05, 0.05, 0.8, Vector3(x, 1.0, 0), HULL, 6)
				k.ball(head, 0.17, Vector3(x, 1.9, 0), Color("ff6b57") if x < 0 else Color("8fe8ff"), 1.0, 1.5)
		"bubble":
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.75, 0.93, 1.0, 0.16)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.05
			glass.rim_enabled = true
			glass.rim = 1.0
			glass.cull_mode = BaseMaterial3D.CULL_BACK
			var s := SphereMesh.new()
			s.radius = 1.62
			s.height = 3.24
			k.put(head, s, Vector3(0, 0.1, 0), glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			k.cyl(head, 0.8, 0.72, 0.2, Vector3(0, -1.2, 0), cloth, 24)
