extends "res://games/scenic/board_view.gd"
## The board behind the Choose a game screen while this game is highlighted.
const Classic := preload("res://games/scenic/classic.gd")

func open() -> void:
	Stories.use("life")
	var g0 = Classic.new()
	g0.story_id = "life"
	g0.lands = 1
	g0.setup([], 7)
	look = "menu"
	setup(g0)

func fit(top: float) -> void:
	room = maxf((top - 100) / 490.0, 0.5)
	center_y = (top - 66) / 2
