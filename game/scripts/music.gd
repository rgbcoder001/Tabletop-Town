extends Node
## One piece of music for every style, made for this game by tools/music.py. It plays on through menus and
## games, and changes over softly when the style does.
const Access := preload("res://scripts/access.gd")
var _a: AudioStreamPlayer
var _piece := ""

static func of(tree: SceneTree) -> Node:
	var m := tree.root.get_node_or_null("Music")
	if m == null:
		m = load("res://scripts/music.gd").new()
		m.name = "Music"
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(m)
	return m

func play(piece: String) -> void:
	if Access.music == 0 or Access.volume == 0:
		if _a:
			_a.queue_free()
			_a = null
		_piece = ""
		return
	var loud := linear_to_db(Access.volume / 10.0 * Access.music / 10.0 * 0.8)
	if piece == _piece:
		_a.volume_db = loud
		return
	_piece = piece
	if not is_inside_tree():
		await ready
	if _a:
		var old := _a
		var t := create_tween()
		t.tween_property(old, "volume_db", -50.0, 1.2)
		t.tween_callback(old.queue_free)
	var s: AudioStreamOggVorbis = load("res://music/%s.ogg" % piece)
	s.loop = true
	_a = AudioStreamPlayer.new()
	_a.stream = s
	_a.volume_db = -50.0
	add_child(_a)
	_a.play()
	create_tween().tween_property(_a, "volume_db", loud, 1.5)
