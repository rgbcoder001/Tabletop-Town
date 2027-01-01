extends RefCounted
const Access := preload("res://scripts/access.gd")
## What every small 3D stage shares: light, a moving backdrop in the theme's style, and bunting.
const Themes := preload("res://scripts/themes.gd")
const Kit := preload("res://scripts/kit.gd")
const Pixels := preload("res://scripts/pixels.gd")

## wide stretches the backdrop for stages with several people on them.
static func dress(stage: Node3D, kit: Kit, base: Color, dusk := false, wide := 1.0) -> Camera3D:
	var th := Themes.cur
	var cam := Camera3D.new()
	cam.fov = 27
	stage.add_child(cam)
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.62, 0.38, 0)
	var soft := Color("fff2ea").lerp(base, 0.12) if th.art != "retro" else Color("cbb8ff")
	Access.shine(sun, Color("ffd0a0") if dusk else th.sun, 1.0, soft.srgb_to_linear() * 0.48)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5 if th.art != "retro" else 0.5
	sun.directional_shadow_max_distance = 40 * wide
	stage.add_child(sun)
	var rim := OmniLight3D.new()
	rim.position = Vector3(-5, 5, -3)
	rim.light_color = base.lightened(0.5)
	rim.light_energy = 2.0
	rim.omni_range = 14
	stage.add_child(rim)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = base
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = soft
	e.ambient_light_energy = 0.48
	e.glow_enabled = th.low == 0.0
	e.glow_intensity = 0.35 if th.art != "hd2d" else 0.9
	e.glow_hdr_threshold = 1.6 if th.art != "retro" else 2.2
	we.environment = e
	stage.add_child(we)
	# The backdrop: rays, speed lines, drifting lights or stepped bands
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 top : source_color;
uniform vec3 low : source_color;
uniform int kind = 0;
uniform vec2 mid = vec2(0.5, 0.5);
void fragment() {
	vec2 p = UV - mid;
	p.x *= 1.5;
	float y = clamp(UV.y * 1.7 - 0.25, 0.0, 1.0);
	vec3 c = mix(top, low, kind == 3 ? floor(y * 7.0) / 7.0 : y);
	float a = atan(p.y, p.x);
	float r = length(p);
	if (kind == 0) c = mix(c, vec3(1.0), 0.13 * step(0.5, fract(a * 12.0 / 6.2832 + TIME * 0.02)));
	if (kind == 1) {
		float n = fract(sin(floor(a * 44.0 / 6.2832) * 91.7 + floor(TIME * 9.0) * 0.37) * 4375.5);
		float line = smoothstep(0.34, 0.5, abs(fract(a * 44.0 / 6.2832) - 0.5)) * smoothstep(0.10 + n * 0.10, 0.34, r);
		c = mix(c, vec3(1.0), line * 0.75);
	}
	if (kind == 2) {
		for (int i = 0; i < 12; i++) {
			float f = float(i);
			vec2 q = vec2(fract(f * 0.37 + TIME * 0.008 * (1.0 + mod(f, 3.0))), fract(f * 0.61 - TIME * 0.012)) - UV;
			q.x *= 1.5;
			c = mix(c, vec3(1.0), 0.22 * smoothstep(0.035 + 0.012 * mod(f, 4.0), 0.03 + 0.012 * mod(f, 4.0), length(q)));
		}
	}
	if (kind == 4) {          // stars over a glowing haze
		c = mix(mix(top, vec3(0.02, 0.01, 0.07), 0.72), mix(low, vec3(0.16, 0.06, 0.3), 0.6), y);
		vec2 g = UV * vec2(36.0, 24.0);
		vec2 i = floor(g);
		float r1 = fract(sin(dot(i, vec2(12.9898, 78.233))) * 43758.5453);
		float r2 = fract(r1 * 57.31);
		float r3 = fract(r2 * 91.7);
		float s = step(0.66, r3) * smoothstep(0.13, 0.03, length(fract(g) - vec2(0.2 + r1 * 0.6, 0.2 + r2 * 0.6)));
		c += vec3(1.0, 0.95, 0.85) * s * (0.6 + 0.4 * sin(TIME * 2.0 + r1 * 40.0));
	}
	ALBEDO = c;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("top", th.sky_top[3] if dusk else base.lerp(Color.WHITE, 0.12))
	m.set_shader_parameter("low", th.sky_low[3] if dusk else base.lerp(Color(1, 0.98, 0.92), 0.7))
	m.set_shader_parameter("kind", {"story": 0, "retro": 1, "modern": 2, "pixel": 3, "sprite": 3, "hd2d": 2}[th.art] if th.world != "space" else 4)
	var quad := QuadMesh.new()
	quad.size = Vector2(30, 20) * wide
	kit.put(stage, quad, Vector3(0, 3.0, -11.0 - (wide - 1.0) * 6.0), m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if th.art == "sprite":
		Pixels.lens(cam)
	if th.art == "hd2d":
		var lens := CameraAttributesPractical.new()
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = 15.0 * wide
		lens.dof_blur_far_transition = 7.0 * wide
		lens.dof_blur_amount = 0.09
		cam.attributes = lens
	return cam

## Two poles with a sagging string of flags and lamps between them.
static func bunting(stage: Node3D, kit: Kit, half: float, z: float, high := 4.5) -> void:
	for x in [-half, half]:
		kit.cyl(stage, 0.09, 0.09, high + 0.15, Vector3(x, 0, z), Color("8a5f3c"), 8)
	var n := int(half * 3.0)
	for i in range(1, n):
		var k := float(i) / n
		var p := Vector3(lerpf(-half, half, k), high - sin(k * PI) * 0.55, z)
		if i % 2:
			var flag := kit.cyl(stage, 0.0, 0.25, 0.42, Vector3.ZERO, Themes.cur.wheel[(i / 2) % 4], 4)
			flag.position = p - Vector3(0, 0.2, 0)
			flag.scale.z = 0.25
		else:
			kit.ball(stage, 0.12, p, Color("fff0b0"), 1.0, 1.2)
