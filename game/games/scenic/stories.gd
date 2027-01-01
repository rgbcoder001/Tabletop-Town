extends RefCounted
## What a game is about. A style (themes.gd) changes how things look; a story
## changes the spaces, the cards, the careers and the landscape.
##   life    childhood, work, family, retirement
##   fantasy classes, levels, monsters and a journey to the last castle
##   space   a star crew, from cadet to captain
## The cards themselves are in cards_life.gd, cards_fantasy.gd and cards_space.gd.
const Content := preload("res://games/scenic/content.gd")
const SceneArt := preload("res://scripts/scene_art.gd")
const ORDER := ["life", "fantasy", "space"]
const LENGTHS := [15, 30, 60, 120]         # minutes; the board doubles each time

static var id := ""
static var cur: Dictionary = {}
static var spaces: Dictionary = Content.SPACES      # type -> name, hint, color, icon
static var _made := {}

## party adds or replaces what Party mode needs; see party_cards.gd.
static func use(which: String, party := false) -> void:
	var key := which + (" party" if party else "")
	if id == key:
		return
	id = key
	cur = of(which)
	if party:
		if not _made.has(key):
			var extra: Dictionary = load("res://games/scenic/party_cards.gd").of(which)
			var all := cur.merged(extra, true)
			all.words = cur.words.merged(extra.words, true)
			all.spaces = cur.spaces.duplicate(true)
			for t in extra.spaces:
				all.spaces[t] = all.spaces.get(t, {}).merged(extra.spaces[t], true)
			_made[key] = all
		cur = _made[key]
	spaces = {}
	for t in BASE:
		spaces[t] = Content.SPACES.get(t, {}).merged(BASE[t], true).merged(cur.spaces.get(t, {}), true)
		SceneArt.tints[t] = spaces[t].get("color", Color("7f9bff"))

static func of(which: String) -> Dictionary:
	if not _made.has(which):
		_made[which] = load("res://games/scenic/cards_%s.gd" % which).story()
	return _made[which]

## Icon and name for every type a board can hold.
const BASE := {
	"job": {"icon": "job"}, "work": {"icon": "work"}, "people": {"icon": "people"}, "fun": {"icon": "fun"}, "health": {"icon": "health"},
	"money": {"icon": "money"}, "partner": {"icon": "partner"}, "payday": {"icon": "payday"}, "home": {"icon": "home"}, "family": {"icon": "family"},
	"grad": {"icon": "grad"}, "wedding": {"icon": "wedding"}, "cross": {"icon": "cross"}, "wow": {"icon": "wow"}, "retire": {"icon": "retire"},
	"later": {"icon": "later"}, "gate": {"icon": "gate"},
	"school": {"name": "School Day", "hint": "Lessons, lunch and other trouble.", "color": Color("4f7cff"), "icon": "school"},
	"promote": {"name": "The Big Review", "hint": "Everybody stops here.", "color": Color("e0453a"), "icon": "promote"},
}

## An amount in this story's money.
static func cash(v: int) -> String:
	return ("-" if v < 0 else "") + String(cur.get("cash", "$%dk")) % absi(v)

static func word(k: String) -> String:
	return cur.words[k]

# --- the journey ------------------------------------------------------------------------------

## How many regions each chapter gets, by board size (1, 2, 4 or 8 lands of four regions).
const SPANS := {
	"life": {1: [1, 1, 1, 1], 2: [1, 1, 1, 2, 2, 1], 4: [2, 2, 3, 3, 3, 3], 8: [4, 4, 6, 6, 6, 6]},
	"quest": {1: [1, 1, 1, 1], 2: [1, 1, 2, 2, 1, 1], 4: [2, 2, 4, 4, 2, 2], 8: [4, 4, 8, 8, 4, 4]}}
## Region whose stop sign is graduation, the wedding and each promotion.
const MILES := {
	"life": {1: [0, 1, []], 2: [1, 2, [4]], 4: [3, 5, [8, 11]], 8: [7, 12, [10, 16, 21, 26]]},
	"quest": {1: [0, 2, [1]], 2: [0, 2, [3, 5]], 4: [1, 5, [7, 11]], 8: [3, 10, [15, 23]]}}

## What fills a long and a short road. Paydays are added at fixed places.
const BAGS := {
	"kid": [["fun", "fun", "fun", "people", "people", "people", "health", "health", "money", "money", "school"], ["school", "school", "money", "people", "fun"]],
	"start": [["fun", "fun", "fun", "people", "people", "people", "health", "health", "money", "money", "partner"], ["work", "job", "money", "people", "home"]],
	"coast": [["fun", "fun", "fun", "people", "people", "health", "health", "home", "family", "partner", "money"], ["work", "money", "job", "home", "partner"]],
	"family": [["family", "family", "family", "home", "home", "people", "people", "fun", "health", "money", "partner"], ["work", "work", "job", "money", "partner"]],
	"wow": [["fun", "fun", "people", "people", "health", "health", "home", "family", "work", "money", "partner"], ["wow", "wow", "wow", "wow", "wow", "fun"]]}

## Every region in order: {chapter, first, kid, lo, hi, stop, roads: [long, short]}.
static func journey(lands: int) -> Array:
	var kind: String = cur.kind
	var spans: Array = SPANS[kind][lands]
	var miles: Array = MILES[kind][lands]
	var names: Array = cur.chapters if lands > 1 else cur.chapters_short
	var out := []
	var total := lands * 4
	for c in spans.size():
		for k in spans[c]:
			var i := out.size()
			var kid: bool = kind == "life" and i <= miles[0]
			var tier := clampi(i * 4 / total, 0, 3)
			var age := [tier, tier]
			if kind == "life":
				age = [-1, -1] if kid else ([[0, 1], [2, 2], [3, 3]][c - 1] if lands == 1 else [c - 2, c - 2])
			var stop := "cross"
			if i == total - 1:
				stop = "retire"
			elif i == miles[0]:
				stop = "grad"
			elif i == miles[1]:
				stop = "wedding"
			elif i in miles[2]:
				stop = "promote"
			var bag: String = "kid" if kid else ("start" if i <= miles[0] else ["coast", "family", "wow"][(i - miles[0] - 1) % 3])
			var road := []
			for r in 2:
				var nm: String
				var note: String
				if lands == 1:
					nm = cur.first_roads[i][r][0]
					note = cur.first_roads[i][r][1]
				else:
					var pool: Array = cur.road_names[r]
					nm = ("Far " if i >= pool.size() else "") + String(pool[i % pool.size()])
					note = cur.road_notes["wow" if bag == "wow" else ("kid" if i <= miles[0] else bag)][r]
					if i == miles[0]:
						nm = cur.first_roads[0][r][0]
						note = cur.first_roads[0][r][1]
				road.append({"name": nm, "note": note, "bag": BAGS[bag][r], "pay": [4, 9] if r == 0 else ([5] if bag == "wow" else [1, 5])})
			out.append({"chapter": names[c], "first": k == 0, "kid": kid, "lo": age[0], "hi": age[1], "stop": stop, "roads": road, "wow": bag == "wow"})
	return out

## Party mode's journey has one road and, in a normal life, starts after school.
## The last quarter of the road is always the last quarter of life.
const PARTY_SPANS := {1: [1, 1, 1, 1], 2: [1, 1, 2, 1, 1, 2], 4: [2, 2, 4, 2, 2, 4], 8: [4, 4, 8, 4, 4, 8]}
const PARTY_MILES := {1: [0, 1, []], 2: [0, 2, [4]], 4: [1, 5, [7, 10]], 8: [3, 10, [7, 14, 19, 25]]}

## Every region in order: {chapter, first, stop}.
static func party_journey(lands: int) -> Array:
	var life: bool = cur.kind == "life"
	var spans: Array = PARTY_SPANS[lands] if life else SPANS.quest[lands]
	var miles: Array = PARTY_MILES[lands] if life else MILES.quest[lands]
	var names: Array = cur.chapters if lands > 1 else cur.chapters_short
	var out := []
	for c in spans.size():
		for k in spans[c]:
			var i := out.size()
			var stop := "retire" if i == lands * 4 - 1 else ("grad" if i == miles[0] else ("wedding" if i == miles[1] else ("promote" if i in miles[2] else "cross")))
			out.append({"chapter": names[c], "first": k == 0, "stop": stop})
	return out

## Region where players choose between studying and starting work.
static func study_at(lands: int) -> int:
	return MILES[cur.kind][lands][0]

## "became a Engineer" -> "became an Engineer". Only looks at names, which start with a capital.
static func an(text: String) -> String:
	var re := RegEx.create_from_string("\\ba (?=[AEIO])")
	return re.sub(text, "an ", true)
