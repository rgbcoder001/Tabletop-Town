extends Control
## The whole journey as a thin strip: one piece per chapter, a mark for every stop sign
## and a dot for every player.
const Lang := preload("res://scripts/lang.gd")
const Themes := preload("res://scripts/themes.gd")
const Marks := preload("res://scripts/marks.gd")
var g
var font: Font

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var th := Themes.cur
	var total: int = g.regions.size()
	var starts := []
	for i in total:
		if g.regions[i].first:
			starts.append(i)
	var lead := 0.0
	for p in g.players:
		lead = maxf(lead, g.progress(p.pos))
	for c in starts.size():
		var a: float = float(starts[c]) / total * size.x
		var b: float = float(starts[c + 1] if c + 1 < starts.size() else total) / total * size.x
		var r := Rect2(a + 1, 0, b - a - 2, size.y)
		var on: bool = lead * size.x > a or c == 0
		draw_rect(r, th.panel if on else Color(th.panel, 0.62))
		var done := clampf(lead * size.x - a, 0.0, b - a - 2)
		draw_rect(Rect2(a + 1, 0, done, size.y), Color(th.raised, 0.95))
		if th.edge.a > 0:
			draw_rect(r, th.edge, false, 1.0)
	for i in range(1, total):
		if not i in starts:
			var x := float(i) / total * size.x
			draw_line(Vector2(x, size.y - 4), Vector2(x, size.y), Color(th.soft, 0.8), 2.0)
	var spots := {}
	for p in g.players:
		var at := clampf(g.progress(p.pos) * size.x, 9, size.x - 9)
		var key := int(at / 14)
		at += spots.get(key, 0) * 11.0
		spots[key] = spots.get(key, 0) + 1
		Marks.paint(self, p.id, Vector2(at, size.y / 2), 8.0, p.color, th.ink)
	# Names last, so a crowd of dots never hides them
	for c in starts.size():
		var a: float = float(starts[c]) / total * size.x
		var b: float = float(starts[c + 1] if c + 1 < starts.size() else total) / total * size.x
		var on: bool = lead * size.x > a or c == 0
		draw_string_outline(font, Vector2(a + 4, size.y - 6), Lang.t(g.regions[starts[c]].chapter), HORIZONTAL_ALIGNMENT_CENTER, b - a - 8, 15, 5, th.panel)
		draw_string(font, Vector2(a + 4, size.y - 6), Lang.t(g.regions[starts[c]].chapter), HORIZONTAL_ALIGNMENT_CENTER, b - a - 8, 15, th.text if on else th.soft)
