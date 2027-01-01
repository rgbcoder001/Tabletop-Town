extends Node
## This device's line to an online room. Lives above the scene, so it survives menus and new games.
## Every device runs the same game from the same seed; only choices travel. They are filed by
## moment (game, turn, step) and seat, and everybody hears them in the same order.
const RoomServer := preload("res://scripts/room_server.gd")
const VERSION := 4                  # raise whenever the rules, cards or messages change
const LETTERS := RoomServer.LETTERS
signal changed                      # connection, people or lobby
signal heard(key, seat, value)      # somebody's choice arrived
signal snapped                      # the host's copy of the game arrived
signal refused(why)
signal reacted(from, i)             # somebody said one of the quick phrases
signal returned                     # let in, with everything that happened meanwhile

var me := ""                        # fingerprint of this device
var host := false
var state := "off"                  # off, joining, in, lost, refused
var where := ""                     # ws://address:port
var code := ""                      # the room's name on that server
var owner_id := ""                  # who hosts
var online := []                    # fingerprints of everybody connected
var gone := {}                      # fingerprint -> when they left, in ms
var people := {}                    # fingerprint -> the players on that device
var lobby := {}                     # settings and seats, from the host
var snap := {}                      # the latest copy of the game
var run := 0                        # which game since the room opened
var over := 0                       # the last game we saw the end of
var turn := -1                      # moment within it: raised at every save
var step := 0                       # and at every decision
var inbox := {}                     # "run:turn:step" -> [[seat, value], ...] in order
var seats := []                     # owner of every player, "" for a computer
var tries := 0                      # calls that failed since the last good one
var delay := 0                      # last round trip, in ms
var server                          # when this game is the server
var router := {"state": "", "address": ""}      # opening the port: trying, open, closed
var _key := ""
var _ws: WebSocketPeer
var _outbox := []
var _last := 0
var _try_at := 0
var _ping_at := 0
var _bulk := false
var _thread: Thread
var _upnp: UPNP

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	if _ws:
		_ws.close(1000)
	if _thread:
		_thread.wait_to_finish()
	if _upnp and router.state == "open":
		_upnp.delete_port_mapping(server.port if server else RoomServer.PORT, "TCP")

func use_key(key: String) -> void:
	_key = key
	me = key.sha256_text().left(12)

# --- codes ---------------------------------------------------------------------------------------

## Twelve letters hold an address (32 bits), a port near ours (4) and a secret room number (24).
static func pack(ip: String, port: int, secret: int) -> String:
	var v := 0
	for part in ip.split("."):
		v = v << 8 | int(part)
	v = (v << 4 | (port - RoomServer.PORT)) << 24 | secret
	var out := ""
	for i in 12:
		out = LETTERS[v & 31] + out
		v >>= 5
	return "%s-%s-%s" % [out.substr(0, 4), out.substr(4, 4), out.substr(8, 4)]

## {where, code}, or {} if it can't be a code. Also takes "server.example.com/ABCDEF" for a room on a server.
static func unpack(text: String) -> Dictionary:
	text = text.strip_edges()
	if "/" in text:
		var full := text if "://" in text else "ws://" + text
		var cut := full.rfind("/")
		var place := full.left(cut)
		if not (place.begins_with("ws://") or place.begins_with("wss://")) or place.get_slice("://", 1) == "":
			return {}
		if place.count(":") == 1 and place.begins_with("ws://"):
			place += ":%d" % RoomServer.PORT
		return {"where": place, "code": full.substr(cut + 1).strip_edges().to_upper()}
	var bare := text.to_upper().replace("-", "").replace(" ", "")
	if bare.length() != 12:
		return {}
	var v := 0
	for c in bare:
		var at := LETTERS.find(c)
		if at < 0:
			return {}
		v = v << 5 | at
	var secret := v & 0xFFFFFF
	v >>= 24
	var port := RoomServer.PORT + (v & 15)
	v >>= 4
	return {"where": "ws://%d.%d.%d.%d:%d" % [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255, port], "code": "R%d" % secret}

static func is_ip(text: String) -> bool:
	return text.is_valid_ip_address() and not ":" in text

## Addresses that only work at home, or behind a provider that shares one address between customers.
static func is_private(ip: String) -> bool:
	var p := Array(ip.split(".")).map(func(x): return int(x))
	return p.size() != 4 or p[0] in [0, 10, 127] or (p[0] == 172 and p[1] >= 16 and p[1] < 32) or (p[0] == 192 and p[1] == 168) or (p[0] == 169 and p[1] == 254) or (p[0] == 100 and p[1] >= 64 and p[1] < 128)

static func home_address() -> String:
	var best := ""
	for ip in IP.get_local_addresses():
		if is_ip(ip) and ip != "127.0.0.1" and is_private(ip) and not ip.begins_with("100.") and not ip.begins_with("169.254.") and not ip.begins_with("172."):
			if best == "" or ip.begins_with("192.168."):
				best = ip
	return best

## A virtual private network such as Tailscale gives friends an address that always works.
static func vpn_address() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("100.") and is_ip(ip) and is_private(ip):
			return ip
	return ""

# --- opening and joining ----------------------------------------------------------------------------

## Starts a room inside this game. secret: reuse an old one so that old codes keep working.
func open_here(secret: int, use_router := true, port := RoomServer.PORT) -> bool:
	server = RoomServer.new()
	server.only = "R%d" % secret
	if not server.open(port) and not server.open(RoomServer.PORT, 16):
		server = null
		return false
	add_child(server)
	host = true
	_start("ws://127.0.0.1:%d" % server.port, server.only)
	if use_router:
		open_router()
	return true

## Asks the router to let friends in. Takes a few seconds, so it runs on the side.
func open_router() -> void:
	if router.state == "trying" or server == null:
		return
	if _thread:
		_thread.wait_to_finish()
	router = {"state": "trying", "address": router.address}
	_thread = Thread.new()
	var port: int = server.port
	_thread.start(func():
		var u := UPNP.new()
		var found := {"state": "closed", "address": ""}
		if u.discover(2500, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
			found.address = u.query_external_address()
			if u.add_port_mapping(port, port, "Tabletop Town", "TCP", 0) == UPNP.UPNP_RESULT_SUCCESS:
				found.state = "open"
		_routed.call_deferred(u, found))

func _routed(u: UPNP, found: Dictionary) -> void:
	_upnp = u
	if found.address == "" or is_private(found.address):       # shared with the neighbors: nobody can call in
		found.shared = found.address != ""
		found.address = ""
		found.state = "closed"
	router = found
	changed.emit()

func open_on(place: String, room := "") -> void:
	host = true
	_start(place, room)

func join(place: String, room: String) -> void:
	host = false
	_start(place, room)

func _start(place: String, room: String) -> void:
	where = place
	code = room
	state = "joining"
	_dial()

func _dial() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = RoomServer.MAX_BYTES * 2
	_ws.outbound_buffer_size = RoomServer.MAX_BYTES
	_ws.max_queued_packets = 4096
	_last = Time.get_ticks_msec()
	if _ws.connect_to_url(where) != OK:
		_ws = null
		_try_at = _last + 2500
	else:
		_ws.set_meta("fresh", true)

func _process(_d: float) -> void:
	if state in ["off", "refused"]:
		return
	var now := Time.get_ticks_msec()
	if _ws == null:
		if now >= _try_at:
			_dial()
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if _ws.get_meta("fresh", false):
				_ws.set_meta("fresh", false)
				_ws.set_no_delay(true)
				_last = now
				_put({"t": "enter", "key": _key, "code": code, "host": host, "v": VERSION})
			while _ws and _ws.get_available_packet_count() > 0:
				_last = now
				var raw := _ws.get_packet()
				var m = bytes_to_var(raw) if raw.size() >= 4 else null
				if m is Dictionary:
					_got(m)
			if now > _ping_at:
				_ping_at = now + 3000
				_put({"t": "ping", "at": now})
			if now - _last > 10000:
				_lost()
		WebSocketPeer.STATE_CLOSED:
			_lost()
		_:
			if now - _last > 9000:
				_lost()

func _lost() -> void:
	_ws = null
	tries += 1
	_try_at = Time.get_ticks_msec() + 2000
	if state == "in":
		state = "lost"
	changed.emit()

func _put(m: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.put_packet(var_to_bytes(m))

func _got(m: Dictionary) -> void:
	match m.get("t"):
		"pong":
			delay = Time.get_ticks_msec() - int(m.at)
		"no":
			if state == "in":
				return
			if state == "lost" and m.why in ["code", "busy"]:      # the host's game restarted and isn't back yet
				_ws.close()
				_lost()
				return
			state = "refused"
			_ws.close()
			_ws = null
			refused.emit(m.why)
		"in":
			state = "in"
			tries = 0
			code = m.code
			owner_id = m.host
			host = owner_id == me
			_bulk = true
			for q in m.log:
				_take(q)
			_bulk = false
			for q in _outbox:      # said while the line was down
				_put(q)
			returned.emit()
			changed.emit()
		"who":
			for id in online:
				if not m.ids.has(id) and not gone.has(id):
					gone[id] = Time.get_ticks_msec()
			for id in m.ids:
				gone.erase(id)
			online = m.ids
			changed.emit()
		"m":
			_take(m)

func _take(m: Dictionary) -> void:
	var d = m.get("d")
	if not d is Dictionary:
		return
	match d.get("k"):
		"lobby":
			if m.f == owner_id and not host and d.get("lobby") is Dictionary:      # the host knows better than its echo
				lobby = d.lobby
				if not _bulk:
					changed.emit()
		"people":
			if d.get("people") is Array:
				people[m.f] = d.people.slice(0, 8)
				changed.emit()
		"react":
			var i = d.get("i")
			if i is int and i >= 0 and i < 12 and Time.get_ticks_msec() - _last_word.get(m.f, -9999) > 800:      # nobody can flood the screen
				_last_word[m.f] = Time.get_ticks_msec()
				reacted.emit(m.f, i)
		"snap":
			if m.f == owner_id and not host and d.get("game") is Dictionary and d.get("seats") is Array:
				for k in inbox.keys():
					if int(k) < d.run:
						inbox.erase(k)
				snap = d
				seats = d.seats
				if not _bulk:
					snapped.emit()
		"pick":
			var seat = d.get("seat")
			if not seat is int or seat < 0 or seat >= seats.size() or not d.get("key") is String:
				return
			if m.f != seats[seat] and m.f != owner_id:
				return
			_outbox = _outbox.filter(func(q): return q.d.key != d.key or q.d.seat != seat)
			if not inbox.has(d.key):
				inbox[d.key] = []
			if inbox[d.key].any(func(q): return q[0] == seat):       # the first answer counts
				return
			inbox[d.key].append([seat, d.get("v")])
			heard.emit(d.key, seat, d.get("v"))

func leave() -> void:
	state = "off"
	queue_free()

# --- what the lobby says ----------------------------------------------------------------------------

var _last_word := {}

## Only for show, so the server doesn't keep it for latecomers.
func react(i: int) -> void:
	_put({"t": "say", "d": {"k": "react", "i": i}})

func tell_people(list: Array) -> void:
	_put({"t": "say", "d": {"k": "people", "people": list}})

func tell_lobby(l: Dictionary) -> void:
	lobby = l
	_put({"t": "say", "slot": "lobby", "d": {"k": "lobby", "lobby": l}})

# --- moments ------------------------------------------------------------------------------------------

func key() -> String:
	return "%d:%d:%d" % [run, turn, step]

## Every device reaches the same decisions in the same order, so counting them names them.
func next() -> String:
	step += 1
	return key()

## The host's copy goes to the server with everything needed to come back in at this moment.
func tell_snap(d: Dictionary) -> void:
	_put({"t": "say", "slot": "snap", "upto": run * 100000 + turn, "d": {"k": "snap", "run": run, "turn": turn}.merged(d)})

func pick(at: String, seat: int, v) -> void:
	var m := {"t": "say", "tag": run * 100000 + turn, "d": {"k": "pick", "key": at, "seat": seat, "v": v}}
	_outbox.append(m)
	_put(m)

func answer(at: String, seat: int) -> Array:
	for q in inbox.get(at, []):
		if q[0] == seat:
			return q
	return []

func mine(seat: int) -> bool:
	return seat >= 0 and seat < seats.size() and seats[seat] == me

func away(seat: int) -> bool:
	return seats[seat] != "" and not online.has(seats[seat])

func away_for(seat: int) -> int:
	return Time.get_ticks_msec() - gone.get(seats[seat], Time.get_ticks_msec()) if away(seat) and gone.has(seats[seat]) else (1 << 30 if away(seat) else 0)

## Has somebody already answered for this device's players at a later moment? Then it is catching up.
func behind() -> bool:
	for k in inbox:
		var q: PackedStringArray = k.split(":")
		if int(q[0]) == run and (int(q[1]) > turn or (int(q[1]) == turn and int(q[2]) > step)):
			for a in inbox[k]:
				if mine(a[0]):
					return true
	return false

## Forget answers from turns that are over.
func tidy() -> void:
	for k in inbox.keys():
		var q: PackedStringArray = k.split(":")
		if int(q[0]) < run or (int(q[0]) == run and int(q[1]) < turn):
			inbox.erase(k)
