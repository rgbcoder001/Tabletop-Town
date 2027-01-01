extends RefCounted
## The rules of the sample game: roll a die in turn, first to 15 wins. No screen code in here,
## and every bit of luck comes from rng, so it plays out the same on every computer in a room.
var rng := RandomNumberGenerator.new()
var players := []
var turn := 0

func setup(folks: Array, seed_: int) -> void:
	rng.seed = seed_
	for i in folks.size():
		players.append({"id": i, "total": 0}.merged(folks[i]))

func roll() -> int:
	var n := rng.randi_range(1, 6)
	players[turn % players.size()].total += n
	turn += 1
	return n

func is_over() -> bool:
	return players.any(func(p): return p.total >= 15)

func save() -> Dictionary:
	return {"players": players, "turn": turn, "seed": rng.seed, "state": rng.state}

func restore(d: Dictionary) -> void:
	players = d.players
	turn = d.turn
	rng.seed = d.seed
	rng.state = d.state
