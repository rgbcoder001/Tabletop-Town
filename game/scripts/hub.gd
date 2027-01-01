extends "res://scripts/table.gd"
## The first screen: every game in the app. Also where an online room goes to pick its next game.
var covers := {}              # game id -> what is shown behind the menu while it is highlighted
var shown := ""

func _menu() -> void:
	step = ""
	_clear(panel)
	shade.visible = true
	_seats()
	_title(Games.APP, "Choose a game for the room" if net else "Choose a game")
	on_back = _lobby if net else Callable()
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_place(scroll, Rect2(40, 26, 1192, 262))
	var row := _hbox(16)
	scroll.add_child(row)
	var wide: float = maxf(430.0, minf(760.0, (1192.0 - (Games.list.size() - 1) * 16) / Games.list.size()))
	var first: Button
	for q in Games.list:
		var b := _tile(Rect2(0, 0, wide, 250), q.name, q.about, _open.bind(q.id))
		b.set_meta("game", q.id)
		b.reparent(row, false)
		b.custom_minimum_size = Vector2(wide, 248 * V)
		var v: Control = b.get_child(0)
		v.add_child(_spacer())
		if net == null and (q.saves + ["-online"]).any(func(s): return save_path != "" and FileAccess.file_exists(slot_of(q.id, s))):
			v.add_child(_label("You have a game to continue", 17, GOLD, true, true))
		v.add_child(_label("%d to %d players, %s" % [q.least, q.most, q.time], 17, CREAM, true, true))
		b.focus_entered.connect(_show.bind(q.id))
		b.mouse_entered.connect(_show.bind(q.id))
		if first == null or q.id == last_game:
			first = b
	var side := _vbox(10)
	for q in [["Back to the room", _lobby], ["Options", _options]] if net else [["Play online", _online], ["Scrapbook", _scrapbook], ["Options", _options], ["Quit", func(): get_tree().quit()]]:
		var b := _button(q[0], q[1])
		b.size_flags_vertical = SIZE_EXPAND_FILL
		side.add_child(b)
	_place(side, Rect2(1248, 30, 312, 250))
	_show(first.get_meta("game"))
	first.grab_focus()

func _open(id: String) -> void:
	last_game = id
	_save_settings()
	_go(id)

## The highlighted game's board fills the window behind the menu.
func _show(id: String) -> void:
	if shown == id and covers.get(id):
		return
	shown = id
	var path: String = Games.of(id).get("cover", "")
	if path != "" and not covers.has(id):
		covers[id] = load(path).new()
		covers[id].mouse_filter = MOUSE_FILTER_IGNORE
		holder.add_child(covers[id])
		if covers[id].has_signal("built"):
			covers[id].built.connect(func(): bg.visible = Duo.on())
		covers[id].size = view.size
		covers[id].open()
	for k in covers:
		covers[k].visible = k == id
	bg.visible = Duo.on() or not covers.has(id) or not covers[id].get("land")
	_resized()

func _backdrop() -> void:
	_show(shown if shown != "" else (last_game if Games.has(last_game) else Games.list[0].id))

func _resized() -> void:
	for k in covers:
		covers[k].size = view.size
		covers[k].fit(_open_sky())

func _use_theme(id: String) -> void:
	super(id)
	for k in covers:          # a board wears the style it was built in
		covers[k].queue_free()
	covers = {}
	if shown != "":
		var again := shown
		shown = ""
		_show(again)

## A game that somebody in this room was in the middle of, whichever it was.
func _peek_online() -> Dictionary:
	var best := {}
	var when := 0
	for q in Games.list:
		var d := read_online(q.id)
		if not d.is_empty() and FileAccess.get_modified_time(slot_of(q.id, "-online")) > when:
			when = FileAccess.get_modified_time(slot_of(q.id, "-online"))
			best = d
	return best

## Start, here, means choosing what to start.
func _start_online() -> void:
	_menu()

## The host came back with the room to pick another game.
func _arrive() -> void:
	if net.host:
		_seat_everybody()
		_menu()
	else:
		_lobby()
