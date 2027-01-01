extends RefCounted
## The pixel theme's sheep-drawn cart. The other themes drive the 3D cars in kit.gd.
const People := preload("res://scripts/people.gd")

static func draw(ci: CanvasItem, c: Vector2, p: Dictionary, flip: bool) -> void:
	var col: Color = p.color
	var riders: int = p.get("kids", 0) + (1 if p.get("married", false) else 0)
	var look: Dictionary = People.of(p)
	var d := -1.0 if flip else 1.0
	for i in mini(riders, 2):
		People.sprite(ci, c + Vector2(d * (-19 + i * 9), 2), 1.0, People.partner(p) if i == 0 else People.child(p, i), Color("e8a0b8") if i else Color("8fb3e8"))
	People.sprite(ci, c + Vector2(d * -6, 3), 1.6, look, col)
	People.cart(ci, c + Vector2(0, 13), 1.6, col, flip)
