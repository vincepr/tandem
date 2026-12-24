extends Node
## Keyboard and gamepad, turned into what a hand wants: up, down, left, right, main, side, target, weapon, s0..s3 (the four symbols).
## Touch is not in here, the fight reads that itself.
##
## Two people at one PC: `-- keys=left` listens to WASD, `-- keys=right` to numpad, arrows and gamepad. Windows gives keys only to the window in
## front, so each window passes on what belongs to the other one. Without `keys` everything works in the same window.
## One key can mean two things (numpad 7: a symbol or the next weapon); the screen that listens picks the one that makes sense.

signal pressed(means: Array)
signal released(means: Array)

const LEFT := {
	KEY_W: ["up"], KEY_S: ["down"], KEY_A: ["left"], KEY_D: ["right"], KEY_SPACE: ["main"], KEY_Q: ["side"], KEY_E: ["target"], KEY_R: ["weapon"],
	KEY_1: ["s0"], KEY_2: ["s1"], KEY_3: ["s2"], KEY_4: ["s3"]}
## The corners of the numpad lie like the four symbols on the screen.
const RIGHT := {
	KEY_KP_8: ["up"], KEY_KP_5: ["down"], KEY_KP_2: ["down"], KEY_KP_4: ["left"], KEY_KP_6: ["right"], KEY_UP: ["up"], KEY_DOWN: ["down"], KEY_LEFT: ["left"], KEY_RIGHT: ["right"],
	KEY_KP_0: ["main"], KEY_KP_ENTER: ["main"], KEY_KP_PERIOD: ["side"], KEY_KP_9: ["target", "s1"], KEY_KP_7: ["weapon", "s0"], KEY_KP_1: ["s2"], KEY_KP_3: ["s3"]}
const PAD := {
	JOY_BUTTON_A: ["main", "s2"], JOY_BUTTON_B: ["side", "s3"], JOY_BUTTON_X: ["side", "s0"], JOY_BUTTON_Y: ["target", "s1"],
	JOY_BUTTON_RIGHT_SHOULDER: ["target"], JOY_BUTTON_LEFT_SHOULDER: ["weapon"],
	JOY_BUTTON_DPAD_UP: ["up"], JOY_BUTTON_DPAD_DOWN: ["down"], JOY_BUTTON_DPAD_LEFT: ["left"], JOY_BUTTON_DPAD_RIGHT: ["right"]}
const NAMES := {
	"left": {"main": "Space", "side": "Q", "target": "E", "weapon": "R", "s0": "1", "s1": "2", "s2": "3", "s3": "4"},
	"right": {"main": "Num 0", "side": "Num .", "target": "Num 9", "weapon": "Num 7", "s0": "7", "s1": "9", "s2": "1", "s3": "3"},
	"pad": {"main": "A", "side": "X", "target": "RB", "weapon": "LB", "s0": "X", "s1": "Y", "s2": "A", "s3": "B"}}
const PORTS := {"left": 47820, "right": 47821}
const DEAD := 0.25

var side := ""                      ## left, right, or "" for everything.
var device := ""                    ## What was used last: left, right, pad, or "" for touch and mouse.

var _held: Dictionary = {}          ## key or button -> its meanings
var _lean := Vector2.ZERO           ## Left stick of the gamepad.
var _tilt := ""                     ## Direction the stick has "pressed", for menus.
var _udp := PacketPeerUDP.new()
var _own_pad := false               ## The gamepad reaches this window by itself.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("keys="):
			use(arg.get_slice("=", 1))


func use(which: String) -> void:
	side = which
	device = which
	_udp.close()
	_udp.bind(PORTS[side], "127.0.0.1")
	_udp.set_dest_address("127.0.0.1", PORTS["right" if side == "left" else "left"])


func _process(_dt: float) -> void:
	while _udp.is_bound() and _udp.get_available_packet_count() > 0:
		var note: Variant = bytes_to_var(_udp.get_packet())
		if note is Array and note.size() == 3 and not (_own_pad and str(note[0]).begins_with("pad")):
			_take(note[0], note[1], note[2])


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		var key: int = event.physical_keycode
		if LEFT.has(key) or RIGHT.has(key):
			_sort("left" if LEFT.has(key) else "right", ["key", key, event.pressed])
	elif event is InputEventJoypadButton and PAD.has(event.button_index):
		_own_pad = true
		_sort("right", ["pad", int(event.button_index), event.pressed])
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_own_pad = true
		_sort("right", ["pad_axis", int(event.axis), event.axis_value])
	elif event is InputEventScreenTouch and side == "" and event.pressed:
		device = ""


## Mine, or for the other window?
func _sort(whose: String, note: Array) -> void:
	if side == "" or side == whose:
		_take(note[0], note[1], note[2])
	else:
		_udp.put_packet(var_to_bytes(note))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# Whoever lets go of a key now, tells another window.
		for id: String in _held.keys():
			if id.begins_with("key"):
				_let_go(id)
		if side != "":
			_udp.put_packet(var_to_bytes(["clear", 0, false]))


func _take(kind: String, code: int, value: Variant) -> void:
	match kind:
		"key":
			device = "left" if LEFT.has(code) else "right"
			_hold("key%d" % code, LEFT.get(code, RIGHT.get(code, [])), value)
		"pad":
			device = "pad"
			_hold("pad%d" % code, PAD.get(code, []), value)
		"pad_axis":
			_lean["x" if code == JOY_AXIS_LEFT_X else "y"] = value
			if _lean.length() > 0.5:
				device = "pad"
			var tilt := ""
			if _lean.length() > 0.6:
				tilt = ("right" if _lean.x > 0.0 else "left") if absf(_lean.x) > absf(_lean.y) else ("down" if _lean.y > 0.0 else "up")
			if tilt != _tilt:
				_tilt = tilt
				if tilt:
					pressed.emit([tilt])
		"clear":
			for id: String in _held.keys():
				if id.begins_with("key"):
					_let_go(id)


func _hold(id: String, means: Array, on: bool) -> void:
	if on and not _held.has(id):
		_held[id] = means
		pressed.emit(means)
	elif not on:
		_let_go(id)


func _let_go(id: String) -> void:
	if _held.has(id):
		var means: Array = _held[id]
		_held.erase(id)
		released.emit(means)


## Where the hands want to go, length 0..1.
func stick() -> Vector2:
	var way := Vector2.ZERO
	for means: Array in _held.values():
		match means[0]:
			"up": way.y -= 1.0
			"down": way.y += 1.0
			"left": way.x -= 1.0
			"right": way.x += 1.0
	if way != Vector2.ZERO:
		return way.normalized()
	return _lean.limit_length(1.0) if _lean.length() > DEAD else Vector2.ZERO


## What is printed on the key for something, "" if only fingers are used.
func key_for(what: String) -> String:
	return NAMES[device].get(what, "") if NAMES.has(device) else ""
