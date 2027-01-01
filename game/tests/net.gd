extends SceneTree
## Checks the online room without the game: codes, order, secrecy, dropping out and coming back.
const Net := preload("res://scripts/net.gd")
const Server := preload("res://scripts/room_server.gd")
var bad := 0
func check(what: String, ok: bool) -> void:
	if not ok:
		bad += 1
		print("FAILED ", what)
func _initialize() -> void: run()
func until(f: Callable, ms := 6000) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		if f.call():
			return true
		await process_frame
	return false
func person(name: String) -> Node:
	var n = Net.new()
	n.use_key(name.sha256_text())
	root.add_child(n)
	return n
func run() -> void:
	for i in 300:
		var ip := "%d.%d.%d.%d" % [randi() % 256, randi() % 256, randi() % 256, randi() % 256]
		var port := Server.PORT + randi() % 16
		var secret := randi() % (1 << 24)
		var u: Dictionary = Net.unpack(" " + Net.pack(ip, port, secret).to_lower())
		check("code for " + ip, u.get("where") == "ws://%s:%d" % [ip, port] and u.get("code") == "R%d" % secret)
	check("nonsense codes", Net.unpack("hello").is_empty() and Net.unpack("AAAA-AAAA-AAA1").is_empty() and Net.unpack("").is_empty())
	check("server codes", Net.unpack("play.example.com/abcdef") == {"where": "ws://play.example.com:%d" % Server.PORT, "code": "ABCDEF"} and Net.unpack("wss://x.org/abcdef").where == "wss://x.org")
	check("private addresses", Net.is_private("100.99.1.2") and Net.is_private("192.168.0.4") and not Net.is_private("8.8.4.4") and not Net.is_private("100.20.0.1"))
	var a = person("ana")
	check("opens", a.open_here(1234, false))
	check("host gets in", await until(func(): return a.state == "in"))
	check("host is host", a.host)
	var b = person("ben")
	b.join(a.where, a.code)
	check("friend gets in", await until(func(): return b.state == "in" and a.online.size() == 2))
	var c = person("cat")
	var why := [""]
	c.refused.connect(func(w): why[0] = w)
	c.join(a.where, "R999")
	await until(func(): return why[0] != "")
	check("wrong code is refused", why[0] == "code")
	c.queue_free()
	# Order and ownership
	for n in [a, b]:
		n.run = 1
		n.turn = 0
	a.seats = [a.me, b.me, ""]
	a.tell_snap({"game": {"x": 1}, "seats": [a.me, b.me, ""]})
	check("copy arrives", await until(func(): return b.snap.get("run", 0) == 1))
	var at: String = a.next()
	b.next()
	for i in 20:
		a.pick("1:0:%d" % (i + 1), 0, i)
		b.pick("1:0:%d" % (i + 1), 1, i)
	check("everything arrives", await until(func(): return a.inbox.size() == 20 and b.inbox.size() == 20 and a.inbox["1:0:20"].size() == 2 and b.inbox["1:0:20"].size() == 2))
	check("same order everywhere", str(a.inbox) == str(b.inbox))
	b.pick("1:0:50", 0, "cheat")
	b.pick("1:0:50", 1, "fine")
	await until(func(): return a.inbox.get("1:0:50", []).size() > 0)
	a.pick("1:0:50", 1, "too late")
	await until(func(): return false, 300)
	check("nobody answers for others", str(a.inbox["1:0:50"]) == str([[1, "fine"]]))
	# A line that drops, a choice made meanwhile, and a device that starts over
	a.server.set_process(false)
	b._ws.close()
	b._lost()
	check("notices", b.state == "lost")
	b.pick("1:0:60", 1, "offline")
	a.server.set_process(true)
	check("comes back", await until(func(): return b.state == "in"))
	check("what was said offline arrives", await until(func(): return a.inbox.has("1:0:60")))
	b.free()
	check("host sees them gone", await until(func(): return a.online.size() == 1))
	check("computer may step in", a.away(1) and a.away_for(1) >= 0)
	a.turn = 1
	a.tell_snap({"game": {"x": 2}, "seats": [a.me, b.me if is_instance_valid(b) else "ben".sha256_text().sha256_text().left(12), ""]})
	a.pick("1:1:1", 0, 7)
	b = person("ben")
	b.join(a.where, a.code)
	check("restarted device catches up", await until(func(): return b.snap.get("turn", -1) == 1 and b.inbox.has("1:1:1")))
	check("history is dropped", not b.inbox.has("1:0:1"))
	check("same device, same seat", b.mine(1))
	# The host's game closes and opens again with the same code
	var port: int = a.server.port
	a.free()
	check("friend notices", await until(func(): return b.state == "lost", 15000))
	a = person("ana")
	check("opens again", a.open_here(1234, false) and a.server.port == port)
	check("friend returns alone", await until(func(): return b.state == "in" and a.online.size() == 2, 9000))
	# Rubbish must not hurt the server
	var raw := StreamPeerTCP.new()
	raw.connect_to_host("127.0.0.1", port)
	await until(func():
		raw.poll()
		return raw.get_status() == StreamPeerTCP.STATUS_CONNECTED)
	raw.put_data("GET / HTTP/1.1\r\n\r\n".to_utf8_buffer())
	for junk in [PackedByteArray([1]), PackedByteArray([255, 255, 255, 255, 9]), var_to_bytes({"t": "say"}), var_to_bytes([1]), var_to_bytes({"t": "enter"}), var_to_bytes({"t": "say", "tag": 1, "d": {"k": "pick", "key": 5, "seat": "x"}}), var_to_bytes({"t": "say", "slot": "snap", "d": {"k": "snap", "game": {}, "run": 9, "seats": []}})]:
		b._ws.put_packet(junk)
	await until(func(): return false, 500)
	check("survives rubbish", a.state == "in" and b.state == "in" and a.run == 0)
	print("net: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(bad)
