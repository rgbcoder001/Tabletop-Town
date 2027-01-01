extends Control
## Quick words for friends in an online room: pick one, and everybody sees your character say it.
## They are only for show. They never reach the rules, and nobody's game waits for them.
const Pad := preload("res://scripts/pad.gd")
const Access := preload("res://scripts/access.gd")
const SAYS := [["Hello!", "happy"], ["Good luck!", "happy"], ["Nice one!", "happy"], ["Ha ha!", "happy"],
	["Wow!", "wow"], ["Oh no!", "sad"], ["Sorry!", "sad"], ["Thank you!", "happy"],
	["Your turn!", "calm"], ["One moment...", "calm"], ["I want a rematch!", "wow"], ["Good game!", "happy"]]
var ui
var _list: VBoxContainer
var _said := 0             # when we last said something, in ms

func _ready() -> void:
	name = "Talk"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 80
	_list = ui._vbox(8)
	_list.resized.connect(func(): _list.position = Vector2(1588 - _list.size.x, 112))      # tips are on the left
	add_child(_list)
	ui.net.reacted.connect(_heard)

## Opens the phrases. Pressing one sends it and closes them.
func open() -> void:
	if ui.net == null or ui.net.state != "in" or ui.has_node("Phrases") or ui.pad._raw():
		return
	var o: Array = ui._overlay(880, 360)
	o[0].name = "Phrases"
	o[1].add_child(ui._label("Say something", 28, ui.CREAM, true))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	o[1].add_child(grid)
	for i in SAYS.size():
		var b: Button = ui._button(SAYS[i][0], func():
			o[0].queue_free()
			send(i))
		b.set_meta("say", i)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 74)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(b)
		if i == 0:
			b.grab_focus.call_deferred()

func send(i: int) -> void:
	if Time.get_ticks_msec() - _said < 1200:
		return
	_said = Time.get_ticks_msec()
	ui.net.react(i)

func _heard(from: String, i: int) -> void:
	var who := {}
	if ui.g and from in ui.net.seats:      # whoever of theirs is playing now, else their first
		var theirs: Array = ui.g.players.filter(func(p): return ui.net.seats[p.id] == from)
		who = theirs[0]
		if "cur" in ui.g and ui.g.cur is Dictionary and theirs.has(ui.g.cur):
			who = ui.g.cur
	elif not ui.net.people.get(from, []).is_empty() and ui.net.people[from][0] is Dictionary:
		var p: Dictionary = ui.net.people[from][0]
		who = {"name": str(p.get("name", "")).left(14), "who": ui.Cast.tidy(p.get("who"), ui.People.SEATS[0]), "color": ui.COLORS[maxi(ui.net.online.find(from), 0) % 8]}
	if who.is_empty():
		return
	while _list.get_child_count() > 3:
		_list.get_child(0).free()
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = SIZE_SHRINK_END
	pc.mouse_filter = MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", ui._box(ui.PANEL, 14, 8, 3, who.color))
	var row: HBoxContainer = ui._hbox(12)
	pc.add_child(row)
	var face: Control = ui._mugshot(who.who, who.color, SAYS[i][1])
	face.custom_minimum_size = Vector2(72, 72)
	row.add_child(face)
	var v: VBoxContainer = ui._vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	v.add_child(ui._label(who.name, 16, who.color, true))
	v.add_child(ui._label(SAYS[i][0], 24, ui.CREAM, true))
	row.add_child(ui._vbox(0))
	_list.add_child(pc)
	ui.sfx.play("click")
	var t := pc.create_tween()
	if not Access.calm:
		pc.modulate.a = 0.0
		t.tween_property(pc, "modulate:a", 1.0, 0.2)
	t.tween_interval(4.0)
	t.tween_property(pc, "modulate:a", 0.0, 0.3)
	t.tween_callback(func():
		pc.queue_free()
		_list.reset_size.call_deferred())
