extends Node3D
const Access := preload("res://scripts/access.gd")
## Turns a small 3D model into a live pixel sprite: it is drawn into a tiny picture from
## the viewer's side, then shown on a flat card with a dark outline. The 16-bit and HD-2D
## styles use this for people, cars and monsters.
var vp: SubViewport
var root: Node3D            # put the model in here
var card: MeshInstance3D
var _wait := 0.0
var rate := 12.0            # pictures a second, like hand-drawn frames

## px = picture size, tall = how many units of the model fit in its height, mid = height of its middle
func setup(px: Vector2i, tall: float, mid: float, th: Dictionary, upright := false) -> void:
	vp = SubViewport.new()
	vp.size = px
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = tall
	cam.position = Vector3(0, mid, 20)
	world.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.light_color = th.sun
	sun.light_energy = 1.0
	world.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("f4ecff")
	e.ambient_light_energy = 0.55
	we.environment = e
	world.add_child(we)
	root = Node3D.new()
	world.add_child(root)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec3 ink : source_color;
uniform bool upright = false;
void vertex() {
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 up = upright ? vec3(0.0, 1.0, 0.0) : INV_VIEW_MATRIX[1].xyz;
	mat4 face = mat4(vec4(side, 0.0), vec4(up, 0.0), vec4(INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]);
	face = face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	// Stand in front of the ground the lower half would otherwise sink into
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * eye;
	vec4 front = PROJECTION_MATRIX * (eye + vec4(0.0, 0.0, 1.3, 0.0));
	POSITION.z = front.z / front.w * POSITION.w;
}
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(tex, 0));
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		float near = max(max(texture(tex, UV + vec2(px.x, 0.0)).a, texture(tex, UV - vec2(px.x, 0.0)).a), max(texture(tex, UV + vec2(0.0, px.y)).a, texture(tex, UV - vec2(0.0, px.y)).a));
		if (near < 0.5) { discard; }
		ALBEDO = ink;
	} else {
		ALBEDO = floor(pow(c.rgb, vec3(0.4545)) * 11.0 + 0.5) / 11.0;
		ALBEDO = pow(ALBEDO, vec3(2.2));
	}
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", vp.get_texture())
	m.set_shader_parameter("ink", Color("241f3d"))
	m.set_shader_parameter("upright", upright)
	card = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tall * px.x / px.y, tall)
	q.center_offset = Vector3(0, mid, 0)
	card.mesh = q
	card.material_override = m
	card.custom_aabb = AABB(Vector3(-tall, -tall * 0.5, -tall), Vector3(tall * 2, tall * 2, tall * 2))
	add_child(card)

func _process(d: float) -> void:
	_wait -= d
	if _wait <= 0.0:
		_wait = 1.0 / rate
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## A lens for the 16-bit style: few colors, a dither pattern and dark edges around things.
static func lens(cam: Camera3D) -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, cull_disabled;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
float far(vec2 uv, mat4 inv) {
	vec4 p = inv * vec4(uv * 2.0 - 1.0, texture(depth, uv).r, 1.0);
	return -p.z / p.w;
}
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(screen, 0));
	vec3 c = pow(texture(screen, SCREEN_UV).rgb, vec3(0.4545));
	float d = far(SCREEN_UV, INV_PROJECTION_MATRIX);
	float edge = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(i == 0 ? 1.0 : (i == 1 ? -1.0 : 0.0), i == 2 ? 1.0 : (i == 3 ? -1.0 : 0.0)) * px;
		edge = max(edge, far(SCREEN_UV + o, INV_PROJECTION_MATRIX) - d);
	}
	vec2 g = floor(SCREEN_UV / px);
	float dith = mod(g.x + g.y, 2.0) * 0.5 - 0.25;
	float gray = dot(c, vec3(0.3, 0.59, 0.11));
	c = clamp((mix(vec3(gray), c, 1.22) - 0.5) * 1.16 + 0.45, 0.0, 1.0);
	c = floor(c * 13.0 + 0.5 + dith * 0.7) / 13.0;
	c = mix(c, c * 0.34, step(0.85, edge));
	ALBEDO = pow(c, vec3(2.2));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = -100
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1, 1)
	q.mesh = mesh
	q.material_override = m
	q.extra_cull_margin = 16000
	q.position.z = -2.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(q)

# --- pixel pictures made in code ------------------------------------------------------------------

static var _pics := {}

## Fine grain for walls and roofs, so flat colors look hand-pixelled.
static func grain() -> ImageTexture:
	if not _pics.has("grain"):
		var img := Image.create(32, 32, true, Image.FORMAT_RGB8)
		var r := RandomNumberGenerator.new()
		r.seed = 11
		for y in 32:
			for x in 32:
				var s: float = 1.0 - [0.0, 0.0, 0.05, 0.10, 0.16][r.randi() % 5]
				if y % 8 == 7 or (x + (y / 8) * 5) % 16 == 15:      # a hint of brickwork
					s -= 0.07
				img.set_pixel(x, y, Color(s, s, s))
		img.generate_mipmaps()
		_pics["grain"] = ImageTexture.create_from_image(img)
	return _pics["grain"]

## Tree pictures: [trunk, leaves] for a round tree (0) or a fir (1). Leaves are gray, to be tinted.
static func tree(kind: int) -> Array:
	var key := "tree%d" % kind
	if not _pics.has(key):
		var w := 32
		var h := 40
		var trunk := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var leaf := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(28, 40):
			for x in range(13, 19):
				var wide := 2 if y < 37 else 3
				if absi(x * 2 - 31) <= wide * 2:
					trunk.set_pixel(x, y, Color("2b2136") if absi(x * 2 - 31) > wide * 2 - 2 else (Color("8a5f3c") if x < 16 else Color("6b452c")))
		var r := RandomNumberGenerator.new()
		r.seed = 3 + kind
		var inside := func(x: int, y: int) -> bool:
			if kind == 0:
				for q in [[16.0, 11.0, 9.5], [9.0, 18.0, 7.5], [23.0, 18.0, 7.5], [16.0, 22.0, 9.0]]:
					if Vector2(x + 0.5 - q[0], y + 0.5 - q[1]).length() < q[2]:
						return true
				return false
			for t in 3:
				var top := 1 + t * 9
				if y >= top and y < top + 15 and absf(x + 0.5 - 16) < (y - top) * 0.62 + 1.2 + t * 1.6 - (1.0 if y % 3 == 0 else 0.0):
					return true
			return false
		for y in h:
			for x in w:
				if not inside.call(x, y):
					continue
				var rim: bool = not (inside.call(x - 1, y) and inside.call(x + 1, y) and inside.call(x, y - 1) and inside.call(x, y + 1))
				var light := 1.0 - (x * 0.35 + y) / 46.0 + (0.16 if (x * 3 + y * 5) % 7 < 2 else 0.0) + r.randf() * 0.08
				if kind == 1:
					light += 0.2 if (y - 1) % 9 < 3 else 0.0
				var s: float = [0.55, 0.75, 1.0, 1.25][clampi(int(light * 4.6), 0, 3)]
				leaf.set_pixel(x, y, Color(0.16, 0.13, 0.24) if rim else Color(s * 0.8, s * 0.8, s * 0.72))
		_pics[key] = [ImageTexture.create_from_image(trunk), ImageTexture.create_from_image(leaf)]
	return _pics[key]

## A 5x7 letter set, one byte per column, for headings in the sprite styles.
const LETTERS := "0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649562050 0005030000 001C224100 0041221C00 2A1C7F1C2A 08083E0808 0050300000 0808080808 0060600000 2010080402 3E5149453E 00427F4000 4261514946 2141454B31 1814127F10 2745454539 3C4A494930 0171090503 3649494936 064949291E 0036360000 0056360000 0814224100 1414141414 0041221408 0201510906 324979413E 7E1111117E 7F49494936 3E41414122 7F4141221C 7F49494941 7F09090101 3E41415132 7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F0204027F 7F0408107F 3E4141413E 7F09090906 3E4151215E 7F09192946 4649494931 01017F0101 3F4040403F 1F2040201F 7F2018207F 6314081463 0304780403 6151494543 007F414100 0204081020 0041417F00 0402010204 4040404040 0001020400 2054545478 7F48444438 3844444420 384444487F 3854545418 087E090102 0C5252523E 7F08040478 00447D4000 2040443D00 007F102844 00417F4000 7C04180478 7C08040478 3844444438 7C14141408 081414187C 7C08040408 4854545420 043F444020 3C4040207C 1C2040201C 3C4030403C 4428102844 0C5050503C 4464544C44 0008364100 00007F0000 0041360800 0804081008"
static var _font: FontFile

static func font() -> FontFile:
	if _font:
		return _font
	_font = FontFile.new()
	_font.fixed_size = 16
	_font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	_font.allow_system_fallback = true
	_font.fallbacks = [ThemeDB.fallback_font]
	# Each dot becomes 3 by 2 pixels, half overlapping the next, which makes the strokes bold
	var size := Vector2i(16, 0)
	var img := Image.create(2048, 32, false, Image.FORMAT_LA8)
	var at := 2
	var list := LETTERS.split(" ")
	var marks := []
	for i in list.size():
		var low: bool = char(32 + i) in "gpqy"
		var used := []
		for c in 5:
			var bits := list[i].substr(c * 2, 2).hex_to_int() << (1 if low else 0)
			if bits != 0:
				used.append([c, bits])
		var from: int = 0 if used.is_empty() else used[0][0]
		var wide: int = 4 if used.is_empty() else (used[-1][0] - from + 1) * 2 + 1
		for u in used:
			for y in 9:
				if u[1] >> y & 1:
					img.fill_rect(Rect2i(at + (u[0] - from) * 2, 4 + y * 2, 3, 2), Color(1, 1, 1, 1))
		marks.append([at, wide])
		at += wide + 3
	_font.set_cache_ascent(0, 16, 14.0)
	_font.set_cache_descent(0, 16, 4.0)
	_font.set_texture_image(0, size, 0, img)
	for i in marks.size():
		var code := 32 + i
		_font.set_glyph_advance(0, 16, code, Vector2(marks[i][1] + 2, 0))
		_font.set_glyph_offset(0, size, code, Vector2(0, -14))
		_font.set_glyph_size(0, size, code, Vector2(marks[i][1], 18))
		_font.set_glyph_uv_rect(0, size, code, Rect2(marks[i][0], 4, marks[i][1], 18))
		_font.set_glyph_texture_idx(0, size, code, 0)
	return _font
