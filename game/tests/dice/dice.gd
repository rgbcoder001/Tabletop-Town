extends "res://scripts/table.gd"
## The sample game's screen. Menus, players, saving and online rooms all come from table.gd.
const Rules := preload("res://tests/dice/rules.gd")

func _id() -> String:
	return "dice"

func _new_game():
	return Rules.new()

func _progress() -> String:
	return "Turn %d" % (g.turn + 1)

func _help() -> void:
	var o := _overlay(600, 300)
	o[1].add_child(_label("Roll in turn. First to 15 wins.", 20, CREAM, false, true))
	o[1].add_child(_button("Got it", o[0].queue_free, true))

func _play() -> void:
	_use_theme(theme_id)
	step = ""
	while not g.is_over():
		_keep()
		var p: Dictionary = g.players[g.turn % g.players.size()]
		_clear(panel)
		_place(_label(", ".join(g.players.map(func(q): return "%s %d" % [q.name, q.total])), 22, CREAM, true), Rect2(40, 20, 1500, 40))
		_place(_label(p.name + "'s turn", 32, p.color, true), Rect2(40, 70, 700, 50))
		if p.bot:
			await _wait(0.4)
		else:
			var b := _button("Roll", func(): pass, true)
			_place(b, Rect2(40, 150, 300, 70))
			b.disabled = not _mine(p)
			if not b.disabled:
				b.grab_focus()
			if net:
				await _ours(p, b, func(): return 1, func(): return 1, func(_v): pass)
			else:
				await b.pressed
		g.roll()
	_forget()
	_fresh_page()
	var best: Dictionary = g.players.filter(func(q): return q.total >= 15)[0]
	_place(_label(best.name + " wins", 42, CREAM, true), Rect2(40, 22, 1000, 60), page)
	var again := _button("Play again" if net == null else "Back to the room", func(): get_tree().reload_current_scene(), true)
	_place(again, Rect2(40, 826, 300, 54), page)
	again.grab_focus()
