extends "res://games/scenic/game.gd"
## Classic mode: take turns, spin 1 to 10, drive, see what the space holds.
## Everything turns into money at the end and the biggest total wins.
## Set story_id and lands before setup: stories.gd says what the journey is about, and
## every extra land adds four more stretches of road.

## The road forks at the start and after every stop sign, then joins again at the next
## one. Each region has LONG spaces and a stop (numbered first), then come the short
## roads, SHORT spaces for each region.
const LONG := 13
const SHORT := 7
var roads: Array = []        # [region][0 long, 1 short]
var study_at := 0            # region where you choose to study or start work
var retired := 0
var turn := 0                # whose turn it is, so a saved game can go on
var _bonus := 1.0

func setup(configs: Array, seed_value: int) -> void:
	super.setup(configs, seed_value)
	for p in players:
		p.goal = {"id": "none", "name": "", "want": {}}
		p.merge({"retired": false, "road": 0, "forks": []})

func _starters() -> Array:
	return _shuffled(story.starters) if not story.starters.is_empty() else super._starters()

## Everything that follows from the story and the length.
func _learn() -> void:
	Stories.use(story_id)
	story = Stories.cur
	regions = Stories.journey(lands)
	roads = regions.map(func(r): return r.roads)
	study_at = Stories.study_at(lands)
	# Longer games take longer to rise through the ranks
	var stretch := pow(lands, 0.85) * (1.7 if is_quest() else 1.0)
	_need = RANK_XP.map(func(x): return x * stretch)
	_level_step = {1: 2.8, 2: 3.7, 4: 4.3, 8: 4.5}[lands]
	_price = pow(lands, 0.6)
	_bonus = lands
	_load_events()

func _make_board() -> void:
	board.clear()
	for r in regions:
		board.append_array(_stretch(r.roads[0], LONG))
		board.append(r.stop)
	for r in regions:
		board.append_array(_stretch(r.roads[1], SHORT))

func _stretch(road: Dictionary, n: int) -> Array:
	var bag := _shuffled(road.bag)
	return range(n).map(func(i): return "payday" if i in road.pay else bag.pop_back())

# --- finding the way --------------------------------------------------------------------------

## Spaces on the long roads and stops; the short roads come after these.
func trunk() -> int:
	return regions.size() * (LONG + 1)

func is_stop(idx: int) -> bool:
	return idx >= 0 and idx < trunk() and idx % (LONG + 1) == LONG

func finish() -> int:
	return trunk() - 1

func region(idx: int) -> int:
	return clampi(idx / (LONG + 1), 0, regions.size() - 1) if idx < trunk() else (idx - trunk()) / SHORT

func stage() -> int:
	return region(cur.get("pos", 0)) * 4 / regions.size()

## True when the next space depends on which road is chosen.
func at_fork(p: Dictionary) -> bool:
	return p.pos == -1 or is_stop(p.pos) and p.pos != finish()

## The region the road ahead belongs to.
func ahead(pos: int) -> int:
	return (pos + 1) / (LONG + 1) if pos < trunk() else region(pos)

func first_space(r: int, road: int) -> int:
	return r * (LONG + 1) if road == 0 else trunk() + r * SHORT

func road_spaces(r: int, road: int) -> Array:
	var a := first_space(r, road)
	return range(a, a + (LONG if road == 0 else SHORT))

func choose_road(p: Dictionary, road: int) -> void:
	p.road = road
	p.forks.append(road)
	var r := ahead(p.pos)
	if p.pos == -1 and r != study_at:
		start(p, story.novice)
	if r != study_at:
		p.log.append({"stage": r * 4 / regions.size(), "text": "took the " + roads[r][road].name, "w": 3 if regions[r].wow and road == 1 else 1})

func next_space(p: Dictionary, idx: int) -> int:
	if idx == -1 or is_stop(idx):
		return first_space(ahead(idx), p.road)
	if idx >= trunk() and (idx - trunk() + 1) % SHORT == 0:
		return region(idx) * (LONG + 1) + LONG
	return idx + 1

## Every space from here to the next stop sign.
func to_stop(p: Dictionary) -> Array:
	var out := []
	var i: int = p.pos
	while i != finish():
		i = next_space(p, i)
		out.append(i)
		if is_stop(i):
			break
	return out

## 0 at the start, 1 at the end, whichever roads were taken.
func progress(pos: int) -> float:
	if pos < 0:
		return 0.0
	var r := region(pos)
	var k := (pos % (LONG + 1) + 1.0) / (LONG + 1) if pos < trunk() else (pos - first_space(r, 1) + 1.0) / (SHORT + 1)
	return (r + k) / regions.size()

func is_over() -> bool:
	return retired >= players.size() and not players.is_empty()

# --- money, ranks and levels ----------------------------------------------------------------------

func home_value(h: Dictionary) -> int:
	return 0 if h.is_empty() else home_prices[h.id][3 if is_over() else stage()]

func apply(p: Dictionary, fx: Dictionary) -> void:
	var f := fx.duplicate()
	f.erase("energy")
	super.apply(p, f)

func salary(p: Dictionary) -> int:
	return p.career.pay * 2 + rank(p) * 2

func start(p: Dictionary, career: Dictionary) -> void:
	cur = p
	p.career = career
	p.studied = career.id == "student"
	if not career.id in ["student", "novice", "kid"]:
		p.careers_held = [career.id]
	if p.studied:
		note(p, "hit the books" if not is_quest() else "trained hard", 3)
	elif career.id != story.novice.id:
		note(p, "started out as a " + career.name, 3)

func spin_wheel() -> int:
	return rng.randi_range(1, 10)

## Spaces driven through, ending early at a stop sign.
func route(p: Dictionary, n: int) -> Array:
	return to_stop(p).slice(0, n)

## Call for every space entered. Returns what it paid, if anything.
func enter(p: Dictionary, idx: int) -> Dictionary:
	p.pos = idx
	cur = p
	if board[idx] != "payday":
		return {}
	var fx := {"money": salary(p)}
	for extra in [p.career.fx, p.home.get("fx", {})]:
		for k in extra:
			fx[k] = fx.get(k, 0) + extra[k]
	apply(p, fx)
	var was := level(p)
	p.xp += 3
	_learned(p, was)
	return fx

# --- cards ---------------------------------------------------------------------------------------

func _ages() -> Array:
	var r: Dictionary = regions[region(cur.pos)]
	return [r.lo, r.hi]

func _stop_at(p: Dictionary) -> int:
	return region(p.pos)

func _raises() -> int:
	return 99

func school_gift() -> int:
	return 12

func _patience() -> float:
	return 1.0

func _new_listing() -> void:
	if not is_quest():       # adventures have their own job cards
		super._new_listing()

func _applied(p: Dictionary, _c: Dictionary) -> Dictionary:
	resolve_job([p])
	return {"out": Stories.an("You got it! You're a %s now." % p.career.name), "fx": {}, "ok": true}

## The card for the space p stopped on. Choices may carry "do" for special rules.
func land(p: Dictionary) -> Dictionary:
	cur = p
	var t: String = board[p.pos]
	var w: Array = story.cards.get({"partner": "race"}.get(t, t), [])
	if t in ["work", "people", "fun", "health", "money", "school"] or t == "job" and is_quest():
		for d in p.due:
			if d.round <= round_no:
				p.due.erase(d)
				return _clean(_by_id[d.id])
		return _fight_card(p) if t == "work" and is_quest() else _clean(_draw_event(t))
	match t:
		"job":
			_new_listing()
			return _clean(_job_card(p))
		"payday":
			return _e(t, t, 0, 3, w[0], w[1], [_ch(w[2], {"money": 5}, w[3], w[4]), _ch(w[5], {"bonds": 4, "joy": 2}, w[6], w[7])])
		"home":
			return _home_card(p)
		"partner":
			var r := rival(p)
			var s := w.map(func(x): return x.format({"r": r.name}))
			return _e(t, t, 0, 3, s[0], s[1], [
				_ch(s[2], {"money": 7}, s[3], s[4], {"odds": 0.55, "fail": {"money": -4, "joy": 2}, "fail_out": s[5], "fail_recap": s[6], "do": "race", "rival": r.id}),
				_ch(s[7], {"bonds": 3, "joy": 1}, s[8], s[9])])
		"grad", "promote", "wedding", "cross", "family", "wow":
			return _clean(stop_card(p, t))
	retired += 0 if p.retired else 1
	var bonus := int([20, 12, 6, 0][clampi(retired - 1, 0, 3)] * _bonus)
	p.retired = true
	return _e("retire", "retire", 0, 3, w[0], "You're number %d to arrive%s %s" % [retired, ", which pays %s." % Stories.cash(bonus) if bonus > 0 else ". No rush, no prize.", w[1]], [
		_ch(w[2], {"joy": 6, "health": 4, "money": bonus}, w[3], w[4]), _ch(w[5], {"money": bonus + 9}, w[6], w[7])])

func _home_card(p: Dictionary) -> Dictionary:
	var h: Dictionary = home_offers()[p.id]
	var cost := move_cost(p, h)
	var perk := []
	for k in h.fx:
		perk.append("+%d %s every payday" % [h.fx[k], k])
	perk.append(h.trend)
	var ch := [_ch("Buy it" if can_move(p, h) else "Can't afford it", {"money": -cost}, "Boxes everywhere. It's yours.", "", {"do": "buy", "off": not can_move(p, h), "home": h}),
		_ch("Keep driving", {}, "Not today.", "")]
	if not p.home.is_empty():
		ch.append(_ch("Sell yours", {"money": home_value(p.home)}, "Sold. You travel light.", "", {"do": "buy", "home": {}}))
	return _e("home", "home", 0, 3, "For Sale: " + h.name, "%s %s, %s." % [h.note, Stories.cash(home_value(h)), ", ".join(perk)], ch)

## Energy only exists in Party mode.
func _clean(card: Dictionary) -> Dictionary:
	var c := card.duplicate(true)
	for ch in c.choices:
		ch.fx.erase("energy")
		if ch.has("fail"):
			ch.fail.erase("energy")
	return c

func score(p: Dictionary) -> Dictionary:
	var w: Dictionary = story.words
	var s := {w.cash: p.money, w.home: home_value(p.home), w.kin: p.kids * 8 + (8 if p.married else 0),
		"Joy": p.joy, "Bonds": p.bonds, "Health": p.health, "Fame": p.fame * 2}
	var total := 0
	for k in s:
		total += s[k]
	s["total"] = total
	return s

func recap_open(s: int) -> String:
	return story.recap[s]

func _kept() -> Array:
	return super._kept() + ["turn", "retired"]
