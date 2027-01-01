extends Control
## The scrapbook: who won how often, and the life story of every finished game.
const History := preload("res://scripts/history.gd")
const Games := preload("res://scripts/games.gd")
const PAGES := ["Players", "Past games"]
var ui
var _page := 0
var _body: Control
var _open := 0            # which past game is shown

func _ready() -> void:
	name = "Scrapbook"
	ui._stretch(self)
	set_meta("modal", true)
	set_meta("back", _close)
	_build()

func turn(by: int) -> void:
	_page = posmod(_page + by, PAGES.size())
	_build()

func _close() -> void:
	queue_free()
	ui._menu()

func _build() -> void:
	ui._clear(self)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.12, 0.85)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ui._box(ui.PANEL, 16, 24))
	add_child(pc)
	ui._center(pc, 1400, minf(ui.H - 60, 1100))
	var v: VBoxContainer = ui._vbox(14)
	pc.add_child(v)
	var tabs: HBoxContainer = ui._hbox(8)
	v.add_child(tabs)
	var group := ButtonGroup.new()
	for i in PAGES.size():
		var b: Button = ui._tab(PAGES[i], group, i == _page, func():
			_page = i
			_build())
		b.set_meta("tab", i)
		tabs.add_child(b)
	_body = ui._vbox(10)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_body)
	var done: Button = ui._button("Done", _close, true)
	done.custom_minimum_size.y = 56
	v.add_child(done)
	for q in History.all():
		ui.Lang.keep(q.players.map(func(p): return p.name))
	if History.all().is_empty():
		_body.add_child(ui._spacer())
		var l: Label = ui._label("Finish a game and its stories are kept here.", 24, ui.SOFT, false, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_body.add_child(l)
		_body.add_child(ui._spacer())
		done.grab_focus()
	elif _page == 0:
		_people()
		done.grab_focus()
	else:
		_games()

func _roll(into: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	into.add_child(s)
	return s

func _people() -> void:
	var grid := GridContainer.new()
	grid.columns = 2 if ui.U > 1.1 else 3
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_roll(_body).add_child(grid)
	var list := History.people()
	for i in list.size():
		var p: Dictionary = list[i]
		var tint: Color = ui.COLORS[i % 8]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ui._box(ui.RAISED, 12, 14))
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(card)
		var row: HBoxContainer = ui._hbox(14)
		card.add_child(row)
		var face: Control = ui._mugshot(p.who, tint, "happy" if i == 0 else "calm")
		face.custom_minimum_size = Vector2(104, 112)
		row.add_child(face)
		var v: VBoxContainer = ui._vbox(2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(v)
		v.add_child(ui._label(p.name, 26, ui.CREAM, true))
		v.add_child(ui._label("%d won" % p.wins, 20, ui.GOLD, true))
		v.add_child(ui._label("%d played" % p.games, 17, ui.SOFT))
		v.add_child(ui._label("Favorite character: %s" % ui.Cast.ROWS[p.who[0]][0], 16, ui.SOFT, false, true))

func _games() -> void:
	var row: HBoxContainer = ui._hbox(18)
	row.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(row)
	var left := _roll(row)
	left.size_flags_stretch_ratio = 0.62
	var list: VBoxContainer = ui._vbox(8)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_child(list)
	var page := _roll(row)
	var group := ButtonGroup.new()
	_open = mini(_open, History.all().size() - 1)
	for i in History.all().size():
		var q: Dictionary = History.all()[i]
		var b: Button = ui._tab("", group, i == _open, func():
			_open = i
			_tell(page, q))
		b.custom_minimum_size.y = 84 * ui.U
		b.set_meta("past", i)
		var v: VBoxContainer = ui._vbox(0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		b.add_child(v)
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		v.add_child(ui._label(", ".join(q.players.map(func(p): return p.name)), 18, ui.CREAM, true))
		v.get_child(0).clip_text = true
		var what: Label = ui._label("%s, %s" % [q.story, _day(q.when)], 15, ui.SOFT)
		what.clip_text = true
		v.add_child(what)
		list.add_child(b)
		if i == _open:
			b.grab_focus()
	_tell(page, History.all()[_open])

func _day(when: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(when + Time.get_time_zone_from_system().bias * 60)
	return "%d-%02d-%02d" % [d.year, d.month, d.day]

func _tell(page: ScrollContainer, q: Dictionary) -> void:
	ui._clear(page)
	page.scroll_vertical = 0
	var v: VBoxContainer = ui._vbox(8)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	page.add_child(v)
	v.add_child(ui._label("%s, %s, %s" % [Games.of(q.game).get("name", q.game), q.mode, q.story], 17, ui.SOFT, false, true))
	for i in q.players.size():
		var p: Dictionary = q.players[i]
		var top: HBoxContainer = ui._hbox(12)
		v.add_child(top)
		var face: Control = ui._mugshot(p.who, ui.COLORS[i % 8], "happy" if p.won else "calm")
		face.custom_minimum_size = Vector2(76, 84)
		top.add_child(face)
		var who: VBoxContainer = ui._vbox(0)
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		top.add_child(who)
		who.add_child(ui._label(p.name, 24, ui.CREAM, true))
		who.add_child(ui._label(p.title, 16, ui.SOFT))
		top.add_child(ui._label(p.score, 30, ui.GOLD if p.won else ui.CREAM, true))
		for line in p.tale:
			v.add_child(ui._story_line(p.name, line, 17))
