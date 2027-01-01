extends RefCounted
## Secret goal targets for every story and length, tuned so a player who chases a goal makes
## it a little more than half the time. tests/balance.sh targets prints new ones.
const ALL := {
	"life 1": {"early": 88, "broke": 15, "mattress": 169, "table": 62, "ox": 59, "laugh": 67, "hats": 5, "loyal": 5, "level": 29, "story": 7},
	"life 2": {"early": 217, "broke": 37, "mattress": 416, "table": 127, "ox": 108, "laugh": 147, "hats": 8, "loyal": 5, "level": 60, "story": 13},
	"life 4": {"early": 462, "broke": 77, "mattress": 894, "table": 251, "ox": 214, "laugh": 297, "hats": 11, "loyal": 5, "level": 119, "story": 25},
	"life 8": {"early": 1066, "broke": 167, "mattress": 1972, "table": 499, "ox": 428, "laugh": 581, "hats": 12, "loyal": 5, "level": 238, "story": 50},
	"fantasy 1": {"early": 158, "broke": 16, "mattress": 263, "table": 59, "ox": 74, "laugh": 76, "hats": 6, "loyal": 35, "level": 31, "story": 6},
	"fantasy 2": {"early": 361, "broke": 38, "mattress": 631, "table": 114, "ox": 116, "laugh": 149, "hats": 13, "loyal": 62, "level": 59, "story": 13},
	"fantasy 4": {"early": 725, "broke": 79, "mattress": 1280, "table": 239, "ox": 238, "laugh": 297, "hats": 26, "loyal": 98, "level": 115, "story": 25},
	"fantasy 8": {"early": 1509, "broke": 147, "mattress": 2646, "table": 467, "ox": 452, "laugh": 574, "hats": 51, "loyal": 97, "level": 231, "story": 49},
	"space 1": {"early": 150, "broke": 11, "mattress": 256, "table": 60, "ox": 71, "laugh": 80, "hats": 6, "loyal": 36, "level": 31, "story": 7},
	"space 2": {"early": 336, "broke": 24, "mattress": 591, "table": 112, "ox": 112, "laugh": 164, "hats": 13, "loyal": 63, "level": 60, "story": 13},
	"space 4": {"early": 686, "broke": 49, "mattress": 1206, "table": 234, "ox": 221, "laugh": 316, "hats": 26, "loyal": 96, "level": 123, "story": 26},
	"space 8": {"early": 1361, "broke": 99, "mattress": 2469, "table": 466, "ox": 421, "laugh": 636, "hats": 50, "loyal": 97, "level": 232, "story": 51},
}

static func of(story: String, lands: int) -> Dictionary:
	return ALL.get("%s %d" % [story, lands], ALL["life 1"])
