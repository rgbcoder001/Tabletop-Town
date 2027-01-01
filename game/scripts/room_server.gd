extends Node
## Passes messages between players who can't reach each other directly. It knows nothing about the
## game: it numbers every message, sends it to everybody in the room in the same order, and keeps
## what a latecomer needs. Runs inside the host's game, or on its own with server.sh.
const PORT := 24565
const MAX_ROOMS := 200
const MAX_PEOPLE := 16
const MAX_BYTES := 1 << 20
const QUIET := 12000             # ms without a word before somebody counts as gone
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var port := 0
var only := ""                   # inside a game: the one room there is
var lag := 0                     # tests: ms to hold every message back, each way
var _tcp := TCPServer.new()
var _links := []                 # {ws, ip, id, room, seen, since}
var _rooms := {}                 # code -> {host, slots, log, next, empty}
var _misses := {}                # address -> [wrong codes, time of the first]
var _late := []                  # [time, callable]

## Tries a few ports, so a second game on the same computer works too.
func open(first := PORT, tries := 1) -> bool:
	for i in tries:
		if _tcp.listen(first + i) == OK:
			port = first + i
			return true
	return false

func _exit_tree() -> void:
	for l in _links:
		l.ws.close(1001, "closing")
	_tcp.stop()

func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	while not _late.is_empty() and _late[0][0] <= now:
		_late.pop_front()[1].call()
	while _tcp.is_connection_available():
		var s := _tcp.take_connection()
		if _links.size() >= MAX_ROOMS * 4:
			s.disconnect_from_host()
			continue
		s.set_no_delay(true)
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = MAX_BYTES
		ws.outbound_buffer_size = MAX_BYTES * 2
		ws.max_queued_packets = 4096
		var ip := s.get_connected_host()
		if ws.accept_stream(s) == OK:
			_links.append({"ws": ws, "ip": ip, "id": "", "room": "", "seen": now})
	for l in _links.duplicate():
		l.ws.poll()
		match l.ws.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				while l.ws.get_available_packet_count() > 0:
					l.seen = now
					var raw: PackedByteArray = l.ws.get_packet()
					var m = bytes_to_var(raw) if raw.size() >= 4 else null      # plain data only, never objects
					if m is Dictionary:
						if lag > 0:
							_late.append([now + lag, _heard.bind(l, m)])
						else:
							_heard(l, m)
				if now - l.seen > QUIET:
					_drop(l)
			WebSocketPeer.STATE_CLOSED:
				_drop(l)
			_:
				if now - l.seen > QUIET:
					_drop(l)
	for code in _rooms.keys():
		var r: Dictionary = _rooms[code]
		if r.empty > 0 and now - r.empty > 3600000 and only == "":      # an hour with nobody in it
			_rooms.erase(code)

func _send(l: Dictionary, m: Dictionary) -> void:
	if lag > 0:
		_late.append([Time.get_ticks_msec() + lag, func():
			if l.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
				l.ws.put_packet(var_to_bytes(m))])
	elif l.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		l.ws.put_packet(var_to_bytes(m))

func _inside(code: String) -> Array:
	return _links.filter(func(l): return l.room == code)

func _presence(code: String) -> void:
	var ids := _inside(code).map(func(l): return l.id)
	for l in _inside(code):
		_send(l, {"t": "who", "ids": ids})

func _drop(l: Dictionary) -> void:
	_links.erase(l)
	l.ws.close()
	var code: String = l.room
	l.room = ""
	if _rooms.has(code):
		if _inside(code).is_empty():
			_rooms[code].empty = Time.get_ticks_msec()
		_presence(code)

func _no(l: Dictionary, why: String) -> void:
	_send(l, {"t": "no", "why": why})

func _heard(l: Dictionary, m: Dictionary) -> void:
	if not l in _links:
		return
	match m.get("t"):
		"ping":
			_send(l, {"t": "pong", "at": m.get("at", 0)})
		"enter":
			_enter(l, m)
		"say":
			if _rooms.has(l.room) and m.has("d"):
				_say(l, m)

func _enter(l: Dictionary, m: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var miss: Array = _misses.get(l.ip, [0, now])
	if now - miss[1] > 60000:
		miss = [0, now]
	if miss[0] >= 20:
		_no(l, "busy")
		return
	for k in ["key", "code"]:
		if not m.get(k) is String or m[k].length() > 64:
			_no(l, "code")
			return
	if m.key.length() < 16 or l.room != "":
		_no(l, "code")
		return
	# Only the device itself knows its key. Everybody else sees this fingerprint of it.
	var id: String = m.key.sha256_text().left(12)
	var code: String = m.code
	if m.get("host", false):
		if only != "":
			code = only
		elif code == "":
			while code == "" or _rooms.has(code):
				code = ""
				for i in 6:
					code += LETTERS[randi() % LETTERS.length()]
		if not _rooms.has(code):
			if _rooms.size() >= MAX_ROOMS:
				_no(l, "busy")
				return
			_rooms[code] = {"host": id, "slots": {}, "log": [], "next": 1, "empty": 0, "v": m.get("v", 0)}
		elif _rooms[code].host != id:
			_no(l, "taken")
			return
	if not _rooms.has(code):
		miss[0] += 1
		_misses[l.ip] = miss
		_no(l, "code")
		return
	var r: Dictionary = _rooms[code]
	if r.v != m.get("v", 0):
		_no(l, "version")
		return
	for o in _inside(code):
		if o.id == id:          # the same device came back before its old line was noticed
			o.room = ""
			_links.erase(o)
			o.ws.close()
	if _inside(code).size() >= MAX_PEOPLE:
		_no(l, "full")
		return
	l.id = id
	l.room = code
	r.empty = 0
	var all: Array = r.slots.values() + r.log
	all.sort_custom(func(a, b): return a.n < b.n)
	_send(l, {"t": "in", "id": id, "code": code, "host": r.host, "log": all})
	_presence(code)

func _say(l: Dictionary, m: Dictionary) -> void:
	var r: Dictionary = _rooms[l.room]
	var out := {"t": "m", "n": r.next, "f": l.id, "d": m.d}
	r.next += 1
	var slot = m.get("slot", "")
	if slot is String and slot != "" and l.id == r.host:
		r.slots[slot.left(16)] = out       # replaces the last one of its kind
		if m.get("upto") is int:           # everything before this moment of the game is now history
			r.log = r.log.filter(func(q): return q.tag >= m.upto)
	elif m.get("tag") is int:
		if r.log.size() < 4000:
			r.log.append(out.merged({"tag": m.tag}))
	for o in _inside(l.room):
		_send(o, out)
