extends SceneTree
## The Choose a game screen with a second, tiny game: menus, saves, and a room that moves from game to game.
## Args after --: [folder for pictures]          offline, one computer
##                host|join <folder>             two copies in one room
var M
var bad := 0
var dir := ""
var a: PackedStringArray
func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
	print("ok  " if ok else "FAILED  ", what)
func frames(k := 3) -> void:
	for i in k:
		await process_frame
func scene():
	return current_scene
## Waits until the scene is this game's ("" for the chooser) and, if given, shows this step.
func arrive(id: String, step = null, secs := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await process_frame
		var s = current_scene
		if is_instance_valid(s) and s.has_method("_id") and s._id() == id and not s._leaving and (step == null or s.step == step):
			await frames()
			if is_instance_valid(s) and s == current_scene and not s._leaving:
				return true
	return false
func button(meta: String, v) -> Button:
	for b in scene().find_children("*", "Button", true, false):
		if b.has_meta(meta) and b.get_meta(meta) == v and not b.disabled:
			return b
	return null
func text(t: String) -> Button:
	for b in scene().find_children("*", "Button", true, false):
		if b.text == t and not b.disabled:
			return b
	return null
func press(b: Button, what: String) -> void:
	check("there is " + what, b != null)
	if b:
		b.grab_focus()
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = JOY_BUTTON_A
			e.pressed = down
			Input.parse_input_event(e)
			await frames(2)
func back() -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_B
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)
func shot(n: String) -> void:
	if dir != "":
		await frames(20)
		root.get_texture().get_image().save_png("%s/hub_%s.png" % [dir, n])
func said() -> String:
	return " | ".join(scene().find_children("*", "Label", true, false).map(func(l): return l.text))
## Rolls whenever it is our turn, until the results are up.
func dice(most := 99) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 40000 and most > 0:
		await process_frame
		var s = current_scene
		if not is_instance_valid(s) or s._over:
			return
		var b := text("Roll")
		if b and not b.is_queued_for_deletion():
			b.pressed.emit()
			most -= 1
			await frames(2)
func _initialize() -> void:
	run()
func run() -> void:
	a = OS.get_cmdline_user_args()
	var online := a.size() > 0 and a[0] in ["host", "join"]
	dir = a[0] if a.size() > 0 and not online else ""
	var T = load("res://scripts/table.gd")
	M = T
	T.Games.list.append({"id": "dice", "name": "Dice Dash", "about": "A tiny sample game. Roll in turn, first to 15 wins.", "time": "2 minutes", "least": 2, "most": 4,
		"scene": "res://tests/dice/dice.tscn", "file": "dice", "saves": [""]})
	T.remember = false
	T.muted = true
	T.fast = true
	T.theme_id = "story"
	T.save_path = "user://test-hub%s.save" % (a[0] if online else "")
	for id in ["scenic", "dice"]:
		for s in ["", "-party", "-online"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(T.slot_of(id, s)))
	change_scene_to_file("res://hub.tscn")
	check("the app opens on the chooser", await arrive("", ""))
	if online:
		await room(T)
	else:
		await alone(T)
	print("hub: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(bad)

func alone(T) -> void:
	check("both games are there", button("game", "scenic") != null and button("game", "dice") != null)
	check("slots differ", T.slot_of("scenic") != T.slot_of("dice"))
	await shot("choose")
	button("game", "dice").grab_focus()
	await shot("choose_second")
	await press(button("game", "scenic"), "The Scenic Route")
	check("it opens", await arrive("scenic", ""))
	check("its menu leads back", text("All games") != null)
	await shot("scenic")
	await back()
	check("Back returns to the chooser", await arrive("", ""))
	check("the highlight is on the last game", root.gui_get_focus_owner() == button("game", "scenic"))
	await press(button("game", "dice"), "the second game")
	check("the second game opens", await arrive("dice", ""))
	await shot("dice")
	await press(button("menu", "new"), "New game")
	check("style first", scene().step == "style")
	await press(text("Next"), "Next")
	check("then players", scene().step == "players")
	check("four players at most", "2 to 4" in said())
	await press(text("Start"), "Start")
	await dice(3)
	scene()._pause()
	await frames()
	await press(text("Save and leave"), "Save and leave")
	check("leaving goes to its menu", await arrive("dice", ""))
	check("it can be continued", button("menu", "continue") != null)
	await press(text("All games"), "All games")
	await arrive("", "")
	check("the chooser says so", "continue" in said())
	await press(button("game", "dice"), "the second game")
	await arrive("dice", "")
	await press(button("menu", "continue"), "Continue")
	check("the turn was kept", scene().g != null and scene().g.turn == 3)
	await dice()
	check("somebody wins", "wins" in said())
	check("nothing left to continue", scene()._peek("").is_empty())
	await press(text("Play again"), "Play again")
	await arrive("dice", "")
	scene()._options()
	await frames()
	scene().get_node("Options").turn(-1)
	await frames()
	check("mini-games option belongs to the other game", button("row", "minigames") == null and button("row", "speed") != null)

## Both copies: lobby in the chooser, Dice Dash, back to the chooser, then The Scenic Route.
func room(T) -> void:
	var host: bool = a[0] == "host"
	T.room_port = 24575
	T.device_key = (a[0] + "0123456789abcdef").sha256_text()
	T.my_people = [{"name": "Ana" if host else "Ben", "who": null}]
	await press(text("Play online"), "Play online")
	check("the online screen", scene().step == "online")
	if host:
		await press(button("online", "host"), "Host a room")
		await arrive("", "lobby")
		while T.net.server == null or T.net.state != "in":
			await process_frame
		var f := FileAccess.open(a[1] + "/code.part", FileAccess.WRITE)
		f.store_string(T.Net.pack("127.0.0.1", T.net.server.port, T.room_secret))
		f.close()
		DirAccess.rename_absolute(a[1] + "/code.part", a[1] + "/code")
		await seats(T, 2)
		await press(text("Choose a game"), "Choose a game")
		check("choosing for the room", "for the room" in said())
		await press(button("game", "dice"), "the sample game")
		check("the room moved", await arrive("dice", "lobby"))
		await seats(T, 2)
		await frames(40)
		await press(button("online", "start"), "Start")
	else:
		while not FileAccess.file_exists(a[1] + "/code"):
			await process_frame
		for l in scene().find_children("*", "LineEdit", true, false):
			if l.has_meta("code"):
				l.text = FileAccess.get_file_as_string(a[1] + "/code")
		await press(button("online", "join"), "Join")
		check("a friend waits with the host", await arrive("", "lobby"))
		check("and follows to the game", await arrive("dice"))      # the host may have pressed Start already
	await playing("dice")
	await dice()
	check("the same winner: " + said().get_slice(" | ", 0), "wins" in said())
	FileAccess.open(a[1] + "/win_" + a[0], FileAccess.WRITE).store_string(said() + str(scene().g.save().state))
	var other := a[1] + "/win_" + ("join" if host else "host")
	while not FileAccess.file_exists(other) or FileAccess.get_file_as_string(other) == "":
		await process_frame
	check("nothing differs", FileAccess.get_file_as_string(other) == said() + str(scene().g.save().state))
	await press(text("Back to the room"), "Back to the room")
	check("back in the room", await arrive("dice", "lobby"))
	if host:
		await seats(T, 2)
		await press(button("online", "game"), "Change game")
		check("to the chooser", await arrive("", ""))
		await press(button("game", "scenic"), "The Scenic Route")
		check("to the other game", await arrive("scenic", "lobby"))
		await seats(T, 2)
		await frames(40)
		await press(button("online", "start"), "Start")
	else:
		check("the friend follows again", await arrive("scenic"))
	await playing("scenic")
	await frames(60)
	check("The Scenic Route runs for both", scene()._id() == "scenic" and scene().g != null and T.net.state == "in" and scene().g.players.map(func(p): return p.name) == ["Ana", "Ben"])
	FileAccess.open(a[1] + "/end_" + a[0], FileAccess.WRITE).store_string("x")
	while not FileAccess.file_exists(a[1] + "/end_" + ("join" if host else "host")):
		await process_frame
	await frames(20)

func seats(T, k: int) -> void:
	while T.net.lobby.get("seats", []).size() < k or T.net.online.size() < k:
		await process_frame

func playing(id: String) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 20000:
		await process_frame
		if is_instance_valid(current_scene) and current_scene._id() == id and current_scene.g != null and not current_scene._leaving:
			check(id + " started", true)
			return
	check(id + " started", false)
