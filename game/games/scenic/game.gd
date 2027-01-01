extends RefCounted
## Pure rules. No nodes, no drawing, so it can be simulated headless.
## This is Party mode plus everything Classic (classic.gd) shares with it: stories, ranks
## and levels, homes, cards and saving. Set story_id and lands before setup.
const Content := preload("res://games/scenic/content.gd")
const Stories := preload("res://games/scenic/stories.gd")
const Targets := preload("res://games/scenic/targets.gd")

const SPACES_PER_STAGE := 14
const ROUNDS_PER_STAGE := 3
const TOKENS := 5
const MAX_ENERGY := 4
const CURVE := [0, 2, 4, 5, 6, 6]            # diminishing returns on time
const LIVING := [3, 4, 5, 4]                 # cost of living per round
const WEAR := [1, 2, 3, 3]                   # health lost per round
const DRIFT := 2                             # joy and bonds fade a little every round
const RANK_XP := [0, 6, 16, 30, 46]
const AREAS := ["work", "bonds", "health", "joy"]
const METERS := ["money", "joy", "bonds", "health", "fame"]
const GOAL_POINTS := 20
const SKILLS := {
	"luck": "Lucky: gambles succeed 12% more often.",
	"guard": "Tough: lost gambles cost half as much.",
	"purse": "Greedy: 2 extra whenever a card pays money.",
	"charm": "Charming: +1 bond when a card gives joy or bonds.",
	"focus": "Studious: every stop teaches you more.",
	"fight": "Fierce: 20% better in fights, and wins pay 2 extra."}


var story_id := "life"
var lands := 1               # length: each land is four more regions, three rounds each
var story: Dictionary = {}
var regions: Array = []      # see Stories.journey and Stories.party_journey
var cur := {}
var news: Array = []         # things worth a popup: {id, text}
var opened := -1             # the last region whose opening events have been played
var goals: Dictionary = {}   # goal id -> target
var rng := RandomNumberGenerator.new()
var players: Array = []
var board: Array = []       # space type per index
var hoods: Array = []       # one per stage
var round_no := 0           # 0..11
var listing: Dictionary = {}
var home_prices := {}       # home id -> four values, one per moving day plus the finish
var _events: Array = []
var _by_id := {}
var _used := {}
var _ventures: Array = []
var _votes: Array = []
var _rests: Array = []
var _wow: Array = []
var _need: Array = []        # experience for each rank
var _level_step := 1.0
var _price := 1.0

## Everything that follows from the story and the length.
func _learn() -> void:
	Stories.use(story_id, true)
	story = Stories.cur
	regions = Stories.party_journey(lands)
	goals = Targets.of(story_id, lands)
	# Longer games take longer to rise through the ranks
	_need = RANK_XP.map(func(x): return x * (pow(lands, 0.9) * 1.5 if is_quest() else pow(lands, 1.03)))
	_level_step = {1: 2.0, 2: 2.5, 4: 3.3, 8: 6.6}[lands]
	_price = pow(lands, 0.6)
	_load_events()

func _load_events() -> void:
	_events = story.events
	_by_id.clear()
	for e in _events:
		_by_id[e.id] = e

func is_quest() -> bool:
	return story.kind == "quest"

func setup(configs: Array, seed_value: int) -> void:
	rng.seed = seed_value
	_learn()
	hoods = []
	while hoods.size() < regions.size():
		hoods.append_array(_shuffled(story.hoods))
	_make_board()
	for h in Content.HOMES:
		home_prices[h.id] = h.price.map(func(v): return maxi(4, int(round(v * _price * rng.randf_range(0.85, 1.15)))))
	var bag := []
	var starters := _starters()
	for i in configs.size():
		if bag.size() < 2:           # more than five players: goals may come up twice
			bag = _shuffled(story.get("goals", Content.GOALS))
		var n := starters.size()
		var p := {
			"id": i, "name": configs[i].name, "bot": configs[i].bot, "color": configs[i].color, "who": configs[i].get("who", []),
			"money": 8, "joy": 8, "bonds": 6, "health": 12, "fame": 0, "energy": 2, "xp": 0,
			"career": {}, "careers_held": [], "goal": {}, "home": {}, "home_cost": 0, "studied": false,
			"goal_options": [bag.pop_back(), bag.pop_back()],
			"job_options": [starters[(i * 2) % n], starters[(i * 2 + 1) % n]],
			"pos": -1, "split": [2, 1, 1, 1], "spin": [1, 2], "pick": 1, "log": [], "due": [],
			"landed": {}, "retire_work": 0, "young_health": 0, "history": [],
			"kids": 0, "married": false, "seen": {}, "promos": 0, "quests": 0, "purse": broke() - 11 * lands,
		}
		players.append(p)
	_new_listing()

func _starters() -> Array:
	return _shuffled(story.careers.filter(func(c): return c.stage == 0))

func _shuffled(a: Array) -> Array:
	var b := a.duplicate()
	for i in range(b.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = b[i]
		b[i] = b[j]
		b[j] = t
	return b

func _make_board() -> void:
	board.clear()
	for s in regions.size():
		var bag := ["job", "job", "work", "work", "people", "people", "fun", "fun", "health", "health", "money", "money", "partner"]
		if s % 2 == 1:        # longer games mix in two more kinds of space
			if lands > 1:
				bag[bag.find("health")] = "wow"
				bag[bag.find("people")] = "family"
		for attempt in 200:
			bag = _shuffled(bag)
			var ok: bool = board.is_empty() or board.back() != bag[0]
			for i in range(1, bag.size()):
				if bag[i] == bag[i - 1]:
					ok = false
			if ok:
				break
		board.append_array(bag)
		board.append("gate")

## The stretch of road everybody is on.
func region_now() -> int:
	return mini(round_no / ROUNDS_PER_STAGE, regions.size() - 1)

## How far along life is, in quarters. It sets the cost of living and which cards come up.
func stage() -> int:
	return region_now() * 4 / regions.size()

func rounds() -> int:
	return ROUNDS_PER_STAGE * regions.size()

func is_over() -> bool:
	return round_no >= rounds()

## 0 at the start, 1 at the end.
func progress(pos: int) -> float:
	return (pos + 1.0) / board.size()

## What everybody does before this region begins: "" or a kind of stop sign.
func ceremony() -> String:
	var r := region_now()
	if r == 0:
		return ""
	var stop: String = regions[r - 1].stop
	return stop if lands > 1 or stop in ["grad", "promote"] else ""

func moving_day() -> bool:
	return region_now() > 0 and region_now() % {1: 1, 2: 2, 4: 2, 8: 4}[lands] == 0

func voting_day() -> bool:
	return ends_stage() and (region_now() + 1) % (2 if lands == 8 else 1) == 0

func rank(p: Dictionary) -> int:
	var r := 1
	for i in _need.size():
		if p.xp >= _need[i]:
			r = i + 1
	return r

## Adventures count up to level 99; each five levels make the class's best trait grow.
func level(p: Dictionary) -> int:
	return mini(1 + int(p.xp / _level_step), 99) if is_quest() else rank(p)

func _tell(p: Dictionary, text: String) -> void:
	news.append({"id": p.id, "text": text})

func _learned(p: Dictionary, before: int) -> void:
	if not is_quest() or level(p) <= before:
		return
	var rises: int = level(p) / 5 - before / 5
	var what: String = p.career.get("grow", "health")
	if rises > 0:
		apply(p, {what: rises * 2})
		_tell(p, "Level %d!  +%d %s" % [level(p), rises * 2, story.words.cash.to_lower() if what == "money" else what])
	else:
		_tell(p, "Level %d!" % level(p))

func skill(p: Dictionary) -> String:
	return p.career.get("skill", "")

func wage(p: Dictionary, tokens: int) -> int:
	return int(round(CURVE[tokens] * (p.career.pay + rank(p) - 1) * 0.65))

## Owners save $1k of rent every round.
func living(p: Dictionary) -> int:
	return LIVING[stage()] - (0 if p.home.is_empty() else 1)

func set_start(p: Dictionary, goal: Dictionary, career: Dictionary) -> void:
	p.goal = goal
	p.career = career
	if career.id == "student":
		p.studied = true
		note(p, "hit the books" if not is_quest() else "trained hard", 3)
		return
	p.careers_held = [career.id]
	note(p, "started out as a " + career.name, 3)

# --- studying and homes -------------------------------------------------------

func graduation_offers(p: Dictionary) -> Array:
	if p.studied:
		return _shuffled(story.careers.filter(func(c): return c.stage == (0 if is_quest() else 1))).slice(0, 3 if is_quest() else 2)
	if is_quest():
		return []
	var others: Array = _shuffled(story.careers.filter(func(c): return c.stage == 0 and c.id != p.career.get("id")))
	return [p.career, others[0]] if _grown_up() else others.slice(0, 2)

## Party's normal life starts at work in your twenties, not at school.
func _grown_up() -> bool:
	return Stories.cur.get("words", {}).has("stay_or_go")

## What the guild or the fleet gives its new graduates.
func school_gift() -> int:
	return 30

func graduate(p: Dictionary, career: Dictionary) -> void:
	p.career = career
	var second: bool = _grown_up() and not p.studied
	var stays: bool = second and p.careers_held.has(career.id)
	if not second:
		p.careers_held = [career.id]
	elif not p.careers_held.has(career.id):
		p.careers_held.append(career.id)
	p.xp = maxi(p.xp, ceili(_need[1])) if p.studied else p.xp + 6
	if p.studied and is_quest():
		p.money += school_gift()
	note(p, ("stayed on as a " if stays else "changed jobs and became a " if second else "graduated and became a ") + career.name, 4)

## How many promotions in a normal life come with more pay.
func _raises() -> int:
	return 2

## What the next step up looks like: two branches, then one legend, in an adventure;
## in a normal life, more senior at the same work or something new.
func promotions(p: Dictionary) -> Array:
	if is_quest():
		return story.careers.filter(func(c): return c.get("from", "") == p.career.id)
	var up: Dictionary = p.career.duplicate()
	up.pay += 1 if p.promos < _raises() else 0
	up.name = ["Senior ", "Chief ", "Legendary ", "Immortal "][mini(p.promos, 3)] + String(p.career.get("plain", p.career.name))
	up["plain"] = p.career.get("plain", p.career.name)
	var others: Array = story.careers.filter(func(c): return c.stage >= 1 and not p.careers_held.has(c.id))
	return [up] + ([] if others.is_empty() else [others[rng.randi_range(0, others.size() - 1)]])

func home_value(h: Dictionary) -> int:
	return 0 if h.is_empty() else home_prices[h.id][3 if is_over() else maxi(stage() - 1, 0)]

## Cash plus whatever the home would sell for.
func worth(p: Dictionary) -> int:
	return p.money + home_value(p.home)

## One home for each player. Nobody is offered one that somebody lives in, unless the
## table is so full that two players have to be neighbors.
func home_offers() -> Array:
	var taken := players.map(func(p): return p.home.get("id", ""))
	var free := _shuffled(Content.HOMES.filter(func(h): return not taken.has(h.id)))
	var out := []
	for p in players:
		if free.is_empty():
			free = _shuffled(Content.HOMES)
		var k := 0
		while free[k].id == p.home.get("id", "") and k < free.size() - 1:
			k += 1
		var h: Dictionary = free.pop_at(k)
		# Homes keep their prices and perks but change their names with the story
		if not story.homes.is_empty():
			var other: Array = story.homes[Content.HOMES.find(h)]
			h = h.merged({"name": other[0], "note": other[1]}, true)
		out.append(h)
	return out

## What buying would cost after selling the current home.
func move_cost(p: Dictionary, h: Dictionary) -> int:
	return home_value(h) - home_value(p.home)

func can_move(p: Dictionary, h: Dictionary) -> bool:
	return move_cost(p, h) <= p.money

## h may be empty, which means sell up and rent.
func move_home(p: Dictionary, h: Dictionary) -> void:
	var gain: int = home_value(p.home) - p.home_cost
	if not p.home.is_empty() and gain >= 4:
		note(p, "sold the %s for a tidy profit" % p.home.name, 3)
	p.money -= move_cost(p, h)
	p.home = h
	p.home_cost = home_value(h)
	if not h.is_empty():
		note(p, "moved into the " + h.name, 3)

## scores: higher is better, one per player. Returns the prize for each.
func party_prizes(scores: Array) -> Array:
	var out := []
	for i in players.size():
		var place := scores.filter(func(s): return s > scores[i]).size()
		var fx: Dictionary = [{"joy": 3, "energy": 1}, {"joy": 2}, {"joy": 1}][mini(place, 2)]
		if scores[i] <= 0.0:
			fx = {"joy": 1}
		apply(players[i], fx)
		out.append(fx)
	return out

func note(p: Dictionary, text: String, weight := 2) -> void:
	if text != "":
		p.log.append({"stage": stage(), "text": Stories.an(text), "w": weight})

func apply(p: Dictionary, fx: Dictionary) -> void:
	for k in fx:
		if k == "energy":
			p.energy = clampi(p.energy + fx[k], 0, MAX_ENERGY)
		elif k == "money":
			p.money += fx[k]          # debt is allowed, and it costs joy
		else:
			p[k] = maxi(p[k] + fx[k], 0)

# --- planning -------------------------------------------------------------

func spin(p: Dictionary) -> Array:
	var a := rng.randi_range(1, 6)
	var b := rng.randi_range(1, 5)
	if b >= a:
		b += 1
	p.spin = [a, b]
	p.pick = a
	return p.spin

func pick_cost(p: Dictionary, n: int) -> int:
	return mini(absi(n - p.spin[0]), absi(n - p.spin[1]))

func can_pick(p: Dictionary, n: int) -> bool:
	return n >= 1 and n <= 7 and pick_cost(p, n) <= p.energy

func target(p: Dictionary, n: int) -> int:
	return mini(p.pos + n, (region_now() + 1) * SPACES_PER_STAGE - 1)

# --- resolving a round ------------------------------------------------------

## Applies time split and movement for everyone at once.
func resolve_plans() -> void:
	for p in players:
		var s: Array = p.split
		p.energy -= pick_cost(p, p.pick)
		var before := level(p)
		apply(p, {"money": wage(p, s[0]) - living(p), "bonds": CURVE[s[1]] - DRIFT,
			"health": CURVE[s[2]] - WEAR[stage()], "joy": CURVE[s[3]] - DRIFT, "xp": s[0]})
		apply(p, p.career.fx)
		apply(p, p.home.get("fx", {}))
		apply(p, {"energy": 1 if s[2] > 0 else 0})
		if stage() == 0:
			p.young_health += s[2]
		if stage() == 3:
			p.retire_work += s[0]
		if p.money < 0:
			p.joy = maxi(p.joy - 2, 0)
		if p.health <= 3:
			p.joy = maxi(p.joy - 1, 0)
			p.energy = maxi(p.energy - 1, 0)
		var was: int = p.pos
		p.pos = target(p, p.pick)
		var t: String = board[p.pos]
		if was != p.pos:
			p.landed[t] = p.landed.get(t, 0) + 1
			if t == hoods[region_now()].type:
				apply(p, hoods[region_now()].fx)
			if t == "gate":
				apply(p, {"joy": 4, "energy": 1})
		_learned(p, before)

## One personal card (or an empty dictionary) per player.
func draw_cards() -> Array:
	var out := []
	for p in players:
		cur = p
		var card := {}
		for d in p.due:
			if d.round <= round_no:
				card = _by_id[d.id]
				p.due.erase(d)
				break
		var t: String = board[p.pos]
		if card.is_empty():
			if t == "job":
				card = _job_card(p)
			elif t == "work" and is_quest():
				card = _fight_card(p)
			elif t in ["work", "people", "fun", "health", "money"]:
				card = _draw_event(t)
			elif t in ["family", "wow"]:
				card = stop_card(p, t)
		out.append(card)
	return out

## Which ages of card suit this moment.
func _ages() -> Array:
	return [stage(), stage()]

## A card of this type that suits the chapter, least seen first.
func _draw_event(type: String) -> Dictionary:
	var age := _ages()
	var pool := _events.filter(func(e): return e.type == type and e.lo <= age[1] and e.hi >= age[0])
	var least := 999999
	var best := []
	for e in pool:
		var n: int = cur.seen.get(e.id, 0) * 10 + _used.get(e.id, 0)
		if n < least:
			least = n
			best = []
		if n == least:
			best.append(e)
	var e: Dictionary = best[rng.randi_range(0, best.size() - 1)]
	_used[e.id] = _used.get(e.id, 0) + 1
	cur.seen[e.id] = cur.seen.get(e.id, 0) + 1
	return e

## The card for a stop sign where everybody does the same thing, or nothing for this player.
func stop_card(p: Dictionary, t: String) -> Dictionary:
	cur = p
	var w: Array = story.cards.get("full" if t == "family" and p.kids >= 6 else t, [])
	match t:
		"grad":
			var offers := graduation_offers(p)
			if not offers.is_empty():
				if not p.studied:
					w = story.cards.grad_work if not _grown_up() else ["Stay or Go?", Stories.word("stay_or_go"), "%s it is, then."]
				return _e(t, t, 0, 3, w[0], w[1].format({"g": school_gift()}), offers.map(func(c): return _class_choice(c, w[2], "grad")))
			if not is_quest():     # already at work: a review instead, when the game is long enough
				return stop_card(p, "promote") if lands > 1 else {}
			w = story.cards.grad_work
			return _e(t, t, 0, 3, w[0], w[1], [_ch(w[3], {"xp": 6}, w[4], w[5]), _ch(w[6], {"joy": 5, "health": 3}, w[7], w[8])])
		"promote":
			return _e(t, t, 0, 3, w[0], w[1], promotions(p).map(func(c): return _class_choice(c, w[2], "promote")) + [
				_ch(w[3], {"xp": 5, "health": 3} if is_quest() else {"joy": 5, "health": 3}, w[4], w[5])])
		"wedding":
			return _e(t, t, 0, 3, w[0], w[1], [
				_ch(w[2], {"bonds": 6, "joy": 3, "money": -4}, w[3], w[4], {"do": "marry"}), _ch(w[5], {"joy": 4, "money": 5}, w[6], w[7])])
		"family":
			if p.kids >= 6:
				return _e(t, t, 0, 3, w[0], w[1], [_ch(w[2], {"bonds": 6, "money": -2}, w[3], w[4]), _ch(w[5], {"joy": 4, "health": 1}, w[6], w[7])])
			return _e(t, t, 0, 3, w[0], w[1], [
				_ch(w[2], {"bonds": 3, "joy": 2, "money": -3}, w[3], w[4], {"do": "kid"}), _ch(w[5], {"joy": 4}, w[6], w[7])])
		"wow":
			if _wow.is_empty():
				_wow = _shuffled(range(story.wow.size()))
			var c: Array = story.wow[_wow.pop_back()]
			return _e("wow", "wow", 0, 3, c[0], c[1], [c[2], c[3]])
		"cross":
			# Everybody gets the same stop, so the card follows the place
			if _rests.is_empty():
				_rests = _shuffled(range(story.rests.size())) if lands > 1 else [0]
			return story.rests[_rests[_stop_at(p) % _rests.size()]]
	return {}

## The region whose stop sign p is at.
func _stop_at(_p: Dictionary) -> int:
	return region_now() - 1

func _class_choice(c: Dictionary, out: String, what: String) -> Dictionary:
	return _ch("%s, pay %d" % [c.name, c.pay], c.fx, Stories.an(out % c.name), "", {"do": what, "career": c, "hint": SKILLS.get(c.get("skill", ""), "")})

## Adventures meet a monster here. It gets tougher along the way, and so do you.
func _fight_card(p: Dictionary) -> Dictionary:
	var s := stage()
	var f: Array = story.foes[s][rng.randi_range(0, 3)]
	var hit: Array = story.fight[0]
	var out: Array = story.fight[1][rng.randi_range(0, 2)]
	var named := func(x): return x.format({"f": f[0]})
	return _e("fight", "work", 0, 3, f[0], f[1], [
		_ch(hit[0], {"money": 7 + s * 2 + (2 if skill(p) == "fight" else 0), "fame": 1, "xp": 3}, hit[1], named.call(hit[2]),
			{"odds": 0.55 + (rank(p) - 1 - s) * 0.05 + (0.2 if skill(p) == "fight" else 0.0), "fail": {"health": -3, "xp": 2}, "fail_out": hit[3], "fail_recap": named.call(hit[4])}),
		_ch(out[0], out[3], out[1], named.call(out[2]))]).merged({"foe": f[2]})

func _ch(label: String, fx: Dictionary, out: String, recap_text: String, extra := {}) -> Dictionary:
	return Content._c(label, fx, out, recap_text, extra)

func _e(id: String, type: String, lo: int, hi: int, title: String, text: String, choices: Array) -> Dictionary:
	return Content._e(id, type, lo, hi, title, text, choices)

## What the job space offers this round: a career, or in an adventure a quest with a prize.
func _new_listing() -> void:
	if story.has("quests"):
		var q: Dictionary = story.quests[rng.randi_range(0, story.quests.size() - 1)]
		while q.id == listing.get("id", ""):
			q = story.quests[rng.randi_range(0, story.quests.size() - 1)]
		var prize: Dictionary = q.prize.duplicate()
		if prize.has("money"):
			prize.money += stage() * 2
		listing = q.merged({"prize": prize}, true)
		return
	var pool: Array = story.careers.filter(func(c): return c.stage <= stage() and c.id != listing.get("id", ""))
	listing = pool[rng.randi_range(0, pool.size() - 1)]

func _job_card(p: Dictionary) -> Dictionary:
	if story.has("quests"):
		return Content._e("job", "job", 0, 3, listing.name, listing.note, [
			Content._c("Take the %s" % ("mission" if story_id == "space" else "quest"), {}, "You put your name down.", "", {"apply": true, "prize": listing.prize}),
			Content._c(story.words.train, {"xp": 3, "money": 3}, "You feel sharper already.", "")])
	var stay := Content._c("Ace an exam" if p.career.id == "student" else "Impress your boss", {"xp": 3, "money": 3}, "Noted, in a good way.", "")
	if listing.id == p.career.id:
		return Content._e("job", "job", 0, 3, "Your Own Job, Advertised", "They're hiring a %s. That's your job. Awkward." % listing.name, [
			stay, Content._c("Ask for a raise", {"money": 6}, "They panic and pay.", "got a raise by finding their own job in the listings")])
	return Content._e("job", "job", 0, 3, "Wanted: " + listing.name, listing.note + " Base pay %d." % listing.pay, [
		Content._c("Apply", {}, "Application sent.", "", {"apply": true}), stay])

func odds(p: Dictionary, choice: Dictionary) -> float:
	if not choice.has("odds"):
		return 1.0
	var o := clampf(choice.odds + (p.health - 12) * 0.01 / lands, 0.2, 0.9)
	return minf(o + 0.12, 0.95) if skill(p) == "luck" else o

## Old choices return years later, and years are longer in a long game.
func _patience() -> float:
	return pow(lands, 0.5)

func decide(p: Dictionary, card: Dictionary, idx: int) -> Dictionary:
	cur = p
	var c: Dictionary = card.choices[idx]
	if c.get("apply", false):
		return _applied(p, c)
	match c.get("do", ""):
		"buy":
			move_home(p, c.home)
			return {"out": c.out, "fx": c.fx, "ok": true}
		"grad":
			graduate(p, c.career)
			return {"out": c.out, "fx": {}, "ok": true}
		"promote":
			var was_id: String = p.career.id
			p.career = c.career
			if c.career.id != was_id:
				p.careers_held.append(c.career.id)
			p.promos = p.promos + 1 if c.career.id == was_id or is_quest() else 0
			note(p, "became a " + c.career.name, 5)
			return {"out": c.out, "fx": {}, "ok": true}
	var was := level(p)
	var r := choose(p, card, idx)
	r.fx = r.fx.duplicate()
	var more := {}
	match skill(p):
		"guard":
			if not r.ok:
				for k in r.fx:
					if r.fx[k] < 0:
						more[k] = -r.fx[k] / 2
		"purse":
			if r.fx.get("money", 0) > 0:
				more["money"] = 2
		"charm":
			if r.fx.get("joy", 0) > 0 or r.fx.get("bonds", 0) > 0:
				more["bonds"] = 1
	apply(p, more)
	for k in more:
		r.fx[k] = r.fx.get(k, 0) + more[k]
	match c.get("do", ""):
		"kid": p.kids += 1
		"marry":
			p.married = true
			for q in players:
				if q != p:
					q.money -= 2
					p.money += 2
			r.fx.money += 2 * (players.size() - 1)
		"race":
			players[c.rival].money += -7 if r.ok else 4
	if card.id == "p_kid" and idx == 0:
		p.kids += 1
	elif card.id == "l_wedding" and idx == 0:
		p.married = true
	if is_quest():
		p.xp += 4 if skill(p) == "focus" else 2
		_learned(p, was)
	return r

## In Party mode everyone who applied is compared once all the cards are played.
func _applied(_p: Dictionary, c: Dictionary) -> Dictionary:
	return {"out": c.out, "fx": {}, "ok": true, "applied": true}

## Returns {out, fx, ok}
func choose(p: Dictionary, card: Dictionary, idx: int) -> Dictionary:
	var c: Dictionary = card.choices[idx]
	var ok := rng.randf() < odds(p, c)
	var fx: Dictionary = c.fx if ok else c.fail
	apply(p, fx)
	var big: bool = card.type == "later" or c.has("later") or not ok
	note(p, c.recap if ok else c.fail_recap, 4 if big else 2)
	if ok and c.has("later"):
		p.due.append({"id": c.later, "round": round_no + int(rng.randi_range(c.wait[0], c.wait[1]) * _patience())})
	return {"out": c.out if ok else c.fail_out, "fx": fx, "ok": ok}

## Fame helps when several people want the same thing.
func renown(p: Dictionary) -> int:
	return int(p.fame / (3.0 * lands))

## Everyone who applied for the listing this round competes for it. With
## mini-game scores, finishing order replaces the dice.
func resolve_job(applicants: Array, scores := []) -> Dictionary:
	if applicants.is_empty():
		return {}
	var best := {}
	var top := -1
	var lines := []
	for i in applicants.size():
		var p: Dictionary = applicants[i]
		var die := rng.randi_range(1, 6)
		if not scores.is_empty():
			die = [6, 3, 1][mini(scores.filter(func(s): return s > scores[i]).size(), 2)]
		var total: int = die + rank(p) + renown(p)
		lines.append({"p": p, "die": die, "total": total})
		if total > top or (total == top and rng.randf() < 0.5):
			top = total
			best = p
	for p in applicants:
		if p == best and listing.has("prize"):
			var was := level(p)
			p.quests += 1
			apply(p, listing.prize)
			_learned(p, was)
			note(p, listing.recap, 3 if applicants.size() == 1 else 5)
		elif p == best:
			p.career = listing
			p.promos = 0
			p.xp = int(p.xp * 0.7)
			if not p.careers_held.has(listing.id):
				p.careers_held.append(listing.id)
			var beat := ""
			if applicants.size() > 1:
				beat = " and beat " + ", ".join(applicants.filter(func(q): return q != best).map(func(q): return q.name)) + " to the job"
			note(p, "became a " + listing.name + beat, 3 if beat == "" else 5)
		else:
			apply(p, {"xp": 1, "joy": 1})
			note(p, ("lost a job to " if not listing.has("prize") else "lost a quest to ") + best.name, 3)
	return {"winner": best, "lines": lines, "job": listing}

## Everybody on a Joint Venture space pulls in the closest player who is still free.
func draw_ventures() -> Array:
	var out := []
	var busy := []
	for p in players:
		if board[p.pos] != "partner" or busy.has(p.id):
			continue
		var others := players.filter(func(q): return q != p and not busy.has(q.id))
		if others.is_empty():
			break
		others.sort_custom(func(a, b): return absi(a.pos - p.pos) < absi(b.pos - p.pos))
		if _ventures.is_empty():
			_ventures = _shuffled(story.ventures)
		busy.append_array([p.id, others[0].id])
		out.append({"card": _ventures.pop_back(), "a": p, "b": others[0]})
	return out

func resolve_venture(v: Dictionary, a_in: bool, b_in: bool) -> Array:
	var res := []
	for side in [[v.a, v.b, a_in, b_in], [v.b, v.a, b_in, a_in]]:
		var fx: Dictionary = v.card.out
		if side[2]:
			fx = v.card.both if side[3] else v.card.alone
		apply(side[0], fx)
		if side[2] and side[3]:
			note(side[0], v.card.recap.format({"o": side[1].name}), 5)
		elif side[2]:
			note(side[0], "was left hanging by " + side[1].name, 4)
		res.append(fx)
	return res

func draw_vote() -> Dictionary:
	# The town picks on whoever has been in the news least.
	var pool := players.duplicate()
	pool.sort_custom(func(a, b): return a.get("voted", 0) < b.get("voted", 0) if a.get("voted", 0) != b.get("voted", 0) else a.fame < b.fame)
	var subject: Dictionary = pool[0]
	subject["voted"] = subject.get("voted", 0) + 1
	if _votes.is_empty():
		_votes = _shuffled(story.votes)
	return {"card": _votes.pop_back(), "subject": subject}

func resolve_vote(v: Dictionary, ballots: Array) -> Dictionary:
	var yes := ballots.count(0)
	var no := ballots.count(1)
	var tie := yes == no
	var side := (rng.randi_range(0, 1) if tie else (0 if yes > no else 1))
	var opt: Array = v.card.a if side == 0 else v.card.b
	apply(v.subject, opt[1])
	note(v.subject, opt[2], 4)
	return {"side": side, "tie": tie, "label": opt[0], "fx": opt[1]}

func ends_stage() -> bool:
	return round_no % ROUNDS_PER_STAGE == ROUNDS_PER_STAGE - 1

func end_round() -> void:
	for p in players:
		p.history.append({"money": p.money, "joy": p.joy, "bonds": p.bonds, "health": p.health, "fame": p.fame})
		if ends_stage():
			p.pos = (region_now() + 1) * SPACES_PER_STAGE - 1
			if region_now() == lands - 1 and p.young_health <= lands and _by_id.has("l_bill"):
				p.due.append({"id": "l_bill", "round": rounds() / 2 + rng.randi_range(0, 1)})
	round_no += 1
	if not is_over():
		_new_listing()

# --- scoring ----------------------------------------------------------------

## What a finished secret goal is worth.
func goal_points() -> int:
	return GOAL_POINTS * lands

func goal_text(goal: Dictionary) -> String:
	return goal.text.format({"t": goals[goal.id], "m": Stories.cash(goals[goal.id]), "b": Stories.cash(broke()), "r": lands})

func broke() -> int:
	return int(25 * pow(lands, 1.35) * (1.6 if is_quest() else 1.0))

## 0..1; exactly 1 means the goal is met.
func goal_progress(p: Dictionary) -> float:
	var T := goals
	match p.goal.id:
		"early":
			var m := clampf(worth(p) / float(T.early), 0, 1)
			if stage() < 3 and not is_over():
				return m * 0.9
			return m if p.retire_work <= lands else minf(m, 1.0) * 0.4
		"broke":
			var f := clampf(p.fame / float(T.broke), 0, 1)
			return f if worth(p) <= broke() else f * 0.5
		"mattress": return clampf(worth(p) / float(T.mattress), 0, 1)
		"table": return clampf(p.bonds / float(T.table), 0, 1)
		"ox": return clampf(p.health / float(T.ox), 0, 1)
		"laugh": return clampf(p.joy / float(T.laugh), 0, 1)
		"hats" when is_quest(): return clampf(p.quests / float(T.hats), 0, 1)
		"hats": return clampf(p.careers_held.size() / float(T.hats), 0, 1)
		"loyal" when is_quest(): return clampf(level(p) / float(T.loyal), 0, 1)
		"loyal":
			if p.careers_held.size() > 1:
				return 0.0
			return clampf(p.xp / float(_need[T.loyal - 1]), 0, 1)
		"level": return clampf(mini(p.joy, mini(p.bonds, p.health)) / float(T.level), 0, 1)
		"story": return clampf(p.landed.get("fun", 0) / float(T.story), 0, 1)
	return 0.0

func score(p: Dictionary) -> Dictionary:
	var g := goal_progress(p)
	var s := {
		"Money": int(floor(worth(p) / 2.0)), "Joy": p.joy, "Bonds": p.bonds, "Health": p.health, "Fame": p.fame * 2,
		"Goal": goal_points() if g >= 1.0 else int(floor(g * goal_points() * 0.4)),
	}
	s["Balance"] = mini(s["Money"], mini(p.joy, mini(p.bonds, p.health)))
	var total := 0
	for k in s:
		total += s[k]
	s["total"] = total
	return s

func title_for(p: Dictionary) -> String:
	var best := ""
	var top := -99.0
	var words := {"money": "Comfortable", "joy": "Unstoppable", "bonds": "Beloved", "health": "Indestructible", "fame": "Notorious"}
	var scale := {"money": 0.4 / lands, "joy": 1.0, "bonds": 1.0, "health": 1.1, "fame": 2.4}
	for k in words:
		if p[k] * scale[k] > top:
			top = p[k] * scale[k]
			best = words[k]
	return "The %s %s" % [best, p.career.name]

func recap_open(s: int) -> String:
	return story.recap[s]

## A short life story: the two or three weightiest moments of every stage.
func recap(p: Dictionary, per_stage := 3) -> Array:
	return recap_parts(p, per_stage).map(func(q):
		var bits: Array = q[1]
		var line: String = q[0].format({"n": p.name}) + (bits[0] if bits.size() == 1 else ", ".join(bits.slice(0, -1)) + " and " + bits[-1])
		return line.trim_suffix(".") + ".")

## For every stage of life: how the sentence opens, and what happened.
func recap_parts(p: Dictionary, per_stage := 3) -> Array:
	var out := []
	var told := {}      # never tell the same joke twice
	for s in 4:
		var items: Array = p.log.filter(func(l): return l.stage == s and not told.has(l.text))
		var idx := range(items.size())
		idx.sort_custom(func(a, b): return items[a].w > items[b].w if items[a].w != items[b].w else a < b)
		idx = idx.slice(0, per_stage)
		idx.sort()
		var bits := []
		for i in idx:
			if not bits.has(items[i].text):
				bits.append(items[i].text)
				told[items[i].text] = true
		if bits.is_empty():
			bits = ["mostly minded the garden"]
		out.append([recap_open(s), bits])
	return out

func rival(p: Dictionary) -> Dictionary:
	var others := players.filter(func(q): return q != p)
	others.sort_custom(func(a, b): return score(a).total > score(b).total)
	return others[0]

# --- saving ------------------------------------------------------------------------------------------

func _kept() -> Array:
	return ["story_id", "lands", "players", "board", "hoods", "round_no", "listing", "home_prices", "opened", "_used", "_wow", "_rests", "_ventures", "_votes"]

func save() -> Dictionary:
	var d := {"seed": rng.seed, "state": rng.state}
	for k in _kept():
		d[k] = get(k)
	return d

func restore(d: Dictionary) -> void:
	for k in _kept():
		set(k, d.get(k, get(k)))
	_learn()
	rng.seed = d.seed
	rng.state = d.state
	cur = players[0]
