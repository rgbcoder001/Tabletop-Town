extends SceneTree
## One computer in an online game, pressing the real buttons. play_online.sh starts several of these.
## Args after --: <host|join> <folder shared by the computers> <which computer> <players here> <seats in all>
## <party|classic> <style> <story> <lands> <ms of delay each way> <plain|drops|restart|hostrestart|gone|again> <pictures or ->
var a: PackedStringArray
var main
var rnd := RandomNumberGenerator.new()
var host := false
var chaos := ""
var shots := "-"
var seen := {}
var n := 0
var trouble := 0             # drops, restarts and so on so far
var next_trouble := 0
var ended := false
var games := 0
var prints := {}
var idle := 0
var last_key := ""

func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	host = a[0] == "host"
	chaos = a[10]
	shots = a[11] if a.size() > 11 else "-"
	rnd.seed = hash(a[1] + a[2])
	var M = load("res://games/scenic/scenic.gd")
	Engine.time_scale = 7.0
	M.fast = true
	M.muted = true
	M.remember = false
	M.PATIENCE = 2500
	M.mode = a[5]
	M.theme_id = a[6]
	M.story_id = a[7]
	M.lands = int(a[8])
	M.save_path = a[1] + "/%s.save" % a[2]
	M.server_at = OS.get_environment("ROOM_SERVER")      # through server.sh instead of the host's own game
	M.Access.language = ["en", "es", "fil"][int(a[2]) % 3]      # each computer in a language of its own
	main = load("res://games/scenic/scenic.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	run()

func say(x) -> void:
	print("[%s] " % a[2], x)

func buttons(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion())

func click(b) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var at: Vector2 = b.get_global_rect().position + b.size * 0.5
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)

func shot(tag: String, limit := 1) -> void:
	if shots == "-" or seen.get(tag, 0) >= limit:
		return
	seen[tag] = seen.get(tag, 0) + 1
	for i in 3:
		await process_frame
	n += 1
	root.get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [shots, a[2], n, tag])

func pressing(by: Callable) -> bool:
	for b in buttons(main):
		if by.call(b):
			click(b)
			return true
	return false

func frames(k: int) -> void:
	for i in k:
		await process_frame

func words() -> Array:
	return main.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)

func run() -> void:
	var t0 := Time.get_ticks_msec()
	next_trouble = t0 + rnd.randi_range(6000, 12000)
	while Time.get_ticks_msec() - t0 < 200000:
		await process_frame
		if current_scene and current_scene != main:
			main = current_scene
		if not is_instance_valid(main) or not main.is_inside_tree():
			continue
		var net = main.net
		if net == null:
			await get_in()
			continue
		if host and net.server:
			net.server.lag = int(a[9])
		if main.g and net.turn >= 0:
			# The same moment must look the same on every computer
			for k in main._prints:
				prints["%d:%d" % [net.run, k]] = main._prints[k]
			var key: String = net.key()
			idle = idle + 1 if key == last_key else 0
			last_key = key
			if Time.get_ticks_msec() > next_trouble and not ended and net.state == "in":
				await make_trouble(net)
				continue
		if main.g == null:
			await in_lobby(net)
			continue
		await shot_waiting()
		if rnd.randf() < 0.03 and net.state == "in":      # quick phrases never disturb a game
			net.react(rnd.randi() % 12)
		if await play(net):
			return
	say("TIMEOUT at %s state %s seats %s inbox %s words %s" % [main.net.key() if main.net else "-", main.net.state if main.net else "-", main.net.seats if main.net else "-", main.net.inbox.keys().slice(-3) if main.net else "-", words().slice(0, 30)])
	quit(1)

func shot_waiting() -> void:
	if main.has_node("Waiting"):
		await shot("waiting", 3)
	if main.has_node("Line"):
		await shot("lost", 1)

func make_trouble(net) -> void:
	next_trouble = Time.get_ticks_msec() + rnd.randi_range(5000, 9000)
	match chaos:
		"drops":
			if not host:
				trouble += 1
				net._ws.close()
				net._lost()
				net._try_at += rnd.randi_range(0, 3000)
		"restart":
			if not host and trouble < 3:
				trouble += 1
				main._leave_room()
				await frames(4)
		"hostrestart":
			if host and trouble < 2:
				trouble += 1
				main._leave_room()
				await frames(4)
		"gone":
			if a[2] == "1" and trouble < 1:
				trouble += 1
				say("GONE")
				quit()

func get_in() -> void:
	var file: String = a[1] + "/code"
	if main.step != "online":
		await shot("menu")
		pressing(func(b): return b.get_meta("menu", "") == "online")
		await frames(3)
		return
	if main.my_people.size() < int(a[3]):
		pressing(func(b): return b.has_meta("add"))
		await frames(3)
		return
	for i in main.my_people.size():
		for le in main.find_children("*", "LineEdit", true, false):
			if le.get_meta("my_name", -1) == i and le.text != "P%s%d" % [a[2], i]:
				le.text = "P%s%d" % [a[2], i]
				le.text_changed.emit(le.text)
	await shot("online")
	if host:
		var go := "continue" if trouble > 0 else "host"
		if not pressing(func(b): return b.get_meta("online", "") == go):
			say("OVERFLOW no button to " + go)
		await frames(3)
		if main.net:
			while main.net and main.net.state != "in":
				await process_frame
			var f := FileAccess.open(file, FileAccess.WRITE)
			f.store_string(main._room_code()[0])
			f.close()
	elif FileAccess.file_exists(file):
		var code := FileAccess.get_file_as_string(file)
		if code == "":
			return
		for le in main.find_children("*", "LineEdit", true, false):
			if le.has_meta("code"):
				le.text = code
		pressing(func(b): return b.get_meta("online", "") == "join")
		await frames(3)

func in_lobby(net) -> void:
	await frames(4)
	if not is_instance_valid(main) or not is_instance_valid(net) or main.g or main.net == null or main.step != "lobby" or net.state != "in":
		return
	if not host:
		if net.lobby.get("seats", []).size() > 0:
			await shot("lobby_friend")
		return
	var seats: Array = net.lobby.get("seats", [])
	var all_here: bool = seats.all(func(q): return q.owner == "" or net.online.has(q.owner))
	var files := DirAccess.get_files_at(a[1])
	var folks: int = seats.filter(func(q): return q.owner != "").size()
	var want_folks := int(FileAccess.get_file_as_string(a[1] + "/folks")) if files.has("folks") else 99
	if main.saved_game.is_empty():
		if folks < want_folks:
			return
		if seats.size() < int(a[4]):
			pressing(func(b): return b.get_meta("online", "") == "computer")
			return
	if all_here:
		await shot("lobby_host")
		pressing(func(b): return b.get_meta("online", "") == "start")

func finish(net) -> void:
	ended = true
	var g = main.g
	say("DONE final=%d turns=%d trouble=%d drifted=%d scores=%s" % [main._print_of(g.save()), net.turn, trouble, main.drifted, g.players.map(func(p): return g.score(p).total)])
	var f := FileAccess.open(a[1] + "/prints" + a[2], FileAccess.WRITE)
	for k in prints:
		f.store_line("%s %d" % [k, prints[k]])
	f.store_line("end%d %d" % [net.run, main._print_of(g.save())])
	f.close()

func play(net) -> bool:
	var bs := buttons(main)
	if bs.any(func(b): return b.text == "Back to the room"):
		await shot("end")
		await finish(net)
		games += 1
		if chaos == "again" and games < 2:
			ended = false
			pressing(func(b): return b.text == "Back to the room")
			await frames(5)
			return false
		if host:       # the others still need this room
			var t := Time.get_ticks_msec()
			var alone := t
			while Time.get_ticks_msec() - alone < 9000 and Time.get_ticks_msec() - t < 60000:
				await process_frame
				if net.online.size() > 1:
					alone = Time.get_ticks_msec()
		quit()
		return true
	for mg in (main.panel.get_children() if is_instance_valid(main.panel) else []).filter(func(c): return "ready_flags" in c):
		await shot("mg_%s_%s" % [mg.kind, mg.state], 1)
		if not is_instance_valid(mg):
			return false
		for i in mg.players.size():
			if mg.players[i].bot or not main._mine(mg.players[i]) or (mg.state == "ready" and mg.ready_flags[i]):
				continue
			if mg.state == "ready" or rnd.randf() < {"toast": 0.03, "airbed": 0.35, "kettle": 0.3 if mg.t > mg.whistle else 0.004}[mg.kind]:
				for down in [true, false]:
					var e := InputEventKey.new()
					e.physical_keycode = mg.KEYS[mg.players[i].id]
					e.keycode = e.physical_keycode
					e.pressed = down
					root.push_input(e, true)
		return false
	var has := func(k): return bs.filter(func(b): return b.has_meta(k))
	var text := func(t): return bs.filter(func(b): return b.text == t)
	if not has.call("begin").is_empty():
		var cards := bs.filter(func(b): return b.toggle_mode)
		click(cards[rnd.randi() % cards.size()])
		await process_frame
		if is_instance_valid(has.call("begin")[0]):
			click(has.call("begin")[0])
	elif not has.call("road").is_empty() and main.board.fork >= 0:
		await shot("fork")
		var r: Array = has.call("road").filter(func(b): return is_instance_valid(b))
		if not r.is_empty():
			click(r[rnd.randi() % r.size()])
	elif not text.call("Spin").is_empty():
		for d in [-1, 1]:
			var move := buttons(main).filter(func(b): return b.has_meta("area") and b.get_meta("area")[1] == d)
			if not move.is_empty():
				click(move[rnd.randi() % move.size()])
				await process_frame
		for b in buttons(main):
			if b.text == "Spin":
				click(b)
				break
	elif not text.call("Lock it in").is_empty():
		var picks: Array = has.call("pick")
		click(picks[rnd.randi() % picks.size()])
		await process_frame
		click(text.call("Lock it in")[0])
	elif not has.call("option").is_empty():
		var o: Array = has.call("option")
		await shot("choice", 2)
		o = o.filter(func(b): return is_instance_valid(b))
		if not o.is_empty():
			click(o[rnd.randi() % o.size()])
	elif not text.call("Continue").is_empty():
		click(text.call("Continue")[0])
	else:
		for b in bs:
			if b.text.begins_with("I'm "):
				click(b)
				break
	return false
