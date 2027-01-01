extends SceneTree
## A room server without a game, for a computer everybody can reach. Started by server.sh.
## Args after --: [port]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s = load("res://scripts/room_server.gd").new()
	var port := int(a[0]) if a.size() > 0 else 24565
	Engine.max_fps = 120
	if not s.open(port):
		print("Port %d is taken." % port)
		quit(1)
		return
	root.add_child(s)
	print("Rooms are open on TCP port %d. Press Ctrl+C to stop." % port)
