extends RefCounted
## Pretends there is a second screen for the other tests: put DUO=1920x1080 in front (the far screen's size).
## With NEAR=1280x960 as well, the window is the board's and that near screen is the other one, as on some devices.
const Duo := preload("res://scripts/duo.gd")

static func begin() -> void:
	var px := OS.get_environment("DUO").split("x")
	if px.size() == 2:
		Duo.pretend = Vector2i(int(px[0]), int(px[1]))
	px = OS.get_environment("NEAR").split("x")
	if px.size() == 2:
		Duo.pretend_near = Vector2i(int(px[0]), int(px[1]))

## The picture of both screens above each other, or of the only one.
static func picture(root: Window) -> Image:
	var near := root.get_texture().get_image()
	if not Duo.on():
		return near
	if Duo.it.crossed:
		near = near.get_region(Rect2i(Duo.it.part()))
	var far: Image = Duo.it.far.get_texture().get_image()
	near.convert(Image.FORMAT_RGBA8)
	far.convert(Image.FORMAT_RGBA8)
	var out := Image.create_empty(maxi(near.get_width(), far.get_width()), near.get_height() + far.get_height() + 20, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.1, 0.1, 0.1))
	out.blit_rect(far, Rect2i(Vector2i.ZERO, far.get_size()), Vector2i((out.get_width() - far.get_width()) / 2, 0))
	out.blit_rect(near, Rect2i(Vector2i.ZERO, near.get_size()), Vector2i((out.get_width() - near.get_width()) / 2, far.get_height() + 20))
	return out
