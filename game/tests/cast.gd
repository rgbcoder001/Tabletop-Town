extends SceneTree
## Saves pictures of everybody you can play. Args after --: <style> <dir> [styles: every hairstyle instead]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	load("res://scripts/themes.gd").use(a[0], "life")
	var Cast = load("res://scripts/cast.gd")
	var Art = load("res://scripts/scene_art.gd")
	var hair: bool = a.size() > 2
	for page in (1 if hair else 2):
		var made := []
		for i in (24 if hair else 32):
			var s = Art.new()
			var who: Array = [16 + i % 2 * 32, 4, 2, i] if hair else Cast.plain(page * 32 + i)
			s.player = {"id": 0, "who": who, "color": [Color("ff7a66"), Color("4cc9b0"), Color("ffc145"), Color("b48cf2")][i % 4]}
			s.mood = "calm"
			s.portrait = true
			s.position = Vector2(i % 8 * 200 + 2, i / 8 * 225)
			s.size = Vector2(196, 222)
			root.add_child(s)
			var l := Label.new()
			l.text = Cast.STYLES[i] if hair else Cast.ROWS[page * 32 + i][0]
			s.add_child(l)
			made.append(s)
		for k in 40:
			await process_frame
		root.get_texture().get_image().save_png("%s/cast_%s_%d.png" % [a[1], a[0], 9 if hair else page])
		for s in made:
			s.queue_free()
	quit()
