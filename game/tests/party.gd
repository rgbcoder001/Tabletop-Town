extends SceneTree
## Saves pictures of the three mini-games and the compass. Args after --: <theme> <dir>
func _initialize() -> void:
	run()
func snap(path: String) -> void:
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(path)
func run() -> void:
	var a := OS.get_cmdline_user_args()
	load("res://scripts/themes.gd").use(a[0])
	var cols := [Color("ff7a66"), Color("4ec9b0"), Color("ffc145"), Color("b48cf2"), Color("5b9dff"), Color("ff93cf"), Color("a5d64a"), Color("d9e2f2")]
	var bold := SystemFont.new()
	bold.font_weight = 700
	for kind in ["toast", "airbed", "kettle"]:
		var who := []
		for i in {"toast": 4, "airbed": 2, "kettle": 8}[kind]:
			who.append({"id": i, "name": ["Sam", "Robin", "Juniper", "Ziggy", "Hazel", "Milo", "Pepper", "Otis"][i], "color": cols[i], "bot": i == 2})
		var mg = load("res://games/scenic/minigame.gd").new()
		mg.size = Vector2(1600, 818)
		root.add_child(mg)
		mg.play(who, bold, 0.3, kind)
		await snap("%s/mg_%s_%s_1.png" % [a[1], a[0], kind])
		for i in who.size():
			mg.press(i)
		while mg.state != "play":
			await process_frame
		if kind == "airbed":
			for i in 17:
				mg.press(0)
			for i in mg.limit + 1:
				mg.press(1)
			for i in 14:
				await process_frame
		elif kind == "toast":
			mg.t = mg.length * 0.7
			mg.press(0)
			mg.t = mg.length * 0.79
			mg.press(1)
			for i in 20:
				await process_frame
		else:
			mg.t = mg.whistle
			for i in 12:
				await process_frame
		await snap("%s/mg_%s_%s_2.png" % [a[1], a[0], kind])
		if kind == "kettle":
			mg.press(1)
		mg.t = mg.length
		for i in 40:
			await process_frame
		await snap("%s/mg_%s_%s_3.png" % [a[1], a[0], kind])
		mg.queue_free()
		await process_frame
	var d = load("res://games/scenic/dial.gd").new()
	d.custom_minimum_size = Vector2(600, 590)
	d.size = d.custom_minimum_size
	root.add_child(d)
	await d.spin_to(1, 4, 0.3)
	await snap("%s/mg_%s_dial.png" % [a[1], a[0]])
	print("compass shows ", d.shows())
	quit()
