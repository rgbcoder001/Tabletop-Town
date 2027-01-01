extends SceneTree
## Plays a full game by pressing the real buttons. Args after --: <kinds e.g. human,bot> <screenshot dir or -> <seed>
## <games|nogames> <party|classic> <style> <plain|contest|resume> <story> <lands 1, 2, 4 or 8>
## contest: every space offers a job, so players keep competing. resume: leaves twice and continues the saved game.
var resume := 0
var kept := {}
var limit := 50000
var chosen := {}
var levels := 0
var shots := "-"
var n := 0
var clicks := 0
var pads := 0             # 1: everything on one controller, 2: a controller each
var dev := 0
var longest := 0
var dressed := 0
var spins := 0
var compass := 0
var announced := false
var keys := 0
var road_clicks := 0
var roads_taken := [0, 0]
var rivalries := {}
var contest := false
var contests := {}        # kind: how many were checked
var rows := {}            # who met whom
var due := {}             # what the contest in progress should lead to
var seen := {}
var main
var want := {}
var rnd := RandomNumberGenerator.new()

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	shots = a[1]
	rnd.seed = int(a[2])
	seed(int(a[2]))
	var M = load("res://games/scenic/scenic.gd")
	Engine.time_scale = 5.0
	M.fast = true
	M.muted = true
	M.remember = false
	M.mode = a[4] if a.size() > 4 else "party"
	M.theme_id = a[5] if a.size() > 5 else "story"
	M.minigames = a.size() < 4 or a[3] != "nogames"
	contest = a.size() > 6 and a[6] == "contest"
	resume = 2 if a.size() > 6 and a[6] == "resume" else 0
	M.save_path = "user://test-%s.save" % a[2] if resume > 0 else ""
	want = {"theme": M.theme_id, "story": a[7] if a.size() > 7 else "life", "length": int(a[8]) if a.size() > 8 else 1}
	M.theme_id = "modern" if M.theme_id == "story" else "story"      # so every choice has to be clicked
	M.story_id = "space" if want.story == "life" else "life"
	M.lands = 2 if want.length == 1 else 1
	limit = 45000 + 30000 * want.length
	Engine.time_scale = 5.0 + want.length * 2.5
	var kinds := a[0].split(",")
	for i in M.NAMES.size():
		M.setup_memory.append({"name": M.NAMES[i], "kind": kinds[i] if i < kinds.size() else "off"})
	pads = int(OS.get_environment("PADS"))
	M.Access.text = int(OS.get_environment("TEXT"))
	M.Access.contrast = OS.get_environment("CONTRAST") == "1"
	M.Access.names = M.Access.contrast
	M.Access.calm = M.Access.contrast
	M.Access.language = OS.get_environment("TONGUE")      # es or fil: also lists what nobody translated
	if M.Access.language != "":
		M.Lang.missing = {}
	M.Access.hold = OS.get_environment("HOLD") == "1"
	load("res://tests/two.gd").begin()
	main = load("res://games/scenic/scenic.tscn").instantiate()
	root.add_child(main)
	run()

func buttons(node: Node) -> Array:
	var out := []
	for b in node.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled:
			out.append(b)
	return out

## With a controller: walk the highlight there one D-pad press at a time, then press A.
func reach(b: Control) -> void:
	clicks += 1
	if pads == 2 and b is Button and b.text.begins_with("I'm "):      # everybody brings their own controller
		for p in main.g.players:
			if b.text == "I'm " + p.name:
				dev = p.id
	var steps := 0
	while steps < 45:
		if not is_instance_valid(b) or not b.is_inside_tree():
			return
		var f = root.gui_get_focus_owner()
		if f == b:
			break
		if f == null:
			await process_frame
			steps += 1
			continue
		var side := way(f, b)
		if side < 0:
			print("OVERFLOW can't reach ", b.name, " '", main.Pad.words(b).left(50), "' from '", main.Pad.words(f).left(40), "'")
			b.grab_focus()
			break
		await tap({SIDE_LEFT: JOY_BUTTON_DPAD_LEFT, SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT, SIDE_TOP: JOY_BUTTON_DPAD_UP, SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN}[side])
		steps += 1
	longest = maxi(longest, steps)
	await tap(JOY_BUTTON_A)

func tap(k: int, d := -1) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = dev if d < 0 else d
		e.button_index = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame

## The first step of the shortest way from one control to another.
func way(from: Control, to: Control) -> int:
	var first := {from: -1}
	var line := [from]
	while not line.is_empty():
		var c: Control = line.pop_front()
		for side in 4:
			var q: Control = c.find_valid_focus_neighbor(side)
			if q and not first.has(q):
				first[q] = side if c == from else first[c]
				if q == to:
					return first[q]
				line.append(q)
	return -1

## A real mouse click, so anything covering a button makes the test stall.
func click(b) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	if pads > 0:
		await reach(b)
		return
	var at: Vector2 = b.get_global_rect().position + b.size * Vector2(rnd.randf_range(0.1, 0.9), rnd.randf_range(0.2, 0.8))
	var two = load("res://scripts/duo.gd")
	if two.on() and two.it.crossed:      # the buttons are on the other display
		for what in [0, 2]:
			two.it._finger(root, what, 0, root.get_final_transform() * at)
		clicks += 1
		return
	if OS.get_environment("TOUCH") == "1":      # a finger instead of a mouse
		for down in [true, false]:
			var f := InputEventScreenTouch.new()
			f.pressed = down
			f.position = root.get_final_transform() * at
			Input.parse_input_event(f)
			await process_frame
		clicks += 1
		return
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
	clicks += 1

func shot(tag: String, limit := 2) -> void:
	if shots == "-" or seen.get(tag, 0) >= limit:
		return
	seen[tag] = seen.get(tag, 0) + 1
	for i in 3:
		await process_frame
	n += 1
	load("res://tests/two.gd").picture(root).save_png("%s/%02d_%s.png" % [shots, n, tag])

## Works out who should be hired from the finished scores, without asking the game.
func expect(mg) -> void:
	var g = main.g
	if mg.state != "done" or not due.is_empty() or not rivalries.has(g.round_no) or contests.has(g.round_no):
		return
	var totals := []
	for i in mg.players.size():
		var p: Dictionary = mg.players[i]
		var place: int = mg.scores.filter(func(x): return x > mg.scores[i]).size()
		if i > 0 and p.id < mg.players[i - 1].id:
			print("OVERFLOW contest out of seat order")
		totals.append([6, 3, 1][mini(place, 2)] + g.rank(p) + int(p.fame / (3.0 * g.lands)))
	due = {"who": mg.players.duplicate(), "totals": totals, "job": g.listing, "kind": mg.kind, "before": mg.players.map(func(p): return p.career), "quests": mg.players.map(func(p): return p.quests)}

func check_hire() -> void:
	var title := ""
	var words: Array = main.panel.find_children("*", "Label", true, false).map(func(l): return l.text)
	for w in words:
		if due.job.name in w and " goes to " in w:
			title = w
	if title == "":
		return
	var best: int = due.totals.max()
	var hired := 0
	for i in due.who.size():
		var p: Dictionary = due.who[i]
		var won: bool = title.ends_with(" goes to " + p.name)
		if won and due.who.filter(func(q): return q.name == p.name).size() > 1:      # namesakes: go by who got it
			won = p.quests == due.quests[i] + 1 if main.g.is_quest() else p.career == due.job and due.before[i] != due.job
		if won:
			hired += 1
			if due.totals[i] != best or (p.quests != due.quests[i] + 1 if main.g.is_quest() else p.career != due.job):
				print("OVERFLOW wrong winner ", title, " ", due.totals)
		elif p.career != due.before[i] or p.quests != due.quests[i]:
			print("OVERFLOW loser's job changed ", p.name)
		if not words.any(func(w): return ("Mini-game" in w) and ("total %d with" % due.totals[i]) in w):
			print("OVERFLOW card total differs from ", due.totals[i], " for ", p.name)
	if hired != 1:
		print("OVERFLOW hired ", hired)
	contests[main.g.round_no] = due.kind
	rows["+".join(due.who.map(func(p): return p.name))] = true
	due = {}

## Humans in a mini-game press their real keys at random moments.
func play_keys(mg) -> void:
	var tag := "contest" if rivalries.has(main.g.round_no) and not contests.has(main.g.round_no) else "mg"
	await shot("%s_%s_%s" % [tag, mg.kind, mg.state], 1)
	if not is_instance_valid(mg):
		return
	expect(mg)
	for i in mg.players.size():
		if mg.players[i].bot or (mg.state == "ready" and mg.ready_flags[i]):
			continue
		if mg.state == "ready" or rnd.randf() < {"toast": 0.03, "airbed": 0.35, "kettle": 0.3 if mg.t > mg.whistle else 0.004}[mg.kind]:
			if pads > 0 and mg.players.filter(func(p): return not p.bot).size() <= 4:
				var d: int = mg.players[i].id if pads == 2 else 0
				var crew: Array = mg._crew(d)
				await tap(JOY_BUTTON_X if crew.size() < 2 else mg.ZONES[crew.find(i)][0], d)
				keys += 1
				if not is_instance_valid(mg):
					return
				continue
			for down in [true, false]:
				var e := InputEventKey.new()
				e.physical_keycode = mg.KEYS[mg.players[i].id]
				e.keycode = mg.KEYS[mg.players[i].id]
				e.pressed = down
				root.push_input(e, true)
			keys += 1

## Saved and continued: everything about the players must be the same.
func same(a: Dictionary, b: Dictionary) -> bool:
	for k in a:
		if k != "theme" and str(a[k]) != str(b.get(k)):
			print("OVERFLOW ", k, " changed after continuing")
			return false
	return true

## Opens the character chooser and changes everything about somebody, with real clicks.
func dress(bs: Array) -> void:
	var faces := bs.filter(func(b): return b.has_meta("dress"))
	await click(faces[dressed])
	var seat: Dictionary = main.setup_memory[dressed]
	dressed += 1
	for i in 3:
		await process_frame
	var w = main.get_child(-1)
	if not "who" in w:
		print("OVERFLOW chooser did not open")
		return
	var aim := [rnd.randi_range(0, 63), rnd.randi_range(0, 11), rnd.randi_range(0, 15)]
	for q in [["page", aim[0] / 32], ["person", aim[0]], ["skin", aim[1]], ["hair", aim[2]], ["style", 1]]:
		for b in buttons(w):
			if b.get_meta(q[0], -9) == q[1]:
				await click(b)
				break
		for i in 6:
			await process_frame
	await shot("chooser", 2)
	var should: Array = aim + [(main.Cast.ROWS[aim[0]][3] + 1) % main.Cast.STYLES.size()]
	for c in w.get_children():
		if c is PanelContainer and (c.size.y > 841 or c.size.x > 1521):
			print("OVERFLOW chooser ", c.size)
	for b in buttons(w):
		if b.text == "That's me":
			await click(b)
			break
	await process_frame
	if seat.who != should or seat.name != main.Cast.ROWS[aim[0]][0]:
		print("OVERFLOW chose ", should, " but got ", seat)
	for i in 3:
		await process_frame

func overflow() -> void:
	var cards: Array = main.panel.get_children().filter(func(c): return c is PanelContainer) if is_instance_valid(main.panel) else []
	for i in cards.size():
		for k in i:
			if cards[i].get_rect().grow(-1).intersects(cards[k].get_rect().grow(-1)):
				print("OVERFLOW overlapping ", [cards[k], cards[i]].map(func(c): return [c.get_rect(), c.find_children("*", "Label", true, false).map(func(l): return l.text).slice(0, 4)]))
		if cards[i].position.x < 0 or cards[i].position.x + cards[i].size.x > 1601:
			print("OVERFLOW off screen ", cards[i].get_rect())
	for c in main.panel.get_children() if is_instance_valid(main.panel) else []:
		if c is PanelContainer and c.position.y + c.size.y > 310 * main.V + 1:
			print("OVERFLOW panel ", c.size, " ", c.find_children("*", "Label", true, false).map(func(l): return l.text).slice(0, 4))

func run() -> void:
	await process_frame
	await shot("menu")
	if shots != "-":
		main._help()
		await shot("help")
		main.get_child(-1).queue_free()
		main._pause()
		await shot("pause")
		main.get_child(-1).queue_free()
		await process_frame
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit:
		await process_frame
		if main == null or not is_instance_valid(main) or not main.is_inside_tree():
			if current_scene and current_scene.is_inside_tree():
				main = current_scene
			continue
		if contest and main.g:
			for i in main.g.board.size():
				if main.g.board[i] != "gate":
					main.g.board[i] = "job"
		if not due.is_empty() and is_instance_valid(main.panel):
			check_hire()
			if due.is_empty():
				await shot("hired", 2)
		var bs := buttons(main)
		var by := {}
		for b in bs:
			by[b.text] = b
		for l in main.panel.find_children("*", "Label", true, false) if is_instance_valid(main.panel) else []:
			if " want the " in l.text and main.g:
				rivalries[main.g.round_no] = true
		if by.has("Play again"):
			await shot("end")
			var g = main.g
			for q in main.Lang.missing if main.Lang.missing else {}:
				print("UNTRANSLATED|", q.replace("\n", "\\n"))
			print("DONE longest walk=", longest, " clicks=", clicks, " keys=", keys, " rivalries=", rivalries.size(), " contests checked=", contests.values(), " ", rows.keys(), " spins checked=", spins, " compass checked=", compass, " roads=", roads_taken, " clicked on map=", road_clicks, " homes=", g.players.map(func(p): return p.home.get("id", "-")), " studied=", g.players.map(func(p): return p.studied), " rounds=", g.round_no, " levels=", g.players.map(func(p): return g.level(p)), " goals=", g.players.map(func(p): return snappedf(g.goal_progress(p), 0.01)) if not main._is_classic() else [], " ", want, " scores=", g.players.map(func(p): return g.score(p).total))
			if rivalries.size() != contests.size() and main.minigames:
				print("OVERFLOW unchecked contests: ", rivalries.size(), " seen, ", contests.size(), " checked")
			if resume > 0 or main.save_path != "" and FileAccess.file_exists(main._slot(main.mode)):
				print("OVERFLOW saved game left behind or never continued")
			for b in bs:
				if b.has_meta("result") and b.get_meta("result") in [1, g.players.size() - 1]:
					await click(b)
					await process_frame
					await process_frame
					await shot("end_other", 1)
			for c in main.get_children():
				if c is PanelContainer and c.position.y + c.size.y > 812:
					print("OVERFLOW ending ", c.size)
			quit()
			return
		var mgs: Array = main.panel.get_children().filter(func(c): return "ready_flags" in c)
		if not mgs.is_empty():
			await play_keys(mgs[0])
			continue
		# The announced number must be the one under the pointer
		var said := 0
		for l in main.panel.find_children("*", "Label", true, false) if is_instance_valid(main.panel) else []:
			if l.text.ends_with("!") and l.text.trim_suffix("!").is_valid_int():
				said = int(l.text)
		if said > 0 and not announced:
			spins += 1
			await process_frame
			if main.board.wheel_shows() != said:
				print("OVERFLOW wheel shows ", main.board.wheel_shows(), " but the game said ", said)
			if spins < 3:
				await shot("landed", 2)
		announced = said > 0
		var opts := bs.filter(func(b): return b.has_meta("option"))
		var roads := bs.filter(func(b): return b.has_meta("road"))
		overflow()
		if not roads.is_empty() and main.board.fork >= 0:
			var k := rnd.randi_range(0, 1)
			roads[k if k < roads.size() else 0].grab_focus()
			var map = main.holder.get_node_or_null("ForkMap")
			if map:
				await shot("fork", 4)
				if not is_instance_valid(map) or main.board.fork < 0:
					continue
				if pads > 0 or rnd.randf() < 0.5:
					await click(roads[k])
				else:
					for i in 40:      # let the camera settle
						await process_frame
					var line: PackedVector2Array = main.board.lane(main.board.fork, k)
					var spot := Control.new()
					spot.size = Vector2(2, 2)
					main.holder.add_child(spot)
					spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
					spot.position = line[line.size() / 2]
					await click(spot)
					spot.queue_free()
					road_clicks += 1
				await process_frame
				if main.board.hot != k:
					print("OVERFLOW wrong road picked")
				roads_taken[k] += 1
		elif main.step == "" and not bs.filter(func(b): return b.has_meta("menu")).is_empty():
			if not kept.is_empty():
				await shot("continue", 1)
			var go: String = "continue " + main.mode if not kept.is_empty() else String(main.mode)
			for b in bs:
				if b.get_meta("menu", "") == go:
					await click(b)
					break
			if not kept.is_empty():
				await process_frame
				if main.g == null or not same(kept, main.g.save() if main._is_classic() else main._peek(main.mode)):
					print("OVERFLOW continue failed")
				kept = {}
		elif main.step != "" and (by.has("Next") or by.has("Hit the road")) and main.g == null:
			await shot("setup_" + main.step, 1)
			if main.step == "players" and dressed < 3:
				await dress(bs)
				continue
			var done := true
			for b in bs:
				var id: Array = b.get_meta("setup", ["", ""])
				if id[0] != "" and want[id[0]] == id[1] and not b.button_pressed:
					done = false
					await click(b)
					break
			if done:
				await click(by["Next"] if by.has("Next") else by["Hit the road"])
			for i in 3:
				await process_frame
			if main.g and (main.g.lands != want.length or main.g.story_id != want.story):
				print("OVERFLOW wrong setup ", main.g.lands, " ", main.g.story_id)
			if main.g and main.Themes.cur.id != want.theme:
				print("OVERFLOW wrong style ", main.Themes.cur.id)
		elif bs.any(func(b): return b.has_meta("begin")):
			await shot("start")
			var cards := bs.filter(func(b): return b.toggle_mode)
			await click(cards[rnd.randi_range(0, 2)])
			await process_frame
			await click(bs.filter(func(b): return b.has_meta("begin"))[0])
		elif by.has("Spin") and resume > 0 and main.g.round_no == 7 - resume * 2:
			resume -= 1
			kept = main._peek(main.mode)      # saved when this turn began
			main._pause()
			for i in 4:          # until the window has its final layout
				await process_frame
			await shot("pause_save", 1)
			for b in buttons(main):
				if b.text == "Save and leave":
					current_scene = main
					await click(b)
			for i in 4:
				await process_frame
		elif by.has("Spin"):
			var plus := bs.filter(func(b): return b.has_meta("area") and b.get_meta("area")[1] == -1)
			if rnd.randf() < 0.6 and not plus.is_empty():
				await click(plus[rnd.randi_range(0, plus.size() - 1)])
				await process_frame
				var add := buttons(main).filter(func(b): return b.has_meta("area") and b.get_meta("area")[1] == 1)
				if add.is_empty():
					print("OVERFLOW taking a slice away did nothing, highlight on ", root.gui_get_focus_owner(), " ", main.pad.how)
					continue
				await click(add[rnd.randi_range(0, add.size() - 1)])
				await process_frame
			await shot("split", 1)
			for b in buttons(main):
				if b.text == "Spin":
					await click(b)
					break
		elif by.has("Lock it in"):
			for d in main.panel.find_children("*", "Control", true, false):
				if d.has_method("shows"):
					compass += 1
					if d.shows() != d.numbers:
						print("OVERFLOW compass shows ", d.shows(), " but the game said ", d.numbers)
			var picks := bs.filter(func(b): return b.has_meta("pick"))
			var b = picks[rnd.randi_range(0, picks.size() - 1)]
			await click(b)
			await shot("pick", 2)
			await click(by["Lock it in"])
		elif not opts.is_empty():
			var words: Array = main.find_children("*", "Label", true, false).map(func(l): return l.text)
			var tag := "cards"
			var S = main.Stories
			for pair in [[S.cur.words.get("vote", "-"), "vote"], [S.cur.words.get("sell", "-"), "owner"], [S.cur.words.get("rent", "-"), "moving"]]:
				if words.has(pair[0]):
					tag = pair[1]
					break
			if not main._is_classic() and tag == "cards":
				for stop in ["grad", "promote", "wedding", "cross"]:
					if words.any(func(w): return w.begins_with(S.spaces[stop].name.trim_suffix("!"))):
						tag = stop
			var rv = main.get_node_or_null("Reveal")
			if rv:
				tag = "reveal_" + main.g.board[main.g.cur.pos]
				levels = maxi(levels, main.g.level(main.g.cur))
				for c in rv.get_children():
					if c is PanelContainer and c.visible and (c.position.y + c.size.y > 898 or c.size.x > 1082 + 840 * (main.U - 1.0)):
						print("OVERFLOW reveal ", c.size, " ", c.find_children("*", "Label", true, false).map(func(l): return l.text).slice(0, 3))
						quit(1)
						return
			await shot(tag, 1)
			await click(opts[rnd.randi_range(0, opts.size() - 1)])
		elif by.has("Continue"):
			await shot("result", 3)
			await click(by["Continue"])
		else:
			if main.mode == "classic" and rnd.randf() < 0.02:
				await shot("moving_along", 4)
			for k in by:
				if k.begins_with("I'm "):
					await shot("curtain", 1)
					await click(by[k])
					break
	print("TIMEOUT")
	quit(1)
