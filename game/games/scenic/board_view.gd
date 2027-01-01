extends Control
const Lang := preload("res://scripts/lang.gd")
const Access := preload("res://scripts/access.gd")
const Marks := preload("res://scripts/marks.gd")
## The 3D board on screen: the camera, the cars and the labels floating over them.
const Stories := preload("res://games/scenic/stories.gd")
const Themes := preload("res://scripts/themes.gd")
const Vehicles := preload("res://games/scenic/vehicles.gd")
const Pixels := preload("res://scripts/pixels.gd")
const Land := preload("res://games/scenic/land.gd")
signal ticked
signal built              # a new board stands on the table

const LANE_COLORS := [Color("ffb52e"), Color("22b8b0")]
var th: Dictionary = {}
var game
var land: Land
var cam: Camera3D
var at := {}            # player id -> space index the car has reached
var on := {}            # player id -> [region, road] it is driving on
var cars := {}          # player id -> distance along that road
var hop := {}           # player id -> height of the current bounce
var nodes := {}         # player id -> the 3D car
var heads := {}         # player id -> smoothed heading
var small := {}         # player id -> size, when a crowd shares a space
var slot := {}          # player id -> sideways shift when sharing a space

var look := "board"     # board, wheel or menu, used when no car is followed
var follow := -1        # player the camera follows
var zoom := 1.0         # closer when larger
var center_y := 337.0   # where on screen the subject should sit
var near := -1          # region to look at, for planning on a long board
var fork := -1          # region whose two roads are being offered
var hot := 0            # the road being pointed at
var fork_names := ["", ""]
var flash := -1         # space being revealed
var reach := {}         # index -> number label, while planning
var selected := -1
var focus_player := -1
var room := 1.0            # how much of the usual height is free above the panels
var popups: Array = []  # floating text: {pos, text, color, t}
var _curbs: Array = []
var _curb_region := -1
var _rings: Array[MeshInstance3D] = []
var _beam: MeshInstance3D
var _t := 0.0
var moving := false     # the camera is on its way somewhere
var _pose := []         # current [target, distance, pitch, yaw]
var _rot := 0.0
var _flick := 0.0
var _last := 0

## Builds the board for a game on another thread. What was there stays in view until it is ready.
func setup(g) -> void:
	if not is_inside_tree():      # the far screen is still being put up
		await tree_entered
	_ticket += 1
	var mine := _ticket
	var next := Land.new()
	var style := Themes.cur
	next.prepare(style)
	var task := WorkerThreadPool.add_task(next.build.bind(g), true, "Board")
	_tasks[task] = next
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
		if not _tasks.has(task):      # the screen closed, and _exit_tree cleaned up
			return
	WorkerThreadPool.wait_for_task_completion(task)
	_tasks.erase(task)
	if mine != _ticket:      # something else was asked for meanwhile
		next.free()
		return
	_show(g, next, style)
	built.emit()

var _ticket := 0
var _tasks := {}

func busy() -> bool:
	return not _tasks.is_empty()

func _exit_tree() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
		_tasks[task].free()
	_tasks.clear()

func _show(g, next: Land, style: Dictionary) -> void:
	game = g
	th = style
	follow = -1
	fork = -1
	near = -1
	zoom = 1.0
	flash = -1
	focus_player = -1
	popups.clear()
	_curbs.clear()
	_curb_region = -1
	_rings.clear()
	_pose = []
	for c in get_children():
		remove_child(c)
		c.queue_free()
	land = next
	add_child(land)
	land.bake_icons()
	cam = Camera3D.new()
	cam.fov = 35
	cam.far = 1500
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = th.low == 0.0
	lens.dof_blur_near_enabled = th.low == 0.0
	lens.dof_blur_amount = 0.045 if th.art != "hd2d" else 0.13
	cam.attributes = lens
	add_child(cam)
	if th.art == "sprite":      # no perspective, like a map made of tiles
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		Pixels.lens(cam)
	cam.make_current()
	_quality()
	if not resized.is_connected(_quality):
		resized.connect(_quality)
	at.clear()
	nodes.clear()
	for p in g.players:
		cars[p.id] = 0.0
		on[p.id] = [0, 0]
		at[p.id] = -1
		small[p.id] = 1.0
		if p.pos >= 0:          # a continued game
			var spot: Array = land.spot_lane[p.pos]
			at[p.id] = p.pos
			on[p.id] = [spot[0], spot[1]]
			cars[p.id] = spot[2]
		hop[p.id] = 0.0
		heads[p.id] = Vector3.RIGHT * land.flip
		slot[p.id] = Vector2.ZERO
		nodes[p.id] = _sprite_car(p) if th.art == "pixel" and th.world != "space" else (_flat_car(p) if th.sprites else land.kit.car(land, p.color))
	refresh_riders()
	for i in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.9
		ring.outer_radius = 1.08
		var r := land.kit.put(land, ring, Vector3.ZERO, _glow_mat(Color(1, 0.97, 0.85)))
		r.visible = false
		_rings.append(r)
	var tube := CylinderMesh.new()
	tube.top_radius = 1.5
	tube.bottom_radius = 1.5
	tube.height = 9
	tube.cap_top = false
	tube.cap_bottom = false
	_beam = land.kit.put(land, tube, Vector3.ZERO, _beam_mat())
	_beam.visible = false
	_process(0.0)

## Measures the first seconds of drawing. A computer that can't keep up gets light graphics by itself.
func _watch_speed(d: float) -> void:
	if Access.quality >= 0 or Access.timed or not is_visible_in_tree() or not get_window().has_focus() or Engine.max_fps in range(1, 50):
		_times.clear()
		return
	_times.append(d)
	if _times.size() < 75:
		return
	var late := _times.slice(15)      # the first frames are still loading
	late.sort()
	_times.clear()
	var hz := DisplayServer.screen_get_refresh_rate()
	var usual: float = late[30]      # the middle one, so hiccups don't count
	var goal := 1.0 / hz if hz > 0 else 1.0 / 60
	if usual > maxf(0.028, 1.5 * goal) and Access.tier() > 0:
		Access.slow += 1
	elif Access.full() and usual > 1.2 * goal:      # High looks nearly the same, so it may as well keep up with the screen
		Access.slow += 1
	else:
		Access.timed = true

var _times: Array[float] = []
var _tier := 3                    # the quality this board is drawn in now

func _quality() -> void:
	_tier = Access.tier()
	var vp := get_viewport()
	if vp == null:
		return
	var pixel: bool = th.low > 0.0
	vp.msaa_3d = Viewport.MSAA_DISABLED if pixel else Viewport.MSAA_4X
	# The pixel world is drawn small and blown up, like the handheld games it nods to
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if pixel else Viewport.SCALING_3D_MODE_BILINEAR
	# and keeps its big pixels on every screen
	var px := Vector2(vp.size)
	vp.scaling_3d_scale = clampf(th.low * 900.0 / minf(px.y, px.x / 1.6), 0.1, 1.0) if pixel else Access.sharpness(px)
	if _tier > 1 and not pixel and (_tier == 2 or px.x * px.y > 8.5e6):      # beyond 4K the dots are too small to see the difference
		vp.msaa_3d = Viewport.MSAA_2X
	if _tier < 2 and not pixel:
		vp.msaa_3d = Viewport.MSAA_2X if _tier == 1 else Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][_tier], true)
	var R := RenderingServer
	R.directional_soft_shadow_filter_set_quality([R.SHADOW_QUALITY_SOFT_LOW, R.SHADOW_QUALITY_SOFT_LOW, R.SHADOW_QUALITY_SOFT_LOW, R.SHADOW_QUALITY_SOFT_MEDIUM][_tier])
	# Blur and shade are soft anyway: their cheap versions look the same
	R.camera_attributes_set_dof_blur_bokeh_shape(R.DOF_BOKEH_BOX)
	R.camera_attributes_set_dof_blur_quality(R.DOF_BLUR_QUALITY_LOW, false)
	R.environment_set_ssao_quality(R.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)
	land.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if _tier == 3 and game.lands < 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	land.air.ssao_enabled = th.low == 0.0 and _tier == 3
	land.air.glow_enabled = _tier > 0

func _ready() -> void:
	if land:
		_quality()
		cam.make_current()

func _glow_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m

func _beam_mat() -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, blend_add, shadows_disabled;\nvoid fragment() { ALBEDO = vec3(1.0, 0.93, 0.7); ALPHA = pow(clamp(UV.y * 2.0, 0.0, 1.0), 2.0) * 0.4; }"
	var m := ShaderMaterial.new()
	m.shader = s
	return m

## The pixel theme keeps its hand-drawn people: flat sprites in a 3D world.
func _sprite_car(p: Dictionary) -> Node3D:
	var n := Node3D.new()
	land.add_child(n)
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 72)
	vp.transparent_bg = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Control.new()
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.draw.connect(func(): Vehicles.draw(c, Vector2(48, 52), p, n.get_meta("flip", false)))
	vp.add_child(c)
	n.add_child(vp)
	var s := Sprite3D.new()
	s.texture = vp.get_texture()
	s.pixel_size = 0.05
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.position.y = 1.5
	n.add_child(s)
	var blob := CylinderMesh.new()
	blob.top_radius = 0.85
	blob.bottom_radius = 0.85
	blob.height = 0.02
	land.kit.put(n, blob, Vector3(0, 0.02, 0), _glow_mat(Color(0.1, 0.1, 0.25, 0.35)))
	n.set_meta("art", c)
	return n

## The sprite styles draw the real car as a small picture, seen from wherever the camera is.
func _flat_car(p: Dictionary) -> Node3D:
	var n := Pixels.new()
	land.add_child(n)
	n.rate = 15.0
	n.setup(Vector2i(88, 66) if th.art == "hd2d" else Vector2i(64, 48), 3.9, 0.95, th)
	n.set_meta("car", land.kit.car(n.root, p.color))
	var blob := CylinderMesh.new()
	blob.top_radius = 1.0
	blob.bottom_radius = 1.0
	blob.height = 0.02
	if th.art == "sprite":
		n.card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.kit.put(n, blob, Vector3(0, 0.03, 0), _glow_mat(Color(0.1, 0.1, 0.25, 0.4)))
	return n

## Call after somebody marries or has a child.
func refresh_riders() -> void:
	if game == null:
		return
	for p in game.players:
		var key := "%s %d" % [p.get("married", false), p.get("kids", 0)]
		if nodes.has(p.id) and not nodes[p.id].has_meta("art") and nodes[p.id].get_meta("riders", "") != key:
			nodes[p.id].set_meta("riders", key)
			land.kit.fill_seats(nodes[p.id].get_meta("car", nodes[p.id]), p)

# --- driving ----------------------------------------------------------------------------------

func _road_of(id: int) -> Curve3D:
	return land.lanes[on[id][0]][on[id][1]]

## Drives one car space by space. on_space is called with each space entered.
func drive(p: Dictionary, spaces: Array, step := 0.3, on_space := Callable()) -> void:
	for idx in spaces:
		var to: Array = land.spot_lane[idx]
		var from := 0.0
		var road: int = to[1]
		var was: int = at[p.id]
		if was >= 0 and land.spot_lane[was][0] == to[0]:
			from = land.spot_lane[was][2]
			road = land.spot_lane[was][1] if land.spot_lane[was][1] == 1 else road
		on[p.id] = [to[0], road]
		var goal: float = to[2] if road == to[1] else _road_of(p.id).get_baked_length()
		var t := create_tween()
		t.tween_method(func(k):
			cars[p.id] = lerpf(from, goal, k)
			hop[p.id] = sin(k * PI) * 0.55, 0.0, 1.0, step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await t.finished
		at[p.id] = idx
		hop[p.id] = 0.0
		if on_space.is_valid():
			on_space.call(idx)

## Every car drives at the same time.
func move_all(speed := 1.0) -> void:
	var longest := 0
	for p in game.players:
		longest = maxi(longest, p.pos - at[p.id])
	if longest == 0:
		return
	var step := minf(0.3, 2.2 / longest) * speed
	near = game.region_now() if game.lands > 1 else -1
	for p in game.players:
		if p.pos > at[p.id]:
			drive(p, range(at[p.id] + 1, p.pos + 1), step)
	var t := create_tween()
	t.tween_interval(step * longest + 0.12)
	await t.finished

func car_at(id: int) -> Vector3:
	return _road_of(id).sample_baked(cars[id])

func _place_cars(d: float) -> void:
	# Cars sharing a space line up two by two
	var groups := {}
	for p in game.players:
		groups.get_or_add(Vector2i(Vector2(car_at(p.id).x, car_at(p.id).z) / 1.2), []).append(p.id)
	for g in groups.values():
		for i in g.size():
			var want := Vector2.ZERO
			small[g[i]] = lerpf(small.get(g[i], 1.0), 0.78 if g.size() > 4 else 1.0, 1.0 - exp(-d * 8.0))
			if g.size() > 4:
				want = Vector2(1.95 - 1.3 * (i / 2), -0.6 if i % 2 else 0.6)
			elif g.size() > 1:
				want = Vector2((0.95 if i < 2 else -0.95) if g.size() > 2 else 0.0, -0.74 if i % 2 else 0.74)
			slot[g[i]] = slot[g[i]].lerp(want, 1.0 - exp(-d * 8.0))
	for p in game.players:
		var id: int = p.id
		var n: Node3D = nodes[id]
		var c := _road_of(id)
		var dir := Land.heading(c, maxf(cars[id], 0.3))
		heads[id] = heads[id].lerp(dir, 1.0 - exp(-d * 10.0)).normalized()
		var f: Vector3 = heads[id]
		var side := Vector3(-f.z, 0, f.x).normalized()
		n.position = car_at(id) + side * slot[id].y + f * slot[id].x + Vector3(0, 0.14 + hop[id], 0)
		if n.has_meta("art"):
			n.set_meta("flip", (cam.basis.inverse() * f).x < 0.0)
			n.get_meta("art").queue_redraw()
			continue
		var turn := Basis(f, f.cross(-side).normalized() * -1.0 if f.cross(side).y < 0 else f.cross(side).normalized() * -1.0, side).orthonormalized()
		var body: Node3D = n
		if n.has_meta("car"):
			# Sixteen directions, like frames on a sprite sheet
			var yaw := snappedf(atan2(f.x, f.z), TAU / 16)
			body = n.get_meta("car")
			body.basis = cam.basis.inverse() * Basis(Vector3.UP, yaw - PI / 2)
			n.scale = Vector3.ONE * 1.12 * small[id]
		else:
			n.basis = turn
			n.scale = Vector3.ONE * 1.12 * small[id]
		for w in body.get_meta("wheels"):
			w.rotation.z = -cars[id] / 0.25

# --- spinner -----------------------------------------------------------------------------------

func spin_to(n: int, speed := 1.0) -> void:
	var goal := -(n - 0.5) * TAU / 10 + randf_range(-0.2, 0.2)
	_rot = fposmod(_rot, TAU)
	goal += TAU * ceilf((_rot - goal) / TAU) + TAU * 5
	var t := create_tween()
	t.tween_method(func(v):
		_rot = v
		var k := int(floor(v / (TAU / 10)))
		if k != _last:
			_last = k
			_flick = 0.35
			ticked.emit(), _rot, goal, 3.0 * speed).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await t.finished

## The number under the pointer, read from where the wheel really is.
func wheel_shows() -> int:
	var d: Vector3 = land.wheel.global_basis.inverse() * Vector3(0, 0, -1)
	return int(fposmod(atan2(d.z, d.x), TAU) / (TAU / 10)) + 1

# --- camera --------------------------------------------------------------------------------------

func _dir(pitch: float, yaw: float) -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))

## The closest distance at which every point fits the free part of the screen.
func _fit(pts: Array, mid: Vector3, pitch: float, yaw: float, half: Vector2) -> float:
	var b := Basis.looking_at(-_dir(pitch, yaw))
	var px := size.y / (2.0 * tan(deg_to_rad(cam.fov / 2)))
	var best := 5.0
	for p in pts:
		var q: Vector3 = b.inverse() * (p - mid)
		best = maxf(best, maxf(absf(q.x) * px / half.x, absf(q.y) * px / half.y) + q.z)
	return best

func _want() -> Array:
	var f := land.flip
	if fork >= 0:
		var pts := []
		for road in 2:
			var c: Curve3D = land.lanes[fork][road]
			for i in 13:
				pts.append(c.sample_baked(c.get_baked_length() * i / 12.0))
		var box := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			box = box.expand(p)
		var yaw: float = [-1.15, -0.1, 0.1, 1.15][fork % 4] * f
		var tip := 0.86
		if th.art == "sprite":
			yaw = 0.0
			tip = 0.92
		return [box.get_center(), _fit(pts, box.get_center(), tip, yaw, Vector2(size.x / 2 - 100, 178 * room)), tip, yaw]
	if look == "wheel" and follow >= 0:
		return [land.spins[on[follow][0] / 4] + Vector3(0, 0.6, 0), 23.0 * size.y / 900.0, 1.0, 0.0]
	if follow >= 0:
		var p := car_at(follow)
		var region: int = on[follow][0]
		var yaw: float = [-0.55, -0.12, 0.1, 0.5][region % 4] * f
		return [p + Vector3(0, 0.6, 0) + heads[follow] * 1.2, 38.0 / zoom * size.y / 900.0, 0.68, yaw]
	if near >= 0:
		var c: Curve3D = land.lanes[near][0]
		var pts := []
		for i in 15:
			pts.append(c.sample_baked(c.get_baked_length() * i / 14.0))
		if game.players.any(func(p): return at[p.id] >= 0 and on[p.id][0] == near - 1):
			pts.append(land.lanes[near - 1][0].sample_baked(land.lanes[near - 1][0].get_baked_length()))
		var box := AABB(pts[0], Vector3.ZERO)
		for p in pts:
			box = box.expand(p)
		var turn: float = [-0.5, -0.1, 0.1, 0.5][near % 4] * f
		var lean := 0.82
		if th.art == "sprite":
			turn = 0.0
			lean = 0.92
		return [box.get_center(), _fit(pts, box.get_center(), lean, turn, Vector2(size.x / 2 - 140, 190 * room)), lean, turn]
	var corners := []
	for x in [land.LOW.x + 2, land.HIGH.x - 2]:
		for z in [land.LOW.y + 2, land.HIGH.y - 1.5]:
			corners.append(land.m(Vector3(x, 1, z)))
	var pitch: float = 0.6 if land.rows == 1 else 0.8
	pitch = clampf(pitch + (room - 1.0) * 0.35, pitch, 1.0)      # a squarer screen looks down more, to fill its height
	if th.art == "sprite":
		pitch = 0.92
	var sway := sin(_t * 0.12) * (0.22 / land.cols) if look == "menu" and not Access.calm else 0.0
	var middle: Vector2 = (land.LOW + land.HIGH) / 2
	var mid := land.m(Vector3(middle.x, 0, middle.y + 0.75))
	return [mid, _fit(corners, mid, pitch, sway, Vector2(size.x / 2 - 10, (290 if th.art != "sprite" or look == "menu" else 250) * room)), pitch, sway]

func _near(w: Array) -> bool:
	return _pose[0].distance_to(w[0]) < 7.0 and absf(_pose[1] - w[1]) < 6.0 and absf(_pose[3] - w[3]) < 0.2

func _move_camera(d: float) -> void:
	var w := _want()
	if th.art == "sprite":
		w[2] = 0.92 if look != "wheel" or follow < 0 else 1.15
		w[3] = 0.0
	if _pose.is_empty() or d == 0.0 or Access.calm and not _near(w):      # a cut instead of a swoop
		_pose = w
	else:
		var k := 1.0 - exp(-d * (4.2 if follow >= 0 and look != "wheel" and fork < 0 else 3.2))
		for i in 4:
			_pose[i] = lerp(_pose[i], w[i], k)
	moving = _pose[0].distance_to(w[0]) > 0.05 or absf(_pose[1] - w[1]) > 0.05
	var out := _dir(_pose[2], _pose[3])
	var dist: float = _pose[1]
	# Shift the picture so the subject sits above the panels
	var unit := 2.0 * dist * tan(deg_to_rad(cam.fov / 2)) / size.y
	cam.v_offset = -(size.y / 2 - center_y) * unit
	cam.position = _pose[0] + out * dist
	if th.art == "sprite":
		cam.size = unit * size.y
		cam.position = _pose[0] + out * 250.0
	cam.basis = Basis.looking_at(-out)
	var lens: CameraAttributesPractical = cam.attributes
	var tilt: bool = th.art == "hd2d"      # a narrow band in focus makes the world look like a model
	lens.dof_blur_far_distance = dist * (1.12 if tilt else 1.25) + (1.0 if tilt else 3.0)
	lens.dof_blur_far_transition = dist * (0.5 if tilt else 0.9)
	lens.dof_blur_near_distance = dist * (0.86 if tilt else 0.62)
	lens.dof_blur_near_transition = dist * 0.3
	lens.dof_blur_far_enabled = Access.full() and th.low == 0.0
	lens.dof_blur_near_enabled = Access.full() and th.low == 0.0
	if th.art != "sprite":      # shadows only as far as the camera looks: sharper, and the map can be smaller
		land.sun.directional_shadow_max_distance = clampf(dist * 2.2, 50.0, 130.0)
	if _tier == 3 and th.low == 0.0:      # from far away the shade in corners is smaller than a dot
		var shade := clampf((190.0 - dist) / 50.0, 0.0, 1.0)
		land.air.ssao_intensity = 2.2 * shade
		land.air.ssao_enabled = shade > 0.0
	land.turn_icons(_pose[3])

func screen_of(p: Vector3) -> Vector2:
	return cam.unproject_position(p)

func spot_on_screen(idx: int) -> Vector2:
	return screen_of(land.spots[idx])

# --- forks ----------------------------------------------------------------------------------------

## The two roads through a region as they appear on screen.
func lane(s: int, road: int) -> PackedVector2Array:
	var c: Curve3D = land.lanes[s][road]
	var out := PackedVector2Array()
	for i in 41:
		out.append(screen_of(c.sample_baked(c.get_baked_length() * i / 40.0)))
	return out

## Which offered road is under this point of the screen: 0, 1 or -1.
func lane_at(p: Vector2) -> int:
	if fork < 0:
		return -1
	var best := -1
	var near := 44.0
	for k in 2:
		var pts := lane(fork, k)
		for i in pts.size() - 1:
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]))
			if d < near:
				near = d
				best = k
	return best

## Lit curbs along both roads, with light running toward the next stop.
func _light_curbs() -> void:
	if _curb_region != fork:
		for c in _curbs:
			for n in c:
				n.queue_free()
		_curbs.clear()
		_curb_region = fork
		if fork >= 0:
			var sh := Shader.new()
			sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 col : source_color;
uniform float on = 0.0;
void fragment() {
	float run = smoothstep(0.25, 0.5, abs(fract(UV.y * 0.35 - TIME * 1.3) - 0.5) * 2.0);
	ALBEDO = mix(col * 0.75, mix(vec3(1.0), col * 1.35, run), on);
}"""
			for k in 2:
				var c: Curve3D = land.lanes[fork][k]
				var pair := []
				for side in [-1.0, 1.0]:
					var m := ShaderMaterial.new()
					m.shader = sh
					m.set_shader_parameter("col", LANE_COLORS[k])
					var x: float = side * (Land.ROAD + 0.18)
					pair.append(land.kit.put(land, land.strip(c, 1.6, c.get_baked_length() - 1.6, x - 0.2, x + 0.2, -0.2, 0.3), Vector3.ZERO, m))
				_curbs.append(pair)
	for k in _curbs.size():
		for n in _curbs[k]:
			n.material_override.set_shader_parameter("on", 1.0 if k == hot else 0.0)
			n.scale.y = lerpf(n.scale.y, 1.0, 0.2)

# --- every frame ------------------------------------------------------------------------------------

func popup(idx: int, text: String, col: Color) -> void:
	popups.append({"pos": land.spots[idx] + Vector3(0, 2.2, 0), "text": text, "color": col, "t": 0.0})

func _process(d: float) -> void:
	if game == null or land == null:
		return
	_t += d
	_watch_speed(d)
	if _tier != Access.tier():
		_quality()
	_move_camera(d)
	_place_cars(d)
	_light_curbs()
	_flick = lerpf(_flick, 0.0, minf(d * 14.0, 1.0))
	for i in land.wheels.size():
		land.wheels[i].rotation.y = PI / 2 - _rot      # wedge 1 starts at the pointer, on the far side
		land.flicks[i].rotation.y = _flick
	for i in _rings.size():
		_rings[i].visible = flash >= 0
		if flash >= 0:
			var g := fposmod(_t * 0.9 + i / 3.0, 1.0)
			_rings[i].position = land.spots[flash] + Vector3(0, 0.3 + g * 0.5, 0)
			_rings[i].scale = Vector3.ONE * (1.1 + g * 2.2)
			_rings[i].material_override.albedo_color.a = 1.0 - g
	_beam.visible = flash >= 0
	if flash >= 0:
		_beam.position = land.spots[flash] + Vector3(0, 4.6, 0)
	for q in popups:
		q.t += d
	popups = popups.filter(func(q): return q.t < 1.5)
	queue_redraw()

func _plate(at_p: Vector2, lines: Array, fill: Color, edge: Color, text: Color, px := 20, clear := []) -> Rect2:
	var f := get_theme_default_font()
	lines = lines.map(Lang.t)
	px = int(px * Access.text_size())
	var w := 0.0
	var h := 10.0
	for i in lines.size():
		var s := px if i == 0 else px - 5
		w = maxf(w, f.get_string_size(lines[i], 0, -1, s).x)
		h += s * 1.3
	w += 28
	var r := Rect2(at_p - Vector2(w / 2, h), Vector2(w, h))
	r.position.x = clampf(r.position.x, 6, size.x - 6 - w)
	r.position.y = maxf(r.position.y, 110)      # below the scores and the journey strip
	for k in clear.size():      # names never cover each other
		for q in clear:
			if q.intersects(r):
				r.position.y = q.end.y + 2
	clear.append(r)
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(th.radius)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 5
	draw_style_box(sb, r)
	var y := r.position.y + 5
	for i in lines.size():
		var s := px if i == 0 else px - 5
		y += s * 1.3
		draw_string(f, Vector2(r.position.x, y - s * 0.28), lines[i], HORIZONTAL_ALIGNMENT_CENTER, w, s, text if i == 0 else (th.gold if fill == th.panel else text))
	return r

func _draw() -> void:
	if game == null or land == null or cam == null or not cam.is_inside_tree():
		return
	var f := get_theme_default_font()
	# Neighborhood names, on the full view of the board
	if fork < 0 and follow < 0 and look == "board":
		var said := []
		for s in land.hoods.size():
			var h: Dictionary = game.hoods[s]
			var at_p := screen_of(land.hoods[s] + Vector3(0, 6.4, 0))
			if "roads" in game or game.lands > 1 and near < 0:
				if game.lands == 1:
					_plate(at_p, [h.name, game.regions[s].chapter], th.panel, th.edge, th.text, 18, said)
				elif game.regions[s].first:
					_plate(at_p, [game.regions[s].chapter], th.panel, th.edge, th.text, 18, said)
				continue
			if near >= 0 and s != near:
				continue
			var fx := []
			for k in h.fx:
				fx.append("+%d %s" % [h.fx[k], {"xp": "experience"}.get(k, k)])
			_plate(at_p, [h.name, "%s: %s" % [Stories.spaces[h.type].name, ", ".join(fx)]], th.panel, th.edge, th.text, 18, said)
	if fork >= 0:
		for k in [1 - hot, hot]:
			var c: Curve3D = land.lanes[fork][k]
			var p := screen_of(c.sample_baked(c.get_baked_length() * 0.5) + Vector3(0, 1.4, 0))
			var lit: bool = k == hot
			p.y = maxf(p.y, 128)
			_plate(p, [fork_names[k]], LANE_COLORS[k] if lit else th.panel, LANE_COLORS[k], Color("20223c") if lit else th.text, 25 if lit else 21)
	for i in reach:
		var p := spot_on_screen(i)
		draw_circle(p, 17, Color(th.panel, 0.95), true, -1, true)
		draw_arc(p, 17, 0, TAU, 32, th.text, 2.5, true)
		draw_string(f, p + Vector2(-20, 7), str(reach[i]), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, th.text)
	if selected >= 0:
		draw_arc(spot_on_screen(selected), 24 + sin(_t * 5) * 2, 0, TAU, 40, Color("ff5a48"), 6, true)
	if nodes.has(focus_player) and look != "wheel":
		var c := screen_of(nodes[focus_player].position + Vector3(0, 3.2 if nodes[focus_player].has_meta("art") else 2.1, 0)) + Vector2(0, sin(_t * 5) * 4)
		draw_colored_polygon([c + Vector2(-15, -19), c + Vector2(15, -19), c + Vector2(0, 3)], th.ink)
		draw_colored_polygon([c + Vector2(-10, -16), c + Vector2(10, -16), c + Vector2(0, -2)], game.players[focus_player].color)
	if Access.names and fork < 0 and look != "wheel":
		var taken := []
		for p in game.players:
			if nodes.has(p.id):
				var at_n := screen_of(nodes[p.id].position + Vector3(0, 2.0, 0))
				var spot := Rect2(at_n - Vector2(60, 30), Vector2(120, 30))
				while taken.any(func(r): return r.intersects(spot)):      # cars side by side stack their names
					spot.position.y -= 32
				taken.append(spot)
				_plate(spot.position + Vector2(60, 30), [p.name], th.panel, p.color, th.text, 16)
	for q in popups:
		var a := clampf((1.5 - q.t) * 2.0, 0, 1)
		var p: Vector2 = screen_of(q.pos) - Vector2(200, 60 * ease(minf(q.t, 1.0), 0.4))
		draw_string_outline(f, p, Lang.t(q.text), HORIZONTAL_ALIGNMENT_CENTER, 400, 34, 10, Color(th.ink, a))
		draw_string(f, p, Lang.t(q.text), HORIZONTAL_ALIGNMENT_CENTER, 400, 34, Color(q.color, a))
	if th.art == "modern" and not Access.calm:        # drifting petals
		for i in int(34 * size.x / 1600.0):
			var p := Vector2(fposmod(i * 131.0 + _t * (22 + i % 5 * 9), size.x + 80) - 40, fposmod(i * 89.0 + _t * (16 + i % 4 * 8) + sin(_t + i) * 14, size.y + 40) - 20)
			draw_set_transform(p, _t * 0.8 + i, Vector2.ONE * (0.8 + i % 4 * 0.35))
			draw_colored_polygon([Vector2(-6, 0), Vector2(0, -4), Vector2(7, 0), Vector2(0, 4)], Color(1, 0.78, 0.87, 0.9))
		draw_set_transform(Vector2.ZERO)
