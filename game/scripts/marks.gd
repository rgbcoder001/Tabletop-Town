extends Control
## Every seat has a shape as well as a color, so nobody has to tell players apart by color.
var id := 0
var tint := Color.WHITE
const NAMES := ["circle", "square", "triangle", "diamond", "star", "cross", "heart", "moon"]

static func make(p: Dictionary, px: float, col: Color) -> Control:
	var m = load("res://scripts/marks.gd").new()
	m.id = p.id
	m.tint = col
	m.custom_minimum_size = Vector2(px, px)
	m.size_flags_vertical = SIZE_SHRINK_CENTER
	m.mouse_filter = MOUSE_FILTER_IGNORE
	return m

func _draw() -> void:
	paint(self, id, size / 2, minf(size.x, size.y) / 2, tint)

static func shape(i: int, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	match i:
		0:
			for k in 24:
				out.append(Vector2.from_angle(TAU * k / 24) * r)
		1:
			out = PackedVector2Array([Vector2(-r, -r) * 0.84, Vector2(r, -r) * 0.84, Vector2(r, r) * 0.84, Vector2(-r, r) * 0.84])
		2:
			out = PackedVector2Array([Vector2(0, -r), Vector2(r, r * 0.8), Vector2(-r, r * 0.8)])
		3:
			out = PackedVector2Array([Vector2(0, -r), Vector2(r * 0.8, 0), Vector2(0, r), Vector2(-r * 0.8, 0)])
		4:
			for k in 10:
				out.append(Vector2.from_angle(-PI / 2 + TAU * k / 10) * r * (1.05 if k % 2 == 0 else 0.48))
		5:
			var a := r * 0.36
			out = PackedVector2Array([Vector2(-a, -r), Vector2(a, -r), Vector2(a, -a), Vector2(r, -a), Vector2(r, a), Vector2(a, a), Vector2(a, r), Vector2(-a, r), Vector2(-a, a), Vector2(-r, a), Vector2(-r, -a), Vector2(-a, -a)])
		6:
			for k in 28:
				var t := TAU * k / 28
				out.append(Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))) * r / 16.0)
		_:
			for k in 17:
				out.append(Vector2.from_angle(0.9 + (TAU - 1.8) * k / 16.0) * r)
			for k in range(15, 0, -1):
				out.append(Vector2(r * 0.42, 0) + Vector2.from_angle(1.25 + (TAU - 2.5) * k / 16.0) * r * 0.78)
	return out

static func paint(ci: CanvasItem, i: int, at: Vector2, r: float, col: Color, edge := Color.TRANSPARENT) -> void:
	var s := shape(i % 8, r)
	for k in s.size():
		s[k] += at
	if edge.a > 0:
		var line := s.duplicate()
		line.append(s[0])
		ci.draw_polyline(line, edge, 5.0, true)
	ci.draw_colored_polygon(s, col)
