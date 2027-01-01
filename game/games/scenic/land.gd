extends Node3D
const Access := preload("res://scripts/access.gd")
## The board itself: a molded landscape with two raised roads through every region.
const Themes := preload("res://scripts/themes.gd")
const Stories := preload("res://games/scenic/stories.gd")
const Icons := preload("res://scripts/icons.gd")
const Kit := preload("res://scripts/kit.gd")

## A board is one or more lands, each TILE in size with four regions. Two rows of lands
## make a horseshoe: the second row is turned half around and runs back the other way.
const TILE := Vector2(80, 53.5)
const TILE_LOW := Vector2(-40, -29)
const ROAD := 1.62                  # half width
const MARGIN := 3.35                # clear road on each side of a stop sign
const SPIN_AT := Vector3(-2.0, 0.55, 11.5)

## Where the stop signs stand in a land, and the bends of the long and the short road between them.
const STOPS := [Vector3(-29, 0.9, 16), Vector3(-27, 1.3, -12), Vector3(1, 1.4, -11.5), Vector3(28, 1.3, -11.5), Vector3(17, 1.1, 17)]
const LONG := [
	[Vector3(-20, 1.0, 14), Vector3(-13.5, 1.5, 6), Vector3(-15, 1.9, -3.5), Vector3(-21, 1.6, -7.5)],
	[Vector3(-23, 2.6, -20), Vector3(-12, 3.6, -22.5), Vector3(-2, 2.5, -20)],
	[Vector3(4, 1.7, -4), Vector3(11, 2.2, 1.5), Vector3(18.5, 2.0, 0), Vector3(20.5, 1.7, -7)],
	[Vector3(35, 1.5, -6), Vector3(35, 2.0, 4), Vector3(31, 1.6, 14), Vector3(23, 1.1, 19.5)]]
const SHORT := [
	[Vector3(-34.5, 1.2, 8), Vector3(-35, 1.7, -4)],
	[Vector3(-18, 1.7, -13.5), Vector3(-8, 1.9, -12.5)],
	[Vector3(9, 2.2, -18), Vector3(20, 2.3, -18)],
	[Vector3(27.6, 1.5, -4), Vector3(25, 1.9, 5), Vector3(18.5, 1.4, 10.5)]]
## Roads that come in from the land before, or go on to the next one.
const ENTER := {
	"on": [[Vector3(-33, 1.1, 17.5), Vector3(-22, 1.2, 15), Vector3(-13.5, 1.5, 6), Vector3(-15, 1.9, -3.5), Vector3(-20.5, 1.6, -6.7)], [Vector3(-37, 1.2, 7), Vector3(-36, 1.7, -4)]],
	"turn": [[Vector3(-10, 1.0, 24.5), Vector3(-11.3, 1.3, 14), Vector3(-13.5, 1.6, 4), Vector3(-15, 1.9, -3.5), Vector3(-20.5, 1.6, -6.7)], [Vector3(-18.2, 1.0, 24), Vector3(-26, 1.1, 16.5), Vector3(-29.5, 1.3, 6), Vector3(-30, 1.6, -4)]]}
const LEAVE := [[Vector3(26, 1.5, -4), Vector3(23, 1.7, 5), Vector3(21, 1.3, 14), Vector3(28, 1.1, 19.5)], [Vector3(34.5, 1.5, -5), Vector3(34.5, 1.7, 5)]]
const LEAVE_STOP := Vector3(37, 1.2, 14)
const RIVER := [Vector2(10.5, -5.5), Vector2(8, -1.5), Vector2(7.8, 4), Vector2(9.3, 9), Vector2(8.6, 15), Vector2(9.8, 20), Vector2(9, 27)]
const RIVER_MEET := [Vector2(10.5, -5.5), Vector2(8, -1.5), Vector2(7.8, 4), Vector2(9.3, 9), Vector2(8.6, 15), Vector2(5, 20), Vector2(0, 24.5)]
const HOOD_AT := [Vector3(-25.5, 0, 3), Vector3(-12.5, 0, -17.6), Vector3(7, 0, -11), Vector3(29.6, 0, 4.5)]
const STOP_HOUSE := [Vector3(-33.5, 0, -14.5), Vector3(-4, 0, -6), Vector3(34.5, 0, -12), Vector3(13.2, 0, 12.5)]
const SNOW_PEAK := Vector3(15.5, 7.2, -8.5)
const VOLCANO := Vector3(32.5, 7.5, -22)

var th: Dictionary
var kit: Kit
var flip := 1.0                     # -1 mirrors the whole board
var LOW := TILE_LOW                 # corners of the whole board, in table units
var HIGH := TILE_LOW + TILE
var STEP := 0.5
var tiles := 1
var cols := 1
var rows := 1
var hoods: Array[Vector3] = []      # landmark of each region, in real coordinates
var spins: Array[Vector3] = []      # one spinner per land
var wheels: Array[Node3D] = []
var flicks: Array[Node3D] = []
var _flat := []                     # [land] -> places kept clear and level, in land coordinates
var _bits := []                     # [point, color] of every region, for the grass
var lanes := []                     # [region][0 long, 1 short] -> Curve3D
var spots: Array[Vector3] = []
var spot_lane := []                 # space -> [region, road, distance along it]
var ground := []                    # height field
var nx := 0
var nz := 0
var wheel: Node3D
var wheel_flick: Node3D
var icons: Array[MultiMesh] = []     # one per picture, all turned toward the camera
var _icon_spots := {}               # [picture, big, color] -> places
var _icon_mats := []
var _yaw := INF
var spaces := {}                    # the story's, kept from before the building started
var smoke: Array[Node3D] = []
var _gap := PackedFloat32Array()    # distance to the nearest road
var _rng := RandomNumberGenerator.new()
static var _atlas := {}             # icon name -> texture, baked once

func m(v: Vector3) -> Vector3:
	return Vector3(v.x * flip, v.y, v.z)

## From a land's own coordinates to the board's.
func lift(v: Vector3, k: int) -> Vector3:
	if k < cols:
		return v + Vector3(k * TILE.x, 0, 0)
	return Vector3((2 * cols - 1 - k) * TILE.x - v.x, v.y, 49.0 - v.z)

## The land under a point, and the point in that land's coordinates: (x, z, land).
func drop(x: float, z: float) -> Vector3:
	var c := clampi(int((x + 40.0) / TILE.x), 0, cols - 1)
	if rows > 1 and z > 24.5:
		return Vector3(c * TILE.x - x, 49.0 - z, 2 * cols - 1 - c)
	return Vector3(x - c * TILE.x, z, c)

func measure(n: int) -> void:
	tiles = n
	cols = {1: 1, 2: 2, 4: 2, 8: 4}[n]
	rows = n / cols
	LOW = TILE_LOW
	HIGH = TILE_LOW + Vector2(TILE.x * cols, TILE.y * rows)
	STEP = {1: 0.5, 2: 0.5, 4: 0.64, 8: 0.8}[n]
	for k in n:
		var houses := STOP_HOUSE.duplicate()
		var marks := HOOD_AT.duplicate()
		if enters(k) == "turn":
			marks[0] = Vector3(-21.3, 0, 7)
		if leaves(k):
			houses[3] = Vector3(30.5, 0, 12)
		_flat.append([marks, houses])

func enters(k: int) -> String:
	return "" if k == 0 else ("turn" if k == cols else "on")

func leaves(k: int) -> bool:
	return k < tiles - 1 and k != cols - 1 or k == cols - 1 and rows == 1 and k < tiles - 1

## What has to be fetched on the main thread before build() runs on another.
func prepare(theme: Dictionary) -> void:
	th = theme
	spaces = Stories.spaces
	kit = Kit.new(th)
	kit.mat(Color.WHITE)
	kit.tree_meshes()

func build(g) -> void:
	_rng.seed = g.rng.seed
	flip = -1.0 if _rng.randf() < 0.5 else 1.0
	var forks: bool = "roads" in g       # Party drives along a single road
	measure(g.lands)
	_roads(forks)
	_place_spaces(forks)
	_climates()
	_shape_ground()
	_ground_mesh()
	_frame()
	for s in lanes.size():
		for road in lanes[s].size():
			_road_mesh(lanes[s][road])
	_bridge()
	for i in spots.size():
		_space(i, g.board[i])
	_scenery(g)
	for k in tiles:
		_spinner(k)
	_lights()
	_lay_icons()
	var moving: Array = wheels + flicks + smoke
	for q in kit.spinning:
		moving.append(q[0])
	Kit.combine(self, moving)

# --- roads and spaces -------------------------------------------------------------------

func _curve(pts: Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.15
	for i in pts.size():
		var h := Vector3.ZERO
		if i > 0 and i < pts.size() - 1:
			h = (pts[i + 1] - pts[i - 1]) / 5.5
		c.add_point(pts[i], -h, h)
	return c

func _roads(forks: bool) -> void:
	var from := STOPS[0]
	for k in tiles:
		for s in 4:
			var both := []
			var long: Array = LONG[s]
			var short: Array = SHORT[s]
			var to: Vector3 = lift(STOPS[s + 1], k)
			if s == 0 and k > 0:
				long = ENTER[enters(k)][0]
				short = ENTER[enters(k)][1]
			elif s == 3 and leaves(k):
				long = LEAVE[0]
				short = LEAVE[1]
				to = lift(LEAVE_STOP, k)
			for bends in ([long, short] if forks else [long]):
				var pts := [m(from)]
				for b in bends:
					pts.append(m(lift(b + Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.15, 0.25), _rng.randf_range(-0.6, 0.6)), k)))
				pts.append(m(to))
				both.append(_curve(pts))
			lanes.append(both)
			from = to

func _place_spaces(forks: bool) -> void:
	for road in (2 if forks else 1):
		for s in lanes.size():
			var c: Curve3D = lanes[s][road]
			var n := 13 if road == 0 else 7
			var end := c.get_baked_length()
			for i in n:
				var o := lerpf(MARGIN, end - MARGIN, i / (n - 1.0))
				spots.append(c.sample_baked(o))
				spot_lane.append([s, road, o])
			if road == 0:
				spots.append(c.sample_baked(end))
				spot_lane.append([s, 0, end])

## Every land of a long journey has its own weather and colors.
const CLIMATES := [Color.TRANSPARENT, Color("e2a24a"), Color("eef3fb"), Color("e9cf8a"), Color("b9a0e0"), Color("3f9f5a"), Color("cf7a52"), Color("f2b8cf")]
const ALIEN := [Color.TRANSPARENT, Color("5f7fe0"), Color("e0e6ff"), Color("e88a5a"), Color("62d0a0"), Color("c05ad0"), Color("4a4f8a"), Color("f0c860")]

func _climates() -> void:
	for k in tiles:
		var c: Color = (ALIEN if th.world == "space" else CLIMATES)[k]
		for s in 4:
			var at: Vector2 = [Vector2(-25, 3), Vector2(-12, -18), Vector2(13, -9), Vector2(29, 5)][s]
			var p := lift(Vector3(at.x, 0, at.y), k)
			_bits.append([Vector2(p.x, p.z), (th.turf[s] as Color).lerp(Color(c, 1), 0.62 if c.a > 0.0 else 0.0)])

static func heading(c: Curve3D, o: float) -> Vector3:
	var end := c.get_baked_length()
	var d := c.sample_baked(minf(o + 0.25, end)) - c.sample_baked(maxf(o - 0.25, 0.0))
	return d.normalized() if d.length() > 0.001 else Vector3.RIGHT

static func side_of(c: Curve3D, o: float) -> Vector3:
	var d := heading(c, o)
	return Vector3(-d.z, 0, d.x).normalized()

## A flat-topped strip that follows a road between two distances.
func strip(c: Curve3D, from: float, to: float, left: float, right: float, low: float, high: float, bevel := 0.06) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(2, int((to - from) / 0.4))
	var rows := []
	for i in n + 1:
		var o := lerpf(from, to, float(i) / n)
		var p := c.sample_baked(o)
		var q := side_of(c, o)
		var up := Vector3.UP
		rows.append([p + q * left + up * low, p + q * left + up * (high - bevel), p + q * (left + bevel) + up * high,
			p + q * (right - bevel) + up * high, p + q * right + up * (high - bevel), p + q * right + up * low, o, q])
	for i in n:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for k in 5:
			var q: Vector3 = a[7]
			var nn: Vector3 = [-q, (Vector3.UP - q).normalized(), Vector3.UP, (Vector3.UP + q).normalized(), q][k]
			_quad(st, a[k], a[k + 1], b[k + 1], b[k], nn, a[6], b[6])
	for e in [[rows[0], -1.0], [rows[n], 1.0]]:
		var r: Array = e[0]
		var d: Vector3 = heading(c, r[6]) * e[1]
		_quad(st, r[0], r[1], r[4], r[5], d, 0, 0)
		_quad(st, r[1], r[2], r[3], r[4], d, 0, 0)
	return Kit.solid(st.commit_to_arrays())

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, v0: float, v1: float) -> void:
	var tri := [[a, 0, v0], [b, 1, v0], [c, 1, v1], [a, 0, v0], [c, 1, v1], [d, 0, v1]]
	if (c - a).cross(b - a).dot(n) < 0.0:
		tri.reverse()
	for q in tri:
		st.set_normal(n)
		st.set_uv(Vector2(q[1], q[2]))
		st.add_vertex(q[0])

func _road_mesh(c: Curve3D) -> void:
	var end := c.get_baked_length()
	kit.put(self, strip(c, 0.0, end, -ROAD, ROAD, -0.75, -0.06, 0.1), Vector3.ZERO, kit.mat(th.tile))
	kit.put(self, strip(c, 0.0, end, -ROAD + 0.2, ROAD - 0.2, -0.3, 0.0, 0.03), Vector3.ZERO, kit.mat(th.road, 0.0, false))

func is_stop(t: String) -> bool:
	return t in ["grad", "wedding", "promote", "cross", "retire", "gate"]

func _space(i: int, t: String) -> void:
	var col: Color = spaces[t].color
	var at: Array = spot_lane[i]
	var c: Curve3D = lanes[at[0]][at[1]]
	var big := is_stop(t)
	if big:
		kit.cyl(self, 2.15, 2.15, 0.34, spots[i] - Vector3(0, 0.2, 0), th.tile, 8).rotation.y = PI / 8
		kit.cyl(self, 1.9, 1.84, 0.26, spots[i], col, 8).rotation.y = PI / 8
	else:
		var n := 13 if at[1] == 0 else 7
		var half := minf((c.get_baked_length() - MARGIN * 2) / (n - 1.0) / 2 - 0.1, 2.6)
		kit.put(self, strip(c, at[2] - half, at[2] + half, -ROAD + 0.32, ROAD - 0.32, -0.05, 0.16, 0.07), Vector3.ZERO, kit.mat(col, 0.0, false))
	_icon_spots.get_or_add([spaces[t].icon, big, t == "gate"], []).append(spots[i] + Vector3(0, 0.285 if big else 0.185, 0))

func _lay_icons() -> void:
	for key in _icon_spots:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (2.6 if key[1] else 1.75)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plane
		mm.instance_count = _icon_spots[key].size()
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.material_override = icon_mat(key[0], Color("2c3154") if key[2] else Color.WHITE)
		add_child(n)
		icons.append(mm)
		_icon_mats.append(n.material_override)
	turn_icons(0.0)

## Keeps the pictures on the spaces upright for the camera.
func turn_icons(yaw: float) -> void:
	if absf(yaw - _yaw) < 0.002:
		return
	_yaw = yaw
	var b := Basis(Vector3.UP, yaw)
	var i := 0
	for key in _icon_spots:
		for k in _icon_spots[key].size():
			icons[i].set_instance_transform(k, Transform3D(b, _icon_spots[key][k]))
		i += 1

func icon_mat(t: String, col: Color) -> StandardMaterial3D:
	var k := StandardMaterial3D.new()
	k.albedo_color = col
	k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if th.art == "sprite" else BaseMaterial3D.TRANSPARENCY_ALPHA
	k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	k.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	k.albedo_texture = _atlas.get(t)
	k.set_meta("icon", t)
	return k

## Draws each icon once into a texture. Needs a real screen, so tests without one skip it.
func bake_icons() -> void:
	if not _atlas.is_empty() or DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(128 * Icons.BOARD.size(), 128)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.msaa_2d = Viewport.MSAA_4X
	var c := Control.new()
	c.draw.connect(func():
		var x := 64
		for t in Icons.BOARD:
			Icons.draw(c, t, Vector2(x, 64), 44, Color.WHITE)
			x += 128)
	vp.add_child(c)
	add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var all := vp.get_texture().get_image()
	var i := 0
	for t in Icons.BOARD:
		var one := all.get_region(Rect2i(i * 128, 0, 128, 128))
		one.fix_alpha_edges()
		one.generate_mipmaps()
		_atlas[t] = ImageTexture.create_from_image(one)
		i += 1
	vp.queue_free()
	for q in _icon_mats:
		q.albedo_texture = _atlas[q.get_meta("icon")]

# --- ground ----------------------------------------------------------------------------------

func _shape_ground() -> void:
	nx = int((HIGH.x - LOW.x) / STEP) + 1
	nz = int((HIGH.y - LOW.y) / STEP) + 1
	_gap.resize(nx * nz)
	_gap.fill(99.0)
	var road_y := PackedFloat32Array()
	road_y.resize(nx * nz)
	var reach := int(7.0 / STEP)
	for both in lanes:
		for c: Curve3D in both:
			var o := 0.0
			while o <= c.get_baked_length():
				_near(c.sample_baked(o), reach, road_y)
				o += 0.8
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi() % 10000
	noise.frequency = 0.055
	ground = []
	ground.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var k := iz * nx + ix
			var x := LOW.x + ix * STEP      # unmirrored, like all the layout constants
			var z := LOW.y + iz * STEP
			var q := drop(x, z)             # the same place seen from its own land
			var land := int(q.z)
			var lx := q.x
			var lz := q.y
			var h := 1.1 + noise.get_noise_2d(x, z) * 1.5
			var d: float = _gap[k]
			h += _cone(lx, lz, SNOW_PEAK, 6.2) + _cone(lx, lz, VOLCANO, 7.5)
			var crater := Vector2(lx - VOLCANO.x, lz - VOLCANO.z).length()
			if crater < 1.9:
				h -= (1.9 - crater) * 1.6
			h = lerpf(road_y[k] - 0.5, h, smoothstep(2.1, 6.0, d))
			# Flat ground for the spinner and the buildings
			h = lerpf(0.5, h, smoothstep(6.6, 8.5, Vector2(lx - SPIN_AT.x, lz - SPIN_AT.z).length()))
			for spot in _flat[land][0] + _flat[land][1]:
				var near := Vector2(lx - spot.x, lz - spot.z).length()
				if near < 4.5:
					h = lerpf(1.0, h, maxf(smoothstep(2.6, 4.5, near), 1.0 - smoothstep(1.4, 2.6, d)))
			# The sea behind the coast road, and the river down to the front edge
			var shore := -25.6 + sin(x * 0.35) * 0.8 + sin(x * 0.13) * 0.7
			var back := maxf(lx - 14.0, 0.0) * 0.8
			if land % cols != 0:      # the coast swings out to meet the next land
				back = maxf(back, maxf(-30.0 - lx, 0.0) * 2.08)
			h = lerpf(-1.1, h, smoothstep(shore - 1.2, shore + 1.3, lz + back) if d > 2.4 else 1.0)
			h = lerpf(-0.9, h, smoothstep(0.9, 2.3, _river_gap(Vector2(x, z))))
			# Settle down to the tray's rim
			var edge := minf(minf(x - LOW.x, HIGH.x - x), minf(z - LOW.y, HIGH.y - z))
			h = minf(h, lerpf(0.45, 9.0, smoothstep(0.0, 5.0, edge)))
			ground[k] = h

func _near(p: Vector3, reach: int, road_y: PackedFloat32Array) -> void:
	var cx := int((p.x * flip - LOW.x) / STEP)
	var cz := int((p.z - LOW.y) / STEP)
	for iz in range(maxi(cz - reach, 0), mini(cz + reach + 1, nz)):
		for ix in range(maxi(cx - reach, 0), mini(cx + reach + 1, nx)):
			var d := Vector2(LOW.x + ix * STEP - p.x * flip, LOW.y + iz * STEP - p.z).length()
			var k := iz * nx + ix
			if d < _gap[k]:
				_gap[k] = d
				road_y[k] = p.y

func _cone(x: float, z: float, peak: Vector3, r: float) -> float:
	var d := Vector2(x - peak.x, z - peak.z).length() / r
	return peak.y * pow(maxf(1.0 - d, 0.0), 1.25) * (1.0 + 0.13 * sin(atan2(z - peak.z, x - peak.x) * 7.0) * minf(d * 2, 1)) if d < 1.0 else 0.0

func _river_gap(at: Vector2) -> float:
	var best := 99.0
	var q := drop(at.x, at.y)
	var p := Vector2(q.x, q.y)
	if p.x < -8.0 or p.x > 20.0:
		return best
	var bends: Array = RIVER if rows == 1 else RIVER_MEET
	for i in bends.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, bends[i], bends[i + 1])))
	return best

func height(x: float, z: float) -> float:
	var ix := clampi(int((x * flip - LOW.x) / STEP + 0.5), 0, nx - 1)
	var iz := clampi(int((z - LOW.y) / STEP + 0.5), 0, nz - 1)
	return ground[iz * nx + ix]

func gap(x: float, z: float) -> float:
	var ix := clampi(int((x * flip - LOW.x) / STEP + 0.5), 0, nx - 1)
	var iz := clampi(int((z - LOW.y) / STEP + 0.5), 0, nz - 1)
	return _gap[iz * nx + ix]

func turf(x: float, z: float) -> Color:
	var c := Color(0, 0, 0)
	var sum := 0.0
	var p := Vector2(x, z)
	for q in _bits:
		if absf(q[0].x - x) > 66.0 and tiles > 1:
			continue
		var w := 1.0 / pow(p.distance_to(q[0]) + 2.0, 4.0)
		c += q[1] * w
		sum += w
	return c / sum

func _ground_mesh() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for iz in nz:
		for ix in nx:
			var k := iz * nx + ix
			# x here is the unmirrored coordinate; the mirror only moves the vertex
			var x := LOW.x + ix * STEP
			var z := LOW.y + iz * STEP
			var h: float = ground[k]
			v.append(Vector3(x * flip, h, z))
			uv.append(Vector2(x, z) / 6.0)
			var dx: float = ground[iz * nx + mini(ix + 1, nx - 1)] - ground[iz * nx + maxi(ix - 1, 0)]
			var dz: float = ground[mini(iz + 1, nz - 1) * nx + ix] - ground[maxi(iz - 1, 0) * nx + ix]
			var nn := Vector3(-dx * flip, STEP * 2, -dz).normalized()
			n.append(nn)
			var c := turf(x, z)
			var q := drop(x, z)
			var hot := Vector2(q.x - VOLCANO.x, q.y - VOLCANO.z).length()
			if h < 0.12:
				c = Color("f3dfa6") if h > -0.5 else th.water.darkened(0.25)
			elif hot < 7.2 and h > 1.9:
				c = c.lerp(Color("5b4358"), smoothstep(1.9, 3.0, h))
				if hot < 1.9:
					c = Color("ff7a2e")
			else:
				c = c.lerp(th.rock, maxf(smoothstep(0.86, 0.72, nn.y) * smoothstep(2.7, 3.5, h), smoothstep(3.2, 4.0, h)))
				c = c.lerp(th.snow, smoothstep(4.0, 4.8, h))
			col.append(c)
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			if flip > 0:
				idx.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
			else:
				idx.append_array([a, a + nx, a + 1, a + 1, a + nx, a + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var g := StandardMaterial3D.new()
	kit.style(g, false)
	g.uv1_triplanar = false
	g.uv1_scale = Vector3.ONE * (1.9 if th.art == "hd2d" else 1.0)
	g.clearcoat_enabled = false
	g.roughness = 0.95
	g.vertex_color_use_as_albedo = true
	g.vertex_color_is_srgb = true
	g.albedo_texture = _speckle()
	if th.low > 0.0 or th.sprites:
		g.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	kit.put(self, mesh, Vector3.ZERO, g)

## Faint texture so the ground never looks like flat paint.
func _speckle() -> ImageTexture:
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var depth: float = {"pixel": 0.16, "story": 0.05, "retro": 0.03, "modern": 0.04, "sprite": 0.14, "hd2d": 0.20}[th.art]
	for y in 64:
		for x in 64:
			var s := 1.0 - r.randf() * depth
			if th.art in ["pixel", "sprite"] and (x / 16 + y / 16) % 2 == 0:
				s -= 0.06
			if th.sprites and (x * 7 + y * 13) % 29 < 2:      # tufts of grass
				s += 0.10
			img.set_pixel(x, y, Color(s, s, s))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _frame() -> void:
	var size := HIGH - LOW
	var mid := (HIGH + LOW) / 2
	mid.x *= flip
	var rim: Color = {"story": Color("f4e3c3"), "retro": Color("3c2a78"), "modern": Color("ffffff"), "pixel": Color("8a6a4a"), "sprite": Color("986838"), "hd2d": Color("6a4a34")}[th.art]
	kit.box(self, Vector3(size.x + 1.0, 2.1, size.y + 1.0), Vector3(mid.x, -3.3, mid.y), rim.darkened(0.12), 0.3)
	for z in [LOW.y - 0.6, HIGH.y + 0.6]:
		kit.box(self, Vector3(size.x + 3.4, 4.0, 1.7), Vector3(mid.x, -3.3, z), rim, 0.5)
	for x in [LOW.x - 0.6, HIGH.x + 0.6]:
		kit.box(self, Vector3(1.7, 4.0, size.y + 3.0), Vector3(x * flip, -3.3, mid.y), rim, 0.5)
	# Water
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform vec3 deep : source_color;
uniform float bands = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = sin(w.x * 1.3 + TIME * 0.9 + sin(w.z * 0.9) * 1.6) * sin(w.z * 1.9 - TIME * 0.7 + w.x * 0.4);
	float foam = smoothstep(0.80, 0.86, a);
	ALBEDO = mix(deep, vec3(1.0), foam * 0.55 + a * 0.05);
	ROUGHNESS = mix(0.08, 0.9, bands);
	SPECULAR = mix(0.6, 0.1, bands);
	NORMAL = normalize(NORMAL + vec3(a, 0.0, a) * 0.06 * (1.0 - bands));
}"""
	var wm := ShaderMaterial.new()
	wm.shader = sh
	wm.set_shader_parameter("deep", th.water)
	wm.set_shader_parameter("bands", 1.0 if th.art in ["retro", "pixel", "sprite"] else 0.0)
	var pl := PlaneMesh.new()
	pl.size = size
	kit.put(self, pl, Vector3(mid.x, -0.18, mid.y), wm)
	# The table it all stands on
	var ts := Shader.new()
	ts.code = """shader_type spatial;
uniform int kind = 0;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
varying vec3 w;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz;
	vec3 c = a;
	if (kind == 0) {            // wooden planks
		float plank = floor(p.y / 9.0);
		float grain = n(vec2(p.x * 0.16 + plank * 17.0, p.y * 2.6)) * 0.6 + n(vec2(p.x * 0.5, p.y * 7.0)) * 0.4;
		c = mix(a, b, grain * 0.8 + h(vec2(plank, 3.0)) * 0.3);
		c *= 1.0 - 0.45 * smoothstep(0.985, 1.0, abs(fract(p.y / 9.0) * 2.0 - 1.0));
	} else if (kind == 1) {     // tatami mats
		vec2 q = p / vec2(44.0, 22.0);
		float weave = 0.5 + 0.5 * sin(p.y * 9.0);
		c = mix(a, b, weave * 0.35 + n(p * vec2(0.3, 5.0)) * 0.35);
		c = mix(c, vec3(0.05, 0.06, 0.16), step(0.972, abs(fract(q.y) * 2.0 - 1.0)));
	} else if (kind == 2) {     // soft checkered cloth
		vec2 q = step(0.5, fract(p / 14.0));
		c = mix(a, b, (q.x + q.y) * 0.5);
	} else if (kind == 4) {     // the night sky, a long way down
		vec2 g = p / 5.0;
		vec2 i = floor(g);
		float d = length(fract(g) - vec2(h(i), h(i + 7.0)) * 0.8 - 0.1);
		float s = step(0.62, h(i + 3.0)) * smoothstep(0.11, 0.02, d) * (0.6 + 0.4 * sin(TIME * 1.5 + h(i) * 40.0));
		c = mix(a, b, smoothstep(0.35, 0.9, n(p * 0.012) * 0.6 + n(p * 0.03) * 0.4));
		EMISSION = vec3(1.0, 0.95, 0.85) * s * 1.2;
	} else {                    // open water with stepped ripples
		float s = floor((n(p * 0.10 + TIME * 0.05) + n(p * 0.23 - TIME * 0.06) * 0.6) * 5.0) / 5.0;
		c = mix(a, b, s);
	}
	ALBEDO = c;
	if (kind == 4) { EMISSION += c; ALBEDO = vec3(0.0); }
	ROUGHNESS = kind == 0 ? 0.42 : 0.95;
	SPECULAR = kind == 0 ? 0.35 : 0.05;
}"""
	var tm := ShaderMaterial.new()
	tm.shader = ts
	var look: Array = {"story": [0, Color("8a5230"), Color("b9774a")], "retro": [1, Color("a8a860"), Color("7f8a4c")], "modern": [2, Color("ffe6ee"), Color("f9bfd2")], "pixel": [3, Color("2f5f9f"), Color("5b9ad0")], "sprite": [3, Color("2850b0"), Color("4880d8")], "hd2d": [0, Color("3a2418"), Color("6a4630")]}[th.art]
	if th.world == "space":
		look = [4, Color("0d0b26"), Color("3a2168")]
	tm.set_shader_parameter("kind", look[0])
	tm.set_shader_parameter("a", look[1])
	tm.set_shader_parameter("b", look[2])
	var tp := PlaneMesh.new()
	tp.size = Vector2(3000, 3000)
	kit.put(self, tp, Vector3(0, -3.3, 0), tm)

## Rails and arches where a road crosses the river.
func _bridge() -> void:
	for both in lanes:
		for c: Curve3D in both:
			var last := -9.0
			var o := 0.0
			while o < c.get_baked_length():
				var p := c.sample_baked(o)
				if _river_gap(Vector2(p.x * flip, p.z)) < 3.0 and o - last > 0.85:
					last = o
					for side in [-1.0, 1.0]:
						var q: Vector3 = p + side_of(c, o) * side * (ROAD + 0.05)
						kit.box(self, Vector3(0.2, 1.7, 0.2), q - Vector3(0, 0.9, 0), Color("e0453a"), 0.05)
						ball_top(q + Vector3(0, 0.86, 0))
					if _river_gap(Vector2(p.x * flip, p.z)) < 2.2:
						kit.box(self, Vector3(0.5, 3.0, 0.5), p - Vector3(0, 3.6, 0), th.tile, 0.08)
				o += 0.1
			if last > 0.0:
				var to := last
				var from := last
				while from > 0.0 and _river_gap(Vector2(c.sample_baked(from).x * flip, c.sample_baked(from).z)) < 3.0:
					from -= 0.1
				for side in [-1.0, 1.0]:
					var x: float = side * (ROAD + 0.05)
					kit.put(self, strip(c, from, to, x - 0.08, x + 0.08, 0.52, 0.66, 0.02), Vector3.ZERO, kit.mat(Color("e0453a")))

func ball_top(p: Vector3) -> void:
	kit.ball(self, 0.15, p, Color("ffd24d"))

# --- things on the ground ----------------------------------------------------------------------

func _scenery(g) -> void:
	for k in tiles:
		for s in 4:
			var r := k * 4 + s
			var n := kit.landmark(self, g.hoods[r].art)
			var at := m(lift(_flat[k][0][s] + Vector3(0, 0.95, 0), k))
			hoods.append(at)
			n.position = at
			n.scale = Vector3.ONE * ([1.25, 0.82, 0.95, 1.05][s])
			var kind: String = g.regions[r].stop
			var b := kit.stop_building(self, kind)
			b.position = m(lift(_flat[k][1][s] + Vector3(0, 0.95, 0), k))
			b.rotation.y = [0.45, 0.25, -0.35, 0.1][s] * flip
			b.scale = Vector3.ONE * 0.95
		# Volcano: glowing crater and puffs of smoke
		var top := m(lift(Vector3(VOLCANO.x, 5.6, VOLCANO.z), k))
		kit.cyl(self, 1.1, 1.1, 0.2, top - Vector3(0, 0.3, 0), Color("ff8a2e"), 18, 2.2)
		for i in 6:
			var puff := kit.ball(self, 0.8, top, Color("f4ecf4"))
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			puff.set_meta("vent", top)
			smoke.append(puff)
	# Little houses along the roads
	var houses := []
	var walls := [Color("fff3dc"), Color("ffe0b8"), Color("d8ecf5"), Color("ffd9dd")]
	var tops := [Color("e4574c"), Color("3f86c8"), Color("e8a13c"), Color("7a5cd6"), Color("3fa36a")]
	var most := 34 * tiles if tiles < 8 else 180
	for i in 900 * tiles:
		if houses.size() >= most:
			break
		var p := Vector2(_rng.randf_range(LOW.x + 2, HIGH.x - 2), _rng.randf_range(LOW.y + 5, HIGH.y - (1.6 if rows == 1 else 5.0)))
		var d := gap(p.x * flip, p.y)
		if d < 3.0 or d > 5.2 or not _free(p, 1.0) or houses.any(func(q): return q.distance_to(p) < 2.7):
			continue
		houses.append(p)
		var n := kit.house(self, _rng.randf_range(0.72, 0.95), walls[i % 4], tops[i % 5])
		n.position = Vector3(p.x * flip, height(p.x * flip, p.y) - 0.1, p.y)
		n.rotation.y = _rng.randf_range(-0.5, 0.5)
	# Trees, drawn in two big batches
	var meshes := kit.tree_meshes()
	var where := [[], []]
	for i in 4200 * tiles if tiles < 8 else 24000:
		var p := Vector2(_rng.randf_range(LOW.x + 0.6, HIGH.x - 0.6), _rng.randf_range(LOW.y + 1, HIGH.y - 0.6))
		if gap(p.x * flip, p.y) < 2.7 or not _free(p, 0.4) or houses.any(func(q): return q.distance_to(p) < 1.7):
			continue
		# Woods come in clumps
		if sin(p.x * 0.55) + sin(p.y * 0.7 + p.x * 0.2) < _rng.randf_range(-0.6, 1.5):
			continue
		where[0 if sin(p.x * 0.23 + 2.0) > _rng.randf_range(-0.7, 0.7) else 1].append(p)
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[k]
		mm.instance_count = where[k].size()
		for i in where[k].size():
			var p: Vector2 = where[k][i]
			var s := _rng.randf_range(0.75, 1.3)
			var at := Vector3(p.x * flip, height(p.x * flip, p.y) - 0.08, p.y)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.25), s)), at))
			var c := turf(p.x, p.y).lerp(th.leaf, 0.5).darkened(0.12 + _rng.randf() * 0.16)
			if th.art == "modern" and k == 1:
				c = Color("ffb3cf").lightened(_rng.randf() * 0.3)
			elif th.art == "story" and _rng.randf() < 0.14:
				c = [Color("f2a03c"), Color("e8695a"), Color("ffc9dd")][_rng.randi() % 3]
			mm.set_instance_color(i, c)
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)
	# Two balloons over the hills
	for q in range(tiles * 2).map(func(i): return [lift([Vector3(-36, 9.5, -26), Vector3(-4, 10.5, -27)][i % 2], i / 2), th.wheel[[0, 3, 2][i % 3]]]):
		var b := Node3D.new()
		b.position = m(q[0])
		add_child(b)
		kit.ball(b, 1.35, Vector3(0, 1.9, 0), q[1], 1.1)
		for i in 4:
			var band := kit.ball(b, 1.37, Vector3(0, 1.9, 0), Color("fff6e6"), 1.1)
			band.scale = Vector3(0.24, 1.0, 1.0)
			band.rotation.y = i * PI / 4
		kit.cyl(b, 0.75, 0.42, 0.5, Vector3(0, 0.3, 0), q[1].darkened(0.2)).rotation.x = PI
		kit.box(b, Vector3(0.6, 0.45, 0.6), Vector3(0, -0.5, 0), Color("a8714a"), 0.1)
		b.set_meta("bob", _rng.randf() * TAU)
		smoke.append(b)

## Nothing else stands here and it is dry land.
func _free(at: Vector2, pad: float) -> bool:
	var q := drop(at.x, at.y)
	var p := Vector2(q.x, q.y)
	if p.distance_to(Vector2(SPIN_AT.x, SPIN_AT.z)) < 7.4 + pad or _river_gap(at) < 2.4 + pad * 0.5:
		return false
	for s in _flat[int(q.z)][0]:
		if p.distance_to(Vector2(s.x, s.z)) < 3.9 + pad:
			return false
	for s in _flat[int(q.z)][1]:
		if p.distance_to(Vector2(s.x, s.z)) < 3.7 + pad:
			return false
	if p.distance_to(Vector2(VOLCANO.x, VOLCANO.z)) < 5.0 or p.distance_to(Vector2(SNOW_PEAK.x, SNOW_PEAK.z)) < 3.2:
		return false
	return height(at.x * flip, at.y) > 0.3

func wheel_color(i: int) -> Color:
	return th.wheel[i % 4 if i < 8 else i % 4 + 1]

func _spinner(land: int) -> void:
	var base := Node3D.new()
	base.position = m(lift(SPIN_AT, land))
	spins.append(base.position)
	add_child(base)
	kit.cyl(base, 6.3, 6.0, 0.55, Vector3.ZERO, th.tile, 48)
	kit.cyl(base, 5.6, 5.6, 0.1, Vector3(0, 0.52, 0), th.ink, 48)
	wheel = Node3D.new()
	wheels.append(wheel)
	wheel.position.y = 0.62
	base.add_child(wheel)
	for i in 10:
		var a := i * TAU / 10
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 8
		for k in n:
			var p := Vector3(cos(a + k * TAU / 80), 0, sin(a + k * TAU / 80))
			var q := Vector3(cos(a + (k + 1) * TAU / 80), 0, sin(a + (k + 1) * TAU / 80))
			var mid := (p + q).normalized()
			_quad(st, p * 1.0 + Vector3(0, 1.0, 0), p * 5.2 + Vector3(0, 0.42, 0), q * 5.2 + Vector3(0, 0.42, 0), q * 1.0 + Vector3(0, 1.0, 0), (Vector3.UP * 7 + mid).normalized(), 0, 0)
			_quad(st, p * 5.2 + Vector3(0, 0.42, 0), p * 5.2, q * 5.2, q * 5.2 + Vector3(0, 0.42, 0), mid, 0, 0)
		kit.put(wheel, Kit.solid(st.commit_to_arrays()), Vector3.ZERO, kit.mat(wheel_color(i), 0.0, false))
		var rib := kit.box(wheel, Vector3(4.2, 0.12, 0.12), Vector3.ZERO, th.tile, 0.05)
		rib.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.137), Vector3(cos(a) * 3.1, 0.73, sin(a) * 3.1))
		kit.cyl(wheel, 0.15, 0.13, 0.62, Vector3(cos(a) * 4.95, 0.3, sin(a) * 4.95), th.tile, 12)
		var b := a + TAU / 20
		var l := kit.sign_text(wheel, str(i + 1), Vector3(cos(b) * 3.7, 0.72, sin(b) * 3.7), 1.75, Color("20223c") if wheel_color(i).get_luminance() > 0.3 else Color.WHITE)
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		l.render_priority = 2
		l.basis = Basis(Vector3.UP, -b - PI / 2) * Basis(Vector3.RIGHT, -PI / 2 - 0.137)
	kit.cyl(wheel, 1.25, 0.95, 0.5, Vector3(0, 0.85, 0), th.accent, 28)
	kit.ball(wheel, 0.62, Vector3(0, 1.4, 0), th.tile)
	wheel_flick = Node3D.new()
	flicks.append(wheel_flick)
	wheel_flick.position = Vector3(0, 1.0, -6.0)
	base.add_child(wheel_flick)
	kit.cyl(base, 0.34, 0.3, 1.3, Vector3(0, 0.3, -6.0), th.ink, 14)
	var tip := kit.roof(wheel_flick, Vector3(0.95, 1.9, 0.2), Vector3.ZERO, th.accent)
	tip.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.38, 0.75))
	kit.ball(wheel_flick, 0.3, Vector3(0, 0.45, 0), th.tile)

var sun: DirectionalLight3D
var air: Environment

func _lights() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(-0.92, -0.62, 0) if th.art != "hd2d" else Vector3(-0.62, -0.85, 0)      # late in the day
	var ambient: float = {"story": 0.42, "retro": 0.42, "modern": 0.44, "pixel": 0.5, "sprite": 0.5, "hd2d": 0.3}[th.art]
	var soft := Color("fff4ea") if th.art != "retro" else Color("b9a4ff")
	var sky_light: Color = th.sky_top[1].srgb_to_linear().lerp(th.sky_low[1].srgb_to_linear(), 0.5)
	Access.shine(sun, th.sun, {"story": 1.15, "retro": 1.0, "modern": 1.0, "pixel": 1.1, "sprite": 1.0, "hd2d": 1.55}[th.art], soft.srgb_to_linear().lerp(sky_light, 0.6) * ambient, {"retro": 1.1, "sprite": 0.8}.get(th.art, 1.0))
	sun.shadow_enabled = true
	sun.shadow_bias = 0.2
	sun.shadow_normal_bias = 3.5      # no hatching on slopes
	sun.shadow_blur = {"retro": 0.6, "story": 2.2, "modern": 2.2}.get(th.art, 1.6)      # a sun with a size (light_angular_distance) looks the same and costs four times as much
	sun.directional_shadow_max_distance = 130
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if th.art == "sprite":
		sun.directional_shadow_max_distance = 420
	add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = th.sky_top[1]
	sm.sky_horizon_color = th.sky_low[1]
	sm.ground_bottom_color = th.turf[0].darkened(0.3)
	sm.ground_horizon_color = th.sky_low[1]
	sky.sky_material = sm
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = ambient
	e.ambient_light_sky_contribution = 0.6
	e.ambient_light_color = soft
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR      # keeps the toy colors true
	e.ssao_enabled = th.low == 0.0
	e.ssao_radius = 1.4
	e.ssao_intensity = 2.2
	e.glow_enabled = true
	e.glow_intensity = {"story": 0.35, "retro": 0.5, "modern": 0.4, "pixel": 0.25, "sprite": 0.1, "hd2d": 0.8}[th.art]
	e.glow_bloom = {"modern": 0.04, "hd2d": 0.10}.get(th.art, 0.02)
	e.glow_hdr_threshold = 2.2 if th.art == "retro" else 1.0      # toon light is bright; only lamps should glow
	e.fog_enabled = true
	e.fog_light_color = th.sky_low[1].lerp(th.sky_low[3], 0.3)
	e.fog_density = 0.0009 / cols
	e.fog_sky_affect = 0.0
	e.adjustment_enabled = true
	e.adjustment_saturation = {"story": 1.12, "retro": 1.25, "modern": 1.1, "pixel": 1.08, "sprite": 1.2, "hd2d": 1.12}[th.art]
	we.environment = e
	air = e
	add_child(we)

var _t := 0.0
func _process(d: float) -> void:
	_t += d
	for q in kit.spinning:
		q[0].rotate_object_local(q[1], q[2] * d)
	for i in smoke.size():
		var n := smoke[i]
		if n.has_meta("bob"):
			n.position.y += sin(_t * 0.8 + n.get_meta("bob")) * 0.35 * d
			continue
		var k := fposmod(_t * 0.13 + i / 6.0, 1.0)
		n.position = n.get_meta("vent") + Vector3((k * 2.6 + sin(i * 9.0) * 0.5) * flip, k * 5.5, 0)
		n.scale = Vector3.ONE * (0.35 + sin(k * PI) * 1.2)
