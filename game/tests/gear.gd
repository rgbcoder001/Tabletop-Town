extends SceneTree
## Saves a picture of every class headgear. Args after --: <style> <file.png>
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var Themes = load("res://scripts/themes.gd")
	Themes.use(a[0], "fantasy")
	var Art = load("res://scripts/scene_art.gd")
	var i := 0
	for g in ["helmet", "pointy", "feather", "flowers", "brim", "hood", "goggles", "antenna", "bubble"]:
		for who in 2:
			var s = Art.new()
			s.player = {"id": [0, 1][(i + who) % 2] + who * 2, "color": [Color("ff7a66"), Color("4cc9b0")][who], "career": {"gear": g}}
			s.mood = "calm"
			s.portrait = true
			s.position = Vector2(i * 176 + 8, 40 + who * 420)
			s.size = Vector2(168, 400)
			root.add_child(s)
		i += 1
	for k in 40:
		await process_frame
	root.get_texture().get_image().save_png(a[1])
	quit()
