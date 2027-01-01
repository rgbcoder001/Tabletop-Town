extends RefCounted
const Access := preload("res://scripts/access.gd")
## Visual themes. Add one by copying an entry and changing the colors.
## art = how things are drawn: story, retro, modern, pixel, sprite or hd2d.
## low = resolution of the 3D world when it is drawn in chunky pixels (0: full)
## sprites = people, cars and monsters are flat pixel sprites (see pixels.gd)

static var cur: Dictionary = {}
const ORDER := ["story", "retro", "modern", "pixel", "sprite", "hd2d"]

static func all() -> Dictionary:
	return {
		"story": {"id": "story", "art": "story", "name": "Storybook", "turf": [Color("86c96a"), Color("5fbf7c"), Color("b4cc58"), Color("e6b85c")], "rock": Color("b59a86"), "snow": Color("fffaf2"), "water": Color("3fa9d8"), "sun": Color("fff0d8"), "light": false, "radius": 10, "slant": 0.0,
			"ink": Color("1d2344"), "bg": Color("141a38"), "deep": Color("141a38"), "panel": Color("262e57"), "raised": Color("35407a"),
			"text": Color("fff3dc"), "soft": Color("b9c0e2"), "accent": Color("ff6b57"), "gold": Color("ffd27a"), "edge": Color.TRANSPARENT,
			"sky_top": [Color("ff9d86"), Color("6cc4dd"), Color("7fc3d6"), Color("e0697a"), Color("151a42")],
			"sky_low": [Color("ffe0b0"), Color("d8f3ee"), Color("ffe6a6"), Color("ffb879"), Color("3b3f82")],
			"land": [Color("f0a284"), Color("7dc59a"), Color("b9bf62"), Color("cf8157"), Color("39487f")],
			"road": Color("2c3154"), "line": Color("ffe3a1"), "tile": Color("fff8ea"), "wheel": [Color("ff6b57"), Color("fff3dc"), Color("2f7f9e"), Color("ffc145")]},
		"retro": {"id": "retro", "art": "retro", "name": "90s Anime", "turf": [Color("52b55c"), Color("2f9c74"), Color("a8b43c"), Color("dc8a4a")], "rock": Color("8a6f94"), "snow": Color("fff6ff"), "water": Color("1f7fd6"), "sun": Color("ffe2c4"), "light": false, "radius": 2, "slant": 0.18,
			"ink": Color("150f2b"), "bg": Color("1a1038"), "deep": Color("100a26"), "panel": Color("2c1b58"), "raised": Color("472b85"),
			"text": Color("fff6e6"), "soft": Color("c9b6ee"), "accent": Color("ff4f8b"), "gold": Color("ffe14d"), "edge": Color("35d6d0"),
			"sky_top": [Color("ff6f91"), Color("1f6fd1"), Color("2a86dc"), Color("c2357f"), Color("170c46")],
			"sky_low": [Color("ffc68a"), Color("9be0f2"), Color("ffe58f"), Color("ff8a4c"), Color("6a2c91")],
			"land": [Color("d9785f"), Color("3f9e58"), Color("88a63a"), Color("a8503d"), Color("352a72")],
			"road": Color("4b4668"), "line": Color("fff6e6"), "tile": Color("fff6e6"), "wheel": [Color("ff4f8b"), Color("35d6d0"), Color("ffe14d"), Color("7a4be0")]},
		"modern": {"id": "modern", "art": "modern", "name": "Modern Anime", "turf": [Color("a5e59a"), Color("7fe0b4"), Color("b6ea8c"), Color("ffc9dc")], "rock": Color("b9b4d6"), "snow": Color("ffffff"), "water": Color("4fc6f2"), "sun": Color("fff8ee"), "light": true, "radius": 18, "slant": 0.0,
			"ink": Color("2a3a66"), "bg": Color("dcebfb"), "deep": Color("c9dbf2"), "panel": Color("ffffff"), "raised": Color("e6f0fd"),
			"text": Color("26345e"), "soft": Color("56668f"), "accent": Color("ff86ab"), "gold": Color("8a5606"), "edge": Color("a9d3f7"),
			"sky_top": [Color("ffb3c7"), Color("2f9bf0"), Color("48aef5"), Color("8d7be8"), Color("1c2a78")],
			"sky_low": [Color("fff0e0"), Color("d4f3ff"), Color("e8fbff"), Color("ffc3b0"), Color("7a7fe0")],
			"land": [Color("a8dcb0"), Color("6fd3a0"), Color("8fd98a"), Color("b79ad0"), Color("4a5fb5")],
			"road": Color("7f92bd"), "line": Color("ffffff"), "tile": Color("ffffff"), "wheel": [Color("8fd0ff"), Color("ffffff"), Color("ffb3cc"), Color("c9b8ff")]},
		"pixel": {"id": "pixel", "art": "pixel", "name": "Pixel Fantasy", "low": 0.4, "turf": [Color("9fce68"), Color("78bd66"), Color("b5cc5c"), Color("d9b766")], "rock": Color("a8957e"), "snow": Color("f6f4ff"), "water": Color("4a8fd8"), "sun": Color("fff3d6"), "light": true, "radius": 5, "slant": 0.0,
			"ink": Color("2b2a45"), "bg": Color("c3d3ea"), "deep": Color("b3c2dd"), "panel": Color("fbfaf4"), "raised": Color("dfe8f7"),
			"text": Color("2d3355"), "soft": Color("566188"), "accent": Color("ffb648"), "gold": Color("885507"), "edge": Color("6f8fd0"),
			"sky_top": [Color("f7cfae"), Color("9fd4ee"), Color("a9daf0"), Color("d7a2c0"), Color("3a3f7d")],
			"sky_low": [Color("fdf0d2"), Color("e8f7f0"), Color("f6f3cf"), Color("f7d3b0"), Color("8386c4")],
			"land": [Color("c3cf83"), Color("93c973"), Color("aac968"), Color("c9aa6a"), Color("6d86a8")],
			"road": Color("c9b48e"), "line": Color("a88f68"), "tile": Color("f7edd3"), "wheel": [Color("e8c988"), Color("fbf4df"), Color("8fb3e8"), Color("e59a8f")]},
		"sprite": {"id": "sprite", "art": "sprite", "name": "16-Bit", "low": 0.3, "sprites": true, "turf": [Color("58b848"), Color("38a068"), Color("a0b838"), Color("d09850")], "rock": Color("987858"), "snow": Color("f0f0f8"), "water": Color("3878e0"), "sun": Color("fff4e0"), "light": false, "radius": 4, "slant": 0.0,
			"ink": Color("101030"), "bg": Color("101848"), "deep": Color("0c1238"), "panel": Color("20308c"), "raised": Color("3850b8"),
			"text": Color("ffffff"), "soft": Color("c8d5fc"), "accent": Color("ffb030"), "gold": Color("ffe058"), "edge": Color("e8f0ff"),
			"sky_top": [Color("f8a070"), Color("58a8f0"), Color("60b0f0"), Color("b060b0"), Color("181850")],
			"sky_low": [Color("f8d8a0"), Color("c8f0f8"), Color("f0f0c0"), Color("f8b080"), Color("5050a0")],
			"land": [Color("c8a070"), Color("58b060"), Color("90b048"), Color("b87048"), Color("384878")],
			"road": Color("685848"), "line": Color("f8e8b0"), "tile": Color("f0e0b8"), "wheel": [Color("e84848"), Color("f8f0d8"), Color("3880e0"), Color("f8c030")]},
		"hd2d": {"id": "hd2d", "art": "hd2d", "name": "HD-2D", "sprites": true, "turf": [Color("6f9a48"), Color("4f8a5c"), Color("a39a48"), Color("bd8a50")], "rock": Color("8a7868"), "snow": Color("f2eef4"), "water": Color("2a7f9a"), "sun": Color("ffd9a0"), "light": false, "radius": 3, "slant": 0.0,
			"ink": Color("1a1620"), "bg": Color("191a26"), "deep": Color("12131c"), "panel": Color("232433"), "raised": Color("3b3a52"),
			"text": Color("f8efdc"), "soft": Color("bdb4a8"), "accent": Color("e0a84c"), "gold": Color("ffd88a"), "edge": Color("a8895a"),
			"sky_top": [Color("e88a5a"), Color("6a94b8"), Color("7aa0b8"), Color("a85a70"), Color("14163a")],
			"sky_low": [Color("ffd090"), Color("f4dcb4"), Color("f8e0a8"), Color("f8a868"), Color("3a3c70")],
			"land": [Color("c08a68"), Color("5f9068"), Color("94945a"), Color("a86a4a"), Color("2e3a5c")],
			"road": Color("54483f"), "line": Color("e8cf9a"), "tile": Color("d8c49c"), "wheel": [Color("c05a44"), Color("f0e2c0"), Color("3f7f8f"), Color("dca648")]},
	}

## world = life, fantasy or space: the story colors the land without changing the style.
static func use(id: String, world := "life") -> void:
	cur = all().get(id, all().story)
	cur["world"] = world
	cur.merge({"low": 0.0, "sprites": false})
	if Access.contrast:
		cur.merge({"light": false, "slant": 0.0, "ink": Color.BLACK, "bg": Color.BLACK, "deep": Color("0a0a0a"), "panel": Color.BLACK, "raised": Color("2c2c2c"), "text": Color.WHITE, "soft": Color("e4e4e4"), "accent": Color("ffd42a"), "gold": Color("ffe55c"), "edge": Color.WHITE}, true)
	cur["leaf"] = Color(0.16, 0.56, 0.33)
	if WORLDS.has(world):
		var w: Dictionary = WORLDS[world]
		cur.turf = range(4).map(func(i): return (cur.turf[i] as Color).lerp(w.turf[i], w.mix))
		for k in ["rock", "water", "leaf"]:
			cur[k] = (cur[k] as Color).lerp(w[k], w.mix)

const WORLDS := {
	"fantasy": {"mix": 0.5, "turf": [Color("8cc152"), Color("4fa574"), Color("d2a63c"), Color("9a86b8")], "rock": Color("8f8798"), "water": Color("3f8fc0"), "leaf": Color("2f7f4a")},
	"space": {"mix": 0.78, "turf": [Color("a98be0"), Color("52bfb6"), Color("d884b0"), Color("e0a060")], "rock": Color("6b5f92"), "water": Color("46e0b4"), "leaf": Color("e0609a")}}

## Player colors, darkened or lightened until they can be read on the windows.
static func legible(c: Color) -> Color:
	var out := c
	var need := 7.0 if Access.contrast else 4.5
	for i in 40:
		if contrast(out, cur.panel) >= need:
			break
		out = out.darkened(0.06) if cur.light else out.lightened(0.06)
	return out

## How far apart two colors are in brightness, 1 to 21, as the web accessibility rules count it.
static func contrast(a: Color, b: Color) -> float:
	var l := [a, b].map(func(c):
		var s: Color = c.srgb_to_linear()
		return 0.2126 * s.r + 0.7152 * s.g + 0.0722 * s.b)
	return (maxf(l[0], l[1]) + 0.05) / (minf(l[0], l[1]) + 0.05)
