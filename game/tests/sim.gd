extends SceneTree
## Balance check:  ../godot/godot --headless --path . -s tests/sim.gd
const Game := preload("res://games/scenic/game.gd")
const Bot := preload("res://games/scenic/bot.gd")

func play(n: int, sd: int, forces := [], story := "life", lands := 1) -> RefCounted:
	var g := Game.new()
	g.story_id = story
	g.lands = lands
	var cfg := []
	for i in n:
		cfg.append({"name": "P%d" % i, "bot": true, "color": Color.WHITE})
	g.setup(cfg, sd)
	for p in g.players:
		if p.id < forces.size() and forces[p.id] != null:
			p["force"] = forces[p.id]
		Bot.start(g, p)
		if g.rng.randf() < 0.25:
			p["never"] = true
	while not g.is_over():
		if g.round_no == 5:          # a saved game must carry on exactly the same
			var h := Game.new()
			h.restore(str_to_var(var_to_str(g.save())))
			assert(h.players.size() == n and h.board == g.board and h.listing == g.listing)
			g = h
		if g.round_no > 0 and g.round_no % 3 == 0:
			var stop: String = g.ceremony()
			if stop != "":
				for p in g.players:
					var card: Dictionary = g.stop_card(p, stop)
					if not card.is_empty():
						g.decide(p, card, Bot.stop(g, p, card))
			if g.moving_day():
				var homes: Array = g.home_offers()
				for p in g.players:
					assert(homes[p.id].id != p.home.get("id", ""))
					var pickd := Bot.home(g, p, homes[p.id])
					if p.has("never"):
						continue
					if pickd != 1:
						g.move_home(p, homes[p.id] if pickd == 0 else {})
		for p in g.players:
			Bot.plan(g, p)
			assert(p.split[0] + p.split[1] + p.split[2] + p.split[3] == 5)
			g.spin(p)
			Bot.pick(g, p)
			assert(g.can_pick(p, p.pick))
		g.resolve_plans()
		var cards: Array = g.draw_cards()
		var apps := []
		for i in n:
			if not cards[i].is_empty():
				var r: Dictionary = g.decide(g.players[i], cards[i], Bot.choice(g, g.players[i], cards[i]))
				if r.has("applied"):
					apps.append(g.players[i])
		g.resolve_job(apps, apps.map(func(_p): return g.rng.randf()) if apps.size() > 1 else [])
		for v in g.draw_ventures():
			g.resolve_venture(v, Bot.venture(g, v.a, v), Bot.venture(g, v.b, v))
		if g.round_no % 3 == 1:
			g.party_prizes(g.players.map(func(_p): return g.rng.randf()))
		if g.voting_day():
			var t: Dictionary = g.draw_vote()
			g.resolve_vote(t, g.players.map(func(p): return Bot.vote(g, p, t)))
		g.news.clear()
		g.end_round()
	return g

## Args after --: goals <shard>   or   track <money|bonds|health|joy|fame>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "classic":
		classic(a[1], int(a[2]), int(a[3]))
	elif a[0] in ["goals", "targets"]:
		goals(a[1], int(a[2]), int(a[3]), a[0] == "targets")
	else:
		track(a[1], int(a[2]), int(a[3]))
	quit()

## goals <story> <lands> <games>: how often goals are met and what scores are made of.
## targets: prints the line for targets.gd instead.
func goals(story: String, lands: int, games: int, tune := false) -> void:
	var goal := {}
	var metric := {}
	var parts := {}
	var tot := []
	var debt := 0
	var lv := 0
	var repeat := 0
	var by := {"studied": [0, 0], "worked": [0, 0], "may buy": [0, 0], "never buys": [0, 0]}
	var seats := {}
	var classes := {}
	for k in games:
		var n := [2, 2, 2, 3, 4, 5, 6, 8][k % 8] as int
		var g = play(n, k * 7 + lands, [], story, lands)
		var best := 0.0
		for p in g.players:
			best = maxf(best, g.score(p).total)
		for p in g.players:
			var s: Dictionary = g.score(p)
			tot.append(s.total)
			lv += g.level(p)
			for x in p.seen:
				repeat = maxi(repeat, p.seen[x])
			var q: Array = seats.get_or_add(n, [0, 0, 0])
			q[0] += 1
			q[1] += s.total
			q[2] += 1 if p.id == 0 and s.total == best else 0
			q = classes.get_or_add(p.career.id, [0, 0])
			q[0] += 1
			q[1] += s.total
			for key in ["studied" if p.studied else "worked", "never buys" if p.has("never") else "may buy"]:
				by[key][0] += 1
				by[key][1] += s.total
			debt += 1 if p.money < 0 else 0
			for x in s:
				parts[x] = parts.get(x, 0.0) + s[x]
			var a: Array = goal.get_or_add(p.goal.id, [0, 0, 0])
			a[0] += 1
			a[1] += 1 if g.goal_progress(p) >= 1.0 else 0
			a[2] += s.total
			var m := {"early": g.worth(p), "broke": p.fame if g.worth(p) <= g.broke() else 0, "mattress": g.worth(p), "table": p.bonds, "ox": p.health, "laugh": p.joy,
				"hats": p.quests if g.is_quest() else p.careers_held.size(), "loyal": g.level(p), "level": mini(p.joy, mini(p.bonds, p.health)), "story": p.landed.get("fun", 0)}
			metric.get_or_add(p.goal.id, []).append(m[p.goal.id])
			assert(g.recap(p).size() == 4)
			assert(not "{" in g.goal_text(p.goal))
	if tune:
		var out := []
		for id in ["early", "broke", "mattress", "table", "ox", "laugh", "hats", "loyal", "level", "story"]:
			var m: Array = metric[id]
			m.sort()
			var v: int = m[int(m.size() * 0.45)]
			out.append("\"%s\": %d" % [id, maxi(v, 1) if id != "loyal" or story != "life" else 5])
		print("	\"%s %d\": {%s}," % [story, lands, ", ".join(out)])
		return
	tot.sort()
	print("%s %d min  total p10/50/90 %d/%d/%d  level %d  same card at most %dx  in debt %d%%" % [story, lands * 15, tot[tot.size() / 10], tot[tot.size() / 2], tot[tot.size() * 9 / 10], lv / tot.size(), repeat, 100 * debt / tot.size()])
	print("    goals met: ", ", ".join(goal.keys().map(func(id): return "%s %d%% (%d)" % [id, 100 * goal[id][1] / goal[id][0], goal[id][2] / goal[id][0]])))
	print("    ", ", ".join(by.keys().map(func(k): return "%s %d" % [k, by[k][1] / maxi(by[k][0], 1)])), "  by players: ", ", ".join(seats.keys().map(func(n): return "%d: %d, first wins %d%%" % [n, seats[n][1] / seats[n][0], 100 * seats[n][2] * n / seats[n][0]])))
	for x in parts:
		parts[x] = roundi(parts[x] / tot.size())
	print("    ", parts)
	if story != "life":
		var ids := classes.keys().filter(func(x): return classes[x][0] > 20)
		ids.sort_custom(func(a, b): return classes[a][1] / classes[a][0] > classes[b][1] / classes[b][0])
		print("    ", ", ".join(ids.map(func(r): return "%s %d" % [r, classes[r][1] / classes[r][0]])))

## track <story> <lands> <games>: does chasing one thing beat playing for your goal?
func track(story: String, lands: int, games: int) -> void:
	var out := []
	for area in ["money", "bonds", "health", "joy", "fame"]:
		var f := {"money": 0.05, "joy": 0.05, "bonds": 0.05, "health": 0.05, "fame": 0.05}
		f[area] = 5.0
		var wins := 0
		for k in games:
			var g = play(2, 90000 + k, [f], story, lands)
			wins += 1 if g.score(g.players[0]).total > g.score(g.players[1]).total else 0
		out.append("%s %d%%" % [area, 100 * wins / games])
	print("%s %d min  chasing one thing beats a goal: %s" % [story, lands * 15, ", ".join(out)])

## classic <story> <lands> <games>
func classic(story: String, lands: int, games: int) -> void:
	var C = load("res://games/scenic/classic.gd")
	var turns := 0
	var tot := []
	var first := [0, 0]
	var study := [0, 0]
	var work := [0, 0]
	var roads := {}
	var parts := {}
	var start := {}
	var lv := 0
	var repeat := 0
	var short_all := [[0, 0], [0, 0], [0, 0]]
	for k in games:
		var g = C.new()
		g.story_id = story
		g.lands = lands
		var n: int = [2, 2, 2, 3, 4, 5, 6, 8][k % 8]
		g.setup(range(n).map(func(i): return {"name": "P%d" % i, "bot": true, "color": Color.WHITE}), k)
		while not g.is_over():
			for p in g.players:
				if p.retired:
					continue
				turns += 1
				if g.at_fork(p):
					var r: int = g.ahead(p.pos)
					g.choose_road(p, g.rng.randi_range(0, 1))
					if r == g.study_at:
						g.start(p, g.story.student if p.road == 0 else p.job_options[g.rng.randi_range(0, 1)])
				for i in g.route(p, g.spin_wheel()):
					g.enter(p, i)
				var card: Dictionary = g.land(p)
				assert(not card.is_empty() and not card.choices.is_empty())
				g.decide(p, card, Bot.classic_choice(g, p, card))
			g.round_no += 1
			g.news.clear()
			if g.round_no == 7:          # a saved game must carry on exactly the same
				var h = C.new()
				h.restore(str_to_var(var_to_str(g.save())))
				assert(h.players.size() == n and h.board == g.board)
				g = h
		var best := 0
		for p in g.players:
			var s: Dictionary = g.score(p)
			tot.append(s.total)
			lv += g.level(p)
			for x in s:
				parts[x] = parts.get(x, 0.0) + s[x]
			for x in p.seen:
				repeat = maxi(repeat, p.seen[x])
			if s.total > g.score(g.players[best]).total:
				best = p.id
			for r in g.regions.size():
				var key: String = ["long", "short"][p.forks[r]] + (" study" if r == g.study_at else (" wow" if g.regions[r].wow else ""))
				var q: Array = roads.get_or_add(key, [0, 0])
				q[0] += 1
				q[1] += s.total
			var share: float = p.forks.count(1) / float(p.forks.size())
			var b: Array = short_all[0 if share < 0.4 else (2 if share > 0.6 else 1)]
			b[0] += 1
			b[1] += s.total
			b = study if p.studied else work
			b[0] += 1
			b[1] += s.total
			if g.is_quest():
				b = start.get_or_add(p.career.id, [0, 0])
				b[0] += 1
				b[1] += s.total
			assert(g.recap(p).size() == 4)
		if n == 2:
			first[0] += 1
			first[1] += 1 if best == 0 else 0
	tot.sort()
	for x in parts:
		parts[x] = roundi(parts[x] / tot.size())
	parts.erase("total")
	var t: float = float(turns) / tot.size()
	print("%s %d min: turns/player %.1f (3 players at 25 s: %d min)  total p10/50/90 %d/%d/%d  first wins %d%% of 2p  study %d work %d  level %d  same card at most %dx" % [story, lands * 15, t, t * 3 * 25 / 60, tot[tot.size() / 10], tot[tot.size() / 2], tot[tot.size() * 9 / 10], 100 * first[1] / first[0], study[1] / study[0], work[1] / work[0], lv / tot.size(), repeat])
	print("    ", parts, "  mostly long/mixed/short: ", short_all.map(func(q): return q[1] / maxi(q[0], 1)))
	print("    ", ", ".join(roads.keys().map(func(r): return "%s %d" % [r, roads[r][1] / roads[r][0]])))
	if not start.is_empty():
		var ids := start.keys()
		ids.sort_custom(func(a, b): return start[a][1] / start[a][0] > start[b][1] / start[b][0])
		print("    ", ", ".join(ids.map(func(r): return "%s %d" % [r, start[r][1] / start[r][0]])))
