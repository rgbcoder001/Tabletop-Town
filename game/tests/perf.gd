extends SceneTree
## Measures how long boards take to build and frames take to draw.
## Args after --: <style> <lands 1, 2, 4 or 8> [steps]. Run it in a window for drawing times.
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	load("res://games/scenic/stories.gd").use("life")
	load("res://scripts/themes.gd").use(a[0])
	var t := Time.get_ticks_usec()
	var g = load("res://games/scenic/classic.gd").new()
	g.lands = int(a[1])
	g.setup([{"name": "A", "bot": true, "color": Color.RED, "who": [0, 0, 0, 0]}, {"name": "B", "bot": true, "color": Color.BLUE, "who": [33, 0, 0, 0]}], 7)
	var rules := Time.get_ticks_usec() - t
	if "steps" in a:
		steps(g)
		quit()
		return
	t = Time.get_ticks_usec()
	var b = load("res://games/scenic/board_view.gd").new()
	b.size = root.get_visible_rect().size
	root.add_child(b)
	await b.setup(g)
	var built := Time.get_ticks_usec() - t
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var out := ""
	for look in ["menu", "board"]:
		b.look = look
		b.focus_player = 0 if look == "board" else -1
		for i in 40:
			await process_frame
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		var n := 0
		var gpu := 0.0
		var cpu := 0.0
		var script := 0.0
		t = Time.get_ticks_usec()
		while Time.get_ticks_usec() - t < 2500000:
			await process_frame
			n += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
			script += Performance.get_monitor(Performance.TIME_PROCESS)
		out += " | %s %.0f fps, gpu %.1f ms, draw cpu %.1f ms, draws %d, objects %d, tris %dk" % [look, n / ((Time.get_ticks_usec() - t) / 1e6), gpu / n, cpu / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
	print("PERF %s x%s: rules %.0f ms, board %.0f ms, nodes %d%s" % [a[0], a[1], rules / 1000.0, built / 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), out])
	quit()

## How long each part of building a board takes, in the order of Land.build().
func steps(g) -> void:
	var l = load("res://games/scenic/land.gd").new()
	root.add_child(l)
	var out := []
	var clock := func(what: String, f: Callable) -> void:
		var t := Time.get_ticks_usec()
		f.call()
		out.append("%s %.0f" % [what, (Time.get_ticks_usec() - t) / 1000.0])
	l.prepare(load("res://scripts/themes.gd").cur)
	l._rng.seed = g.rng.seed
	l.measure(g.lands)
	clock.call("roads", func(): l._roads(true))
	clock.call("spaces placed", func(): l._place_spaces(true); l._climates())
	clock.call("ground shape", l._shape_ground)
	clock.call("ground mesh", l._ground_mesh)
	clock.call("frame", l._frame)
	clock.call("road meshes", func():
		for s in l.lanes.size():
			for road in l.lanes[s].size():
				l._road_mesh(l.lanes[s][road]))
	clock.call("bridge", l._bridge)
	clock.call("space models", func():
		for i in l.spots.size():
			l._space(i, g.board[i]))
	clock.call("scenery", func(): l._scenery(g))
	clock.call("spinner", func():
		for k in l.tiles:
			l._spinner(k))
	clock.call("light", l._lights)
	clock.call("icons", func(): l._lay_icons(); l.bake_icons())
	clock.call("combine", func(): load("res://scripts/kit.gd").combine(l, l.wheels + l.flicks + l.smoke + l.kit.spinning.map(func(q): return q[0])))
	print("STEPS ms ", ", ".join(out))
