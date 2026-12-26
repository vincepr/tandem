extends Node
## Holds the journey (`run`) and who plays it with what, and the line to the phones. The only thing the screens talk to.
##
## One device is the screen: it runs the whole game and shows it. A phone can only be a controller (`role` "pad"): it sends its stick and
## buttons and gets a few words to show (`pad`). So a phone is just another device for `Hands`, and nothing in the rules knows about it.
## Two seats: `seats[n]` is the name of a device, or "" if nobody sits there. A lost phone or gamepad leaves its seat, and the ship waits.
##
## The transport sits in `_open_host` / `_open_client` alone; another `MultiplayerPeer` could be put in there.

signal changed                      ## `view`, a seat or the state of the line is new.
signal menu(n: int, what: String)   ## A press outside of a flight.
signal found                        ## A phone sees other screens nearby than before (`nearby`).

const PORT := 47810
const VERSION := "tandem-5"
const APP := "0.7"                  ## Version of the phone app. It tells the PC, which says so if a phone has an older one.
const HELLO := "%s?" % VERSION
const HERE := "%s!" % VERSION
const SETTINGS := "user://settings.cfg"
const NAMES := {1: "Ada", 2: "Bo"}

var role := "screen"
var names := NAMES
var seats: Dictionary = {1: "", 2: ""}
var lost: Array = []                ## Seats whose device has gone in the middle of a journey.
var old_apps: Dictionary = {}       ## Seats whose phone has an older app: it works, but lacks something.
var hand := 1                       ## Whose press the screens are answering just now.
var halt := false                   ## A menu lies over the flight.
var run := Run.new()
var view: Dictionary = {}
var problem := ""

# Phone only.
var state := "off"                  ## off, searching, joining, on, lost
var pad: Dictionary = {}
var nearby: Dictionary = {}         ## address -> name of the PC
var last_address := ""

var _udp := PacketPeerUDP.new()
var _ask_in := 0.0
var _retry_in := 0.0
var _known_as: Array = []           ## The addresses that the first page shows.
var _known_in := 0.0
var _hosting := false                ## Phones are welcome, so the line has to stay open.
var _seen := 0
var _view_in := 0.0
var _shown: Dictionary = {}         ## seat -> hash of what its phone shows
var _stick_in := 0.0
var _last_stick := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(func(id: int) -> void: Hands.drop("phone%d" % id))
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, "%s/%s" % [VERSION, APP]))
	multiplayer.connection_failed.connect(_on_lost)
	multiplayer.server_disconnected.connect(_on_lost)
	Hands.pressed.connect(_on_pressed)
	Hands.gone.connect(_on_gone)
	view = run.view()


## Called by the main scene, not by tests: opens the door for phones.
func open(as_role: String) -> void:
	role = as_role
	if role == "pad":
		var file := ConfigFile.new()
		file.load(SETTINGS)
		last_address = file.get_value("phone", "address", "")
		search()
		return
	_hosting = true
	if not _open_host():
		problem = "Phones cannot join: port %d is taken. Is the game open twice?" % PORT
	_udp.bind(PORT + 1)
	changed.emit()


func _open_host() -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 6) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	return true


func _line_is_up() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer is ENetMultiplayerPeer and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


## The line of the PC dies with its network (router restarted, Wi-Fi off) and tells nobody. Then the phones have lost their seats, and it is opened again.
func _keep_open(dt: float) -> void:
	_known_in -= dt
	if _hosting and _known_in <= 0.0 and run.phase == "lobby":
		_known_in = 3.0
		if addresses() != _known_as:
			_known_as = addresses()
			changed.emit()
	if not _hosting or _line_is_up():
		_retry_in = 0.0
		return
	for n: int in seats:
		if str(seats[n]).begins_with("phone"):
			Hands.drop(seats[n])
	_retry_in -= dt
	if _retry_in <= 0.0:
		_retry_in = 3.0
		if _open_host():
			problem = ""
			changed.emit()


func _open_client(address: String) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if not address.is_valid_ip_address() or peer.create_client(address, PORT) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	return true


## The addresses under which a phone can reach this PC, the likely ones first.
static func addresses() -> Array:
	var out := []
	for address: String in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			out.append(address)
	out.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.") and not b.begins_with("192."))
	return out


# --- Seats -----------------------------------------------------------------------------------------------------------------------------

func seat_of(device: String) -> int:
	for n: int in seats:
		if seats[n] == device:
			return n
	return 0


func aboard() -> Array:
	return seats.keys().filter(func(n: int) -> bool: return seats[n] != "")


func sit(device: String) -> int:
	var n := seat_of(device)
	if n:
		return n
	for free: int in lost + [1, 2]:
		if seats[free] == "":
			seats[free] = device
			old_apps.erase(free)
			lost.erase(free)
			_crew_changed()
			Sfx.play("lift")
			return free
	return 0


func leave_seat(n: int) -> void:
	old_apps.erase(n)
	seats[n] = ""
	lost.erase(n)
	_crew_changed()


## The one who is left goes on without the other.
func go_on_alone() -> void:
	lost.clear()
	_crew_changed()


func _crew_changed() -> void:
	if lost.is_empty() and not aboard().is_empty():
		run.set_crew(aboard())
	_shown.clear()
	_refresh(true)


func _on_gone(device: String) -> void:
	var n := seat_of(device)
	if n == 0:
		return
	seats[n] = ""
	if run.phase != "lobby":
		lost.append(n)
	_crew_changed()


func _on_pressed(device: String, what: String) -> void:
	if role == "pad":
		return
	var n := seat_of(device)
	if n == 0:
		if what == "main":
			sit(device)
		return
	hand = n
	if what == "menu":
		menu.emit(n, what)
	elif run.phase == "flight" and not halt and lost.is_empty():
		run.flight.press(n, what)
	else:
		menu.emit(n, what)


## Something a player does on a page. See `Run.command`.
func send(cmd: Dictionary) -> void:
	run.command(hand, cmd)
	_refresh()


# --- Time ------------------------------------------------------------------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	_look_around(dt)
	if role == "pad":
		_phone(dt)
		return
	_keep_open(dt)
	if lost.is_empty() and not halt:
		if run.phase == "flight":
			for n: int in run.flight.crew:
				if seats[n] != "":
					run.flight.hands[n] = {"stick": Hands.stick(seats[n]), "main": Hands.held(seats[n], "main")}
		run.tick(dt)
	_view_in -= dt
	if _view_in <= 0.0:
		_view_in = 0.1
		_refresh()
		_tell_phones()


func _refresh(force := false) -> void:
	var now := run.view()
	var bytes := hash(var_to_bytes(now))
	if force or bytes != _seen:
		_seen = bytes
		view = now.duplicate(true)
		changed.emit()


# --- Phones, seen from the PC ----------------------------------------------------------------------------------------------------------

@rpc("any_peer", "reliable")
func _hello(version: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if version.get_slice("/", 0) != VERSION:
		_refuse.rpc_id(id, "The PC runs another version of the game.")
		return
	var n := sit("phone%d" % id)
	if n == 0:
		_refuse.rpc_id(id, "Both places aboard are taken.")
		return
	old_apps.erase(n)
	if version.get_slice("/", 1) != APP:
		old_apps[n] = true
	changed.emit()


@rpc("any_peer", "unreliable_ordered")
func _stick(way: Vector2) -> void:
	Hands.lean("phone%d" % multiplayer.get_remote_sender_id(), way)


@rpc("any_peer", "reliable")
func _button(what: String, on: bool) -> void:
	if what in ["main", "back", "special", "menu"]:
		Hands.hold("phone%d" % multiplayer.get_remote_sender_id(), what, what, on)


@rpc("any_peer", "reliable")
func _pick(i: int) -> void:
	var n := seat_of("phone%d" % multiplayer.get_remote_sender_id())
	if n and run.phase == "vote":
		hand = n
		send({"c": "vote", "i": i})


func _tell_phones() -> void:
	for n: int in seats:
		if not str(seats[n]).begins_with("phone"):
			continue
		var words := _words(n)
		if _shown.get(n) != hash(words):
			_shown[n] = hash(words)
			_show.rpc_id(int(str(seats[n]).trim_prefix("phone")), words)


## All that a phone gets to show.
func _words(n: int) -> Dictionary:
	var out := {"n": n, "name": names[n], "phase": run.phase, "wait": halt or not lost.is_empty()}
	if run.phase == "flight":
		var p := run.flight.prompts(n)
		p.p = snappedf(p.p, 0.05)
		p.back_p = snappedf(p.back_p, 0.05)
		p.special_p = snappedf(p.special_p, 0.05)
		out["prompts"] = p
		out["hull"] = [run.ship.hull, run.ship.hull_max]
	elif run.phase == "vote":
		out["title"] = run.vote.title
		out["options"] = run.vote.options.map(func(o: Dictionary) -> Array: return [o.say, o.has("shut")])
		out["mine"] = run.vote.picks.get(n, -1)
		out["note"] = run.vote.notes[n - 1] if run.vote.notes.size() == 2 else ""
	return out


## A knock in the hand.
func knock(n: int, strength: float) -> void:
	var device: String = seats[n]
	if device.begins_with("phone"):
		_buzz.rpc_id(int(device.trim_prefix("phone")), int(40 + 160 * strength))
	else:
		Hands.shake(device, strength, 0.12 + 0.2 * strength)


# --- Phones, seen from the phone -------------------------------------------------------------------------------------------------------

func search() -> void:
	_close()
	state = "searching"
	nearby = {}
	_ask_in = 0.0
	_udp.close()
	_udp.bind(0)
	_udp.set_broadcast_enabled(true)
	changed.emit()


func join(address: String) -> void:
	_close()
	last_address = address
	state = "joining"
	problem = ""
	if not _open_client(address):
		problem = "That is not an address."
		search()
	changed.emit()


func _close() -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	pad = {}


## The PC is gone. Keep trying: a locked screen is enough to cut the line.
func _on_lost() -> void:
	if role != "pad" or state == "searching":
		return
	state = "lost"
	problem = "No answer from %s" % last_address
	_retry_in = 1.5
	changed.emit()


func send_button(what: String, on: bool) -> void:
	if state == "on":
		_button.rpc_id(1, what, on)


func send_pick(i: int) -> void:
	if state == "on":
		_pick.rpc_id(1, i)


var phone_stick := Vector2.ZERO     ## Set by `PadScreen`.


func _phone(dt: float) -> void:
	if state in ["joining", "on", "lost"] and _retry_in <= 0.0 and not _line_is_up():
		_on_lost()                  # It can die without a word here, too.
	if state == "lost" and _retry_in > 0.0:
		_retry_in -= dt
		if _retry_in <= 0.0 and not _open_client(last_address):
			_retry_in = 3.0
	if state != "on":
		return
	# At rest it is repeated now and then: a lost packet must not leave the ship flying on.
	_stick_in -= dt
	if _stick_in <= 0.0 and phone_stick != _last_stick or _stick_in < -0.15:
		_stick_in = 0.025
		_last_stick = phone_stick
		_stick.rpc_id(1, phone_stick)


@rpc("authority", "reliable")
func _show(words: Dictionary) -> void:
	pad = words
	if state != "on":
		state = "on"
		problem = ""
		var file := ConfigFile.new()
		file.set_value("phone", "address", last_address)
		file.save(SETTINGS)
	changed.emit()


@rpc("authority", "reliable")
func _refuse(why: String) -> void:
	search()
	problem = why
	changed.emit()


@rpc("authority", "unreliable")
func _buzz(ms: int) -> void:
	Input.vibrate_handheld(ms)


# --- Finding each other in the same network -------------------------------------------------------------------------------------------

func _look_around(dt: float) -> void:
	if state == "searching":
		_ask_in -= dt
		if _ask_in <= 0.0:
			_ask_in = 1.0
			var near := ["255.255.255.255", "127.0.0.1"]
			for address: String in addresses():
				var net := address.get_slice(".", 0) + "." + address.get_slice(".", 1) + "." + address.get_slice(".", 2)
				near.append(net + ".255")
				near.append(net + ".1")
			if last_address:
				near.append(last_address)
			for address: String in near:
				_udp.set_dest_address(address, PORT + 1)
				_udp.put_packet(HELLO.to_utf8_buffer())
	while _udp.is_bound() and _udp.get_available_packet_count() > 0:
		var text := _udp.get_packet().get_string_from_utf8()
		var from := _udp.get_packet_ip()
		if role == "screen" and text == HELLO:
			_udp.set_dest_address(from, _udp.get_packet_port())
			var pc := OS.get_environment("COMPUTERNAME")
			_udp.put_packet((HERE + (pc if pc else "PC")).to_utf8_buffer())
		elif state == "searching" and text.begins_with(HERE):
			var pc := text.trim_prefix(HERE)
			# The same PC answers on every network the two share.
			if not nearby.has(from) and not nearby.values().has(pc):
				nearby[from] = pc
				found.emit()
