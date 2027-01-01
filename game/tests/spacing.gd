extends SceneTree
## Checks that no two spaces on a Classic board sit on top of each other, over many random boards.
func _init() -> void:
	var T = load("res://scripts/themes.gd")
	T.use("story")
	var worst := 99.0
	var bad := 0
	var tight := {}
	for k in 60:
		var g = load("res://games/scenic/classic.gd").new()
		g.lands = [1, 1, 2, 4, 8][k % 5]
		g.setup([], k)
		var l = load("res://games/scenic/land.gd").new()
		l._rng.seed = g.rng.seed
		l.flip = 1.0 if k % 2 else -1.0
		l.measure(g.lands)
		l._roads(true)
		l._place_spaces(true)
		var low := 99.0
		for i in l.spots.size():
			for j in i:
				if absf(l.spots[i].x - l.spots[j].x) > 9.0:
					continue
				var big: bool = g.is_stop(i) or g.is_stop(j)
				var gap: float = l.spots[i].distance_to(l.spots[j]) - (0.4 if big else 0.0)
				if gap < 2.2:
					tight["lands %d: %s %s" % [g.lands, l.spot_lane[i].slice(0, 2), l.spot_lane[j].slice(0, 2)]] = snappedf(gap, 0.01)
				low = minf(low, l.spots[i].distance_to(l.spots[j]) - (0.4 if big else 0.0))
		worst = minf(worst, low)
		bad += 1 if low < 2.2 else 0
		l.free()
	print("closest spaces %.2f apart (icons are 1.75 wide), crowded boards %d of 60" % [worst, bad])
	for t in tight:
		print("  ", t, " ", tight[t])
	quit()
