extends SceneTree
## Lists every text of the app, or with a language after --, the ones its file lacks. Skips what only code sees.
const DATA := ["content", "party_cards", "cards_life", "cards_fantasy", "cards_space", "stories", "classic", "game"]
const QUIET := ["id", "icon", "art", "type", "kind", "world", "skill", "do", "scene", "tone", "shape", "pal", "look", "want", "key", "fx", "font", "mark"]
var out := {}

func take(x, key = "") -> void:
	if x is String or x is StringName:
		if str(key) in QUIET or out.has(str(x)) or RegEx.create_from_string("[A-Za-z]{2}").search(x) == null or str(x).begins_with("res://"):
			return
		if not " " in str(x) and str(x) == str(x).to_lower():
			return
		out[str(x)] = true
	elif x is Array:
		for q in x:
			take(q, key)
	elif x is Dictionary:
		for k in x:
			take(x[k], k)

func _initialize() -> void:
	for f in DATA:
		var s = load("res://games/scenic/%s.gd" % f)
		take(s.get_script_constant_map())
	var St = load("res://games/scenic/stories.gd")
	var P = load("res://games/scenic/party_cards.gd")
	for w in St.ORDER:
		take(St.of(w))
		take(P.of(w))
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and a[0] != "-":
		load("res://scripts/lang.gd").use(a[0])
		for k in out.keys():
			if load("res://scripts/lang.gd")._now._exact.has(k):
				out.erase(k)
	for k in out:
		print("T|", k.replace("\n", "\\n"))
	quit()
