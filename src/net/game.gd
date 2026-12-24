extends Node
## The connection between the two phones, and the only thing the screens talk to.
##
## The host keeps the `Run` and lets it tick. Both phones, the host's too, only see `view` (the journey) and `fight` (the battle, many times a
## second), and act through `send()`. So a screen never needs to know which phone it is on.
## Everybody moves their own crew member themselves (`walk`), so running feels immediate.
##
## The transport sits in `_open_host` / `_open_client` alone: another `MultiplayerPeer` (Bluetooth, for instance) can be put in there.
## Needs only: reliable and unreliable messages, about 40 KB/s.

signal changed                      ## `view` or the state of the connection is new.
signal found(games: Dictionary)     ## Games nearby: address -> name of the host.

const PORT := 47810
const VERSION := "tandem-1"
const HELLO := "%s?" % VERSION
const HERE := "%s!" % VERSION
const SETTINGS := "user://settings.cfg"

var me := 1                         ## 1 is the host, 2 the guest.
var hosting := false
var view: Dictionary = {}
var fight: Dictionary = {}
var names: Dictionary = {1: "Ada", 2: "Bo"}
var state := "off"                  ## off, waiting (host without guest), joining, lost (guest without host), on
var problem := ""
var my_name := ""
var last_address := ""
var run: Run

var _guest := 0
var _udp := PacketPeerUDP.new()
var _searching := false
var _ask_in := 0.0
var _retry_in := 0.0
var _games: Dictionary = {}
var _sent := 0
var _view_in := 0.0
var _fight_in := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var file := ConfigFile.new()
	file.load(SETTINGS)
	my_name = file.get_value("player", "name", "")
	last_address = file.get_value("player", "address", "")
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(_on_joined)
	multiplayer.connection_failed.connect(_on_lost)
	multiplayer.server_disconnected.connect(_on_lost)


func remember() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		return                      # Bots and tests do not change the settings of the player.
	var file := ConfigFile.new()
	file.set_value("player", "name", my_name)
	file.set_value("player", "address", last_address)
	file.save(SETTINGS)


# --- Host, join, leave -----------------------------------------------------------------------------------------------------------------

func host() -> bool:
	leave()
	if not _open_host():
		problem = "Port %d is taken. Is the game already open on this device?" % PORT
		changed.emit()
		return false
	hosting = true
	me = 1
	names[1] = my_name if my_name else "Ada"
	run = Run.new()
	state = "waiting"
	_udp.close()
	_udp.bind(PORT + 1)
	_push_view(true)
	return true


## The host goes on without a second player.
func play_alone() -> void:
	if hosting and _guest == 0:
		run.solo = true
		state = "on"
		_push_view(true)


func join(address: String) -> void:
	leave()
	last_address = address
	me = 2
	state = "joining"
	if not _open_client(address):
		_on_lost()
	changed.emit()


func leave() -> void:
	search(false)
	_udp.close()
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	hosting = false
	_guest = 0
	run = null
	view = {}
	fight = {}
	state = "off"
	problem = ""
	changed.emit()


func _open_host() -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 4) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	return true


func _open_client(address: String) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if not address.is_valid_ip_address() or peer.create_client(address, PORT) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	return true


func _on_peer_gone(id: int) -> void:
	if hosting and id == _guest:
		_guest = 0
		if not run.solo:
			state = "waiting"
		changed.emit()


func _on_joined() -> void:
	remember()
	_hello.rpc_id(1, VERSION, my_name)


## The host is gone. Keep trying: a locked screen is enough to cut the line, and the host keeps the journey.
func _on_lost() -> void:
	if hosting or state == "off":
		return
	state = "lost" if view else "joining"
	problem = "No answer from %s" % last_address
	_retry_in = 1.5
	changed.emit()


@rpc("any_peer", "reliable")
func _hello(version: String, guest_name: String) -> void:
	if not hosting:
		return
	if version != VERSION:
		_refuse.rpc_id(multiplayer.get_remote_sender_id(), "The other phone has another version of the game.")
		return
	var id := multiplayer.get_remote_sender_id()
	guest_name = guest_name.left(12) if guest_name else "Bo"
	if run.solo and run.phase != "lobby":
		_refuse.rpc_id(id, "They are already flying alone.")
		return
	if _guest != 0 and _guest != id:
		# The same person again, before the old connection has been given up?
		if guest_name != names[2]:
			_refuse.rpc_id(id, "That ship already has its crew of two.")
			return
		multiplayer.multiplayer_peer.disconnect_peer(_guest)
	_guest = id
	names[2] = guest_name
	run.solo = false
	state = "on"
	_push_view(true)


@rpc("authority", "reliable")
func _refuse(why: String) -> void:
	leave()
	problem = why
	changed.emit()


# --- Looking for games in the same network ---------------------------------------------------------------------------------------------

func search(on: bool) -> void:
	if on == _searching:
		return
	_searching = on
	_games = {}
	_ask_in = 0.0
	_udp.close()
	if on:
		_udp.bind(0)
		_udp.set_broadcast_enabled(true)


## The addresses under which the other phone can reach this one, the likely ones first.
func addresses() -> Array:
	var out := []
	for address: String in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			out.append(address)
	out.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.") and not b.begins_with("192."))
	return out


func _look_around(dt: float) -> void:
	if _searching:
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
		if hosting and text == HELLO and _guest == 0:
			_udp.set_dest_address(from, _udp.get_packet_port())
			_udp.put_packet((HERE + names[1]).to_utf8_buffer())
		elif _searching and text.begins_with(HERE):
			# The same game answers on every network the two devices share.
			var host_name := text.trim_prefix(HERE)
			if not _games.has(from) and not (from == "127.0.0.1" and not _games.is_empty()):
				_games[from] = host_name
				found.emit(_games)


# --- The game itself -------------------------------------------------------------------------------------------------------------------

## Something the player does. See `Run.command` and `Battle.command`.
func send(cmd: Dictionary) -> void:
	if hosting:
		run.command(1, cmd)
		_push_view()
	elif state == "on":
		_command.rpc_id(1, cmd)


## Where my own crew member stands.
func walk(pos: Vector2) -> void:
	if hosting:
		if run.battle:
			run.battle.walk(1, pos)
	elif state == "on":
		_walk.rpc_id(1, pos)


@rpc("any_peer", "reliable")
func _command(cmd: Dictionary) -> void:
	if hosting and not run.solo:
		run.command(2, cmd)
		_push_view()


@rpc("any_peer", "unreliable_ordered")
func _walk(pos: Vector2) -> void:
	if hosting and run.battle:
		run.battle.walk(2, pos)


## Without its second player the ship stands still.
func paused() -> bool:
	return state in ["waiting", "lost"] and not view.is_empty() and view.get("phase", "lobby") != "lobby"


func _physics_process(dt: float) -> void:
	_look_around(dt)
	if state in ["lost", "joining"] and _retry_in > 0.0:
		_retry_in -= dt
		if _retry_in <= 0.0 and not _open_client(last_address):
			_retry_in = 3.0
	if not hosting:
		return
	if state == "on":
		run.tick(dt)
	_view_in -= dt
	if _view_in <= 0.0:
		_view_in = 0.1
		_push_view()
	if run.battle:
		fight = run.battle.view()
		_fight_in -= dt
		if _guest and _fight_in <= 0.0:
			_fight_in = 0.05
			var bytes := var_to_bytes(fight)
			_take_fight.rpc_id(_guest, bytes.size(), bytes.compress(FileAccess.COMPRESSION_ZSTD))


func _push_view(force := false) -> void:
	if run == null:
		return
	var now := run.view()
	now["names"] = names
	var bytes := var_to_bytes(now)
	if not force and hash(bytes) == _sent:
		return
	_sent = hash(bytes)
	view = bytes_to_var(bytes)
	if _guest:
		_take_view.rpc_id(_guest, bytes)
	if run.battle:
		fight = run.battle.view()
	changed.emit()


@rpc("authority", "reliable")
func _take_view(bytes: PackedByteArray) -> void:
	view = bytes_to_var(bytes)
	names = view.names
	state = "on"
	problem = ""
	changed.emit()


@rpc("authority", "unreliable_ordered")
func _take_fight(size: int, bytes: PackedByteArray) -> void:
	fight = bytes_to_var(bytes.decompress(size, FileAccess.COMPRESSION_ZSTD))
