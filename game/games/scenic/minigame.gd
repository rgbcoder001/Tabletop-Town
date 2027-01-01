extends Control
## Ten-second contests that everyone plays at once, one key each.
## Add to the tree, then: var scores = await mg.play(players, bold_font, pace)
signal finished(scores)
signal cue(id)
signal ready_to_go(i)             # online: a player here pressed ready
signal scored(i, v)               # online: a player here finished, v = [score, taps, browning]

# By player, not by place in the row: a contest between two people keeps everyone on their own key
# The back row plays on the number keys, straight above the front row's letters
const Lang := preload("res://scripts/lang.gd")
const Access := preload("res://scripts/access.gd")
const Pad := preload("res://scripts/pad.gd")
const Marks := preload("res://scripts/marks.gd")
## Two or more people on one controller each get a part of it.
const ZONES := [[JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT], [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y], [JOY_BUTTON_LEFT_SHOULDER], [JOY_BUTTON_RIGHT_SHOULDER]]
var KEYS: Array:
	get: return Access.keys
const GAMES := ["toast", "airbed", "kettle"]
const INFO := {
	"toast": ["Perfect Toast", "Press once to pop your toast. Closest to golden wins."],
	"airbed": ["Guest Bed", "Tap to pump it up. Biggest bed wins, but too much and it bursts."],
	"kettle": ["Wait for the Kettle", "Press when the kettle whistles. Ignore everything else."],
}
const GOLDEN := 0.68
const DECK := Vector3(0, 4.9, -3.6)      # where the back row stands
const Themes := preload("res://scripts/themes.gd")
const People := preload("res://scripts/people.gd")
const Kit := preload("res://scripts/kit.gd")
const Stories := preload("res://games/scenic/stories.gd")
const Stage := preload("res://scripts/stage.gd")
const Figure := preload("res://scripts/figure.gd")
const PLATE := 84.0        # height of the name plates along the bottom
var INK: Color = Themes.cur.ink
var CREAM: Color = Themes.cur.text
var SOFT: Color = Themes.cur.soft
var GOLD: Color = Themes.cur.gold

var kind := "toast"
var players: Array = []
var paused := func(): return false
var mine := func(_p): return true      # online: who plays on this screen
var apart := false                     # online: results arrive later
var luck := RandomNumberGenerator.new()      # online, the same hidden limits for everybody
var state := "ready"      # ready, count, play, done
var t := 0.0
var length := 6.0
var bold: Font
var ready_flags := []
var scores := []
var out := []              # finished playing, per player
var taps := []
var limit := 24            # airbed: hidden bursting point, same for everyone
var whistle := 4.0
var decoys := []
var bot_plan := []
var _pace := 1.0
var _beep := -1
var vp: SubViewport
var kit: Kit
var world: Node3D
var cam: Camera3D
var sets: Array = []       # the 3D things belonging to each player
var _confetti: Array = []  # [node, x, speed, phase]
var _time := 0.0

func play(who: Array, font: Font, pace: float, which := "") -> Array:
	players = who
	bold = font
	_pace = pace
	apart = ready_to_go.has_connections()
	if not apart:
		luck.randomize()
	kind = which if which != "" else GAMES[luck.randi() % GAMES.size()]
	limit = luck.randi_range(20, 32)
	whistle = luck.randf_range(3.0, 5.6)
	var noises: Array = Stories.cur.get("decoys", ["Doorbell!", "Phone!", "Cat!"])
	decoys = [[noises[0], 1.0], [noises[1], 2.1]]
	if whistle > 4.2:
		decoys.append([noises[2], 3.3])
	length = {"toast": 5.0, "airbed": 6.0, "kettle": whistle + 1.6}[kind]
	for p in who:
		ready_flags.append(p.bot)
		scores.append(0.0)
		out.append(false)
		taps.append(0)
		var plan := 0.0
		match kind:
			"toast": plan = length * pow(clampf(GOLDEN + randfn(0.0, 0.08), 0.2, 0.98), 1.0 / 1.5)
			"airbed": plan = limit * randf_range(0.6, 1.06)      # pumps they will attempt
			"kettle": plan = whistle + randf_range(0.28, 0.7) if randf() > 0.1 else decoys[1][1] + 0.3
		bot_plan.append(plan)
	_build()
	var result: Array = await finished
	return result

## The part of the screen that belongs to one player; clicking in it counts as their key.
func column(i: int) -> Rect2:
	var at_p := _spot(i) + Vector3(0, 0, 1.0)
	var k := size.x / vp.size.x
	var mid := cam.unproject_position(at_p).x * k
	var next := cam.unproject_position(at_p + Vector3(_gap(), 0, 0)).x * k
	var y := 0.0
	var h := size.y
	if _two_rows():
		var line := cam.unproject_position(Vector3(0, DECK.y - 1.1, DECK.z + 1.9)).y * k
		y = line if i < _front() else 0.0
		h = size.y - line if i < _front() else line
	return Rect2(mid - (next - mid) / 2 + 6, y, next - mid - 12, h)

func _info() -> Array:
	return Stories.cur.get("minigames", {}).get(kind, INFO[kind])

## People playing on this screen.
func _here() -> Array:
	return range(players.size()).filter(func(i): return mine.call(players[i]) and not players[i].bot)

## Who shares this controller. People claim one by using it on their own turn; anybody left over
## takes the next free one when it is first pressed.
func _crew(d: int) -> Array:
	var here := _here()
	if here.size() == 1:
		return here
	var crew := here.filter(func(i): return Pad.claims.get(players[i].id, -1) == d)
	if crew.is_empty():
		for i in here:
			if Pad.claims.get(players[i].id, -1) < 0:
				Pad.claims[players[i].id] = d
				return [i]
	return crew

## Which player a key, button, click or touch belongs to, or -1.
func _whose(e: InputEvent) -> int:
	var here := _here()
	if e is InputEventKey:
		for i in here:
			if e.physical_keycode == KEYS[players[i].id] or (e.physical_keycode == 0 and e.keycode == KEYS[players[i].id]):
				return i
		if here.size() == 1 and (e.keycode in [KEY_SPACE, KEY_ENTER] or e.physical_keycode in [KEY_SPACE, KEY_ENTER]):
			return here[0]      # alone at this screen: the big keys work too
	elif e is InputEventJoypadButton and not e.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE]:
		var crew := _crew(e.device)
		if crew.size() == 1:
			return crew[0]
		for k in mini(crew.size(), 4):
			if e.button_index in ZONES[k]:
				return crew[k]
	elif e is InputEventScreenTouch or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		var at: Vector2 = get_global_transform().affine_inverse() * e.position
		if here.size() == 1 and Rect2(Vector2.ZERO, size).has_point(at):
			return here[0]
		for i in here:
			if column(i).has_point(at):
				return i
	return -1

func _input(e: InputEvent) -> void:
	if paused.call() or players.is_empty() or e is InputEventKey and e.echo:
		return
	var i := _whose(e)
	if i < 0:
		return
	get_viewport().set_input_as_handled()
	if e.is_pressed():
		held[i] = 0.0
		press(i)
	else:
		held.erase(i)

## What to press, in a word: for the key on the stage and for the line below the name.
func control(i: int) -> Array:
	var id: int = players[i].id
	var d: int = Pad.claims.get(id, -1)
	var alone := _here().size() == 1
	if alone and Pad.how == "pad":
		d = Pad.device
	if d >= 0:
		var crew := _crew(d)
		if crew.size() < 2:
			return [Pad.letter(Pad.accept_button(d), d).left(2), "any button"]
		return [["+", "the D-pad"], [Pad.letter(JOY_BUTTON_A, d).left(1), "a face button"], [Pad.letter(JOY_BUTTON_LEFT_SHOULDER, d), Pad.letter(JOY_BUTTON_LEFT_SHOULDER, d)], [Pad.letter(JOY_BUTTON_RIGHT_SHOULDER, d), Pad.letter(JOY_BUTTON_RIGHT_SHOULDER, d)]][mini(crew.find(i), 3)]
	if Pad.how == "touch" or Access.phone():
		return ["", "the screen" if alone else "here"]
	return [Access.key_name(id), Access.key_name(id)]

var held := {}            # who is keeping their button down, and for how long

func press(i: int) -> void:
	if state == "ready":
		if not ready_flags[i]:
			ready_flags[i] = true
			cue.emit("click")
			sets[i].fig.set_mood("happy")
			if apart:
				ready_flags[i] = false      # until everybody has heard it
				ready_to_go.emit(i)
	elif state == "play" and not out[i]:
		match kind:
			"toast":
				scores[i] = maxf(0.01, 1.0 - absf(browning() - GOLDEN))
				out[i] = true
				sets[i].brown = browning()
				sets[i].since = 0.0
				cue.emit("click")
			"airbed":
				taps[i] += 1
				sets[i].pulse = 1.0
				cue.emit("tick")
				scores[i] = float(taps[i])
				if taps[i] > limit:
					scores[i] = 0.0
					out[i] = true
					cue.emit("bad")
					_burst(i)
			"kettle":
				out[i] = true
				scores[i] = 0.0 if t < whistle else 1.0 / (0.05 + t - whistle)
				cue.emit("bad" if t < whistle else "click")

## Online: somebody, here or far away, is ready.
func all_ready(i: int) -> void:
	ready_flags[i] = true
	sets[i].fig.set_mood("happy")

## Online: somebody's result.
func result(i: int, v: Array) -> void:
	got[i] = v
	scores[i] = float(v[0])
	taps[i] = int(v[1])
	out[i] = true
	if kind == "toast":
		sets[i].brown = float(v[2])
	sets[i].since = 0.0
	if kind == "airbed" and not mine.call(players[i]) and taps[i] > limit:
		_burst(i)

var got := {}              # online: the results that have arrived

func browning() -> float:
	return pow(clampf(t / length, 0, 1), 1.5)

func _process(d: float) -> void:
	queue_redraw()
	if players.is_empty() or paused.call():
		return
	if state in ["play", "count"]:
		d *= Access.rate()
	t += d
	_time += d
	_animate(d)
	match state:
		"ready":
			if not ready_flags.has(false) and t > 1.4 * _pace:
				_go("count")
		"count":
			if int(t / 0.6) != _beep:
				_beep = int(t / 0.6)
				cue.emit("tick")
			if t >= 1.8:
				_go("play")
		"play":
			for i in players.size():
				if players[i].bot and not out[i] and mine.call(players[i]):
					if kind == "airbed":
						if taps[i] < int(bot_plan[i]) and t * 6.0 > taps[i]:
							press(i)
					elif t >= bot_plan[i]:
						press(i)
			if kind == "airbed" and Access.hold:      # keeping it down pumps by itself
				for i in held:
					held[i] += d
					if held[i] > 0.16 and not out[i]:
						held[i] = 0.0
						press(i)
			if kind == "toast" and browning() >= GOLDEN - 0.06 and _beep != 99:      # heard as well as seen
				_beep = 99
				cue.emit("tick")
			if kind == "kettle" and t >= whistle and _beep != 99:
				_beep = 99
				cue.emit("stage")
			if apart:
				var here := range(players.size()).filter(func(i): return mine.call(players[i]))      # computers too
				if t >= length or here.all(func(i): return out[i]):
					for i in here:
						out[i] = true
						scored.emit(i, [scores[i], taps[i], sets[i].get("brown", 0.0)])
					_go("wait")
			elif t >= length or not out.has(false):
				_go("done")
		"wait":
			if got.size() == players.size() and t > 0.3:
				_go("done")
		"done":
			if t >= 2.4 * _pace:
				set_process(false)
				finished.emit(scores)

func _go(s: String) -> void:
	state = s
	t = 0.0
	_beep = -1
	if s == "done":
		cue.emit("good")
	for i in players.size() if s != "wait" else 0:
		var won: bool = scores[i] > 0.0 and scores[i] >= scores.max()
		sets[i].fig.set_mood({"count": "wow", "play": "calm", "done": "happy" if won else ("sad" if scores[i] <= 0.0 else "calm")}[s])
		if s == "done" and won and not Access.calm:
			for k in 30:
				var bit := kit.box(world, Vector3(0.22, 0.03, 0.14), Vector3.ZERO, Themes.cur.wheel[k % 4], 0.01)
				_confetti.append([bit, _spot(i) + Vector3(randf_range(-1.9, 1.9), 0, 0), randf_range(0.3, 0.55), randf()])

func _text(s: String, r: Rect2, y: float, px: int, col: Color, heavy := false) -> void:
	s = Lang.t(s)
	draw_string(bold if heavy else get_theme_default_font(), Vector2(r.position.x, r.position.y + y), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, Themes.legible(col))

func _verdict(i: int) -> String:
	if scores[i] <= 0.0:
		return {"toast": "Charcoal", "airbed": "Burst!" if taps[i] > 0 else "Still flat", "kettle": "Too early!" if out[i] else "Missed it"}[kind]
	if scores[i] >= scores.max():
		return "Winner!"
	return "Number %d" % (scores.filter(func(s): return s > scores[i]).size() + 1)

# --- the 3D stage ------------------------------------------------------------------------------

func _gap() -> float:
	return 5.4 if players.size() < 3 else 4.9

func _two_rows() -> bool:
	return players.size() > 4

## How many stand in the front row: the first four players if everybody is here.
func _front() -> int:
	return players.size() if not _two_rows() else ceili(players.size() / 2.0)

## Where a player's spot is on the stage.
func _spot(i: int) -> Vector3:
	var n := _front()
	if i < n:
		return Vector3((i - (n - 1) / 2.0) * _gap(), 0, 0)
	var m := players.size() - n
	return DECK + Vector3((i - n - (m - 1) / 2.0) * _gap(), 0, 0)

func _build() -> void:
	var th := Themes.cur
	var pixel: bool = th.low > 0.0
	kit = Kit.new(th)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if pixel else (Viewport.MSAA_4X if Access.full() else Viewport.MSAA_2X)
	vp.size = _sharp()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	texture_filter = TEXTURE_FILTER_NEAREST if pixel else TEXTURE_FILTER_LINEAR
	add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	cam = Stage.dress(world, kit, {"toast": Color("ffa94d"), "airbed": Color("5b9dff"), "kettle": Color("ff7f9a")}[kind], false, 2.0)
	# Somebody's front lawn, dressed for a block party
	var lawn := CylinderMesh.new()
	lawn.top_radius = 20.0
	lawn.bottom_radius = 20.0
	lawn.height = 1.0
	lawn.radial_segments = 80
	kit.put(world, lawn, Vector3(0, -0.5, -7.0), kit.mat(th.turf[0], 0.0, false))
	if _two_rows():
		var wide := _gap() * (players.size() - _front()) + 0.6
		kit.box(world, Vector3(wide, DECK.y, 4.4), Vector3(0, 0, DECK.z + 0.2), Color("c98a55"), 0.15)
		kit.box(world, Vector3(wide + 0.3, 0.22, 4.7), Vector3(0, DECK.y - 0.2, DECK.z + 0.2), Color("fff3dc"), 0.08)
	Stage.bunting(world, kit, maxf(_front() * _gap() / 2, 6.5), -2.6 if not _two_rows() else DECK.z - 2.6, 5.2 if not _two_rows() else 9.6)
	var far := -6.0 if _two_rows() else 0.0
	for q in [[-9.5, -9.0, 2.0, "e4574c"], [-3.2, -11.0, 2.2, "5f86c0"], [3.6, -10.5, 2.1, "e8a13c"], [10.0, -9.0, 2.0, "4ec9b0"]]:
		var h := Node3D.new()
		h.position = Vector3(q[0] * (1.5 if far < 0.0 else 1.0), 0, q[1] + far)
		h.rotation.y = -q[0] * 0.03
		world.add_child(h)
		kit.house(h, q[2], Color("fff0d0"), Color(q[3]))
	var trees := kit.tree_meshes()
	for q in [[-6.4, -8.0, 1.5], [0.3, -9.0, 1.7], [6.9, -8.2, 1.4], [-12.5, -7.0, 1.7], [12.8, -7.0, 1.6], [-15.0, -10.0, 2.0], [15.0, -10.0, 2.0]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = trees[0 if q[2] < 1.65 else 1]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * q[2]), Vector3(q[0] * (1.4 if far < 0.0 else 1.0), 0, q[1] + far)))
		mm.set_instance_color(0, Color("ffb9d2") if th.art == "modern" else (th.turf[0] as Color).lerp(th.leaf, 0.55).darkened(0.1))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		world.add_child(n)
	for i in players.size():
		_station(i)
	resized.connect(func():
		vp.size = _sharp()
		_aim())
	_aim()
	_animate(0.0)

## Drawn at the screen's own resolution, within reason.
func _sharp() -> Vector2i:
	var k := get_viewport().get_final_transform().get_scale().x
	return Vector2i(size * (0.4 if Themes.cur.low > 0.0 else clampf(k, 0.5, [0.7, 1.0, 1.5, 2.0][Access.tier()])))

func _aim() -> void:
	var aspect := size.x / size.y
	var view_h := maxf(_front() * _gap() / aspect, 6.9 if not _two_rows() else 12.6)
	var dist := view_h / (2.0 * tan(deg_to_rad(cam.fov / 2)))
	var dir := Vector3(0, 0.2, 1).normalized()
	cam.position = Vector3(0, view_h * 0.5 - 1.3 - view_h * 0.07, 1.0) + dir * dist
	cam.basis = Basis.looking_at(-dir)

func _tinted(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	kit.style(m)
	m.albedo_color = col
	return m

func _slice(parent: Node3D, m: Material) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	kit.box(n, Vector3(1.0, 0.85, 0.24), Vector3.ZERO, Color.WHITE, 0.07).material_override = m
	var loaf := kit.box(n, Vector3(1.16, 0.42, 0.24), Vector3(0, 0.66, 0), Color.WHITE, 0.11)
	loaf.material_override = m
	return n

func _station(i: int) -> void:
	var p: Dictionary = players[i]
	var ink := Color("2c3154")
	var root := Node3D.new()
	root.position = _spot(i)
	world.add_child(root)
	var s := {"root": root, "pulse": 0.0, "since": 99.0, "bits": [], "shown": 0.0}
	var spot := Node3D.new()
	spot.position = Vector3(-1.15, 0, 0)
	spot.rotation.y = 0.28
	root.add_child(spot)
	var fig := Figure.new()
	spot.add_child(fig)
	fig.build(kit, People.of(p), p.color, "calm", p.get("career", {}).get("gear", ""))
	fig.phase = i * 1.3
	s.fig = fig
	s.spot = spot
	# A mat in their color, and a big key to press
	kit.cyl(root, 1.2, 1.2, 0.06, Vector3(-1.15, 0, 0), p.color, 32)
	if not p.bot:
		var cap := Node3D.new()
		root.add_child(cap)
		kit.box(root, Vector3(1.15, 0.16, 1.0), Vector3(-1.0, 0, 1.75), ink, 0.07)
		s.cap_mat = _tinted(Color("fff3dc"))
		kit.box(cap, Vector3(0.95, 0.42, 0.8), Vector3.ZERO, Color.WHITE, 0.12).material_override = s.cap_mat
		var letter := kit.sign_text(cap, control(i)[0], Vector3(0, 0.43, 0), 0.72, ink)
		letter.rotation.x = -PI / 2
		letter.font = bold
		cap.rotation.x = 0.5          # tipped toward the camera so the letter reads
		s.cap = cap
		s.letter = letter
	match kind:
		"toast":
			for x in [-1.25, 1.25]:
				kit.cyl(root, 0.09, 0.09, 0.95, Vector3(1.15 + x * 0.85, 0, 0.5), Color("a86e40"), 8)
			kit.box(root, Vector3(2.7, 0.14, 1.5), Vector3(1.15, 0.95, 0.5), Color("fffaf0"), 0.06)
			s.bread = _tinted(_shade(0.0))
			s.slice = _slice(root, s.bread)
			kit.box(root, Vector3(1.34, 0.95, 0.85), Vector3(0.6, 1.09, 0.5), p.color.lerp(Color("c5cff2"), 0.35), 0.18)
			kit.box(root, Vector3(1.2, 0.05, 0.34), Vector3(0.6, 2.02, 0.5), ink, 0.02)
			s.lever = kit.box(root, Vector3(0.16, 0.12, 0.34), Vector3(1.32, 1.2, 0.5), ink, 0.04)
			# The shade to aim for, in the same light as the real slice
			var goal := _slice(root, _tinted(_shade(GOLDEN)))
			goal.position = Vector3(1.98, 1.5, 0.55)
			goal.scale = Vector3.ONE * 0.72
			kit.box(root, Vector3(0.95, 0.4, 0.3), Vector3(1.98, 1.09, 0.75), ink, 0.06)
			kit.sign_text(root, "aim for", Vector3(1.98, 1.29, 0.93), 0.22, Color.WHITE)
			s.puffs = _puffs(root, Color("5a5360"))
		"airbed":
			var bed := Node3D.new()
			bed.position = Vector3(1.05, 0.02, 0.3)
			root.add_child(bed)
			for k in 5:
				var rib := CapsuleMesh.new()
				rib.radius = 0.3
				rib.height = 1.9
				rib.radial_segments = 16
				rib.rings = 5
				var r := kit.put(bed, rib, Vector3(-0.96 + k * 0.48, 0.3, 0), kit.mat(p.color if k % 2 == 0 else p.color.lightened(0.25)))
				r.rotation.x = PI / 2
			s.bed = bed
			kit.cyl(root, 0.24, 0.24, 0.62, Vector3(-0.35, 0, 1.15), Color("e4574c"), 16)
			s.plunger = Node3D.new()
			root.add_child(s.plunger)
			kit.cyl(s.plunger, 0.05, 0.05, 0.7, Vector3.ZERO, Color("c9d2e8"), 8)
			kit.box(s.plunger, Vector3(0.6, 0.13, 0.16), Vector3(0, 0.68, 0), ink, 0.05)
		"kettle":
			kit.box(root, Vector3(2.0, 0.95, 1.4), Vector3(1.15, 0, 0.4), Color("fffaf0"), 0.1)
			kit.box(root, Vector3(1.3, 0.5, 0.08), Vector3(1.15, 0.18, 1.1), ink, 0.05)
			for k in 3:
				kit.ball(root, 0.08, Vector3(0.75 + k * 0.4, 0.81, 1.1), p.color)
			kit.cyl(root, 0.62, 0.62, 0.07, Vector3(1.15, 0.95, 0.4), ink, 24)
			for k in 8:
				var a := k * TAU / 8
				kit.cyl(root, 0.09, 0.0, 0.2, Vector3(1.15 + cos(a) * 0.5, 1.0, 0.4 + sin(a) * 0.5), Color("58b8ff"), 6, 1.4)
			var pot := Node3D.new()
			root.add_child(pot)
			s.metal = _tinted(Color("6f86c9"))
			for part in [kit.cyl(pot, 0.66, 0.6, 0.35, Vector3.ZERO, Color.WHITE, 28), kit.ball(pot, 0.62, Vector3(0, 0.34, 0), Color.WHITE, 0.95)]:
				part.material_override = s.metal
			var spout := kit.cyl(pot, 0.17, 0.1, 0.75, Vector3.ZERO, Color.WHITE, 12)
			spout.material_override = s.metal
			spout.position = Vector3(0.75, 0.55, 0)
			spout.rotation.z = -0.85
			kit.ball(pot, 0.11, Vector3(0, 0.98, 0), ink)
			var grip := TorusMesh.new()
			grip.inner_radius = 0.5
			grip.outer_radius = 0.62
			var g := kit.put(pot, grip, Vector3(0, 0.82, 0), kit.mat(ink))
			g.rotation.x = PI / 2
			s.pot = pot
			s.puffs = _puffs(root, Color.WHITE)
	sets.append(s)

func _puffs(root: Node3D, col: Color) -> Array:
	var all := []
	for k in 6:
		var b := kit.ball(root, 0.16, Vector3.ZERO, col)
		b.visible = false
		all.append(b)
	return all

## The bed gives up: scraps everywhere.
func _burst(i: int) -> void:
	sets[i].since = 0.0
	sets[i].fig.set_mood("wow")
	for k in 16:
		var b := kit.box(sets[i].root, Vector3(0.3, 0.05, 0.22), Vector3.ZERO, players[i].color, 0.02)
		sets[i].bits.append([b, Vector3(randf_range(-2.0, 2.0), randf_range(3.0, 6.5), randf_range(-1.0, 1.5))])

func _animate(d: float) -> void:
	for i in players.size():
		var s: Dictionary = sets[i]
		s.pulse = maxf(s.pulse - d * 7.0, 0.0)
		s.since += d
		s.spot.scale = Vector3(1.0 + 0.05 * s.pulse, 1.0 - 0.1 * s.pulse, 1.0)
		if s.has("cap"):
			var now: String = control(i)[0]
			if s.letter.text != now:
				s.letter.text = now
				s.letter.scale = Vector3.ONE * (1.0 if now.length() < 2 else 0.6)
			var down: bool = (state == "ready" and ready_flags[i]) or (out[i] and state == "play") or s.pulse > 0.3
			s.cap.position = s.cap.position.lerp(Vector3(-1.0, -0.12 if down else 0.12, 1.75), 1.0 - exp(-d * 25.0)) if d > 0.0 else Vector3(-1.0, 0.12, 1.75)
			s.cap_mat.albedo_color = players[i].color if down else Color("fff3dc")
		match kind:
			"toast": _animate_toast(i, s)
			"airbed": _animate_airbed(i, s, d)
			"kettle": _animate_kettle(s)
	for q in _confetti:
		var k := fposmod(_time * q[2] + q[3], 1.0)
		q[0].position = q[1] + Vector3(sin(_time * 2.0 + q[3] * 20.0) * 0.2, (6.5 - k * 6.5) * (0.62 if _two_rows() else 1.0), 0.8 + sin(q[3] * 40.0) * 1.2)
		q[0].rotation = Vector3(_time * 3.0 + q[3] * 9.0, _time * 2.0, 0)

func _animate_toast(i: int, s: Dictionary) -> void:
	var b := 0.0
	if out[i]:
		b = s.get("brown", 0.0)
	elif state == "play":
		b = browning()
	elif state == "done":
		b = 1.0
	s.bread.albedo_color = _shade(b)
	var k := clampf(s.since / 0.55, 0.0, 1.0)
	s.slice.position = Vector3(0.6, 1.52 + (0.38 * k + sin(k * PI) * 1.3 if out[i] else 0.0), 0.5)
	s.slice.rotation.z = sin(k * PI) * 0.5 if out[i] else 0.0
	s.lever.position.y = 1.78 if out[i] or state in ["ready", "count"] else 1.3
	var burnt: bool = state == "done" and b > 0.9
	for n in s.puffs.size():
		var u := fposmod(_time * 0.6 + n / 6.0, 1.0)
		s.puffs[n].visible = burnt
		s.puffs[n].position = Vector3(0.6 + sin(u * 7.0 + n) * 0.25, 2.5 + u * 1.5, 0.5)
		s.puffs[n].scale = Vector3.ONE * (0.1 + sin(u * PI) * 1.2)

func _animate_airbed(i: int, s: Dictionary, d: float) -> void:
	var burst: bool = taps[i] > limit
	s.shown = lerpf(s.shown, 0.0 if burst else taps[i] / 32.0, 1.0 - exp(-d * 18.0))
	var wob: float = sin(t * 46.0) * 0.06 if taps[i] > limit - 5 and state == "play" and not burst and not Access.calm else 0.0
	var f: float = s.shown
	s.bed.scale = Vector3(0.8 + f * 0.3, 0.14 + f * 2.9, 0.9 + f * 0.15)
	s.bed.position.x = 1.05 + wob
	s.bed.rotation.z = wob * 0.5
	s.plunger.position = Vector3(-0.35, 0.55 - 0.42 * s.pulse, 1.15)
	for q in s.bits:
		var u: float = s.since
		var v: Vector3 = q[1]
		q[0].position = Vector3(1.05 + v.x * minf(u, 1.2), maxf(0.06, 0.8 + v.y * u - 6.0 * u * u), 0.3 + v.z * minf(u, 1.2))
		q[0].rotation = Vector3(v.y, v.x, v.z) * minf(u, 1.2) * 2.0

func _animate_kettle(s: Dictionary) -> void:
	var on := _whistling()
	var loud := on and state == "play" and not Access.calm
	s.metal.albedo_color = Color("e4574c") if on else Color("6f86c9")
	s.pot.position = Vector3(1.15 + (sin(_time * 60.0) * 0.05 if loud else 0.0), 1.08, 0.4)
	s.pot.rotation.z = sin(_time * 47.0) * 0.05 if loud else 0.0
	for n in s.puffs.size():
		var u := fposmod(_time * 1.5 + n / 6.0, 1.0)
		s.puffs[n].visible = on
		s.puffs[n].position = Vector3(2.2 + u * 0.75, 1.95 + u * 1.1, 0.4)
		s.puffs[n].scale = Vector3.ONE * (0.4 + u * 1.6) * (1.0 - u * u)

func _whistling() -> bool:
	return state == "done" or (state == "play" and t >= whistle)

func _shade(b: float) -> Color:
	if b < GOLDEN:
		return Color("fbeccb").lerp(Color("dd9a3c"), b / GOLDEN)
	return Color("dd9a3c").lerp(Color("241a18"), (b - GOLDEN) / (1.0 - GOLDEN))

# --- words over the stage -------------------------------------------------------------------------

func _plate(r: Rect2, edge := Color.TRANSPARENT) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Themes.cur.panel
	sb.set_corner_radius_all(12)
	if edge.a > 0:
		sb.border_width_top = 6
		sb.border_color = edge
	draw_style_box(sb, r)

## A speech bubble above something on the stage.
func _bubble(i: int, at_p: Vector3, s: String, col: Color) -> void:
	s = Lang.t(s)
	var at_s := cam.unproject_position(_spot(i) + at_p) * size.x / vp.size.x
	var w := bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 36
	_plate(Rect2(at_s - Vector2(w / 2, 50), Vector2(w, 50)))
	draw_colored_polygon([at_s + Vector2(-10, -1), at_s + Vector2(10, -1), at_s + Vector2(0, 14)], Themes.cur.panel)
	draw_string(bold, at_s + Vector2(-w / 2, -15), s, HORIZONTAL_ALIGNMENT_CENTER, w, 30, Themes.legible(col))

func _draw() -> void:
	if players.is_empty():
		return
	draw_texture_rect(vp.get_texture(), Rect2(Vector2.ZERO, size), false)
	var plain := get_theme_default_font()
	var info: Array = _info().map(func(x): return Lang.t(x) if x is String else x)
	var tw := bold.get_string_size(info[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var hw := plain.get_string_size(info[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_plate(Rect2(20, 14, tw + hw + 58, 52))
	draw_string(bold, Vector2(38, 50), info[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, CREAM)
	draw_string(plain, Vector2(58 + tw, 48), info[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SOFT)
	if state == "play" and kind != "kettle":
		_plate(Rect2(1310, 14, 270, 52))
		draw_rect(Rect2(1326, 34, 238, 12), INK)
		draw_rect(Rect2(1326, 34, 238 * (1.0 - t / length), 12), GOLD)
	for i in players.size():
		var r := column(i)
		var p: Dictionary = players[i]
		var w := minf(r.size.x, 420)
		var tall := PLATE if not _two_rows() else 66.0
		var box := Rect2(r.position.x + (r.size.x - w) / 2, r.end.y - tall - (14 if i < _front() else 2), w, tall)
		_plate(box, p.color)
		_text(p.name, box, 34 if tall == PLATE else 26, 21, p.color, true)
		var half := bold.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x / 2
		Marks.paint(self, p.id, Vector2(box.get_center().x - half - 18, box.position.y + (27 if tall == PLATE else 19)), 9.0, Themes.legible(p.color))
		var line: String = "Press " + control(i)[1] if not p.bot else ""
		if p.bot:
			line = "Computer"
		if state == "ready":
			line = "Ready" if ready_flags[i] else ("Tap %s when you're ready" if control(i)[0] == "" else "Press %s when you're ready") % control(i)[1]
		elif state == "done":
			line = _verdict(i)
		elif out[i]:
			line = "Locked in"
		elif apart and not mine.call(p):
			line = "Playing far away"
		if apart and state == "ready" and not ready_flags[i] and not mine.call(p):
			line = "Not ready yet"
		_text(line, box, 66 if tall == PLATE else 52, 26 if state == "done" else 19, GOLD if line == "Winner!" else CREAM, state == "done")
		if kind == "toast" and state == "play":      # how brown, as a length: color alone isn't enough
			var bar := Rect2(box.get_center().x - 90, box.position.y - 24, 180, 14)
			draw_rect(bar.grow(3), Themes.cur.panel)
			draw_rect(Rect2(bar.position, Vector2(180 * (sets[i].get("brown", 0.0) if out[i] else browning()), 14)), SOFT)
			var mark := bar.position.x + 180 * GOLDEN
			draw_rect(Rect2(mark - 8, bar.position.y - 5, 16, 24), GOLD, false, 3.0)
		if kind == "airbed" and state in ["play", "done"]:
			_bubble(i, Vector3(1.05, 2.75, 0.3), "pop" if taps[i] > limit else str(taps[i]), CREAM)
		if kind == "kettle" and state == "play":
			if t >= whistle:
				_bubble(i, Vector3(1.15, 3.1, 0.4), "NOW!", GOLD)
			else:
				for q in decoys:
					if t >= q[1] and t < q[1] + 0.6:
						_bubble(i, Vector3(1.15, 3.1, 0.4), q[0], CREAM)
	if state == "count":
		var k := fposmod(t / 0.6, 1.0)
		var px := int(260 - 90 * k)
		var s := str(3 - int(t / 0.6))
		draw_string_outline(bold, Vector2(0, 330 + px * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 28, Color("2c3154"))
		draw_string(bold, Vector2(0, 330 + px * 0.35), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, Color.WHITE)
