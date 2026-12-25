extends Node
## Everything somebody can hold: two halves of the keyboard, gamepads, and phones (which `Game` feeds in over the network).
##
## Each is a device with a name: "left" (WASD), "right" (arrows or numpad), "pad0".., "phone<peer>". A device has a stick and four buttons:
## main (work, choose), back (take or leave a station, go back), auto, menu. In menus the stick also counts as up, down, left, right. Who holds which device is decided in `Game`.

signal pressed(device: String, what: String)
signal released(device: String, what: String)
signal gone(device: String)

const KEYS := {
	KEY_W: ["left", "up"], KEY_S: ["left", "down"], KEY_A: ["left", "left"], KEY_D: ["left", "right"],
	KEY_SPACE: ["left", "main"], KEY_Q: ["left", "back"], KEY_E: ["left", "auto"],
	KEY_UP: ["right", "up"], KEY_DOWN: ["right", "down"], KEY_LEFT: ["right", "left"], KEY_RIGHT: ["right", "right"],
	KEY_KP_8: ["right", "up"], KEY_KP_5: ["right", "down"], KEY_KP_2: ["right", "down"], KEY_KP_4: ["right", "left"], KEY_KP_6: ["right", "right"],
	KEY_ENTER: ["right", "main"], KEY_KP_ENTER: ["right", "main"], KEY_KP_0: ["right", "main"],
	KEY_PERIOD: ["right", "back"], KEY_KP_PERIOD: ["right", "back"], KEY_KP_7: ["right", "back"],
	KEY_SLASH: ["right", "auto"], KEY_KP_ADD: ["right", "auto"], KEY_KP_9: ["right", "auto"]}
const PAD := {JOY_BUTTON_A: "main", JOY_BUTTON_B: "back", JOY_BUTTON_X: "auto", JOY_BUTTON_Y: "auto", JOY_BUTTON_RIGHT_SHOULDER: "main", JOY_BUTTON_START: "menu",
	JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right"}
const WAYS := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const DEAD := 0.25

var _held: Dictionary = {}          ## device -> {source: what}
var _lean: Dictionary = {}          ## device -> [left stick, right stick]
var _tilt: Dictionary = {}          ## device -> direction the stick has "pressed", for menus
var _used_numpad := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(func(id: int, on: bool) -> void:
		if not on:
			drop("pad%d" % id))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if get_viewport() and get_viewport().gui_get_focus_owner() is LineEdit:
			return
		var key: int = event.physical_keycode
		if KEYS.has(key):
			if KEYS[key][0] == "right" and event.pressed:
				_used_numpad = OS.get_keycode_string(key).begins_with("Kp")
			hold(KEYS[key][0], "key%d" % key, KEYS[key][1], event.pressed)
	elif event is InputEventJoypadButton and PAD.has(event.button_index):
		hold("pad%d" % event.device, "b%d" % event.button_index, PAD[event.button_index], event.pressed)
	elif event is InputEventJoypadMotion:
		var device := "pad%d" % event.device
		match event.axis:
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
				var both: Array = _lean.get_or_add(device, [Vector2.ZERO, Vector2.ZERO])
				var which := 0 if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] else 1
				var v: Vector2 = both[which]
				if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]:
					v.x = event.axis_value
				else:
					v.y = event.axis_value
				both[which] = v
				_tilted(device)
			JOY_AXIS_TRIGGER_RIGHT:
				hold(device, "trigger", "main", event.axis_value > 0.4)


## The stick of a phone.
func lean(device: String, way: Vector2) -> void:
	_lean[device] = [way.limit_length(1.0), Vector2.ZERO]
	_tilted(device)


func _tilted(device: String) -> void:
	var v: Vector2 = _lean[device][0]
	var was: String = _tilt.get(device, "")
	var now := was if v.length() > 0.4 else ""
	if v.length() > 0.65:
		now = ("right" if v.x > 0.0 else "left") if absf(v.x) > absf(v.y) else ("down" if v.y > 0.0 else "up")
	if now != was:
		_tilt[device] = now
		if now:
			pressed.emit(device, now)


## `source` is the physical button, so that two keys with the same meaning do not cut each other off.
func hold(device: String, source: String, what: String, on: bool) -> void:
	var mine: Dictionary = _held.get_or_add(device, {})
	if on and not mine.has(source):
		mine[source] = what
		pressed.emit(device, what)
	elif not on and mine.has(source):
		mine.erase(source)
		released.emit(device, what)


func drop(device: String) -> void:
	_held.erase(device)
	_lean.erase(device)
	_tilt.erase(device)
	gone.emit(device)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# The keys are let go of in another window.
		for device: String in ["left", "right"]:
			_held.erase(device)


func held(device: String, what: String) -> bool:
	return _held.get(device, {}).values().has(what)


func stick(device: String) -> Vector2:
	var way := Vector2.ZERO
	for what: String in _held.get(device, {}).values():
		way += WAYS.get(what, Vector2.ZERO)
	if way != Vector2.ZERO:
		return way.sign().normalized()
	var both: Array = _lean.get(device, [Vector2.ZERO, Vector2.ZERO])
	var v: Vector2 = both[0] if both[0].length() >= both[1].length() else both[1]
	return v.limit_length(1.0) if v.length() > DEAD else Vector2.ZERO


## What is printed on the button.
func key_for(device: String, what: String) -> String:
	if device.begins_with("pad"):
		return {"main": "A", "back": "B", "auto": "X", "menu": "Start"}.get(what, "")
	if device == "left":
		return {"main": "Space", "back": "Q", "auto": "E", "menu": "Esc"}.get(what, "")
	if device == "right":
		if _used_numpad:
			return {"main": "Num 0", "back": "Num 7", "auto": "Num 9", "menu": "Esc"}.get(what, "")
		return {"main": "Enter", "back": ".", "auto": _printed(KEY_SLASH), "menu": "Esc"}.get(what, "")
	return ""


func _printed(key: Key) -> String:
	var there := DisplayServer.keyboard_get_label_from_physical(key) if DisplayServer.get_name() != "headless" else key
	return {KEY_MINUS: "-", KEY_SLASH: "/"}.get(there, OS.get_keycode_string(there))


static func title_of(device: String) -> String:
	if device.begins_with("pad"):
		return "Controller"
	if device.begins_with("phone"):
		return "Phone"
	return {"left": "WASD", "right": "Arrows / numpad"}.get(device, "")


func shake(device: String, strength: float, seconds: float) -> void:
	if device.begins_with("pad"):
		Input.start_joy_vibration(int(device.trim_prefix("pad")), strength * 0.6, strength, seconds)
