extends SceneTree
## Builds many boards at once on other threads, and drops some halfway: nothing may clash, leak or go missing.
func _initialize() -> void:
	await process_frame
	var Stories = load("res://games/scenic/stories.gd")
	var Themes = load("res://scripts/themes.gd")
	var bad := 0
	for turn in 6:
		Stories.use(["life", "fantasy", "space"][turn % 3])
		Themes.use(Themes.all().keys()[turn], ["life", "fantasy", "space"][turn % 3])
		load("res://scripts/kit.gd")._meshes.clear()
		var views := []
		for i in 8:
			var g = load("res://games/scenic/classic.gd").new()
			g.lands = [1, 2, 1, 4][i % 4]
			g.setup([{"name": "A", "bot": true, "color": Color.RED, "who": [0, 0, 0, 0]}], 7 + i)
			var b = load("res://games/scenic/board_view.gd").new()
			b.size = Vector2(1600, 900)
			root.add_child(b)
			b.setup(g)
			if i % 3 == 1:
				b.setup(g)            # asked again before the first is ready
			views.append(b)
		views[5].free()               # the screen changes meanwhile
		views.remove_at(5)
		while views.any(func(b): return b.busy()):
			await process_frame
		for b in views:
			if b.land == null or b.land.icons.is_empty() or b.land.get_child_count() < 30:
				bad += 1
				print("FAILED  an incomplete board in ", Themes.cur.name)
			b.queue_free()
		await process_frame
	print("boards: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(bad)
