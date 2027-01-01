extends SceneTree
## Saves a picture of every kind of menu and window, to check a screen shape.
## Args after --: <folder> [style] [text 0-2] [notch: left,top,right,bottom in pixels]. Choose the shape with Godot's --resolution WxH.
## Also measures: nothing may stick out of the screen, and the highlight must be on it.
var dir := ""
var bad := 0
var s
func shot(n: String) -> void:
	for i in 14:
		await process_frame
	s = current_scene
	var see := Rect2(s.global_position, Vector2(1600, s.H)).grow(1)
	for b in s.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not see.encloses(b.get_global_rect()):
			var up = b.get_parent()
			while up is Control and not up is ScrollContainer:
				up = up.get_parent()
			if not up is ScrollContainer:
				bad += 1
				print("OUTSIDE ", n, " '", b.text, "' ", b.get_global_rect(), " of ", see)
	var f = root.gui_get_focus_owner()
	if f == null or not root.get_visible_rect().intersects(f.get_global_rect()):
		bad += 1
		print("NO HIGHLIGHT ", n)
	load("res://tests/two.gd").picture(root).save_png("%s/%s.png" % [dir, n])
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var T = load("res://scripts/table.gd")
	T.remember = false
	T.save_path = ""
	T.muted = true
	T.theme_id = a[1] if a.size() > 1 else "story"
	T.Access.text = int(a[2]) if a.size() > 2 else 0
	T.Access.language = OS.get_environment("TONGUE")
	if T.Access.language != "":
		T.Lang.missing = {}
	if a.size() > 3 and "," in a[3]:
		var n := a[3].split_floats(",")
		T.cutout = Vector4(n[0], n[1], n[2], n[3])
	load("res://tests/two.gd").begin()
	change_scene_to_file("res://hub.tscn")
	await shot("1_hub")
	current_scene._options()
	await shot("2_options")
	change_scene_to_file("res://games/scenic/scenic.tscn")
	await shot("3_menu")
	for q in s._steps():
		s._setup(q[0])
		await shot("4_" + q[0])
	s._setup("players")
	s._dress(s.setup_memory[0], Color.CORAL, func(): pass)
	await shot("5_wardrobe")
	change_scene_to_file("res://games/scenic/scenic.tscn")
	await process_frame
	await process_frame
	current_scene._help()
	await shot("6_help")
	for q in T.Lang.missing if T.Lang.missing else {}:
		print("UNTRANSLATED|", q.replace("\n", "\\n"))
	print("SCREENS %s stage %s: %s" % [root.size, Vector2(1600, s.H), "all good" if bad == 0 else "%d wrong" % bad])
	quit(bad)
