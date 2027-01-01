extends "res://scripts/table.gd"
## The Scenic Route: a drive through life, taking turns (Classic) or all at once (Party).
## table.gd looks after windows, players, saving and online rooms.
const Game := preload("res://games/scenic/game.gd")
const Content := preload("res://games/scenic/content.gd")
const Bot := preload("res://games/scenic/bot.gd")
const BoardView := preload("res://games/scenic/board_view.gd")
const Dial := preload("res://games/scenic/dial.gd")
const Classic := preload("res://games/scenic/classic.gd")
const Stories := preload("res://games/scenic/stories.gd")
const Trail := preload("res://games/scenic/trail.gd")
const MiniGame := preload("res://games/scenic/minigame.gd")
const AREA_INFO := [         # the first name comes from the story
	["job", "Work", Color("7f9bff")], ["bonds", "People", Color("ff6f7d")],
	["health", "Health", Color("2fb57c")], ["joy", "Fun", Color("ff9f2e")]]
static var minigames := true
static var mode := "classic"
static var story_id := "life"
static var lands := 1               # board size; see LENGTHS
var board
var hud_last := {}
const LENGTHS := [[1, "15 minutes", "One lap of life at a brisk pace."], [2, "30 minutes", "Twice the road and room to grow."],
	[4, "60 minutes", "Every chapter takes its time."], [8, "120 minutes", "The grand tour. It saves as you go."]]
func _amount(k: String, v: int) -> String:
	var sgn := "+" if v >= 0 else "-"
	return sgn + Stories.cash(absi(v)) if k == "money" else "%s%d" % [sgn, absi(v)]

func _chips(fx: Dictionary, px := 16) -> HBoxContainer:
	var h := _hbox(4)
	for k in fx:
		if fx[k] == 0:
			continue
		h.add_child(IconView.make(k, (px + 2) * U))
		var l := _label(_amount(k, fx[k]), px, CREAM if fx[k] > 0 else (Color("c03a34") if Themes.cur.light else Color("ffab9e")), true)
		h.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size.x = 4
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(gap)
	return h

# --- what table.gd asks for -----------------------------------------------------------------------------

func _id() -> String:
	return "scenic"

func _build() -> void:
	start_word = "Hit the road"
	pause_head = "Rest stop"
	pause_go = "Keep driving"
	board = BoardView.new()
	board.mouse_filter = MOUSE_FILTER_IGNORE
	board.ticked.connect(func(): sfx.play("tick"))
	holder.add_child(board)
	board.built.connect(func(): bg.visible = Duo.on())      # the 3D board fills the window

func _resized() -> void:
	if is_instance_valid(board):
		var top := _open_sky()
		board.size = view.size
		board.room = maxf((top - 100) / 490.0, 0.5)
		board.center_y = (top - 66 if g == null or Duo.on() else top + 84) / 2

func _backdrop() -> void:
	_preview()
	board.look = "menu"
	board.center_y = (_open_sky() - 66) / 2

func _idle(p = null) -> void:
	board.reach = {}
	board.selected = -1
	board.focus_player = p.id if p else -1

func _moving() -> bool:
	return is_instance_valid(board) and (board.busy() or board.moving)      # the last page has no board

func _world() -> String:
	Stories.use(story_id, mode == "party")
	return Stories.cur.world

func _terms() -> Dictionary:
	return {"mode": mode, "story": story_id, "lands": lands, "theme": theme_id, "minigames": minigames}

func _use_terms(d: Dictionary) -> void:
	mode = d.mode
	story_id = d.story
	lands = d.lands
	theme_id = d.theme
	minigames = d.minigames

func _about(t: Dictionary) -> String:
	return "%s, %s, %s, %s" % [t.mode.capitalize(), Stories.of(t.story).name, _minutes(t.lands), Themes.all()[t.theme].name]

func _progress() -> String:
	return "%s, round %d" % [mode.capitalize(), g.round_no + 1]

func _load_own(c: ConfigFile) -> void:
	story_id = c.get_value("game", "story", "life")
	lands = c.get_value("game", "lands", 1)
	mode = c.get_value("game", "mode", "classic")
	minigames = c.get_value("game", "minigames", true)

func _store_own(c: ConfigFile) -> void:
	for k in [["mode", mode], ["story", story_id], ["lands", lands], ["minigames", minigames]]:
		c.set_value("game", k[0], k[1])

func _own_options() -> Array:
	return [] if net else [["minigames", "Mini-games", "Without them, luck decides instead.", func(): return "On" if minigames else "Off", func(_by): minigames = not minigames]]

func _can_save() -> bool:
	return not g.players[0].career.is_empty()

func _tag() -> Dictionary:
	return {"theme": theme_id}

# --- menu --------------------------------------------------------------------

func _menu() -> void:
	step = ""
	_backdrop()
	_clear(panel)
	shade.visible = true
	_seats()
	_title(_info().name, Games.APP)
	on_back = _hub
	var first: Button
	var x := 40.0
	var saves := ["classic", "party"].filter(func(m): return not _peek(m).is_empty())
	for k in saves.size():
		var saved := _peek(saves[k])
		var who: String = ", ".join(saved.players.map(func(p): return p.name))
		var high: float = 250.0 if saves.size() == 1 else 120.0
		var head: String = "Continue" if saves.size() == 1 else "Continue " + saves[k].capitalize()
		var about := "%s, %s, round %d" % [Stories.of(saved.story_id).name, _minutes(saved.lands), saved.round_no + 1]
		var b := _tile(Rect2(x, 30 + k * 130, 370, high), head, "%s\n%s" % [who if saves.size() == 1 else who.left(36), about] if saves.size() == 1 else about, _resume.bind(saves[k]), CORAL, {} if saves.size() == 1 else {"px": 24})
		b.set_meta("menu", "continue " + saves[k])
		if first == null:
			first = b
	if not saves.is_empty():
		x += 386
	var wide := 430.0 if saves.is_empty() else 320.0
	for m in [["classic", "New Classic game", "Take turns to spin, drive and see what you get. Choose a style, a story and a length."], ["party", "New Party game", "Everybody moves at once, with secret goals and mini-games. Choose a style, a story and a length."]]:
		var b := _tile(Rect2(x, 30, wide, 250), m[1], m[2], func():
			mode = m[0]
			_save_settings()
			_setup("style"))
		b.set_meta("menu", m[0])
		if first == null:
			first = b
		x += wide + 16
	var far := _tile(Rect2(x, 30, 300, 250), "Play online", "Everyone at home on their own computer. Host a room or join with a code.", _online)
	far.set_meta("menu", "online")
	x += 316
	_side(x)
	first.grab_focus()

func _minutes(n: int) -> String:
	for l in LENGTHS:
		if l[0] == n:
			return l[1]
	return ""

func _steps() -> Array:
	var style := ["style", "Choose a style", "A style changes how everything looks. The spaces and rules stay the same."]
	var story := ["story", "Choose a story", "A story changes the spaces, cards, careers, goals and landscape."]
	var length := ["length", "How long do you want to play?", "Longer games get a bigger board and more time in each chapter. You can leave and continue later."]
	if net:
		return [["mode", "Classic or Party?", "Online, Party is quickest: everybody plans and plays at the same time."], style, story, length]
	return [style, story, _players_step(), length]

func _fill_step(which: String, group: ButtonGroup) -> void:
	match which:
		"mode":
			for i in 2:
				var id: String = ["classic", "party"][i]
				_choice(group, Rect2(40 + i * 768.0, 94, 752, 192), id.capitalize(), ["Take turns to spin and drive. Everybody watches every turn.", "Everybody moves at once, with secret goals and mini-games."][i], ["mode", id], id == mode, func():
					mode = id
					_save_settings()
					_setup("mode"), Themes.cur)
		"story":
			for i in Stories.ORDER.size():
				var id: String = Stories.ORDER[i]
				var info: Dictionary = Stories.of(id)
				_choice(group, Rect2(40 + i * 512.0, 94, 496, 192), info.name, info.note + "\n" + ", ".join(info.chapters_short) + ".", ["story", id], id == story_id, func():
					story_id = id
					_save_settings()
					_setup("story"), Themes.cur)
		"length":
			for i in LENGTHS.size():
				var l: Array = LENGTHS[i]
				var inside := "%d turns each, %d forks in the road." % [[10, 20, 40, 80][i], l[0] * 4] if mode == "classic" else "%d rounds, %d chapters." % [l[0] * 12, 4 if l[0] == 1 else 6]
				_choice(group, Rect2(40 + i * 383.0, 94, 371, 192), l[1], "%s %s\nWith your %d players: %s." % [l[2], inside, _count(), _estimate(l[0])], ["length", l[0]], l[0] == lands, func():
					lands = l[0]
					_save_settings()
					_setup("length"), Themes.cur)

## How long this group needs. Turns are taken one after another, planning too, so more people take longer.
func _estimate(n: int) -> String:
	var people := setup_memory.filter(func(q): return q.kind == "human").size()
	var bots := _count() - people
	if net:
		bots = net.lobby.get("seats", []).filter(func(q): return q.owner == "").size()
		people = _count() - bots
	var secs := n * 10.0 * (people * 30 + bots * 15) if mode == "classic" else n * 12.0 * (30 + people * 22 if net == null else 75)
	var mins := maxi(5, roundi(secs / 300.0) * 5)
	if mins < 90:
		return "about %d minutes" % mins
	var half := roundi(mins / 30.0)
	return "about %d%s hours" % [half / 2, "½" if half % 2 else ""]

func _new_game():
	var c = Classic.new() if mode == "classic" else Game.new()
	c.story_id = story_id
	c.lands = lands
	return c

## The board behind the menus. Big boards are only built once the length is being chosen.
func _preview() -> void:
	var g0 = _new_game()
	if step != "length":
		g0.lands = 1
	g0.setup([], 7)
	board.setup(g0)

# --- saved game ------------------------------------------------------------------------------
## Each mode keeps a game of its own.
func _save_key() -> String:
	return mode

func _slot(which: String) -> String:
	return slot_of(_id(), "-party" if which == "party" else "")

func _peek(which: String) -> Dictionary:
	var path := _slot(which)
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = f.get_var() if f else null
	return d if d is Dictionary and d.has("story_id") and d.has("lands") and not d.players.is_empty() else {}

func _resume(which: String) -> void:
	var d := _peek(which)
	mode = which
	story_id = d.story_id
	lands = d.lands
	theme_id = d.theme
	g = Classic.new() if which == "classic" else Game.new()
	g.restore(d)
	_play()

func _help() -> void:
	if mode == "classic":
		_help_classic()
		return
	var o := _overlay(940, 800)
	var v: VBoxContainer = o[1]
	v.add_child(_label("How to play", 34, CREAM, true))
	for line in [
		["work", "Split your time", "You get 5 slices a round for work, people, health and fun. The first two slices in anything count most."],
		["fun", "Spin and choose", "You get two numbers. Pick either, or spend energy to nudge by 1 per bolt. The board shows where you'd land."],
		["partner", "Everyone goes at once", "Everybody moves together, then every player gets a card. Go for the same job or quest and you'll compete for it."],
		["health", "Later catches up", "Joy, bonds and health fade every round, and some choices return years on. Look after yourself early."],
		["grad", "Stop signs", "Between stretches of road you graduate, get promoted, marry, rest or move house. In an adventure you have a class and levels instead of a career, and change class twice."],
		["energy", "Mini-games", "One in every stretch, and whenever two people want the same thing. What to press is shown on your spot: a key, a controller button, or tap the spot itself."],
		["cross", "Controls", "Controller: D-pad or stick to move, A to choose, B to go back, Menu to pause, View to read the screen aloud. Keyboard: arrows, Enter and Esc. Mouse and touch: just press things. Larger text, high contrast and more are in Options."],
		["fame", "Score", "Every 2 in money (home included), joy, bond and health is worth 1 point. Fame is worth 2. Your lowest of the first four counts twice, and a finished secret goal adds 20, or more in longer games."]]:
		var row := _hbox(16)
		row.add_child(IconView.make(line[0], 38, GOLD))
		var c := _vbox(2)
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_child(_label(line[1], 21, CREAM, true))
		c.add_child(_label(line[2], 17, SOFT, false, true))
		row.add_child(c)
		v.add_child(row)
	v.add_child(_spacer())
	var b := _button("Got it", o[0].queue_free, true)
	v.add_child(b)
	b.grab_focus()

func _help_classic() -> void:
	var o := _overlay(980, 760)
	var v: VBoxContainer = o[1]
	v.add_child(_label("How to play Classic", 34, CREAM, true))
	for line in [
		["fun", "Spin and drive", "On your turn, spin the wheel and drive that many spaces. Wherever you stop, a card is revealed."],
		["payday", "Paydays", "Collect your pay every time you pass one. Your career or class and your home pay their perks then too."],
		["cross", "Forks", "The road splits at the start and after every stop sign. The long road has more surprises, the short one gets you there sooner. Click the road or its card."],
		["grad", "Stop signs", "Everybody stops at the big red spaces, where the large decisions are made."],
		["home", "A Normal Life", "From childhood to retirement: study or work, change jobs, buy homes, marry and have children."],
		["work", "Adventures", "In The Hero's Road and Star Voyage you pick a class instead of a job. Cards, paydays and fights raise your level, every fifth level makes you stronger, and you change class twice along the way. Each class has a skill of its own."],
		["energy", "Controls", "Controller: D-pad or stick to move, A to choose, B to go back, Menu to pause, View to read the screen aloud. Keyboard: arrows, Enter and Esc. Mouse and touch: just press things. Larger text, high contrast and more are in Options."],
		["fame", "Winning", "Arrive early for a bonus. When everybody is there, cash, home, family, joy, bonds, health and fame are added up. Biggest total wins."]]:
		var row := _hbox(16)
		row.add_child(IconView.make(line[0], 38, GOLD))
		var c := _vbox(2)
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_child(_label(line[1], 21, CREAM, true))
		c.add_child(_label(line[2], 17, SOFT, false, true))
		row.add_child(c)
		v.add_child(row)
	v.add_child(_spacer())
	var b := _button("Got it", o[0].queue_free, true)
	v.add_child(b)
	b.grab_focus()

# --- status bar ----------------------------------------------------------------
func _refresh_hud() -> void:
	_clear(hud)
	var big := U
	U = minf(U, [1.2, 1.2, 1.2, 1.2, 1.1][mini(g.players.size(), 4)])      # as large as fits side by side
	_fill_hud()
	U = big

func _fill_hud() -> void:
	if g.players.size() > 4:
		_small_hud()
		return
	var tight: bool = g.players.size() == 4
	for p in g.players:
		var pc := PanelContainer.new()
		var sb := _box(PANEL, 10, 7)
		sb.border_width_left = 7
		sb.border_color = p.color
		sb.content_margin_left = 14
		pc.add_theme_stylebox_override("panel", sb)
		pc.size_flags_horizontal = SIZE_EXPAND_FILL
		var v := _vbox(2)
		pc.add_child(v)
		var top := _hbox(6)
		top.add_child(Marks.make(p, 17 * U, Themes.legible(p.color)))
		top.add_child(_label(p.name, 18, p.color, true))
		var job := _label("" if p.career.is_empty() else "%s, %s" % [p.career.name, Stories.cur.level % g.level(p)] + ("" if p.home.is_empty() or tight else ", " + p.home.name), 15, SOFT)
		job.clip_text = true
		job.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(job)
		if not p.home.is_empty():
			top.add_child(IconView.make("home", 17))
		v.add_child(top)
		var row := _hbox(3 if tight else 6)
		_stats(p, row, 18, 17, (27 if tight else 46) if U == 1.0 else 20)
		v.add_child(row)
		hud.add_child(pc)

## Five to eight players: one line each, in two rows.
func _small_hud() -> void:
	var grid := GridContainer.new()
	grid.columns = ceili(g.players.size() / 2.0)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	hud.add_child(grid)
	for p in g.players:
		var pc := PanelContainer.new()
		var sb := _box(PANEL, 8, 4)
		sb.border_width_left = 6
		sb.border_color = p.color
		sb.content_margin_left = 11
		pc.add_theme_stylebox_override("panel", sb)
		pc.size_flags_horizontal = SIZE_EXPAND_FILL
		pc.custom_minimum_size.y = 33
		var row := _hbox(3)
		pc.add_child(row)
		row.add_child(Marks.make(p, 13, Themes.legible(p.color)))
		var nm := _label(p.name, 15, p.color, true)
		nm.clip_text = true
		nm.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(nm)
		_stats(p, row, 14, 14, 15)
		grid.add_child(pc)

## Every number a player has, flashing green or red when it changes.
func _stats(p: Dictionary, row: Control, icon: int, px: int, wide: int) -> void:
	var last: Dictionary = hud_last.get(p.id, {})
	for k in ["money", "joy", "bonds", "health", "fame"] + ([] if _is_classic() else ["energy"]):
		row.add_child(IconView.make(k, icon))
		var was: int = last.get(k, p[k])
		var l := _label(("-" if p[k] < 0 else "") + Stories.cash(absi(p[k])) if k == "money" else str(p[k]), px, CREAM, true)
		l.custom_minimum_size.x = wide
		row.add_child(l)
		if was != p[k]:
			var col := Themes.legible(Color("7dffb8") if p[k] > was else Color("ff7d6c"))
			l.add_theme_color_override("font_color", col)
			create_tween().bind_node(l).tween_property(l, "theme_override_colors/font_color", CREAM, 2.2).set_delay(0.8)
		last[k] = p[k]
	hud_last[p.id] = last

func _is_classic() -> bool:
	return g is Classic

func _corner() -> void:
	var plate := Panel.new()
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _box(PANEL, 10, 0))
	_place(plate, Rect2(1440, 8, 152, 72), self)
	var b := _button("Menu", _pause)
	b.focus_mode = FOCUS_NONE
	_place(b, Rect2(1446, 8, 142 if net == null else 70, 30), self)
	if net:
		var hi := _button("Say", talk.open)
		hi.focus_mode = FOCUS_NONE
		hi.set_meta("online", "say")
		_place(hi, Rect2(1520, 8, 68, 30), self)
	var l := _label("", int(15 / U), SOFT)
	l.name = "RoundLabel"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(l, Rect2(1446, 54 if U < 1.1 else 59, 142, 24), self)
	var trail := Trail.new()
	trail.name = "Trail"
	trail.g = g
	trail.font = bold
	trail.mouse_filter = MOUSE_FILTER_IGNORE
	_place(trail, Rect2(12, 82, 1580, 22), self)

func _play() -> void:
	Lang.keep(g.players.map(func(p): return p.name))
	_use_theme(theme_id)
	_clear(panel)
	_resized()
	shade.visible = true
	var l := _label("Setting up the board...", 30, CREAM, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(l, Rect2(0, 110, 1600, 60))
	await board.setup(g)
	_clear(panel)
	board.look = "board"
	hud_last = {}
	step = ""
	_corner()
	_refresh_hud()
	if _is_classic():
		_run_classic()
	else:
		_run()

func _run() -> void:
	if g.players[0].career.is_empty() and net:
		_keep()
		for p in g.players:
			if p.bot:
				Bot.start(g, p)
		await _together(func(p):
			await _curtain(p, "Pick how you start and a secret goal")
			return await _choose_start(p), func(p):
			return [g.rng.randi_range(0, 1), g.rng.randi_range(0, 1)], func(p, v):
			g.set_start(p, p.goal_options[_pick_of(v, 1, 2)], (p.job_options + [g.story.student])[_pick_of(v, 0, 3)]))
	elif g.players[0].career.is_empty():
		for p in g.players:
			if p.bot:
				Bot.start(g, p)
			else:
				await _curtain(p, "Pick how you start and a secret goal")
				await _choose_start(p)
	_refresh_hud()
	while not g.is_over():
		$RoundLabel.text = "Round %d of %d" % [g.round_no + 1, g.rounds()]
		var r: int = g.region_now()
		if g.opened != r:
			_keep()
			await _open_region(r)
			g.opened = r
		_keep()
		board.near = r if g.lands > 1 else -1
		await _round()
	_forget()
	_ending()

## A new stretch of road: where it is, then whatever the last stop sign asked of everybody.
func _open_region(r: int) -> void:
	board.near = -1
	var hood: Dictionary = g.hoods[r]
	if g.regions[r].first:
		await _banner(g.regions[r].chapter, hood.name)
	else:
		var gift := []
		for k in hood.fx:
			gift.append("%s %s" % [_amount(k, hood.fx[k]), {"xp": "experience", "money": ""}.get(k, k)])
		await _banner(hood.name, "%s spaces give %s here" % [Stories.spaces[hood.type].name.trim_suffix("!"), ", ".join(gift).strip_edges()], false)
	var stop: String = g.ceremony()
	if stop != "":
		await _stop_sign(stop)
	if g.moving_day():
		await _moving_day()

func _choices(p: Dictionary, card: Dictionary) -> Array:
	return card.choices.map(func(c): return {"label": c.label, "fx": c.get("prize", c.fx), "odds": g.odds(p, c) if c.has("odds") else -1.0, "fail": c.get("fail", {}), "later": c.has("later"), "hint": c.get("hint", "")})

## Level ups and other news about one player since the last time anybody asked.
func _news(p: Dictionary) -> Array:
	var mine: Array = g.news.filter(func(n): return n.id == p.id).map(func(n): return n.text)
	g.news = g.news.filter(func(n): return n.id != p.id)
	return mine

func _names(who: Array) -> String:
	var all := who.map(func(p): return p.name)
	return "%s and %s both" % all if all.size() == 2 else ", ".join(all.slice(0, -1)) + " and " + all[-1] + " all"

func _round() -> void:
	if net:          # everybody plans at the same time, each on their own screen
		for p in g.players:
			g.spin(p)
			if p.bot:
				Bot.plan(g, p)
				Bot.pick(g, p)
		await _together(func(p):
			await _curtain(p, "%s, round %d" % [g.regions[g.region_now()].chapter, g.round_no + 1])
			await _plan(p)
			return [p.split.duplicate(), p.pick], func(p):
			var kept_split: Array = p.split.duplicate()
			var kept_pick: int = p.pick
			Bot.plan(g, p)
			Bot.pick(g, p)
			var out := [p.split.duplicate(), p.pick]
			p.split = kept_split
			p.pick = kept_pick
			return out, func(p, v):
			var fine: bool = v is Array and v.size() == 2 and v[0] is Array and v[0].size() == 4 and v[0].all(func(x): return x is int and x >= 0) and v[0].reduce(func(x, y): return x + y, 0) == 5 and v[1] is int and g.can_pick(p, v[1])
			p.split = v[0] if fine else [2, 1, 1, 1]
			p.pick = v[1] if fine else p.spin[0])
	for p in g.players if net == null else []:
		g.spin(p)
		if p.bot:
			Bot.plan(g, p)
			Bot.pick(g, p)
		else:
			await _curtain(p, "%s, round %d" % [g.regions[g.region_now()].chapter, g.round_no + 1])
			await _plan(p)
	# Everyone at once
	_clear(panel)
	_header("Everybody drives", null)
	g.resolve_plans()
	_show_splits()
	_refresh_hud()
	sfx.play("move")
	await board.move_all(_pace())
	await _wait(0.7)
	# Personal cards, side by side
	var cards: Array = g.draw_cards()
	var asks := []
	var applicants := []
	for i in g.players.size():
		var p: Dictionary = g.players[i]
		if cards[i].is_empty():
			var t: String = g.board[p.pos]
			var early := t == "gate"
			asks.append({"p": p, "kicker": "" if early else Stories.spaces[t].name, "title": "Early arrival" if early else Stories.spaces[t].name, "text": Stories.word("gate" if early else "deal"), "options": [], "art": t, "fx": {"joy": 4, "energy": 1} if early else {}})
		else:
			var card: Dictionary = cards[i]
			asks.append({"p": p, "kicker": Stories.spaces[card.type].name, "title": card.title, "text": card.text, "options": _choices(p, card), "art": card.type, "foe": card.get("foe", ""),
				"bot": Bot.choice.bind(g, p, card),
				"on_pick": func(idx):
					var r: Dictionary = g.decide(p, card, idx)
					if r.has("applied"):
						applicants.append(p)
					sfx.play("good" if r.ok else "bad")
					_refresh_hud()
					board.refresh_riders()
					return r.merged({"news": _news(p)})})
	await _ask("What happened next", asks)
	# Shared moments
	var contest := []
	applicants.sort_custom(func(x, y): return x.id < y.id)      # seat order, so keys run left to right
	if applicants.size() > 1 and minigames:
		await _notice(Stories.word("want").format({"w": _names(applicants), "j": g.listing.name}), "Settle it. Your %s and fame give you a head start." % ("rank" if not g.is_quest() else "experience"))
		contest = await _play_minigame(applicants)
	var job: Dictionary = g.resolve_job(applicants, contest)
	if not job.is_empty():
		var res := []
		var prize: Dictionary = job.job.get("prize", {})
		for l in job.lines:
			var win: bool = l.p == job.winner
			var txt: String = Stories.word("hired") if win else Stories.word("missed")
			if "%s" in txt:
				txt = Stories.an(txt % job.job.name)
			if job.lines.size() > 1:
				txt += "\n%s %d, total %d with %s and fame." % ["Mini-game" if not contest.is_empty() else "Rolled", l.die, l.total, "rank" if not g.is_quest() else "experience"]
			res.append({"p": l.p, "kicker": Stories.spaces.job.name, "title": Stories.word("hired_head") if win else "Not this time", "text": txt, "options": [], "art": "job", "mood": "happy" if win else "sad", "fx": prize if win else {"xp": 1, "joy": 1}, "news": _news(l.p)})
		_refresh_hud()
		sfx.play("good")
		await _ask(Stories.word("goes").format({"w": job.winner.name, "j": job.job.name}), res)
	for v in g.draw_ventures():
		await _venture(v)
	if g.round_no % g.ROUNDS_PER_STAGE == 1 and minigames:
		await _party()
	if g.voting_day():
		await _vote(g.draw_vote())
	g.end_round()
	if not g.is_over() and g.round_no % g.ROUNDS_PER_STAGE == 0:
		await board.move_all(_pace() * 0.7)

func _notice(a: String, b: String) -> void:
	_clear(panel)
	var v := _vbox(4)
	for row in [[a, 38, CREAM, true], [b, 20, SOFT, false]]:
		var l := _label(row[0], row[1], row[2], row[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	shade.visible = true
	_place(v, Rect2(0, 100, 1600, 100))
	sfx.play("stage")
	await _wait(1.8)

## Returns one score per player given; higher is better.
func _play_minigame(who: Array) -> Array:
	_clear(panel)
	_size(1.0)
	var mg := MiniGame.new()
	mg.paused = func(): return pad.modal() != null
	mg.add_to_group("raw")
	mg.cue.connect(func(id): sfx.play(id))
	panel.add_child(mg)
	_stretch(mg, 82)      # the whole screen below the scores
	$Trail.visible = false
	var scores: Array
	if net == null:
		scores = await mg.play(who, bold, _pace())
	else:
		scores = await _play_apart(mg, who)
	$Trail.visible = true
	return scores

## Online, everybody plays on their own screen against their own clock, so distance doesn't matter.
## First all press ready, then the results travel, then the scores are shown everywhere.
func _play_apart(mg, who: Array) -> Array:
	var ready_at: String = net.next()
	var done_at: String = net.next()
	net.step -= 1
	mg.paused = func(): return false
	mg.mine = func(p): return _mine(p) or p.bot and net.host
	mg.luck.seed = hash("%s %d" % [done_at, g.rng.seed])
	var result := []
	result.resize(who.size())
	var skip: bool = _behind()
	if not skip:
		mg.ready_to_go.connect(func(i):
			if not who[i].bot:
				net.pick(ready_at, who[i].id, 1))
		mg.scored.connect(func(i, v):
			net.pick(done_at, who[i].id, v))
		mg.play(who, bold, _pace())
	else:
		mg.visible = false
	await _answers(ready_at, who.filter(func(p): return not p.bot), func(_p): return 1, func(p, _v):
		if not skip:
			mg.all_ready(who.find(p)))
	net.step += 1
	await _answers(done_at, who, func(_p): return [0.0, 0, 0.0], func(p, v):
		var ok: bool = v is Array and v.size() == 3 and v.all(func(x): return x is int or x is float)
		var i := who.find(p)
		result[i] = float(v[0]) if ok else 0.0
		if not skip:
			mg.result(i, v if ok else [0.0, 0, 0.0]), false)
	if not skip and is_instance_valid(mg):
		await mg.finished
	return result

func _party() -> void:
	await _notice(Stories.word("party") + "!", "Everybody plays. The winner gets joy and energy.")
	var scores: Array = await _play_minigame(g.players)
	var prizes: Array = g.party_prizes(scores)
	_refresh_hud()
	var res := []
	for i in g.players.size():
		var won: bool = scores[i] > 0 and scores[i] >= scores.max()
		res.append({"p": g.players[i], "kicker": Stories.word("party"), "title": "You won!" if won else "Good company anyway",
			"text": Stories.word("won") if won else Stories.word("lost"), "options": [], "art": "party", "mood": "happy" if won else "calm", "fx": prizes[i]})
	await _ask("After the party", res)

## Everybody is at the same stop sign: a new career or class, an oath or a rest.
func _stop_sign(stop: String) -> void:
	var asks := []
	for p in g.players:
		var card: Dictionary = g.stop_card(p, stop)
		if card.is_empty():
			continue
		asks.append({"p": p, "kicker": Stories.spaces[card.type].name, "title": card.title, "text": card.text, "options": _choices(p, card), "art": card.type,
			"bot": Bot.stop.bind(g, p, card),
			"on_pick": func(idx):
				var r: Dictionary = g.decide(p, card, idx)
				sfx.play("good" if r.ok else "bad")
				_refresh_hud()
				board.refresh_riders()
				return r.merged({"news": _news(p)})})
	if not asks.is_empty():
		await _ask(Stories.spaces[stop].name.trim_suffix("!") + ": perks apply every round" if stop in ["grad", "promote"] else Stories.spaces[stop].name, asks)

func _perk(h: Dictionary) -> String:
	var bits := []
	for k in h.fx:
		bits.append("%s %s a round" % [_amount(k, h.fx[k]), k])
	bits.append(h.trend)
	return ", ".join(bits)

func _moving_day() -> void:
	var offers: Array = g.home_offers()
	var asks := []
	for i in g.players.size():
		var p: Dictionary = g.players[i]
		var h: Dictionary = offers[i]
		var cost: int = g.move_cost(p, h)
		var renting: bool = p.home.is_empty()
		var now: int = g.home_value(p.home)
		var opts := [{"label": ("Buy it" if renting else "Swap homes") if g.can_move(p, h) else "Can't afford it", "fx": {"money": -cost}, "off": not g.can_move(p, h)},
			{"label": Stories.word("rent") if renting else "Stay put", "fx": {}}]
		if not renting:
			opts.append({"label": Stories.word("sell"), "fx": {"money": now}})
		var text: String = "%s %s: %s." % [h.note, Stories.cash(g.home_value(h)), _perk(h)]
		asks.append({"p": p, "kicker": Stories.word("renting") if renting else ("%s, worth %s (paid %s)" % [p.home.name, Stories.cash(now), Stories.cash(p.home_cost)] if g.players.size() < 4 else "worth %s, paid %s" % [Stories.cash(now), Stories.cash(p.home_cost)]), "title": h.name, "text": text,
			"options": opts, "art": "home", "bot": Bot.home.bind(g, p, h),
			"on_pick": func(idx):
				if idx != 1:
					g.move_home(p, h if idx == 0 else {})
				sfx.play("good" if idx == 0 else "click")
				_refresh_hud()
				return {"out": Stories.word(["buy", "stay", "sold"][idx]), "fx": {"money": -cost} if idx == 0 else ({"money": now} if idx == 2 else {})}})
	await _ask(Stories.word("moving") % Stories.cash(1), asks)

func _banner(a: String, b: String, place := true) -> void:
	_clear(panel)
	sfx.play("stage")
	var v := _vbox(0)
	var l := _label(a, 72, CREAM, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var m := _label(("This stretch of road: " if place else "") + b, 24, SOFT)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(m)
	shade.visible = true
	_place(v, Rect2(0, 80, 1600, 140))
	v.modulate.a = 0
	var t := create_tween()
	t.tween_property(v, "modulate:a", 1.0, 0.3 * _pace())
	t.tween_interval(1.2 * _pace())
	await t.finished

func _header(text: String, btn: Button) -> void:
	shade.visible = true
	_place(_label(text, 24, CREAM, true), Rect2(24, 9, 1200, 36))
	if btn:
		_place(btn, Rect2(1390, 6, 190, 40))

func _area(a: int) -> String:
	return Stories.word("work") if a == 0 else AREA_INFO[a][1]

func _show_splits() -> void:
	var n: int = g.players.size()
	var small := n > 4
	var gap := 14 if not small else 8
	var w := (1560.0 - (n - 1) * gap) / n
	for i in n:
		var p: Dictionary = g.players[i]
		var v := _card(Rect2(20 + i * (w + gap), 54, w, 236), PANEL, p.color)
		var head := _label(Stories.word("week") % p.name if not small else p.name, 22 if not small else 18, CREAM, true)
		head.clip_text = true
		v.add_child(head)
		for a in 4:
			var row := _hbox(8 if not small else 5)
			row.add_child(IconView.make(AREA_INFO[a][0], 22 if not small else 18, AREA_INFO[a][2]))
			if not small:
				var l := _label(_area(a), 17, SOFT)
				l.custom_minimum_size.x = 74
				row.add_child(l)
			row.add_child(_pips(p.split[a], AREA_INFO[a][2], 26 if not small else 18))
			v.add_child(row)
		for line in _news(p):
			v.add_child(_label(line.split("  ")[0] if small else line, 17, GOLD, true))

func _pips(n: int, col: Color, wide := 26) -> HBoxContainer:
	var h := _hbox(5 if wide > 20 else 3)
	for i in 5:
		var r := Panel.new()
		r.custom_minimum_size = Vector2(wide, 18)
		r.size_flags_vertical = SIZE_SHRINK_CENTER
		r.mouse_filter = MOUSE_FILTER_IGNORE
		r.add_theme_stylebox_override("panel", _box(col if i < n else DEEP, 5, 0))
		h.add_child(r)
	return h

func _choose_start(p: Dictionary) -> Array:
	_clear(panel)
	var picks := [0, 0]
	var go := _button(Stories.word("begin"), func(): pass, true)
	go.set_meta("begin", true)
	_header("%s, where do you begin?" % p.name, go)
	var starts: Array = p.job_options + [g.story.student]
	for col in 2:
		var x: float = [20.0, 938.0][col]
		var w: float = [294.0, 314.0][col]
		_place(_label(["How you start out", "Secret goal (worth %d points)" % g.goal_points()][col], 18, SOFT), Rect2(x + 4, 50, 700, 26))
		var group := ButtonGroup.new()
		for i in (3 if col == 0 else 2):
			var b := Button.new()
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = i == 0
			b.add_theme_stylebox_override("pressed", _box(RAISED, 10, 9, 4, p.color))
			var v := _vbox(6)
			b.add_child(v)
			v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
			if col == 0:
				var c: Dictionary = starts[i]
				v.add_child(_label(Stories.word("study") if i == 2 else c.name, 22, CREAM, true))
				v.add_child(_label(c.note, 16, SOFT, false, true))
				v.add_child(_spacer())
				if c.get("skill", "") != "":
					v.add_child(_label(g.SKILLS[c.skill], 15, GOLD, false, true))
				var row := _hbox(8)
				row.add_child(_label("Pay %d" % c.pay, 17, CREAM, true))
				if not c.fx.is_empty():
					row.add_child(_chips(c.fx))
					row.add_child(_label("a round", 15, SOFT))
				v.add_child(row)
			else:
				v.add_child(_label(p.goal_options[i].name, 23, CREAM, true))
				v.add_child(_label(g.goal_text(p.goal_options[i]), 18, SOFT, false, true))
			b.pressed.connect(func():
				picks[col] = i
				sfx.play("click"))
			_place(b, Rect2(x + i * (w + 12), 80, w, 208))
	go.grab_focus()
	tips.show_once("start", "Two things to pick", "How you start out, and a secret goal that is worth extra points at the end. Don't show the others yours.")
	await _press(go)
	tips.done()
	if net == null:
		g.set_start(p, p.goal_options[picks[1]], starts[picks[0]])
	return picks

# --- planning -----------------------------------------------------------------------
func _plan(p: Dictionary) -> void:
	_clear(panel)
	board.focus_player = p.id
	var left := _card(Rect2(20, 12, 330, 284), PANEL, p.color)
	if U > 1.0:
		left.add_theme_constant_override("separation", 1)
	elif g.goal_text(p.goal).length() >= 55:
		left.add_theme_constant_override("separation", 1 if g.goal_text(p.goal).length() >= 75 else 3)
	left.add_child(_label("Secret goal: " + p.goal.name, 20 if U == 1.0 else 17, CREAM, true, true))
	left.add_child(_label(g.goal_text(p.goal), 16 if g.goal_text(p.goal).length() < 80 else 13, SOFT, false, true))
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.01
	bar.value = g.goal_progress(p)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	bar.add_theme_stylebox_override("background", _box(DEEP, 7, 0))
	bar.add_theme_stylebox_override("fill", _box(p.color, 7, 0))
	left.add_child(bar)
	left.add_child(_spacer())
	left.add_child(_label("%s, %s" % [p.career.name, Stories.cur.level % g.level(p)], 16, CREAM, true, true))
	if g.skill(p) != "":
		left.add_child(_label(g.SKILLS[g.skill(p)], 14 if U == 1.0 else 12, GOLD, false, true))
	left.add_child(_label(("%s %s a round. Health fades by %d, joy and bonds by %d." if U == 1.0 else "%s %s a round. Health -%d, joy and bonds -%d.") % [Stories.word("living"), Stories.cash(g.living(p)), g.WEAR[g.stage()], g.DRIFT], 14 if U == 1.0 else 12, SOFT, false, true))

	var mid := _card(Rect2(364, 12, 560, 284))
	var head := _hbox()
	head.add_child(_label("Split your time", 20, CREAM, true))
	head.add_child(_spacer())
	var free := _label("", 18, GOLD, true)
	head.add_child(free)
	mid.add_child(head)
	var rows := _vbox(8)
	mid.add_child(rows)

	var right := _card(Rect2(938, 12, 642, 284))
	var rh := _hbox(18)
	right.add_child(rh)
	var dial := Dial.new()
	dial.custom_minimum_size = Vector2(250, 246) * (1.0 - (U - 1.0) * 0.5)
	dial.ticked.connect(func(): sfx.play("tick"))
	rh.add_child(dial)
	var side := _vbox(8)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	rh.add_child(side)
	var spin_btn := _button("Spin", func(): pass, true)

	var split: Array = p.split.duplicate()
	var locked := [false]
	var draw_rows := [Callable()]
	draw_rows[0] = func():
		_clear(rows)
		var used: int = split[0] + split[1] + split[2] + split[3]
		free.text = "All 5 slices used" if used == 5 else "%d to place" % (5 - used)
		spin_btn.disabled = used != 5
		for a in 4:
			var row := _hbox(8)
			row.add_child(IconView.make(AREA_INFO[a][0], 26, AREA_INFO[a][2]))
			var nm := _label(_area(a), 18, CREAM, true)
			nm.custom_minimum_size.x = 72
			row.add_child(nm)
			for d in [-1, 1]:
				if d == 1:
					row.add_child(_pips(split[a], AREA_INFO[a][2]))
				var b := _button("-" if d < 0 else "+", func():
					split[a] += d
					draw_rows[0].call())
				b.custom_minimum_size = Vector2(42 * minf(U, 1.2), 40 * U)
				b.disabled = locked[0] or (split[a] == 0 if d < 0 else used >= 5)
				b.set_meta("area", [a, d])
				row.add_child(b)
			var key: String = ["money", "bonds", "health", "joy"][a]
			var amt: int = g.wage(p, split[a]) if a == 0 else g.CURVE[split[a]]
			row.add_child(_chips({key: amt}, 18))
			rows.add_child(row)
		var box: PanelContainer = mid.get_parent()
		_snug.call_deferred(box, Vector2(560, box.size.y))
	draw_rows[0].call()

	side.add_child(_label("Then see where life goes", 20, CREAM, true))
	side.add_child(_label("The compass gives you two numbers. Your time split locks when you spin.", 17, SOFT, false, true))
	side.add_child(_spacer())
	spin_btn.custom_minimum_size.y = 56
	side.add_child(spin_btn)
	spin_btn.grab_focus()
	tips.show_once("plan", "Spend your time", "Move the 5 slices with - and +. Work earns money, the rest keeps you well. Then press Spin.")
	await _press(spin_btn)
	tips.done()
	locked[0] = true
	p.split = split
	draw_rows[0].call()
	spin_btn.disabled = true
	await dial.spin_to(p.spin[0], p.spin[1], _pace())

	_clear(side)
	var pick := [p.spin[0]]
	var th := _hbox(5)
	th.add_child(_label("Drive how far?", 20, CREAM, true))
	th.add_child(_spacer())
	th.add_child(IconView.make("energy", 20))
	th.add_child(_label("%d energy" % p.energy if U < 1.3 else str(p.energy), 17, CREAM, true))
	side.add_child(th)
	var nums := _hbox(5)
	side.add_child(nums)
	var info := _label("", 21, CREAM, true, U > 1.0)
	var hint := _label("", 16, SOFT, false, true)
	side.add_child(info)
	side.add_child(hint)
	side.add_child(_spacer())
	var go := _button("Lock it in", func(): pass, true)
	go.custom_minimum_size.y = 50
	side.add_child(go)
	var group := ButtonGroup.new()
	var show := func():
		var idx: int = g.target(p, pick[0])
		var t: String = g.board[idx]
		board.selected = idx
		var cost: int = g.pick_cost(p, pick[0])
		info.text = Stories.spaces[t].name + ("" if cost == 0 else "  (costs %d energy)" % cost)
		hint.text = Stories.spaces[t].hint
		if t == "job":
			hint.text = Stories.word("listing") % ([g.listing.name, g.listing.pay] if not g.is_quest() else [g.listing.name])
	var wide: PanelContainer = right.get_parent()
	_snug.call_deferred(wide, Vector2(642, wide.size.y))
	board.reach = {}
	for n in range(1, 8):
		var ok: bool = g.can_pick(p, n)
		var b := Button.new()
		b.text = str(n)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(43, 46)
		b.add_theme_font_size_override("font_size", roundi(21 * minf(U, 1.15)))
		b.disabled = not ok
		b.button_pressed = n == pick[0]
		b.set_meta("pick", n)
		if p.spin.has(n):
			b.add_theme_stylebox_override("normal", _box(RAISED, 9, 6, 3, CREAM))
		b.add_theme_stylebox_override("pressed", _box(p.color, 9, 6))
		b.add_theme_color_override("font_pressed_color", INK)
		b.pressed.connect(func():
			pick[0] = n
			sfx.play("click")
			show.call())
		nums.add_child(b)
		if ok:
			board.reach[g.target(p, n)] = n
	show.call()
	var open := nums.get_children().filter(func(b): return not b.disabled)
	for i in range(1, open.size()):      # left and right skip the numbers that are out of reach
		open[i].focus_neighbor_left = open[i].get_path_to(open[i - 1])
		open[i - 1].focus_neighbor_right = open[i - 1].get_path_to(open[i])
	go.grab_focus()
	tips.show_once("drive", "Pick one of the two numbers", "The board shows where each would take you. The numbers beside them cost energy.")
	await _press(go)
	tips.done()
	p.pick = pick[0]
	board.reach = {}
	board.selected = -1
	board.focus_player = -1

# --- cards ---------------------------------------------------------------------------
## Shows one card per entry, all live at the same time. on_pick may return
## {out, fx} to reveal immediately. Resolves to the list of chosen indexes.
func _ask(header: String, asks: Array, reveal_later := Callable()) -> Array:
	_clear(panel)
	if asks.size() > 4:          # two rows already fill the screen
		_size(1.0)
	var go := _button("Continue", func(): pass, true)
	for st in ["normal", "hover", "pressed", "disabled"]:       # slim, to sit inside the title bar
		var slim: StyleBoxFlat = (go.get_theme_stylebox(st) if go.has_theme_stylebox_override(st) else theme.get_stylebox(st, "Button")).duplicate()
		slim.content_margin_top = 3
		slim.content_margin_bottom = 3
		go.add_theme_stylebox_override(st, slim)
	go.disabled = true
	var n := asks.size()
	var beside := n <= 2         # wide cards have the picture on the left, narrow ones on top
	var crowd := n > 4           # two rows of small cards
	var tall: bool = asks.any(func(a): return a.options.size() > 2 and a.options.any(func(o): return o.get("hint", "") != ""))
	var high := (440.0 if tall else 400.0) if beside else (462.0 if not crowd else 360.0)
	var head_y := 238 - high if not crowd else -482.0
	if Duo.on():
		_size(U, 310 - head_y)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.1, 0.0)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(dim)
	_stretch(dim, 84)
	create_tween().tween_property(dim, "color:a", 0.5, 0.3 * _pace())
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _box(PANEL, 12, 0))
	_place(plate, Rect2(20, head_y, 1560, 48))
	_place(_label(header, 24, CREAM, true), Rect2(38, head_y + 6, 1300, 36))
	_place(go, Rect2(1380, head_y + 4, 190, 40))
	var per := n if not crowd else ceili(n / 2.0)
	var w := minf((1560.0 - (per - 1) * 14) / per, 773)
	var result := []
	result.resize(n)
	var bodies := []
	var arts := []
	var react := func(i: int, r: Dictionary):
		var sum := 0
		for k in r.fx:
			sum += r.fx[k]
		arts[i].set_mood("happy" if r.get("ok", true) and sum >= -4 else "sad")
	var state := {"left": 0}
	var acts := {}            # player id -> what choosing does
	var at: String = net.next() if net else ""
	var finish := func():
		if reveal_later.is_valid():
			var texts: Array = reveal_later.call(result)
			for i in n:
				_clear(bodies[i])
				_outcome(bodies[i], texts[i])
				react.call(i, texts[i])
		go.disabled = false
		go.focus_mode = FOCUS_ALL
		go.grab_focus()
	for i in n:
		var a: Dictionary = asks[i]
		var line := i / per
		var here := mini(n - line * per, per)
		var x0 := 800 - (here * w + (here - 1) * 14) / 2
		var v := _card(Rect2(x0 + i % per * (w + 14), 296 - high if not crowd else -428 + line * 366.0, w, high), PANEL, a.p.color)
		v.get_parent().modulate.a = 0.0
		create_tween().tween_property(v.get_parent(), "modulate:a", 1.0, 0.25 * _pace()).set_delay(i * 0.1 * _pace())
		var art := SceneArt.new()
		art.type = a.get("art", "people")
		art.player = a.p
		art.foe = a.get("foe", "")
		art.mood = a.get("mood", "happy" if a.options.is_empty() else "wow")
		arts.append(art)
		if beside:
			var row := _hbox(16)
			row.size_flags_vertical = SIZE_EXPAND_FILL
			v.add_child(row)
			art.custom_minimum_size = Vector2(330 - 370 * (U - 1.0), 0)
			row.add_child(art)
			v = _vbox()
			v.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(v)
		elif not crowd:
			art.custom_minimum_size = Vector2(0, 208 if n < 4 else 160)
			v.add_child(art)
		v.add_theme_constant_override("separation", 4)
		var words := v
		if crowd:
			var row := _hbox(10)
			v.add_child(row)
			art.custom_minimum_size = Vector2(132, 104)
			row.add_child(art)
			words = _vbox(2)
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(words)
		var top := _hbox(8)
		top.add_child(_label(a.p.name, 16, a.p.color, true))
		var kick := _label(a.kicker, 15, SOFT)
		kick.clip_text = true
		kick.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(kick)
		words.add_child(top)
		words.add_child(_label(a.title, 22 if n < 4 else (20 if not crowd else 19), CREAM, true, not beside or U > 1.0))
		v.add_child(_label(a.text, 17 if not crowd else 16, SOFT, false, true))
		v.add_child(_spacer())
		var body := _vbox(6)
		v.add_child(body)
		bodies.append(body)
		if a.options.is_empty():
			result[i] = -1
			body.add_child(_chips(a.get("fx", {}), 19))
			for line_text in a.get("news", []):
				body.add_child(_label(line_text, 17, GOLD, true))
			continue
		state.left += 1
		var act := func(idx):
			if result[i] != null:
				return
			result[i] = idx
			_clear(body)
			if a.has("on_pick"):
				var r: Dictionary = a.on_pick.call(idx)
				_outcome(body, r)
				react.call(i, r)
			else:
				body.add_child(_label("Locked in.", 19, a.p.color, true))
			state.left -= 1
			if state.left == 0 and result.find(null) < 0 and bodies.size() == n:
				finish.call()
		acts[a.p.id] = act
		if a.p.bot and net:          # online, computers answer first, so chance falls the same everywhere
			act.call(_valid(a, a.bot.call()))
			continue
		if a.p.bot or not _mine(a.p):
			body.add_child(_label("Thinking it over...", 17, SOFT))
		if a.p.bot:
			var t := create_tween()
			t.tween_interval((0.9 + i * 0.35) * _pace())
			t.tween_callback(act.bind(a.bot.call()))
			continue
		if not _mine(a.p):
			continue
		var choose := act if net == null else func(k):
			for b in body.find_children("*", "Button", true, false):
				b.disabled = true
			net.pick(at, a.p.id, k)
		var holder: BoxContainer = _vbox(6)
		body.add_child(holder)
		var pair := holder
		for k in a.options.size():
			# In narrow columns a third choice shares a row with the second
			if k == 1 and not beside and a.options.size() == 3:
				pair = _hbox(5)
				holder.add_child(pair)
			var o: Dictionary = a.options[k]
			if not beside and o.get("hint", "") != "":       # only room for the skill's name
				o = o.merged({"hint": "", "skill": o.hint.get_slice(":", 0)}, true)
			if k > 0 and a.options.size() == 3 and o.fx.size() > 1:      # no room beside two perks
				o.erase("skill")
			if not beside and ", pay " in o.label:
				o = o.merged({"label": o.label.get_slice(", pay ", 0), "pay": o.label.get_slice(", pay ", 1)}, true)
			pair.add_child(_option(o, choose.bind(k), false))
	if state.left == 0 and go.disabled:
		finish.call()
	if net:
		_note_right = 1368.0
		_note_up = H - panel.position.y - (head_y + 2) * V
		var open := asks.filter(func(a): return not a.options.is_empty() and not a.p.bot)
		await _answers(at, open.map(func(a): return a.p), func(p): return open.filter(func(a): return a.p == p)[0].bot.call(), func(p, v):
			acts[p.id].call(_valid(open.filter(func(a): return a.p == p)[0], v)))
		_note_right = 0.0
		_note_up = 74.0
	await _press(go)
	return result

## A choice somebody sent, or the last one that can be chosen if it makes no sense.
func _valid(a: Dictionary, v) -> int:
	if v is int and v >= 0 and v < a.options.size() and not a.options[v].get("off", false):
		return v
	for k in range(a.options.size() - 1, -1, -1):
		if not a.options[k].get("off", false):
			return k
	return 0

func _option(o: Dictionary, cb: Callable, tall: bool) -> Button:
	var big := U
	U = minf(U, 1.2)         # these lines can't wrap
	var b := _option_at(o, cb, tall)
	U = big
	return b

func _option_at(o: Dictionary, cb: Callable, tall: bool) -> Button:
	var b := _button("", cb)
	_snug.call_deferred(b)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = (84 if tall else 50) * U
	b.set_meta("option", true)
	b.disabled = o.get("off", false)
	var v := _vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	v.offset_left = 12
	var px := 18 if tall else 16
	v.add_child(_label(o.label, px, CREAM, true))
	var row := _hbox(4)
	if o.get("odds", -1.0) >= 0:
		row.add_child(_label("%d%%" % roundi(o.odds * 100), px - 2, GOLD, true))
	if o.has("pay"):
		row.add_child(_label("Pay " + o.pay, px - 3, SOFT, true))
	row.add_child(_chips(o.fx, px - 2))
	if o.has("skill"):
		row.add_child(_label(o.skill, px - 3, GOLD))
	if o.get("odds", -1.0) >= 0:
		row.add_child(_label("or", px - 3, SOFT))
		row.add_child(_chips(o.fail, px - 2))
	if o.get("later", false):
		row.add_child(_label("may come back", px - 3, GOLD))
	if row.get_child_count() > 0:
		v.add_child(row)
	if o.get("hint", "") != "":
		b.custom_minimum_size.y = 76 * U
		v.add_child(_label(o.hint, 15, GOLD))
	return b

func _outcome(body: Control, r: Dictionary) -> void:
	body.add_child(_label(r.out, 19, CREAM, true, true))
	body.add_child(_chips(r.fx, 19))
	for line in r.get("news", []):
		body.add_child(_label(line, 17, GOLD, true))

func _venture(v: Dictionary) -> void:
	var asks := []
	for side in [[v.a, v.b], [v.b, v.a]]:
		asks.append({"p": side[0], "kicker": "with " + side[1].name, "art": "partner", "title": v.card.title, "text": v.card.text,
			"bot": func(): return 0 if Bot.venture(g, side[0], v) else 1,
			"options": [{"label": "I'm in (if you both are)", "fx": v.card.both}, {"label": "Count me out", "fx": v.card.out}]})
	var both_note: String = Stories.spaces.partner.name + ": go in alone and you get "
	var bits := []
	for k in v.card.alone:
		bits.append(_amount(k, v.card.alone[k]) + ("" if k == "money" else " " + k))
	await _ask(both_note + ", ".join(bits), asks, func(res):
		var fx: Array = g.resolve_venture(v, res[0] == 0, res[1] == 0)
		_refresh_hud()
		var both: bool = res[0] == 0 and res[1] == 0
		sfx.play("good" if both else "bad")
		var out := []
		for i in 2:
			var txt := "You both went for it." if both else ("You went in alone." if res[i] == 0 else ("You left them to it." if res[1 - i] == 0 else "You both walked away."))
			out.append({"out": txt, "fx": fx[i]})
		return out)

func _vote(v: Dictionary) -> void:
	var asks := []
	for p in g.players:
		asks.append({"p": p, "kicker": Stories.word("vote"), "art": "vote", "title": v.card.title, "text": "It's about you. You get a vote too." if p == v.subject else "You decide what happens to %s." % v.subject.name,
			"bot": Bot.vote.bind(g, p, v),
			"options": [{"label": v.card.a[0], "fx": v.card.a[1]}, {"label": v.card.b[0], "fx": v.card.b[1]}]})
	await _ask(v.card.text.format({"n": v.subject.name}), asks, func(res):
		var r: Dictionary = g.resolve_vote(v, res)
		_refresh_hud()
		sfx.play("good")
		return g.players.map(func(p): return {
			"out": ("A tie, so a coin decides: " if r.tie else Stories.word("spoken")) + r.label + ".",
			"fx": r.fx if p == v.subject else {}}))

# --- classic mode -------------------------------------------------------------------------
func _run_classic() -> void:
	while not g.is_over():
		$RoundLabel.text = "Round %d" % (g.round_no + 1)
		while g.turn < g.players.size():
			var p: Dictionary = g.players[g.turn]
			if not p.retired:
				_keep()
				await _classic_turn(p)
			g.turn += 1
		g.turn = 0
		g.round_no += 1
	_forget()
	board.follow = -1
	board.zoom = 1.0
	await _banner(Stories.word("over"), "Time to add it all up", false)
	_ending()

## Shows level ups and other news from the rules on the board.
func _tell(p: Dictionary) -> void:
	for n in g.news.size():
		board.popup(p.pos, g.news[n].text, Color("ffe27a"))
		sfx.play("good")
	g.news.clear()

## Stopped where the road splits: pick a road on the map or from the two cards.
func _fork(p: Dictionary) -> void:
	var r: int = g.ahead(p.pos)
	# The first to reach a new chapter opens it for everybody
	if g.regions[r].first and not g.players.any(func(q): return q.pos >= 0 and g.region(q.pos) >= r) and (r > 0 or p.id == 0):
		board.follow = p.id if p.pos >= 0 else -1
		await _banner(g.regions[r].chapter, g.hoods[r].name)
	_clear(panel)
	board.focus_player = p.id
	board.follow = -1
	board.zoom = 1.0
	board.fork = r
	board.hot = 0
	board.fork_names = [g.roads[r][0].name, g.roads[r][1].name]
	g.cur = p
	_header("%s, which way?" % p.name, null)
	if _mine(p) and not p.bot:
		tips.show_once("fork", "The road splits here", "Pick a card below, or the road itself. The long road has more spaces to win from. The short one gets you there sooner.")
	var picked := [-1]
	var chosen := Button.new()       # only used as a signal source
	chosen.visible = false
	panel.add_child(chosen)
	var pick := func(k: int):
		if picked[0] < 0:
			picked[0] = k
			board.hot = k
			chosen.pressed.emit()
	var cards := []
	for k in 2:
		var road: Dictionary = g.roads[r][k]
		var spaces: Array = g.road_spaces(r, k)
		var b := _button("", pick.bind(k))
		b.set_meta("road", k)
		b.disabled = p.bot
		var tint: Color = board.LANE_COLORS[k]
		b.add_theme_stylebox_override("normal", _box(PANEL, 12, 14, 3, tint))
		b.add_theme_stylebox_override("disabled", _box(PANEL, 12, 14, 3, tint))
		b.add_theme_stylebox_override("hover", _box(RAISED, 12, 14, 6, tint))
		b.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, 12, 14, 6, tint))
		var v := _vbox(6)
		b.add_child(v)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
		v.add_child(_label(road.name, 28, CREAM, true))
		v.add_child(_label("%d spaces. %s" % [spaces.size(), road.note], 18, SOFT, false, true))
		v.add_child(_spacer())
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 18)
		flow.add_theme_constant_override("v_separation", 4)
		flow.mouse_filter = MOUSE_FILTER_IGNORE
		var counts := {}
		for i in spaces:
			counts[g.board[i]] = counts.get(g.board[i], 0) + 1
		var kinds := counts.keys()
		kinds.sort_custom(func(x, y): return counts[x] > counts[y] if counts[x] != counts[y] else x < y)
		for kind in kinds:
			var item := _hbox(6)
			item.add_child(IconView.make(Stories.spaces[kind].icon, 22, Themes.legible(Stories.spaces[kind].color)))
			item.add_child(_label("%d %s" % [counts[kind], Stories.spaces[kind].name], 17, CREAM))
			flow.add_child(item)
		v.add_child(flow)
		b.mouse_entered.connect(func():
			if not b.disabled:
				b.grab_focus())
		b.focus_entered.connect(func(): board.hot = k)
		_place(b, Rect2(20 + k * 787, 54, 773, 242))
		cards.append(b)
	if p.bot:
		var want := Bot.road(g, p)
		await _wait(0.9)
		board.hot = want
		sfx.play("tick")
		await _wait(0.9)
		picked[0] = want
	elif not _mine(p) or _answered_next(p):
		for b in cards:
			b.disabled = true
		_note_up = 340.0
		await _answers(net.next(), [p], func(_p): return Bot.road(g, p), func(_p, v):
			picked[0] = _pick_of([v], 0, 2)
			board.hot = picked[0])
		_note_up = 74.0
		await _wait(0.5)
	else:
		# The roads on the map can be pointed at and clicked too
		var map := Control.new()
		map.name = "ForkMap"
		holder.add_child(map)
		_stretch(map)
		map.gui_input.connect(func(e):
			if not e is InputEventMouse:
				return
			var k: int = board.lane_at(e.position)
			map.mouse_default_cursor_shape = CURSOR_POINTING_HAND if k >= 0 else CURSOR_ARROW
			if k >= 0:
				cards[k].grab_focus()
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					sfx.play("click")
					pick.call(k))
		cards[0].grab_focus()
		if net:
			await _ours(p, chosen, func(): return picked[0], func(): return Bot.road(g, p), func(v):
				picked[0] = _pick_of([v], 0, 2)
				board.hot = picked[0])
		else:
			await chosen.pressed
		holder.remove_child(map)
		map.queue_free()
	tips.done()
	sfx.play("good")
	g.choose_road(p, picked[0])
	await _wait(0.35)
	board.fork = -1
	if r == g.study_at:
		if picked[0] == 0:
			g.start(p, g.story.student)
		else:
			var opts: Array = p.job_options.map(func(c): return {"label": "%s, pay %d" % [c.name, c.pay], "fx": c.fx, "hint": g.SKILLS.get(c.get("skill", ""), "")})
			await _ask(Stories.word("start_head"), [{"p": p, "kicker": "", "title": Stories.word("start"), "text": Stories.word("start_note"), "art": "job", "options": opts, "bot": func(): return g.rng.randi_range(0, 1),
				"on_pick": func(idx):
					g.start(p, p.job_options[idx])
					_refresh_hud()
					return {"out": "%s it is." % p.job_options[idx].name, "fx": {}}}])
	_refresh_hud()

func _classic_turn(p: Dictionary) -> void:
	if g.at_fork(p):
		await _fork(p)
	_clear(panel)
	board.focus_player = p.id
	board.follow = p.id
	board.zoom = 1.7
	board.look = "board"
	g.cur = p
	var in_x := 310.0 if Duo.on() else 0.0      # side by side, with no board to look at between them
	var left := _card(Rect2(20 + in_x, 42, 470, 254), PANEL, p.color)
	var row := _hbox(18)
	left.add_child(row)
	var face := SceneArt.new()
	face.type = "fun"
	face.player = p
	face.mood = "calm"
	face.portrait = true
	face.custom_minimum_size = Vector2(164, 208)
	row.add_child(face)
	var info := _vbox(6)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	var big := U
	U = minf(U, 1.2)
	info.add_child(_label("%s's turn" % p.name, 28 if p.name.length() < 7 else (23 if p.name.length() < 10 else 19), p.color, true))
	info.add_child(_label("%s, %s" % [p.career.name, Stories.cur.level % g.level(p)], 19, CREAM, true, true))
	info.add_child(_label("%s: %s each time" % [Stories.word("pay"), Stories.cash(g.salary(p))], 17, SOFT, false, true))
	if g.skill(p) != "":
		info.add_child(_label(g.SKILLS[g.skill(p)], 15, GOLD, false, true))
	info.add_child(_label(Stories.word("nohome") if p.home.is_empty() else p.home.name, 17, SOFT, false, true))
	var fam := []
	if p.married:
		fam.append(Stories.word("married"))
	if p.kids > 0:
		fam.append(Stories.word("kid") if p.kids == 1 else Stories.word("kids") % p.kids)
	if not fam.is_empty():
		info.add_child(_label(", ".join(fam).left(1).to_upper() + ", ".join(fam).substr(1), 17, SOFT))
	U = big
	var right := _card(Rect2(1130 - in_x, 42, 450, 254))
	var head := _label("Spin the wheel!", 30, CREAM, true, true)
	right.add_child(head)
	var left_to_go: Array = g.to_stop(p)
	var sub := _label("%s to %s, %s." % ["1 space" if left_to_go.size() == 1 else "%d spaces" % left_to_go.size(), Stories.spaces[g.board[left_to_go[-1]]].name, Stories.word("stop")], 18, SOFT, false, true)
	right.add_child(sub)
	right.add_child(_spacer())
	var btn := _button("Spin", func(): pass, true)
	btn.custom_minimum_size.y = 76
	right.add_child(btn)
	if p.bot:
		btn.disabled = true
		btn.text = "%s is spinning..." % p.name
		await _wait(0.9)
		board.look = "wheel"
		await _wait(0.9)
	elif not _mine(p) or _answered_next(p):
		btn.disabled = true
		btn.text = "%s's turn to spin" % p.name
		var look := create_tween().bind_node(btn)
		look.tween_interval(0.9 * _pace())
		look.tween_callback(func(): board.look = "wheel")
		await _answers(net.next(), [p], func(_p): return 0, func(_p, _v): pass)
		look.kill()
		if board.look != "wheel":
			board.look = "wheel"
			await _wait(0.5)
	else:
		btn.grab_focus()
		tips.show_once("spin", "Your turn", "Press Spin and your car drives that many spaces. Big red stop signs hold everybody up, and every payday you pass pays you.")
		# A short look at the car, then over to the wheel. Clicking the board spins too.
		var tw := create_tween().bind_node(btn)
		tw.tween_interval(0.9 * _pace())
		tw.tween_callback(func(): board.look = "wheel")
		var area := Control.new()
		area.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		holder.add_child(area)
		_stretch(area)
		area.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and board.look == "wheel":
				btn.pressed.emit())
		if net:
			await _ours(p, btn, func(): return 0, func(): return 0, func(_v): pass)
		else:
			await btn.pressed
		Pad.claim(p)
		tips.done()
		holder.remove_child(area)
		area.queue_free()
		if board.look != "wheel":
			tw.kill()
			board.look = "wheel"
			await _wait(0.5)
	btn.disabled = true
	var n: int = g.spin_wheel()
	await board.spin_to(n, _pace())
	sfx.play("good")
	head.text = "%d!" % n
	head.add_theme_font_size_override("font_size", roundi(64 * U))
	var way: Array = g.route(p, n)
	sub.text = "Here we go..." if way.size() == n else "Stop sign ahead!"
	await _wait(0.6)
	board.look = "board"
	board.zoom = 1.9
	await _wait(0.75)
	await board.drive(p, way, 0.42 * _pace(), func(idx):
		var paid: Dictionary = g.enter(p, idx)
		sfx.play("tick")
		if not paid.is_empty():
			board.popup(idx, "%s  +%s" % [Stories.word("payday"), Stories.cash(paid.money)], Color("8dffb0"))
			_tell(p)
			sfx.play("good")
			_refresh_hud())
	sub.text = Stories.spaces[g.board[p.pos]].name.trim_suffix("!") + "!"
	board.flash = p.pos
	board.zoom = 2.5
	await _wait(0.65)
	await _reveal(p, g.land(p))
	board.flash = -1
	board.follow = -1
	board.zoom = 1.0
	await _wait(0.35)

## A card flies up from the space, flips over and shows a scene plus the choice.
func _reveal(p: Dictionary, card: Dictionary) -> void:
	var th := Themes.cur
	var kind: String = card.type if Stories.spaces.has(card.type) else "fun"
	var layer := Control.new()
	layer.name = "Reveal"
	layer.size = Vector2(1600, 900)
	layer.position.y = (H - 900) / 2
	layer.set_meta("modal", true)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.1, 0.0)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	_stretch(dim, 84)
	create_tween().tween_property(dim, "color:a", 0.55, 0.3 * _pace())
	var big := Rect2(260 - 420 * (U - 1.0), 104, 1080 + 840 * (U - 1.0), minf(464 * lerpf(1.0, U, 1.2), 770))
	var back := PanelContainer.new()
	back.add_theme_stylebox_override("panel", _box(Stories.spaces[kind].color, 14, 20, 10, th.tile))
	var mark := _vbox(10)
	mark.alignment = BoxContainer.ALIGNMENT_CENTER
	back.add_child(mark)
	var ic := IconView.make(Stories.spaces[kind].icon, 190, Color.WHITE)
	ic.size_flags_horizontal = SIZE_SHRINK_CENTER
	mark.add_child(ic)
	var nm := _label(Stories.spaces[kind].name, 44, Color.WHITE, true)
	nm.add_theme_color_override("font_color", Color.WHITE)
	nm.add_theme_color_override("font_outline_color", INK)
	nm.add_theme_constant_override("outline_size", 10)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(nm)
	_place(back, big, layer)
	back.pivot_offset = big.size / 2
	var from: Vector2 = board.spot_on_screen(p.pos) - position - layer.position - big.size / 2
	if Duo.on():      # down from the board on the other screen
		from = Vector2(big.position.x, -big.size.y)
	back.position = from
	back.scale = Vector2(0.05, 0.08)
	sfx.play("move")
	var t := create_tween().set_parallel()
	t.tween_property(back, "position", big.position, 0.5 * _pace()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(back, "scale", Vector2(0.72, 0.85), 0.5 * _pace()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t.finished
	await _wait(0.45)
	var flip := create_tween()
	flip.tween_property(back, "scale:x", 0.0, 0.16 * _pace()).set_ease(Tween.EASE_IN)
	await flip.finished
	back.visible = false

	var front := PanelContainer.new()
	front.add_theme_stylebox_override("panel", _box(PANEL, 14, 18, 6, Stories.spaces[kind].color))
	var row := _hbox(22)
	front.add_child(row)
	var art := SceneArt.new()
	art.type = kind
	art.player = p
	art.foe = card.get("foe", "")
	art.custom_minimum_size = Vector2(470, 420)
	row.add_child(art)
	var side := _vbox(8)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(side)
	side.add_child(_label("%s: %s" % [p.name, Stories.spaces[kind].name], 17, p.color, true))
	side.add_child(_label(card.title, 30, CREAM, true, true))
	side.add_child(_label(card.text, 19, SOFT, false, true))
	side.add_child(_spacer())
	var body := _vbox(8)
	side.add_child(body)
	_place(front, big, layer)
	front.pivot_offset = big.size / 2
	front.scale.x = 0.0
	# Wrapped text reports its real height only after one layout pass
	await get_tree().process_frame
	await get_tree().process_frame
	front.size = big.size
	sfx.play("stage")
	var open := create_tween()
	open.tween_property(front, "scale:x", 1.0, 0.3 * _pace()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await open.finished

	var picked := [-1]
	var chosen := Button.new()       # only used as a signal source
	layer.add_child(chosen)
	chosen.visible = false
	for k in card.choices.size():
		var c: Dictionary = card.choices[k]
		var b := _option({"label": c.label, "fx": c.fx, "odds": g.odds(p, c) if c.has("odds") else -1.0, "fail": c.get("fail", {}), "later": c.has("later"), "hint": c.get("hint", ""), "off": c.get("off", false) or p.bot or not _mine(p)}, func():
			if picked[0] >= 0:       # online, an answer may already be in
				return
			picked[0] = k
			if net:
				for o in body.get_children():
					o.disabled = true
			chosen.pressed.emit(), false)
		b.custom_minimum_size.y = maxf(62 * U, b.custom_minimum_size.y)
		body.add_child(b)
		if k == 0 and not b.disabled:
			b.grab_focus()
	if _mine(p) and not p.bot:
		tips.show_once("card", "Every space has a card", "Choose one answer. The signs under it show what you win or lose, and a percentage is your chance.", true)
	if p.bot:
		var pick := Bot.classic_choice(g, p, card)
		await _wait(1.5)
		body.get_child(pick).add_theme_stylebox_override("disabled", _box(RAISED, 9, 9, 4, p.color))
		await _wait(0.7)
		picked[0] = pick
	elif net:
		var as_ask := {"options": card.choices}
		if _mine(p) and not _answered_next(p):
			await _ours(p, chosen, func(): return picked[0], func(): return Bot.classic_choice(g, p, card), func(v): picked[0] = _valid(as_ask, v))
		else:
			await _answers(net.next(), [p], func(_p): return Bot.classic_choice(g, p, card), func(_p, v): picked[0] = _valid(as_ask, v))
			if picked[0] < body.get_child_count():
				body.get_child(picked[0]).add_theme_stylebox_override("disabled", _box(RAISED, 9, 9, 4, p.color))
			await _wait(0.7)
	else:
		await chosen.pressed
	var r: Dictionary = g.decide(p, card, picked[0])
	if "card" in Access.learned or tips._now == "card":
		tips.done()
	board.refresh_riders()
	var sum := 0
	for k in r.fx:
		sum += r.fx[k]
	var glad: bool = r.ok and sum >= -4
	art.set_mood("happy" if glad else "sad")
	sfx.play("good" if glad else "bad")
	_refresh_hud()
	_clear(body)
	body.add_child(_label(r.out, 23, CREAM, true, true))
	body.add_child(_chips(r.fx, 24))
	for n in g.news:
		body.add_child(_label(n.text, 21, GOLD, true))
	g.news.clear()
	var go := _button("Continue", func(): pass, true)
	go.custom_minimum_size.y = 56
	body.add_child(go)
	if p.bot or not _mine(p):
		go.visible = false
		await _wait(1.8 if p.bot else 2.6)
	else:
		go.grab_focus()
		tips.show_once("score", "Your numbers are up here", "Money, joy, bonds, health and fame. All of them count when the road ends.", true)
		await _press(go)
		tips.done()
	var out := create_tween()
	out.tween_property(layer, "modulate:a", 0.0, 0.2 * _pace())
	await out.finished
	remove_child(layer)
	layer.queue_free()

## For the scrapbook.
func _remember_game() -> void:
	var order: Array = g.players.duplicate()
	order.sort_custom(func(a, b): return g.score(a).total > g.score(b).total)
	var first: Dictionary = order[0]
	_record(mode.capitalize(), Stories.cur.name, order.map(func(p): return {"name": p.name, "who": p.who, "bot": p.bot, "won": g.score(p).total == g.score(first).total,
		"score": Stories.cash(g.score(p).total) if _is_classic() else str(g.score(p).total), "title": g.title_for(p), "tale": g.recap_parts(p, 3)}))

# --- ending -----------------------------------------------------------------------------
func _ending() -> void:
	_size(minf(U, 1.05))      # these cards are full already, in letters that start out larger
	sfx.play("stage")
	_fresh_page()
	var order: Array = g.players.duplicate()
	order.sort_custom(func(a, b): return g.score(a).total > g.score(b).total)
	var first: Dictionary = order[0]
	var tied: bool = g.score(first).total == g.score(order[1]).total
	_place(_label("A tie. What a trip." if tied else first.name + " took the best road", 42, CREAM, true), Rect2(40, 22, 1000, 60), page)
	_remember_game()
	var n := order.size()
	if n <= 4:
		var w := (1520.0 - (n - 1) * 16) / n
		for i in n:
			_result(order[i], Rect2(40 + i * (w + 16), 100, w, 706), n, i == 0)
	else:          # a list of everybody, and one life story at a time
		var shown := [_result(first, Rect2(620, 100, 940, 706), 2, true)]
		var group := ButtonGroup.new()
		var high := (706.0 - (n - 1) * 8) / n
		for i in n:
			var p: Dictionary = order[i]
			var b := Button.new()
			b.toggle_mode = true
			b.button_group = group
			b.button_pressed = i == 0
			b.set_meta("result", i)
			for st in ["normal", "hover", "pressed", "hover_pressed"]:
				var sb := _box(PANEL if st == "normal" else RAISED, 10, 8, 3 if "pressed" in st else 0, p.color)
				sb.border_width_left = 9
				sb.border_color = p.color
				b.add_theme_stylebox_override(st, sb)
			var row := _hbox(14)
			b.add_child(row)
			row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
			row.offset_left = 24
			row.offset_right = -18
			row.add_child(_label(str(i + 1), 28, SOFT, true))
			var who := _vbox(0)
			who.alignment = BoxContainer.ALIGNMENT_CENTER
			who.size_flags_horizontal = SIZE_EXPAND_FILL
			who.add_child(_label(p.name, 22, p.color, true))
			var t := _label(g.title_for(p), 15, SOFT)
			t.clip_text = true
			who.add_child(t)
			row.add_child(who)
			row.add_child(_label(Stories.cash(g.score(p).total) if _is_classic() else str(g.score(p).total), 30, CREAM, true))
			b.pressed.connect(func():
				sfx.play("click")
				shown[0].queue_free()
				shown[0] = _result(p, Rect2(620, 100, 940, 706), 2, i == 0))
			_place(b, Rect2(40, 100 + i * (high + 8), 564, high), page)
	var bar := _hbox(12)
	_place(bar, Rect2(40, 826, 1520, 54), page)
	var save := _button("Save as picture", func(): pass)
	var where := _label("", 16, SOFT)
	save.pressed.connect(func():
		bar.visible = false
		await RenderingServer.frame_post_draw
		var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		var file := "%s/scenic-route-%d.png" % [dir if dir != "" else OS.get_user_data_dir(), int(Time.get_unix_time_from_system())]
		var err := get_viewport().get_texture().get_image().save_png(file)
		bar.visible = true
		where.text = "Saved to " + file if err == OK else "Couldn't save the picture.")
	var again := _button("Play again" if net == null else "Back to the room", func(): get_tree().reload_current_scene(), true)
	again.custom_minimum_size.x = 200
	bar.add_child(again)
	bar.add_child(save)
	bar.add_child(where)
	again.grab_focus()

## One player's life in a card: title, story, goal and score. n: how many cards share the screen.
func _result(p: Dictionary, r: Rect2, n: int, first: bool) -> PanelContainer:
	var s: Dictionary = g.score(p)
	var pc := PanelContainer.new()
	var sb := _box(PANEL, 14, 20)
	sb.border_width_top = 8
	sb.border_color = p.color
	pc.add_theme_stylebox_override("panel", sb)
	_place(pc, r, page)
	var v := _vbox(16 if n == 2 else 8)
	pc.add_child(v)
	var top := _hbox()
	var who := _vbox(0)
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.add_child(_label(p.name, 30, p.color, true))
	who.add_child(_label(g.title_for(p), 18, SOFT, false, true))
	var face := SceneArt.new()
	face.type = "retire"
	face.player = p
	face.mood = "happy" if first else "calm"
	face.portrait = true
	face.custom_minimum_size = Vector2(76, 84) if n > 2 else Vector2(110, 110)
	top.add_child(face)
	top.add_child(who)
	top.add_child(_label(Stories.cash(s.total) if _is_classic() else str(s.total), 50 if n < 4 else 36, CREAM, true))
	v.add_child(top)
	for part in g.recap_parts(p, 3 if n < 4 else 2):
		v.add_child(_story_line(p.name, part, (23 if _is_classic() else 21) if n <= 2 else (17 if n == 3 else 15)))
	v.add_child(_spacer())
	var done: bool = not _is_classic() and g.goal_progress(p) >= 1.0
	if not _is_classic():
		v.add_child(_label("Secret goal: %s, %s" % [p.goal.name, "done!" if done else "not quite"], 17, GOLD if done else SOFT, true, true))
	var grid := GridContainer.new()
	grid.columns = 7 if n == 2 else (4 if n == 3 else 3)
	grid.add_theme_constant_override("h_separation", 16 if n < 4 else 10)
	for k in s.keys().filter(func(x): return x != "total"):
		var c := _hbox(5)
		c.add_child(_label(Lang.word(k), 16, SOFT))
		c.get_child(0).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		c.add_child(_label(str(s[k]), 17, CREAM, true))
		grid.add_child(c)
	v.add_child(grid)
	return pc
