extends RefCounted
## How people look: their painted faces and the pixel sprites. cast.gd lists who there is,
## figure.gd turns them into 3D characters.
const Cast := preload("res://scripts/cast.gd")
## Who sits where until somebody chooses: Sam, Robin, Juniper, Ziggy, Hazel, Milo, Pepper, Otis.
const SEATS := [0, 32, 1, 33, 34, 2, 35, 3]

## The look of a player.
static func of(p: Dictionary) -> Dictionary:
	return Cast.look(Cast.tidy(p.get("who"), SEATS[p.id % SEATS.size()]))

## Somebody else, never the player. Different k, different person.
static func other(p: Dictionary, k := 1) -> Dictionary:
	var me: int = Cast.tidy(p.get("who"), SEATS[p.id % SEATS.size()])[0]
	return Cast.look(Cast.plain((me + 7 + k * 19) % Cast.ROWS.size()))

## The one a player marries.
static func partner(p: Dictionary) -> Dictionary:
	return other(p, 5)

## Children take after their parents.
static func child(p: Dictionary, k: int) -> Dictionary:
	var c: Array = Cast.tidy(p.get("who"), SEATS[p.id % SEATS.size()]).duplicate()
	c[3] = [5, 1, 7, 3][k % 4]
	return Cast.look(c)

static var _tex := {}
static var _soft := false    # round every corner, for the gentler styles

static func _poly(ci: CanvasItem, o: Vector2, s: float, pts: Array, col: Color, ink := Color.TRANSPARENT, w := 0.0) -> void:
	if _soft and pts.size() < 40:
		for pass_i in 2:
			var round_pts := []
			for i in pts.size():
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[(i + 1) % pts.size()]
				round_pts.append(a.lerp(b, 0.25))
				round_pts.append(a.lerp(b, 0.75))
			pts = round_pts
	var p := PackedVector2Array()
	for v in pts:
		p.append(o + v * s)
	ci.draw_colored_polygon(p, col)
	if w > 0:
		p.append(p[0])
		ci.draw_polyline(p, ink, w, true)

static func _oval(c: Vector2, r: Vector2, a0 := 0.0, a1 := TAU, n := 22) -> Array:
	var out := []
	for i in n:
		out.append(c + Vector2(cos(lerpf(a0, a1, float(i) / (n - 1))) * r.x, sin(lerpf(a0, a1, float(i) / (n - 1))) * r.y))
	if is_equal_approx(a1 - a0, TAU):
		out.pop_back()
	return out

## Eyes, brows, blush and mouth, painted onto the 3D heads. o is the middle of the face;
## s = 1 suits a head 76 px wide. mood: calm, happy, sad, wow
static func face(ci: CanvasItem, o: Vector2, s: float, look: Dictionary, mood: String, art: String, blink := false) -> void:
	var retro := art == "retro"
	_soft = not retro
	var ink: Color = Color("150f2b") if retro else look.hair.darkened(0.55)
	var w := (2.0 if retro else 1.0) * s
	var shade: Color = look.skin.darkened(0.2).lerp(Color("c0506a"), 0.18)
	var dark: Color = look.hair.darkened(0.32)
	# Blush
	var blush := 0.5 if mood in ["happy", "wow"] else 0.22
	for x in [-23, 23]:
		if retro:
			for k in 3:
				ci.draw_line(o + Vector2(x - 6 + k * 5, 23) * s, o + Vector2(x - 3 + k * 5, 17) * s, Color(0.9, 0.3, 0.35, blush + 0.2), 1.6 * s, true)
		else:
			_poly(ci, o, s, _oval(Vector2(x, 20), Vector2(8, 4)), Color(1, 0.4, 0.45, blush))
	var detail: String = look.get("detail", "")
	var woman: bool = look.get("woman", false)
	if detail == "freckles":
		for q in [[-26, 15], [-21, 18], [-17, 14], [17, 14], [21, 18], [26, 15], [-22, 12], [22, 12]]:
			ci.draw_circle(o + Vector2(q[0], q[1]) * s, 1.1 * s, look.skin.darkened(0.28))
	elif detail == "mole":
		ci.draw_circle(o + Vector2(13, 24) * s, 1.3 * s, look.skin.darkened(0.6))
	elif detail in ["beard", "stubble", "goatee", "mustache"]:
		var fuzz := Color(dark, 0.3 if detail == "stubble" else 1.0)
		if detail in ["beard", "stubble"]:
			# Along the jaw, leaving the mouth clear
			var jaw := []
			for k in 15:
				var a := lerpf(0.02, PI - 0.02, k / 14.0)
				jaw.append(Vector2(cos(a) * 37, 9 + sin(a) * 34))
			for k in 15:
				var a := lerpf(PI - 0.02, 0.02, k / 14.0)
				jaw.append(Vector2(cos(a) * 31, 10 + sin(a) * 11))
			_poly(ci, o, s, jaw, fuzz)
			_poly(ci, o, s, _oval(Vector2(0, 29), Vector2(10, 5)), look.skin.lerp(fuzz, 0.0 if detail == "beard" else 0.12))
		elif detail == "goatee":
			_poly(ci, o, s, _oval(Vector2(0, 38), Vector2(8, 6)), fuzz)
		if detail != "stubble":
			_poly(ci, o, s, [Vector2(0, 21), Vector2(7, 22), Vector2(13, 26), Vector2(6, 26), Vector2(0, 24.5), Vector2(-6, 26), Vector2(-13, 26), Vector2(-7, 22)], fuzz)
	# Eyes
	for x in [-16.0, 16.0]:
		var side := signf(x)
		if woman and not blink and mood != "happy":
			for k in 2:       # lashes
				ci.draw_line(o + Vector2(x + side * (9 + k * 2), -3 + k * 4) * s, o + Vector2(x + side * (15 + k * 2), -8 + k * 5) * s, ink, 2.0 * s, true)
		if blink and mood != "happy":
			ci.draw_line(o + Vector2(x - 9, 9) * s, o + Vector2(x + 9, 9) * s, ink, 3.4 * s, true)
		elif art == "story" and mood != "happy":
			_poly(ci, o, s, _oval(Vector2(x, 5), Vector2(5, 8)), ink)
			ci.draw_circle(o + Vector2(x + 1.8, 2) * s, 2.1 * s, Color.WHITE)
		elif mood == "happy":
			var arc := PackedVector2Array()
			for v in _oval(Vector2(x, 11), Vector2(10, 11), PI, TAU, 12):
				arc.append(o + v * s)
			ci.draw_polyline(arc, ink, 3.6 * s, true)
		else:
			var h := (14.0 if retro else 14.5) * (1.18 if mood == "wow" else (0.8 if mood == "sad" else 1.0))
			var ew := 9.0 if retro else 11.5
			var c := Vector2(x, 6)
			_poly(ci, o, s, _oval(c, Vector2(ew, h)), Color.WHITE)
			_poly(ci, o, s, _oval(c + Vector2(-side, 1), Vector2(ew * 0.76, h * 0.86)), look.eye.darkened(0.35))
			_poly(ci, o, s, _oval(c + Vector2(-side, h * 0.4), Vector2(ew * 0.62, h * 0.45)), look.eye.lightened(0.15 if retro else 0.4))
			_poly(ci, o, s, _oval(c + Vector2(-side, 1), Vector2(ew * 0.34, h * 0.42)), ink)
			_poly(ci, o, s, _oval(c + Vector2(-3.4, -h * 0.4), Vector2(3.4, 4.2)), Color.WHITE)
			ci.draw_circle(o + (c + Vector2(3, h * 0.42)) * s, 1.9 * s, Color(1, 1, 1, 0.9))
			var lash := PackedVector2Array()
			for v in _oval(c, Vector2(ew + 1.5, h + 0.5), PI + 0.25, TAU - 0.25, 10):
				lash.append(o + v * s)
			ci.draw_polyline(lash, ink, (4.6 if retro else 3.6) * s, true)
			ci.draw_line(o + (c + Vector2(side * ew, -h * 0.4)) * s, o + (c + Vector2(side * (ew + 5), -h * 0.62)) * s, ink, 2.6 * s, true)
		var tilt: float = {"sad": -5.0, "wow": 0.0}.get(mood, 2.0)
		ci.draw_line(o + Vector2(x - side * 8, -15 - (4 if mood == "wow" else 0) + tilt) * s, o + Vector2(x + side * 9, -16 - (4 if mood == "wow" else 0)) * s, dark, (2.5 if woman else 3.9) * s, true)
	if detail == "glasses":
		for x in [-16, 16]:
			ci.draw_arc(o + Vector2(x, 6) * s, 15.5 * s, 0, TAU, 32, Color("2b2a45"), 2.2 * s, true)
		ci.draw_line(o + Vector2(-2, 4) * s, o + Vector2(2, 4) * s, Color("2b2a45"), 2.2 * s, true)
	# Nose and mouth
	ci.draw_line(o + Vector2(0, 18) * s, o + Vector2(2, 21) * s, shade.darkened(0.2), 2.0 * s, true)
	match mood:
		"happy", "wow":
			var m := _oval(Vector2(0, 26), Vector2(9, 9), 0, PI, 12) if mood == "happy" else _oval(Vector2(0, 30), Vector2(5, 6))
			_poly(ci, o, s, m, Color("a8323e"), ink, maxf(w * 0.7, 1.2 * s))
		"sad": ci.draw_arc(o + Vector2(0, 34) * s, 6 * s, PI + 0.4, TAU - 0.4, 10, ink, 2.4 * s, true)
		_:
			if woman:
				_poly(ci, o, s, _oval(Vector2(0, 30), Vector2(5.5, 2.6)), look.skin.lerp(Color("c03a52"), 0.55))
			ci.draw_arc(o + Vector2(0, 24) * s, 7 * s, 0.4, PI - 0.4, 10, ink, 2.4 * s, true)

# --- pixel art ---------------------------------------------------------------

const BODY := [
	"....KKKKKKKK....", "...KHHHHHHHHK...", "..KHHLLHHHHHHK..", ".KHHLHHHHHHHHHK.", ".KHHHHHHHHHHHHK.",
	".KHHSHHHSHHSHHK.", ".KHSSSSSSSSSSHK.", ".KHSEESSSSEESHK.", ".KHSEWSSSSEWSHK.", ".KhSEESSSSEEShK.",
	"..KPSSSSSSSSPK..", "...KKSSSSSSKK...", "...KCCWWWWCCK...", "..KCCCCWWCCCCK..", "..KSCCCCCCCCSK..",
	"..KSKCCCCCCKSK..", "...KKccccccKK...", "....KCCKKCCK....", "....KBBKKBBK....", "....KKK..KKK....",
]
const HAIR_ROWS := {
	0: {0: "..K.KKKKKK.K....", 1: ".KHKHHHHHHKHK..."},
	1: {10: "KHKPSSSSSSSSPKHK", 11: "KHHKKSSSSSSKKHHK", 12: "KHHKCCWWWWCCKHHK", 13: ".KKCCCCWWCCCCKK."},
	2: {3: ".KCCCCCCCCCCCCK.", 4: ".KccccccccccccK."},
	3: {4: "KKHHHHHHHHHHHHKK", 5: "KHKHHHHHHHHHHKHK", 6: "KHKSSSSSSSSSSKHK", 7: "KHKSEESSSSEESKHK", 8: "KhKSEWSSSSEWSKhK", 9: ".K.KEESSSSEEK.K."},
}
const _LONG := {10: "KHKPSSSSSSSSPKHK", 11: "KHHKKSSSSSSKKHHK", 12: "KHHKCCWWWWCCKHHK", 13: "KHHCCCCWWCCCCHHK", 14: ".KKCCCCCCCCCCKK."}
const _BANGS := {5: ".KHHHHHHHHHHHHK."}
const _OPEN := {4: ".KHHHSSSSSSHHHK.", 5: ".KHSSSSSSSSSSHK."}
const _SHORT := {6: ".KSSSSSSSSSSSSK.", 7: ".KSSEESSSSEESSK.", 8: ".KSSEWSSSSEWSSK.", 9: ".KSSEESSSSEESSK."}
const _WAVES := {10: "KHKPSSSSSSSSPKHK", 11: ".KHHKSSSSSSKHHK."}

## The rows of the sprite that a hairstyle changes.
static func hair_rows(cut: int) -> Dictionary:
	match cut:
		4: return _SHORT.merged({1: "...KhhhhhhhhK...", 2: "..KhhhhhhhhhhK..", 3: ".KhhhhhhhhhhhhK.", 4: ".KhSSSSSSSSSShK.", 5: ".KSSSSSSSSSSSSK."})
		5: return _SHORT.merged({5: ".KHHHHHHHSSSSHK."})
		6: return _SHORT.merged({0: "..KKKKKKKKKKK...", 1: "..KHHLHHHHHHHK..", 2: ".KHHLLHHHHHHHHK.", 4: ".KHHHHHHSSSSHHK.", 5: ".KHSSSSSSSSSSHK."})
		7: return _SHORT.merged({0: "..KKHKKHKKHKK...", 1: ".KHHHHHHHHHHHKK.", 2: "KHLHHHLHHHLHHHHK", 3: "KHHHLHHHLHHHHHHK", 5: ".KHHSHHSSHHSHHK."})
		8: return {4: ".KHHHHHSSHHHHHK.", 5: ".KHHHSSSSSSHHHK."}
		9: return _SHORT.merged(_OPEN).merged({0: ".....KHHHHK....."})
		10: return {0: "..KKKKKKKKKKKK..", 1: ".KHHHHHHHHHHHHK.", 2: "KHHLHHHHHHHLHHHK", 3: "KHHHHHLHHHHHHHHK", 4: "KHHHHHHHHHHHHHHK", 5: "KHHHHHSHHSHHHHHK", 6: "KHHSSSSSSSSSSHHK", 7: "KHHSEESSSSEESHHK", 8: ".KHSEWSSSSEWSHK."}
		12: return _SHORT.merged({1: "...KSSSSSSSSK...", 2: "..KSSSSSSSSSSK..", 3: ".KSSSSSSSSSSSSK.", 4: ".KSSSSSSSSSSSSK.", 5: ".KSSSSSSSSSSSSK."})
		14: return _LONG.merged(_BANGS)
		15: return _BANGS.merged({10: ".KHPSSSSSSSSPHK.", 11: ".KHHKSSSSSSKHHK."})
		16: return _OPEN.merged({0: "....KKKKKKKKHHK.", 1: "...KHHHHHHHHKHHK", 2: "..KHHLLHHHHHHKHK", 10: "..KPSSSSSSSSPKHK"})
		17: return _OPEN.merged({0: ".....KHHHHK.....", 1: "...KHHHHHHHHK..."})
		18: return {5: ".KHHHHHHSSSHHHK.", 10: "..KPSSSSSSSSPHK.", 11: "...KKSSSSSSKKHHK", 12: "...KCCWWWWCCKHHK", 13: "..KCCCCWWCCCKHK."}
		19: return {4: ".KHHHHHSSHHHHHK.", 10: ".KHPSSSSSSSSPHK.", 11: "KHHKKSSSSSSKKHHK", 12: "KHHKCCWWWWCCKHHK", 13: "KHKCCCCWWCCCCKHK"}
		1, 11, 13, 20, 21: return _LONG
		22: return _SHORT.merged({5: ".KHSHHSHHHSHHHK."})
		23: return _WAVES.merged({4: ".KHHHHHSSHHHHHK."})
	return HAIR_ROWS.get(cut, {})

const WOOLLY := [
	"...KKKKKK.....", "..KWWWWWWKKK..", ".KWWwWWWWKFFK.", ".KWWWWwWWKFKK.", ".KWwWWWWWKFFFK", ".KWWWWWwWWKKK.",
	"..KWWWWWWK....", "..KFKKKKFK....", "..KFK..KFK....", "..KKK..KKK....",
]
const CART := [
	"KKKKKKKKKKKKKKKK", "KTTTTTTTTTTTTTTK", "KCCCCCCCCCCCCCCK", "KTtTTtTTtTTtTTtK", ".KKKKKKKKKKKKKK.",
	"..KOOK....KOOK..", "..KOTK....KOTK..", "...KK......KK...",
]

static func _texture(key: String, rows: Array, pal: Dictionary) -> ImageTexture:
	if not _tex.has(key):
		var img := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if pal.has(rows[y][x]):
					img.set_pixel(x, y, pal[rows[y][x]])
		_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]

## Full-body pixel sprite. foot = where it stands, px = size of one pixel.
static func sprite(ci: CanvasItem, foot: Vector2, px: float, look: Dictionary, cloth: Color) -> void:
	var rows := BODY.duplicate()
	var hair := hair_rows(look.cut)
	for r in hair:
		rows[r] = hair[r]
	var t := _texture("p%s%s%s%d" % [look.skin.to_html(), look.hair.to_html(), cloth.to_html(), look.cut], rows, {"K": Color("2b2a45"), "H": look.hair, "h": look.hair.darkened(0.25), "L": look.hair.lightened(0.5),
		"S": look.skin, "E": look.eye.darkened(0.45), "W": Color.WHITE, "P": Color("f79a9a"), "C": cloth, "c": cloth.darkened(0.25), "B": Color("7a4b32")})
	ci.draw_texture_rect(t, Rect2(foot - Vector2(8, 20) * px, Vector2(16, 20) * px), false)

static func cart(ci: CanvasItem, c: Vector2, px: float, cloth: Color, flip: bool) -> void:
	var pal := {"K": Color("2b2a45"), "T": Color("b98350"), "t": Color("8f5f38"), "C": cloth, "O": Color("e3c08a"), "W": Color("fffaf0"), "w": Color("d9d2e6"), "F": Color("6a5a78")}
	var a := _texture("cart" + cloth.to_html(), CART, pal)
	var b := _texture("woolly", WOOLLY, pal)
	var d := -1.0 if flip else 1.0
	ci.draw_texture_rect(b, Rect2(c + Vector2(7 if not flip else -21, -10) * px, Vector2(14 * d, 10) * px), false)
	ci.draw_texture_rect(a, Rect2(c + Vector2(-12 if not flip else -4, -8) * px, Vector2(16 * d, 8) * px), false)
