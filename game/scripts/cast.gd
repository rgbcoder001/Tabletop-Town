extends RefCounted
## The people you can play: 32 men, then 32 women, and the colors and hairstyles to change them with.
## A player keeps their choice as four small numbers, [person, skin, hair color, hairstyle], so it
## saves and travels easily. Add rows at the end of a list; never reorder, or saved choices change.
const MEN := 32

const SKINS := [Color("ffe3d3"), Color("ffd6b8"), Color("f5c9a3"), Color("ebb88a"), Color("dca371"), Color("cb8f5e"),
	Color("b97b4d"), Color("a4693f"), Color("8c5635"), Color("74452b"), Color("5b3523"), Color("46281b")]
const SKIN_NAMES := ["Porcelain", "Fair", "Light", "Golden", "Honey", "Tan", "Caramel", "Bronze", "Brown", "Cocoa", "Deep brown", "Ebony"]

const HAIRS := [Color("211d26"), Color("33262a"), Color("442c22"), Color("5f3d2b"), Color("84502f"), Color("aa7040"),
	Color("cf9e55"), Color("edcb7e"), Color("8f3d28"), Color("d9643f"), Color("a5a4ac"), Color("b03a62"),
	Color("3a5bd0"), Color("f08cb8"), Color("d2c4f0"), Color("7fc9a8")]
const HAIR_NAMES := ["Black", "Soft black", "Dark brown", "Brown", "Chestnut", "Caramel", "Honey", "Blonde", "Auburn", "Copper", "Gray", "Berry", "Blue", "Pink", "Lavender", "Mint"]

## Eye colors are part of the person.
const EYES := [Color("5a3a26"), Color("8a5a30"), Color("3f8a5a"), Color("3a78d0"), Color("4a7fd8"), Color("a04fc0")]

const STYLES := ["Spiky", "Long and loose", "Short with a headband", "Bunches with bows", "Buzz cut", "Side part", "Quiff", "Short curls",
	"Curtains", "Bun and undercut", "Afro", "Wavy, to the shoulder", "Shaved", "Locs", "Long with bangs", "Bob",
	"High ponytail", "Top bun", "Side braid", "Two braids", "Long curls", "Half up with a ribbon", "Short and choppy", "Wavy bob"]

# name, skin, hair color, hairstyle, eyes, detail
const ROWS := [
	["Sam", 1, 12, 0, 1, ""],
	["Juniper", 8, 3, 2, 4, ""],
	["Milo", 1, 7, 8, 3, ""],
	["Otis", 3, 15, 2, 2, ""],
	["Mateo", 5, 0, 5, 0, "stubble"],
	["Santiago", 4, 1, 6, 0, ""],
	["Diego", 6, 0, 7, 0, "goatee"],
	["Javier", 3, 2, 8, 1, ""],
	["Rafael", 7, 0, 4, 0, "beard"],
	["Emilio", 2, 3, 5, 2, "glasses"],
	["Luis", 5, 1, 22, 0, "mustache"],
	["Andres", 6, 2, 9, 1, "beard"],
	["Hector", 4, 10, 5, 0, "mustache"],
	["Nico", 3, 4, 7, 2, "freckles"],
	["Beto", 7, 1, 6, 0, ""],
	["Joaquin", 5, 0, 11, 0, "stubble"],
	["Paolo", 4, 0, 5, 0, ""],
	["Migs", 3, 0, 6, 0, "glasses"],
	["Jericho", 6, 0, 22, 0, ""],
	["Carlo", 5, 1, 8, 0, ""],
	["Bayani", 7, 0, 9, 0, "goatee"],
	["Kiko", 4, 3, 0, 0, ""],
	["Enzo", 2, 1, 8, 0, "mole"],
	["Dante", 6, 0, 4, 0, "stubble"],
	["Jun", 5, 10, 4, 0, "glasses"],
	["Rico", 7, 0, 7, 0, ""],
	["Nonoy", 6, 1, 5, 0, "mustache"],
	["Lito", 5, 0, 2, 0, ""],
	["Gab", 3, 5, 22, 1, ""],
	["Marco", 4, 2, 11, 0, "goatee"],
	["Malik", 10, 0, 4, 0, "beard"],
	["Andre", 9, 0, 13, 0, ""],

	["Robin", 3, 9, 1, 2, ""],
	["Ziggy", 0, 14, 3, 5, ""],
	["Hazel", 6, 0, 22, 2, ""],
	["Pepper", 9, 11, 3, 1, ""],
	["Valentina", 4, 2, 20, 1, ""],
	["Camila", 5, 0, 1, 0, "mole"],
	["Lucia", 3, 3, 23, 1, ""],
	["Ximena", 6, 0, 19, 0, ""],
	["Guadalupe", 7, 0, 18, 0, ""],
	["Marisol", 5, 5, 20, 1, "freckles"],
	["Paloma", 2, 8, 15, 2, "glasses"],
	["Daniela", 4, 1, 16, 0, ""],
	["Yesenia", 7, 1, 17, 0, ""],
	["Catalina", 3, 6, 11, 1, ""],
	["Rosa", 5, 10, 17, 0, "glasses"],
	["Esperanza", 8, 0, 7, 0, ""],
	["Maricel", 4, 0, 14, 0, ""],
	["Althea", 3, 0, 21, 0, ""],
	["Jasmine", 4, 0, 11, 0, ""],
	["Bea", 2, 1, 15, 0, "glasses"],
	["Tala", 6, 0, 16, 0, "mole"],
	["Ligaya", 7, 0, 14, 0, ""],
	["Divina", 5, 3, 20, 0, ""],
	["Joy", 4, 1, 23, 0, ""],
	["Rosalie", 6, 1, 18, 0, ""],
	["Kim", 3, 4, 14, 0, ""],
	["Mutya", 5, 0, 19, 0, ""],
	["Lola Nena", 5, 10, 15, 0, "glasses"],
	["Angel", 4, 5, 21, 0, ""],
	["Bianca", 2, 2, 16, 1, "freckles"],
	["Nia", 10, 0, 10, 0, ""],
	["Imani", 9, 0, 13, 0, "mole"],
]

## The choices a person starts with.
static func plain(i: int) -> Array:
	return [i, ROWS[i][1], ROWS[i][2], ROWS[i][3]]

## Turns any stored or received choice into a valid one.
static func tidy(c, fallback := 0) -> Array:
	if not (c is Array and c.size() == 4):
		return plain(fallback)
	for v in c:
		if not (v is int or v is float):
			return plain(fallback)
	return [clampi(int(c[0]), 0, ROWS.size() - 1), clampi(int(c[1]), 0, SKINS.size() - 1), clampi(int(c[2]), 0, HAIRS.size() - 1), clampi(int(c[3]), 0, STYLES.size() - 1)]

static func look(c: Array) -> Dictionary:
	var r: Array = ROWS[c[0]]
	return {"skin": SKINS[c[1]], "hair": HAIRS[c[2]], "cut": c[3], "eye": EYES[r[4]], "detail": r[5], "woman": c[0] >= MEN}
