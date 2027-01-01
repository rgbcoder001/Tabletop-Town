extends SceneTree
## Saves pictures of the board from every camera. Args after --: <theme> <dir> [seed] [story] [lands]
func _initialize() -> void:
	run()
func run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var story: String = a[3] if a.size() > 3 else "life"
	load("res://scripts/themes.gd").use(a[0], story)
	var g = load("res://games/scenic/classic.gd").new()
	g.story_id = story
	g.lands = int(a[4]) if a.size() > 4 else 1
	g.setup([0, 1, 2, 3].map(func(i): return {"name": "P%d" % i, "bot": true, "color": [Color("ff7a66"), Color("4ec9b0"), Color("ffc145"), Color("b48cf2")][i]}), int(a[2]) if a.size() > 2 else 3)
	load("res://scripts/access.gd").quality = int(OS.get_environment("QUALITY")) if OS.has_environment("QUALITY") else 1
	var b = load("res://games/scenic/board_view.gd").new()
	b.size = root.get_visible_rect().size
	root.add_child(b)
	g.players[0].married = true
	g.players[0].kids = 3
	var t0 := Time.get_ticks_msec()
	await b.setup(g)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var id := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	var costs := []
	var far := []
	print("built in %d ms" % (Time.get_ticks_msec() - t0))
	var spots := [20, 7, 45, 88]
	for i in 4:
		b.at[i] = [20, 7, 45, 78][i] if g.lands == 1 else [5, 50, 61, 108][i] + (g.lands - 2) * 56
		var l: Array = b.land.spot_lane[b.at[i]]
		b.on[i] = [l[0], l[1]]
		b.cars[i] = l[2]
	for shot in [["board", -1, 1.0, -1], ["wheel", 0, 1.0, -1], ["board", 0, 2.2, -1], ["board", 1, 1.8, -1], ["board", 2, 1.8, -1], ["board", 3, 1.8, -1], ["board", -1, 1.0, 0], ["board", -1, 1.0, 1], ["board", -1, 1.0, 2], ["board", -1, 1.0, 3]] + ([] if g.lands == 1 else [["board", -1, 1.0, g.lands * 2], ["board", -1, 1.0, g.lands * 2 - 1]]):
		b.look = shot[0]
		b.follow = shot[1]
		b.zoom = shot[2]
		b.fork = shot[3]
		b.fork_names = ["Long Road", "Short Road"]
		b._pose = []
		var warm := Time.get_ticks_msec()      # the graphics chip needs a moment to reach its full speed again
		while Time.get_ticks_msec() - warm < 900:
			await process_frame
		var ms := 0.0
		for i in 60:
			await process_frame
			ms += RenderingServer.viewport_get_measured_render_time_gpu(id) / 60.0
		far.append(roundi(b._pose[1]))
		costs.append(snappedf(ms, 0.01))
		root.get_texture().get_image().save_png("%s/%s_%s%d_%d.png" % [a[1], a[0], shot[0], shot[1], shot[3]])
	print("cameras this far away: ", far)
	print("LOOK %s, graphics card ms for each camera: %s, worst %.2f (%.0f fps)" % [a[0], costs, costs.max(), 1000.0 / costs.max()])
	quit()
