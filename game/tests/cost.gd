extends SceneTree
## What each effect costs on full graphics: graphics card milliseconds with the effect switched off, one at a time.
## Choose the size with --resolution and the chip with --gpu-index. Args after --: [style] [lands 1, 2, 4 or 8]
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var T = load("res://scripts/table.gd")
	T.remember = false
	T.save_path = ""
	T.muted = true
	T.steady = true
	T.theme_id = a[0] if a.size() > 0 else "story"
	T.Access.quality = 1
	var S = load("res://games/scenic/scenic.gd")
	S.mode = "classic"
	S.lands = int(a[1]) if a.size() > 1 else 1
	change_scene_to_file("res://games/scenic/scenic.tscn")
	await process_frame
	await process_frame
	var s = current_scene
	s.g = s._new_game()
	s.g.setup([{"name": "Ana", "bot": false, "color": Color.CORAL, "who": [0, 0, 0, 0]}, {"name": "Ben", "bot": false, "color": Color.AQUAMARINE, "who": [33, 0, 0, 0]}], 7)
	await s.board.setup(s.g)
	s._clear(s.panel)
	s._resized()
	s._refresh_hud()
	s.board.look = "board"
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp: Viewport = root
	var id := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	var env = s.board.land.air
	var sun = s.board.land.sun
	var lens = s.board.cam.attributes
	var eye: RID = s.board.cam.get_camera_rid()
	var mats := []
	for m in s.board.land.find_children("*", "MeshInstance3D", true, false):
		for q in [m.material_override] + range(m.mesh.get_surface_count() if m.mesh else 0).map(func(i): return m.mesh.surface_get_material(i)):
			if q is StandardMaterial3D and not q in mats:
				mats.append(q)
	var coat := mats.filter(func(q): return q.clearcoat_enabled)
	var edges: int = vp.msaa_3d
	var tries := {
		"everything on": [func(): pass, func(): pass],
		"no ambient shade": [func(): env.ssao_enabled = false, func(): env.ssao_enabled = true],
		"no lens blur": [func(): RenderingServer.camera_set_camera_attributes(eye, RID()), func(): RenderingServer.camera_set_camera_attributes(eye, lens.get_rid())],
		"no glow": [func(): env.glow_enabled = false, func(): env.glow_enabled = true],
		"edges 2x": [func(): vp.msaa_3d = Viewport.MSAA_2X, func(): vp.msaa_3d = edges as Viewport.MSAA],
		"edges off": [func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = edges as Viewport.MSAA],
		"soft shadows low": [func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW), func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)],
		"shadow map 2048": [func(): RenderingServer.directional_shadow_atlas_set_size(2048, true), func(): RenderingServer.directional_shadow_atlas_set_size(4096, true)],
		"no shadows": [func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true],
		"no gloss coat": [func(): coat.map(func(q): q.clearcoat_enabled = false), func(): coat.map(func(q): q.clearcoat_enabled = true)],
		"no fog": [func(): env.fog_enabled = false, func(): env.fog_enabled = true],
		"3D at 75%": [func(): vp.scaling_3d_scale = 0.75, func(): vp.scaling_3d_scale = 1.0],
		"3D at 50%": [func(): vp.scaling_3d_scale = 0.5, func(): vp.scaling_3d_scale = 1.0],
		"no 3D": [func(): vp.disable_3d = true, func(): vp.disable_3d = false],
		"everything on again": [func(): pass, func(): pass]}
	var warm := Time.get_ticks_msec()      # the graphics chip needs a moment to reach its full speed
	while Time.get_ticks_msec() - warm < 2000:
		await process_frame
	for k in tries:
		tries[k][0].call()
		for i in 30:
			await process_frame
		var n := 0
		var gpu := 0.0
		var t := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t < 900000:
			await process_frame
			n += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(id)
		print("COST %-22s %4.0f fps  gpu %.2f ms" % [k, n * 1e6 / (Time.get_ticks_usec() - t), gpu / n])
		tries[k][1].call()
	print("COST scale %.2f msaa %d size %s draws %d" % [vp.scaling_3d_scale, vp.msaa_3d, root.size, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
