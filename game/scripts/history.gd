extends RefCounted
## Every finished game on this device: who played, who won and what happened. Kept only here, never sent anywhere.
const MOST := 300
static var path := "user://history.save"      # tests use their own, or none
static var _games = null

static func all() -> Array:
	if _games == null:
		_games = []
		if path != "" and FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			var d = f.get_var() if f else null
			if d is Array:
				_games = d.filter(func(q): return q is Dictionary and q.get("players") is Array and not q.players.is_empty())
	return _games

## g: {key, game, when, mode, story, players: [{name, who, bot, mine, score, won, title, tale}]}, best player first.
## The same game is kept once, even if somebody came back to its last screen.
static func add(g: Dictionary) -> void:
	if path == "" or all().any(func(q): return q.get("key") == g.key):
		return
	_games.push_front(g)
	_games = _games.slice(0, MOST)
	_save()

static func clear() -> void:
	_games = []
	_save()

static func _save() -> void:
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_var(_games)

## Everybody who ever played here, most wins first: {name, games, wins, who, last}. `who` is the character they pick most.
static func people() -> Array:
	var by := {}
	for q in all():
		for p in q.players:
			if p.get("bot", false):
				continue
			var key: String = p.name.to_lower()
			if not by.has(key):
				by[key] = {"name": p.name, "games": 0, "wins": 0, "faces": {}, "last": q.when}
			by[key].games += 1
			by[key].wins += 1 if p.won else 0
			by[key].faces[p.who] = by[key].faces.get(p.who, 0) + 1
	var out := by.values()
	for p in out:
		var best: Array = p.faces.keys()[0]
		for f in p.faces:
			if p.faces[f] > p.faces[best]:
				best = f
		p.who = best
	out.sort_custom(func(a, b): return a.wins > b.wins if a.wins != b.wins else a.games > b.games)
	return out
