extends Control
const Icons := preload("res://scripts/icons.gd")
var kind := "money"
var tint := Color.WHITE

static func make(k: String, px: float, col = null) -> Control:
	var i = load("res://scripts/icon_view.gd").new()
	i.kind = k
	i.tint = col if col != null else Icons.COLORS.get(k, Color.WHITE)
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

func _draw() -> void:
	Icons.draw(self, kind, size / 2, minf(size.x, size.y) * 0.46, tint)
