extends RefCounted
## Everything a player can adjust to see, hear and control the game their own way.
## Saved with the other settings. options.gd is the screen, pad.gd acts on the controls.
static var text := -1             # 0 normal, 1 large, 2 largest; -1 picks by device
static var contrast := false      # black windows, white text, bright edges
static var names := false         # names over the cars
static var calm := false          # no camera swoops, confetti, shaking, film grain or petals
static var volume := 10           # 0 to 10
static var music := 5              # 0 to 10, beside the volume above
static var tips := true           # explains each step once to somebody new
static var learned := []          # the tips already shown
static var tips_in_tests := false
static var speak := false         # reads cards and the highlighted button aloud
static var rumble := true
static var swap := false          # trade the accept and back buttons
static var hints := true          # which button does what
static var timing := 0            # mini-games: 0 normal, 1 relaxed, 2 very relaxed
static var hold := false          # hold instead of tapping quickly
static var quality := -1          # 0 light, 1 full, 2 lightest, 3 high; -1 picks by device and by how fast it draws
static var slow := 0              # how many steps automatic went down because drawing was slow
static var timed := false         # automatic has made up its mind
static var keys := [KEY_A, KEY_F, KEY_J, KEY_L, KEY_1, KEY_4, KEY_7, KEY_0]      # mini-games, by seat
static var wide := false          # fills the whole screen; F11 or the options
static var duo := 0                # two screens: 0 on, 1 off, 2 swapped
static var quick := false         # phones: as many frames as the screen can show, not 60
static var language := ""          # a code from lang.gd; "" is the language of the device
const KEPT := ["duo", "quick", "language", "wide", "music", "tips", "learned", "text", "contrast", "names", "calm", "volume", "speak", "rumble", "swap", "hints", "timing", "hold", "quality", "keys"]

static func phone() -> bool:
	return OS.has_feature("mobile")

## How richly the 3D world is drawn: 3 full, 2 high, 1 light, 0 lightest.
static func tier() -> int:
	if quality >= 0:
		return [1, 3, 0, 2][quality]
	return maxi((1 if phone() or _built_in() else 3) - slow, 0)

## Graphics inside the processor start with light and never have to struggle first.
static func _built_in() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU

## How much of the screen's resolution the 3D world gets. Light graphics draw about as many
## pixels on every screen, so a 4K screen costs no more than a small one. Text is always sharp.
static func sharpness(px: Vector2) -> float:
	if tier() == 3:
		return 1.0
	return clampf(sqrt([0.6e6, 1.3e6, 7.0e6][tier()] / maxf(px.x * px.y, 1.0)), 0.25, 1.0)

## The most frames a second while something moves; 0 is no limit, so the screen sets the pace.
static func most_frames() -> int:
	return 60 if phone() and not quick else 0

static func show_window() -> void:
	if not phone() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if wide else DisplayServer.WINDOW_MODE_WINDOWED)

static func text_step() -> int:
	return text if text >= 0 else (2 if phone() else 0)

static func text_size() -> float:
	return [1.0, 1.2, 1.4][text_step()]

static func full() -> bool:
	return tier() == 3

## How fast mini-games run on this screen.
static func rate() -> float:
	return [1.0, 0.6, 0.4][timing]

static func key_name(i: int) -> String:
	return OS.get_keycode_string(keys[i])

static func store() -> Dictionary:
	var me = load("res://scripts/access.gd")
	var out := {}
	for k in KEPT:
		out[k] = me.get(k)
	return out

static func recall(d) -> void:
	if not d is Dictionary:
		return
	var me = load("res://scripts/access.gd")
	for k in KEPT:
		if typeof(d.get(k)) == typeof(me.get(k)):
			me.set(k, d[k])
	text = clampi(text, -1, 2)
	timing = clampi(timing, 0, 2)
	volume = clampi(volume, 0, 10)
	if keys.size() != 8 or keys.any(func(k): return not k is int):
		keys = [KEY_A, KEY_F, KEY_J, KEY_L, KEY_1, KEY_4, KEY_7, KEY_0]

## Lights up with a sun that casts shadows. The simpler graphics phones use add such a sun to the finished picture, where
## the numbers are already brightened for the eye, so it would wash everything out. Worked out backwards here, for red,
## green and blue by themselves, so that both kinds of graphics look alike.
## ambient: the light it is added to, linear. 0.8: how squarely the sun meets a board lying flat. `tune`: what a style's own shading adds.
static func shine(sun: DirectionalLight3D, color: Color, energy: float, ambient: Color, tune := 1.0) -> void:
	sun.light_color = color
	sun.light_energy = energy
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	var full := color.srgb_to_linear() * energy * 0.8 * tune
	var out := Color.BLACK
	for i in 3:
		out[i] = pow(pow(ambient[i] + full[i], 1 / 2.2) - pow(ambient[i], 1 / 2.2), 2.2) / 0.8
	var most := maxf(maxf(out.r, out.g), maxf(out.b, 0.001))
	sun.light_energy = most
	sun.light_color = Color(out.r / most, out.g / most, out.b / most).linear_to_srgb()
