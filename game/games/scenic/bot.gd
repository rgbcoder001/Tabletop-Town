extends RefCounted
## Computer players. Weights come from their secret goal plus a little noise.

## Still collecting careers for the Many Hats goal?
static func hopping(g, p: Dictionary) -> bool:
	return p.goal.get("id") == "hats" and g.goal_progress(p) < 1.0

static func weights(p: Dictionary) -> Dictionary:
	var w := {"money": 0.5, "joy": 1.0, "bonds": 1.0, "health": 1.0, "fame": 2.0, "energy": 1.0, "xp": 0.5}
	if p.has("force"):
		w.merge(p.force, true)
		return w
	for k in p.goal.want:
		if w.has(k):
			w[k] = w[k] * 1.7 if p.goal.want[k] > 0 else 0.1
	if p.goal.id == "broke" and p.money > p.get("purse", 14):
		w.money = -0.3
	if p.goal.id == "level":
		var low := mini(p.joy, mini(p.bonds, p.health))
		for k in ["joy", "bonds", "health"]:
			w[k] = 1.8 if p[k] <= low + 1 else 1.0
	if p.health < 6:
		w.health += 1.0
	if p.money < 5:
		w.money += 0.6
	return w

static func value(p: Dictionary, fx: Dictionary) -> float:
	var w := weights(p)
	var v := 0.0
	for k in fx:
		v += fx[k] * w.get(k, 0.0)
	return v

static func start(g, p: Dictionary) -> void:
	g.set_start(p, p.goal_options[g.rng.randi_range(0, 1)], g.story.student if g.rng.randf() < 0.33 else p.job_options[g.rng.randi_range(0, 1)])

static func career_value(p: Dictionary, c: Dictionary) -> float:
	return c.pay * 2.0 + value(p, c.fx) * 2.0

## Index into [buy, stay as you are, sell].
static func home(g, p: Dictionary, offer: Dictionary) -> int:
	var left: int = g.rounds() - g.round_no
	var w: float = weights(p).money
	var v := func(h): return 0.0 if h.is_empty() else (value(p, h.fx) + w) * left
	var buy: float = v.call(offer) - v.call(p.home) + g.rng.randf_range(-3.0, 3.0)
	# Leave something in the bank to live on
	if g.can_move(p, offer) and p.money - g.move_cost(p, offer) >= 3 and buy > 2.0:
		return 0
	return 2 if not p.home.is_empty() and p.money < 0 else 1

static func plan(g, p: Dictionary) -> void:
	var w := weights(p)
	var s := [0, 0, 0, 0]
	for t in g.TOKENS:
		var best := 0
		var top := -99.0
		for a in 4:
			var gain: float
			if a == 0:
				gain = (g.wage(p, s[0] + 1) - g.wage(p, s[0])) * w.money + w.xp
				if p.goal.get("id") == "early" and g.stage() == 3 and s[0] >= (1 if p.retire_work < g.lands else 0):
					gain = -50.0
			else:
				gain = (g.CURVE[s[a] + 1] - g.CURVE[s[a]]) * w[g.AREAS[a]]
			gain += g.rng.randf() * 0.5
			if gain > top:
				top = gain
				best = a
		s[best] += 1
	p.split = s

static func pick(g, p: Dictionary) -> void:
	var top := -99.0
	for n in range(1, 8):
		if not g.can_pick(p, n):
			continue
		var t: String = g.board[g.target(p, n)]
		var v: float = {"job": 2.0, "work": 3.0, "people": 3.5, "fun": 3.5, "health": 3.0, "money": 2.5, "partner": 3.5, "gate": 4.0, "wow": 3.0, "family": 3.5}[t]
		var want: Dictionary = p.goal.get("want", {})
		v += want.get(t, 0.0) + {"people": want.get("bonds", 0.0), "health": want.get("health", 0.0), "money": want.get("money", 0.0)}.get(t, 0.0)
		if t == g.hoods[g.region_now()].type:
			v += value(p, g.hoods[g.region_now()].fx)
		v -= g.pick_cost(p, n) * 1.2
		v += g.rng.randf()
		if v > top:
			top = v
			p.pick = n

static func choice(g, p: Dictionary, card: Dictionary) -> int:
	var best := 0
	var top := -99.0
	for i in card.choices.size():
		var c: Dictionary = card.choices[i]
		var o: float = g.odds(p, c)
		var v := value(p, c.fx) * o
		if c.has("fail"):
			v += value(p, c.fail) * (1.0 - o)
		if c.has("later"):
			v += 4.0
		if c.has("prize"):
			v = value(p, c.prize) * 0.85 + (9.0 if p.goal.get("id") == "hats" else 0.0)
		elif c.get("apply", false):
			v = (g.listing.pay - (4 if p.career.id == "student" else p.career.pay)) * 2.0 + value(p, g.listing.fx) * 2.0 - value(p, p.career.fx) * 2.0
			if hopping(g, p) and not p.careers_held.has(g.listing.id):
				v += 20.0
			if p.goal.get("id") == "loyal":
				v -= 50.0
		v += g.rng.randf() * 1.5
		if v > top:
			top = v
			best = i
	return best

## A stop sign card: a new career or class, an oath, a rest.
static func stop(g, p: Dictionary, card: Dictionary) -> int:
	var best := 0
	var top := -99.0
	for i in card.choices.size():
		var c: Dictionary = card.choices[i]
		var v: float = value(p, c.fx) * g.odds(p, c)
		if c.get("do", "") in ["grad", "promote"]:
			v = 12.0 + career_value(p, c.career)
			if p.goal.get("id") == "loyal" and not g.is_quest() and not p.careers_held.is_empty() and not p.careers_held.has(c.career.id):
				v -= 50.0
			if hopping(g, p) and not p.careers_held.has(c.career.id):
				v += 20.0
		v += g.rng.randf() * 1.5
		if v > top:
			top = v
			best = i
	return best

static func venture(g, p: Dictionary, v: Dictionary) -> bool:
	var trust := 0.68
	var gain := value(p, v.card.both) * trust + value(p, v.card.alone) * (1.0 - trust)
	return gain + g.rng.randf_range(-2.0, 2.0) > value(p, v.card.out)

static func vote(g, p: Dictionary, v: Dictionary) -> int:
	var d := value(v.subject, v.card.a[1]) - value(v.subject, v.card.b[1])
	if p != v.subject:
		d = g.rng.randf_range(-1.0, 1.0)
	return 0 if d >= 0 else 1

static func classic_choice(g, p: Dictionary, card: Dictionary) -> int:
	var best := 1
	var top := -99.0
	for i in card.choices.size():
		var c: Dictionary = card.choices[i]
		if c.get("off", false):
			continue
		var o: float = g.odds(p, c)
		var v := value(p, c.fx) * o + (value(p, c.fail) * (1.0 - o) if c.has("fail") else 0.0)
		match c.get("do", ""):
			"buy": v = -99.0 if c.home.is_empty() else (4.0 if p.home.is_empty() else -1.0)
			"kid", "marry": v += 5.0
			"grad", "promote": v = 20.0 + career_value(p, c.career)
		if c.has("later"):
			v += 3.0
		if c.get("apply", false):
			v = (g.listing.pay - p.career.pay) * 4.0 + (-99.0 if p.career.id == "student" else 0.0)
		v += g.rng.randf_range(0.0, 2.5)
		if v > top:
			top = v
			best = i
	return best

## Which road to take at a fork: a personal taste, nudged by how life is going.
static func road(g, p: Dictionary) -> int:
	var short: float = g.rng.randf_range(-3.0, 3.0)
	if p.health < 8:
		short -= 1.5
	if p.home.is_empty() and g.ahead(p.pos) == 1:
		short -= 0.5
	if g.progress(p.pos) >= 0.7 and g.score(p).total < g.score(g.rival(p)).total:
		short += 1.5
	return 1 if short > 0.0 else 0
