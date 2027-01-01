extends Translation
## Shows the app in another language. Everything inside the games stays English: rules, saved games and
## messages between computers. Godot asks here whenever a text is about to be drawn, so friends in one
## room can each read their own language.
##
## lang/<code>.txt holds the texts: an English line, its translation, an empty line. %s and %d stand for
## anything that gets filled in, and are translated too where possible. A translation that needs
## them in another order says {1}, {2}. A text that isn't in the file stays English.
const LIST := [["en", "English"], ["es", "Español"], ["fil", "Filipino"]]
static var code := "en"
static var missing = null             # a dictionary, in tests: every text nobody translated
static var names := {}                # players, never translated
static var _now: Translation
var _exact := {}
var _shapes := []                     # [RegEx, translation, letters that are always there]
var _known := {}                      # what was asked before
var _word := RegEx.create_from_string("[A-Za-z]{2}")
var _sum := RegEx.create_from_string("[0-9]+(cr|g|k|xp)\\b")      # amounts read the same everywhere
var _lock := Mutex.new()              # boards are built beside the game

static func device_code() -> String:
	var l := OS.get_locale_language()
	return "fil" if l == "tl" else (l if l in ["es", "fil"] else "en")

static func use(which: String) -> void:
	if which == code and (_now != null or which == "en"):
		return
	code = which
	if _now:
		TranslationServer.remove_translation(_now)
		_now = null
	if which != "en":
		_now = load("res://scripts/lang.gd").new()
		_now.locale = which
		_now._read("res://lang/%s.txt" % which)
		TranslationServer.add_translation(_now)
	TranslationServer.set_locale(which)

## What the settings ask for; "" is the language of the device.
static func follow(wish: String) -> void:
	use(wish if LIST.any(func(l): return l[0] == wish) else device_code())

## Names of people stay as they are, even if they are also a word.
static func keep(who: Array) -> void:
	for n in who:
		if not names.has(n):
			names[n] = true
			if _now:
				_now._known.erase(n)

## A word of the app that somebody could also be called, like Joy.
static func word(text: String) -> String:
	return text if _now == null else _now._exact.get(text, text)

## For text that is painted by hand or read aloud.
static func t(text: String) -> String:
	return text if _now == null else _now._find(text)

## A sentence of a life story: how it opens, with {n} for the name, and what happened.
static func tale(name: String, part) -> String:
	if part is String:      # from a scrapbook written before there were languages
		return t(part)
	var bits: Array = part[1].map(t)
	var line: String = t(part[0]).format({"n": name}) + bits[0]
	if bits.size() > 1:
		var last: String = bits[-1]
		var both: String = {"es": " e " if last.to_lower().begins_with("i") or last.to_lower().begins_with("hi") else " y ", "fil": " at "}.get(code, " and ")
		line = t(part[0]).format({"n": name}) + ", ".join(bits.slice(0, -1)) + both + last
	return line.trim_suffix(".") + "."

func _read(path: String) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var i := 0
	while i + 1 < lines.size():
		if lines[i].strip_edges() == "" or lines[i].begins_with("##"):
			i += 1
			continue
		var from := lines[i].replace("\\n", "\n")
		var to := lines[i + 1].replace("\\n", "\n")
		i += 2
		_exact[from] = to
		if "%" in from or "{" in from:
			_shape(from, to)
	_shapes.sort_custom(func(a, b): return a[2] > b[2])      # the most particular first

func _shape(from: String, to: String) -> void:
	var find := RegEx.create_from_string("%[sd]|%%|\\{\\w+\\}")
	var out := "^"
	var at := 0
	var spots := []
	var sure := 0
	for m in find.search_all(from):
		var fixed := from.substr(at, m.get_start() - at)
		sure += fixed.length()
		out += _plain(fixed)
		at = m.get_end()
		if m.get_string() == "%%":
			out += "%"
			continue
		if m.get_string() == "%s" and fixed.ends_with(" a ") or m.get_string() == "%s" and fixed == "a ":      # "a" becomes "an" before some words
			out = out.trim_suffix(" ") + "n? "
		spots.append(m.get_string())
		out += "([+-]?\\d+)" if m.get_string() == "%d" else "(.+?)"
	sure += from.length() - at
	out += _plain(from.substr(at)) + "$"
	# In the translation, every spot becomes {1}, {2}, ...
	var n := 0
	if "%s" in to or "%d" in to:
		while true:
			var m := RegEx.create_from_string("%[sd]").search(to)
			if m == null:
				break
			n += 1
			to = to.substr(0, m.get_start()) + "{%d}" % n + to.substr(m.get_end())
	for k in spots.size():
		if spots[k].begins_with("{"):
			to = to.replace(spots[k], "{%d}" % (k + 1))
	_shapes.append([RegEx.create_from_string(out), to.replace("%%", "%"), sure])

func _plain(s: String) -> String:
	for c in "\\.+*?()[]{}|^$":
		s = s.replace(c, "\\" + c)
	return s

func _get_message(text: StringName, _context: StringName) -> StringName:
	return StringName(_find(text))

func _find(text: String) -> String:
	_lock.lock()
	if not _known.has(text):
		if _known.size() > 4000:
			_known.clear()
		var out = _look(text, 0)
		if out == null and missing is Dictionary and _has_words(text):
			missing[text] = true
		_known[text] = text if out == null else out
	var said: String = _known[text]
	_lock.unlock()
	return said

func _has_words(text: String) -> bool:
	return not names.has(text) and _word.search(_sum.sub(text, "", true)) != null

## Null if nothing of it is known.
func _look(text: String, deep: int):
	if names.has(text):
		return null
	if _exact.has(text):
		return _exact[text]
	if deep > 4 or not _has_words(text):
		return null
	for s in _shapes:
		var m: RegExMatch = s[0].search(text)
		if m == null:
			continue
		var out: String = s[1]
		var fine := true
		var odd := []
		for k in range(1, m.get_group_count() + 1):
			var part := m.get_string(k)
			var told = _look(part, deep + 1)
			if told == null and _has_words(part):
				if s[2] < 12:      # little but spots: only if all of it makes sense
					fine = false
					break
				odd.append(part)
			out = out.replace("{%d}" % k, part if told == null else told)
		if fine:
			if missing is Dictionary:
				for q in odd:
					missing[q] = true
			return out
	# Pieces put together: lines, sentences, lists
	for cut in ["\n", "  ", ": ", ", "]:
		if cut in text:
			var bits := Array(text.split(cut))
			var told := bits.map(func(b): return _look(b, deep + 1))
			if range(bits.size()).all(func(i): return told[i] != null or not _has_words(bits[i])):
				return cut.join(range(bits.size()).map(func(i): return bits[i] if told[i] == null else told[i]))
	for m in RegEx.create_from_string("[.!?] ").search_all(text):
		var head := text.substr(0, m.get_start() + 1)
		var first = _look(head, deep + 1) if _exact.has(head) or deep < 2 else null
		if first != null:
			var rest := text.substr(m.get_end())
			var second = _look(rest, deep + 1)
			if second != null or not _has_words(rest):
				return first + " " + (rest if second == null else second)
	if text.length() > 2 and text[-1] in ".!:":
		var bare = _look(text.left(-1), deep + 1)
		if bare != null:
			return bare + text[-1]
	return null
