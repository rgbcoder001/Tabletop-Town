extends RefCounted
## Every game in the app. To add one, put it in a folder of its own under games/ and list it here.
## ADDING_GAMES.md explains the rest. Raise VERSION in net.gd too, so that online everybody has the same games.
const APP := "Tabletop Town"

##   file   its saved games start with this; never change it once people have the game
##   cover  optional: a Control with open() and fit(panel_height), shown behind the Choose a game screen
static var list := [
	{"id": "scenic", "name": "The Scenic Route", "about": "A drive through life, an adventure or the stars. Spin, take the fork and see what happens.",
		"time": "15 minutes to 2 hours", "least": 2, "most": 8, "scene": "res://games/scenic/scenic.tscn", "cover": "res://games/scenic/cover.gd", "file": "journey", "saves": ["", "-party"]},
]

static func of(id: String) -> Dictionary:
	for q in list:
		if q.id == id:
			return q
	return {}

static func has(id: String) -> bool:
	return not of(id).is_empty()

static func scene(id: String) -> String:
	return of(id).get("scene", "res://hub.tscn")
