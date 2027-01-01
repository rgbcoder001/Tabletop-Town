extends SceneTree
## Frames a second with the whole game on screen, for each graphics setting. Choose the size with --resolution
## and the graphics chip with --gpu-index.
## DUO=1920x1080 in front adds a far screen of that size; --rendering-method gl_compatibility draws as phones do.
## Two numbers for each: the whole board, and close to a car with an event card open. Args after --: [style] [lands 1, 2, 4 or 8]
func _initialize() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var T = load("res://scripts/table.gd")
	T.remember = false
	T.save_path = ""
	T.muted = true
	T.steady = true
	T.theme_id = a[0] if a.size() > 0 else "story"
	var S = load("res://games/scenic/scenic.gd")
	S.mode = "classic"
	S.lands = int(a[1]) if a.size() > 1 else 1
	S.minigames = true
	load("res://tests/two.gd").begin()
	var out := []
	for q in [[1, "full"], [3, "high"], [0, "light"], [2, "lightest"]]:
		T.Access.quality = q[0]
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
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		var wide := await _speed(s)
		s.board.on[0] = [1, 0]
		s.board.cars[0] = 12.0
		s.board.follow = 0
		s.board.zoom = 1.8
		for px in [560, 150]:      # the card's scene and a face, as in a turn
			var art = load("res://scripts/scene_art.gd").new()
			art.player = s.g.players[0]
			art.type = "money"
			art.portrait = px == 150
			s._place(art, Rect2(500 - px / 2, 300, px, px * 0.6), s.panel)
		out.append("%s %d, in a turn %d" % [q[1], wide, await _speed(s)])
	print("BENCH %s%s %s lands %d | %s" % [root.size, " and " + OS.get_environment("DUO") if T.Duo.on() else "", T.theme_id, S.lands, " | ".join(out)])
	quit()

func _speed(s) -> float:
	var warm := Time.get_ticks_msec()      # the graphics chip needs a moment to reach its full speed
	while Time.get_ticks_msec() - warm < 1000:
		await process_frame
	var n := 0
	var t := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t < 1200000:
		await process_frame
		n += 1
	return n * 1e6 / (Time.get_ticks_usec() - t)
