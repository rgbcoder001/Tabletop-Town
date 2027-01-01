extends SceneTree
## Saves a picture of every card scene. Args after --: <theme> <dir>
const KINDS := ["job", "work", "people", "fun", "health", "money", "partner", "home", "family", "grad", "wedding", "cross", "wow", "party", "vote"]
func _initialize() -> void:
	run()
func run() -> void:
	var a := OS.get_cmdline_user_args()
	load("res://scripts/themes.gd").use(a[0])
	var Art = load("res://scripts/scene_art.gd")
	var all := []
	var cols := [Color("ff7a66"), Color("4ec9b0"), Color("ffc145"), Color("b48cf2")]
	for i in 20:
		var s = Art.new()
		s.portrait = i >= 15
		s.type = KINDS[i] if i < 15 else "fun"
		s.player = {"id": i % 4, "color": cols[i % 4]}
		s.mood = "wow" if i < 15 else ["calm", "happy", "sad", "wow", "calm"][i - 15]
		s.position = Vector2(i % 5 * 320, i / 5 * 225)
		s.size = Vector2(316, 221)
		root.add_child(s)
		all.append(s)
	for shot in ["open", "happy", "sad"]:
		if shot != "open":
			for i in 15:
				all[i].set_mood(shot)
		for i in 45:
			await process_frame
		root.get_texture().get_image().save_png("%s/cards_%s_%s.png" % [a[1], a[0], shot])
	# The size used in the game, and what one costs to draw
	for s in all:
		s.queue_free()
	for i in 6:
		var s = Art.new()
		s.type = ["cross", "fun", "payday", "wedding", "people", "retire"][i]
		s.player = {"id": i % 4, "color": cols[i % 4]}
		s.position = Vector2(i % 3 * 480, i / 3 * 440)
		s.size = Vector2(470, 430)
		root.add_child(s)
		all.append(s)
		RenderingServer.viewport_set_measure_render_time(s.vp.get_viewport_rid(), true)
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png("%s/cards_%s_real.png" % [a[1], a[0]])
	var cost := 0.0
	for s in all.slice(20):
		cost = maxf(cost, RenderingServer.viewport_get_measured_render_time_gpu(s.vp.get_viewport_rid()))
	print("dearest card scene: %.1f ms" % cost)
	quit()
