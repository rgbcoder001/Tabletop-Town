extends RefCounted
## Every icon in the game, drawn from simple shapes.

const COLORS := {
	"money": Color("e0b02c"), "joy": Color("ff9f2e"), "bonds": Color("ff6f7d"), "health": Color("2fb57c"),
	"fame": Color("a06bf0"), "energy": Color("35b4e8"), "xp": Color("5b7cfa"), "home": Color("ffd27a"),
}

## Icons that can lie on the board.
const BOARD := ["job", "work", "people", "fun", "health", "money", "partner", "payday", "home", "family", "grad", "wedding", "cross", "wow", "retire", "later", "gate",
	"school", "promote", "quest", "fight", "chest", "castle", "dragon", "alert", "planet", "rocket", "hole"]

static func draw(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(r * 0.24, 1.5)
	match kind:
		"money":
			ci.draw_circle(c, r * 0.9, col)
			ci.draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 0.5), Color(0, 0, 0, 0.45), w)
			ci.draw_line(c + Vector2(-r * 0.3, 0), c + Vector2(r * 0.3, 0), Color(0, 0, 0, 0.45), w)
		"joy":
			ci.draw_circle(c, r * 0.5, col)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8)
				ci.draw_line(c + d * r * 0.68, c + d * r, col, w)
		"bonds", "people":
			ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.22), r * 0.46, col)
			ci.draw_circle(c + Vector2(r * 0.4, -r * 0.22), r * 0.46, col)
			ci.draw_colored_polygon([c + Vector2(-r * 0.82, -0.02 * r), c + Vector2(r * 0.82, -0.02 * r), c + Vector2(0, r * 0.9)], col)
		"health":
			ci.draw_rect(Rect2(c - Vector2(r * 0.26, r * 0.8), Vector2(r * 0.52, r * 1.6)), col)
			ci.draw_rect(Rect2(c - Vector2(r * 0.8, r * 0.26), Vector2(r * 1.6, r * 0.52)), col)
		"fame":
			var pts := PackedVector2Array()
			for i in 10:
				pts.append(c + Vector2.from_angle(-PI / 2 + i * TAU / 10) * (r if i % 2 == 0 else r * 0.45))
			ci.draw_colored_polygon(pts, col)
		"energy":
			ci.draw_colored_polygon([c + Vector2(r * 0.3, -r), c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 0.02, r * 0.15)], col)
			ci.draw_colored_polygon([c + Vector2(-r * 0.3, r), c + Vector2(r * 0.6, -r * 0.15), c + Vector2(r * 0.02, -r * 0.15)], col)
		"xp":
			for i in 3:
				ci.draw_rect(Rect2(c + Vector2(-r * 0.8 + i * r * 0.58, r * 0.7 - (i + 1) * r * 0.5), Vector2(r * 0.42, (i + 1) * r * 0.5)), col)
		"job":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.35), Vector2(r * 1.6, r * 1.1)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.35, -r * 0.7), Vector2(r * 0.7, r * 0.5)), col, false, w)
		"work":
			ci.draw_arc(c, r * 0.5, 0, TAU, 24, col, w * 1.5)
			for i in 6:
				var d := Vector2.from_angle(i * TAU / 6)
				ci.draw_line(c + d * r * 0.55, c + d * r * 0.95, col, w * 1.5)
		"fun":
			ci.draw_line(c + Vector2(-r * 0.3, r * 0.95), c + Vector2(-r * 0.3, -r * 0.9), col, w)
			ci.draw_colored_polygon([c + Vector2(-r * 0.7, -r * 0.75), c + Vector2(r * 0.45, -r * 0.75), c + Vector2(r * 0.95, -r * 0.35), c + Vector2(r * 0.45, r * 0.05), c + Vector2(-r * 0.7, r * 0.05)], col)
		"partner":
			ci.draw_arc(c + Vector2(-r * 0.36, 0), r * 0.55, 0, TAU, 24, col, w)
			ci.draw_arc(c + Vector2(r * 0.36, 0), r * 0.55, 0, TAU, 24, col, w)
		"payday":
			ci.draw_rect(Rect2(c + Vector2(-r, -r * 0.6), Vector2(r * 2, r * 1.2)), col)
			ci.draw_circle(c, r * 0.36, Color(0, 0, 0, 0.4))
		"family":
			ci.draw_circle(c + Vector2(-r * 0.45, -r * 0.45), r * 0.36, col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, 0), Vector2(r * 0.8, r * 0.85)), col)
			ci.draw_circle(c + Vector2(r * 0.5, 0), r * 0.28, col)
			ci.draw_rect(Rect2(c + Vector2(r * 0.18, r * 0.36), Vector2(r * 0.64, r * 0.5)), col)
		"grad":
			ci.draw_colored_polygon([c + Vector2(-r, -r * 0.2), c + Vector2(0, -r * 0.7), c + Vector2(r, -r * 0.2), c + Vector2(0, r * 0.3)], col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.2), Vector2(r, r * 0.45)), col)
			ci.draw_line(c + Vector2(r * 0.85, -r * 0.2), c + Vector2(r * 0.85, r * 0.6), col, w)
		"wedding":
			ci.draw_arc(c + Vector2(0, r * 0.25), r * 0.6, 0, TAU, 24, col, w)
			ci.draw_colored_polygon([c + Vector2(-r * 0.4, -r * 0.75), c + Vector2(r * 0.4, -r * 0.75), c + Vector2(0, -r * 0.2)], col)
		"cross":
			ci.draw_line(c + Vector2(0, r), c, col, w * 1.5)
			for x in [-0.8, 0.8]:
				ci.draw_line(c, c + Vector2(r * x, -r * 0.8), col, w * 1.5)
		"wow":
			ci.draw_colored_polygon([c + Vector2(-r * 0.28, -r), c + Vector2(r * 0.28, -r), c + Vector2(r * 0.14, r * 0.35), c + Vector2(-r * 0.14, r * 0.35)], col)
			ci.draw_circle(c + Vector2(0, r * 0.74), r * 0.24, col)
			for x in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(r * x * 0.55, -r * 0.35), c + Vector2(r * x * 0.95, -r * 0.6), col, w)
				ci.draw_line(c + Vector2(r * x * 0.5, r * 0.15), c + Vector2(r * x * 0.95, r * 0.2), col, w)
		"retire":
			ci.draw_arc(c + Vector2(0, r * 0.4), r * 0.6, PI, TAU, 20, col, w * 2)
			ci.draw_line(c + Vector2(-r, r * 0.55), c + Vector2(r, r * 0.55), col, w)
			for a in [-2.4, -PI / 2, -0.74]:
				ci.draw_line(c + Vector2(0, r * 0.4) + Vector2.from_angle(a) * r * 0.95, c + Vector2(0, r * 0.4) + Vector2.from_angle(a) * r * 1.35, col, w)
		"later":
			ci.draw_arc(c, r * 0.85, 0, TAU, 28, col, w)
			ci.draw_line(c, c + Vector2(0, -r * 0.6), col, w)
			ci.draw_line(c, c + Vector2(r * 0.4, 0), col, w)
		"home":
			ci.draw_colored_polygon([c + Vector2(-r, -r * 0.05), c + Vector2(0, -r * 0.95), c + Vector2(r, -r * 0.05)], col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.68, -r * 0.05), Vector2(r * 1.36, r * 0.9)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.18, r * 0.3), Vector2(r * 0.36, r * 0.55)), Color(0, 0, 0, 0.4))
		"gate":
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.9), c + Vector2(-r * 0.6, -r * 0.9), col, w)
			ci.draw_colored_polygon([c + Vector2(-r * 0.6, -r * 0.9), c + Vector2(r * 0.85, -r * 0.45), c + Vector2(-r * 0.6, 0)], col)
		"school":      # a pencil
			var u := Vector2(0.707, -0.707) * r
			var v := Vector2(0.707, 0.707) * r
			ci.draw_colored_polygon([c - u * 0.35 - v * 0.3, c + u * 0.95 - v * 0.3, c + u * 0.95 + v * 0.3, c - u * 0.35 + v * 0.3], col)
			ci.draw_colored_polygon([c - u * 0.45 - v * 0.3, c - u * 1.05, c - u * 0.45 + v * 0.3], col)
		"promote":     # two chevrons
			for y in [-0.45, 0.25]:
				ci.draw_colored_polygon([c + Vector2(-r * 0.85, r * (y + 0.5)), c + Vector2(0, r * (y - 0.35)), c + Vector2(r * 0.85, r * (y + 0.5)), c + Vector2(r * 0.85, r * (y + 0.05)), c + Vector2(0, r * (y - 0.8)), c + Vector2(-r * 0.85, r * (y + 0.05))], col)
		"quest":       # a scroll
			ci.draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.75), Vector2(r * 1.2, r * 1.5)), col)
			for y in [-0.8, 0.8]:
				ci.draw_line(c + Vector2(-r * 0.85, r * y), c + Vector2(r * 0.85, r * y), col, w * 1.5)
			for y in [-0.35, 0.0, 0.35]:
				ci.draw_line(c + Vector2(-r * 0.35, r * y), c + Vector2(r * 0.35, r * y), Color(0, 0, 0, 0.45), w * 0.6)
		"fight":       # crossed swords
			for x in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(x * r * 0.8, -r * 0.85), c + Vector2(-x * r * 0.62, r * 0.62), col, w * 1.2)
				ci.draw_line(c + Vector2(-x * r * 0.8, r * 0.15), c + Vector2(-x * r * 0.15, r * 0.8), col, w)
				ci.draw_circle(c + Vector2(-x * r * 0.78, r * 0.8), w * 0.8, col)
		"chest":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.9, -r * 0.05), Vector2(r * 1.8, r * 0.8)), col)
			ci.draw_arc(c + Vector2(0, -r * 0.12), r * 0.68, PI, TAU, 20, col, r * 0.42)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.16, -r * 0.2), Vector2(r * 0.32, r * 0.42)), Color(0, 0, 0, 0.45))
		"castle":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.25), Vector2(r * 1.7, r * 1.05)), col)
			for x in [-0.85, -0.2, 0.45]:
				ci.draw_rect(Rect2(c + Vector2(r * x, -r * 0.75), Vector2(r * 0.4, r * 0.55)), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.25), Vector2(r * 0.4, r * 0.55)), Color(0, 0, 0, 0.45))
		"dragon":      # a horned head breathing fire
			ci.draw_colored_polygon([c + Vector2(-r * 0.9, r * 0.1), c + Vector2(-r * 0.55, -r * 0.5), c + Vector2(r * 0.35, -r * 0.5), c + Vector2(r * 0.55, r * 0.25), c + Vector2(r * 0.1, r * 0.8), c + Vector2(-r * 0.15, r * 0.3)], col)
			ci.draw_colored_polygon([c + Vector2(-r * 0.05, -r * 0.45), c + Vector2(r * 0.9, -r), c + Vector2(r * 0.4, -r * 0.3)], col)
			ci.draw_circle(c + Vector2(-r * 0.12, -r * 0.18), w * 0.6, Color(0, 0, 0, 0.5))
			ci.draw_colored_polygon([c + Vector2(-r * 0.75, r * 0.3), c + Vector2(-r * 0.25, r * 0.5), c + Vector2(-r, r * 0.95)], col)
		"alert":
			ci.draw_colored_polygon([c + Vector2(0, -r * 0.95), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)], col)
			ci.draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.25), Color(0, 0, 0, 0.5), w)
			ci.draw_circle(c + Vector2(0, r * 0.55), w * 0.6, Color(0, 0, 0, 0.5))
		"planet":
			ci.draw_circle(c, r * 0.58, col)
			ci.draw_set_transform(c, -0.4, Vector2(1, 0.34))
			ci.draw_arc(Vector2.ZERO, r * 0.95, 0, TAU, 36, col, w * 0.8)
			ci.draw_set_transform(Vector2.ZERO)
		"rocket":
			ci.draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r * 0.4, -r * 0.3), c + Vector2(r * 0.4, r * 0.45), c + Vector2(-r * 0.4, r * 0.45), c + Vector2(-r * 0.4, -r * 0.3)], col)
			for x in [-1.0, 1.0]:
				ci.draw_colored_polygon([c + Vector2(x * r * 0.4, 0), c + Vector2(x * r * 0.85, r * 0.7), c + Vector2(x * r * 0.4, r * 0.45)], col)
			ci.draw_colored_polygon([c + Vector2(-r * 0.22, r * 0.5), c + Vector2(r * 0.22, r * 0.5), c + Vector2(0, r)], col)
			ci.draw_circle(c + Vector2(0, -r * 0.2), r * 0.17, Color(0, 0, 0, 0.45))
		"hole":        # a spiral
			var pts := PackedVector2Array()
			for i in 50:
				pts.append(c + Vector2.from_angle(i * 0.32) * r * (0.12 + i / 50.0 * 0.85))
			ci.draw_polyline(pts, col, w, true)
			ci.draw_circle(c, r * 0.2, col)
