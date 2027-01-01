extends SceneTree
## The scrapbook, the quick phrases and the tips, with pictures. Args after --: <book|talk|tips> <folder> [style] [text 0-2] [language]
var dir := ""
var bad := 0
var n := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("FAILED ", what)

func frames(k: int) -> void:
	for i in k:
		await process_frame

func shot(name: String) -> void:
	await frames(16)
	n += 1
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%d_%s.png" % [dir, n, name])

func open(path: String) -> Node:
	change_scene_to_file(path)
	await frames(3)
	return current_scene

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var part := a[0]
	dir = a[1]
	DirAccess.make_dir_recursive_absolute(dir)
	var T = load("res://scripts/table.gd")
	T.remember = false
	T.save_path = ""
	T.muted = true
	T.fast = true
	T.theme_id = a[2] if a.size() > 2 else "story"
	T.Access.text = int(a[3]) if a.size() > 3 else 0
	if a.size() > 4:
		T.Access.set("language", a[4])
	match part:
		"book": await book(T)
		"talk": await talk(T)
		"tips": await tips(T)
	print("extras ", part, ": ", "all good" if bad == 0 else "%d wrong" % bad)
	quit(bad)

func book(T) -> void:
	# The scrapbook: empty, then with games that were really played to the end
	var H = T.History
	H.path = dir + "/history.save"
	H._games = null
	DirAccess.remove_absolute(H.path)
	var s = await open("res://hub.tscn")
	s._scrapbook()
	await shot("empty")
	check("an empty scrapbook can be closed", root.gui_get_focus_owner() != null)
	s = await open("res://games/scenic/scenic.tscn")
	for k in 9:
		var C = s.Classic.new() if k % 2 else s.Game.new()
		C.story_id = ["life", "fantasy", "space"][k % 3]
		C.lands = 1
		s.mode = ["party", "classic"][k % 2]
		s.g = C
		C.setup(T.NAMES.slice(0, 2 + k % 3).map(func(q): return {"name": q, "bot": k == 4 and q == T.NAMES[1], "color": T.COLORS[T.NAMES.find(q)], "who": T.Cast.tidy(null, T.People.SEATS[T.NAMES.find(q)]), "car": 0}), 100 + k)
		for p in C.players:
			for st in 4:
				p.log.append({"stage": st, "text": "bought everyone dumplings", "w": 5})
				p.log.append({"stage": st, "text": "won a blue ribbon for pie", "w": 4})
				p.log.append({"stage": st, "text": "hid in the shed from their own family", "w": 3})
			p.goal = p.goal_options[0]
			if p.career.is_empty():
				p.career = {"name": "Paper Courier", "pay": 1, "fx": {}, "stage": 0, "id": "papers"}
		s._remember_game()
		s._remember_game()
		s.g = null
	check("nine games kept once each, not %d" % H.all().size(), H.all().size() == 9)
	H._games = null
	check("read back from the file", H.all().size() == 9)
	check("computers aren't counted", H.people().all(func(p): return p.games <= 9) and H.people()[0].wins >= H.people()[-1].wins)
	s = await open("res://hub.tscn")
	s._scrapbook()
	await shot("players")
	s.get_node("Scrapbook").turn(1)
	await shot("past")

func talk(T) -> void:
	# A room with two friends in it
	var net = T.Net.new()
	net.name = "Net"
	root.add_child(net)
	net.set_process(false)
	net.state = "in"
	net.host = false
	net.me = "me"
	net.owner_id = "friend"
	net.online = ["me", "friend"]
	net.people = {"me": [{"name": "Rio", "who": [33, 2, 3, 4]}], "friend": [{"name": "Juniper", "who": [1, 1, 1, 1]}]}
	net.lobby = {"which": "scenic", "terms": {"theme": T.theme_id, "mode": "classic", "story": "life", "lands": 1}, "seats": [{"owner": "friend", "name": "Juniper", "who": [1, 1, 1, 1]}, {"owner": "me", "name": "Rio", "who": [33, 2, 3, 4]}]}
	T.net = net
	var s = await open("res://games/scenic/scenic.tscn")
	await frames(10)
	s.talk.open()
	await shot("phrases")
	check("a phrase is highlighted", root.gui_get_focus_owner() != null and root.gui_get_focus_owner().has_meta("say"))
	s.pad.back()
	await frames(3)
	check("Back closes the phrases", not s.has_node("Phrases"))
	net._take({"f": "friend", "d": {"k": "react", "i": 4}})
	net._take({"f": "friend", "d": {"k": "react", "i": 5}})       # too soon after the first
	net._take({"f": "me", "d": {"k": "react", "i": 6}})
	net._take({"f": "me", "d": {"k": "react", "i": 99}})          # nonsense
	check("two phrases arrived", s.talk._list.get_child_count() == 2)
	await shot("said_lobby")
	# In a game, with the tips of a first turn
	T.Access.tips_in_tests = true
	T.Access.learned = []
	net.seats = ["me", "friend"]
	net.run = 1
	net.turn = 0
	s.mode = "classic"
	s.g = s._new_game()
	s.g.setup([{"name": "Rio", "bot": false, "color": T.COLORS[0], "who": [33, 2, 3, 4]}, {"name": "Juniper", "bot": false, "color": T.COLORS[1], "who": [1, 1, 1, 1]}], 5)
	s._play()
	await create_timer(3.0).timeout
	await shot("game")
	check("a tip is shown", s.tips._now != "")
	net._last_word.clear()
	net._take({"f": "friend", "d": {"k": "react", "i": 1}})
	await shot("said_game")
	T.net = null
	net.queue_free()

func tips(T) -> void:
	T.Access.tips_in_tests = true
	var s
	# Every tip, pressing the highlighted button
	for m in ["classic", "party"]:
		T.Access.learned = []
		T.setup_memory = [{"name": "Rio", "kind": "human"}, {"name": "Juniper", "kind": "bot"}]
		s = await open("res://games/scenic/scenic.tscn")
		s.mode = m
		s._start_game()
		var last := ""
		for k in 900:
			await frames(2)
			if s.tips._now != "" and s.tips._now != last:
				last = s.tips._now
				await create_timer(0.8).timeout
				await shot("tip_%s_%s" % [m, last])
			if T.Access.learned.size() >= (4 if m == "classic" else 3):
				break
			if k % 12 == 0:
				s.pad._send("ui_accept", true)
				s.pad._send("ui_accept", false)
		print("tips in ", m, ": ", T.Access.learned)
		check("all tips of " + m, T.Access.learned.size() >= (4 if m == "classic" else 3))
