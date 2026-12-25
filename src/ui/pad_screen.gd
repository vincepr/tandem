class_name PadScreen extends Control
## The phone as a controller: a stick that appears under the left thumb, one big and two small buttons on the right.
## Finds the PC by itself. During a vote it shows the options, and the hint that only this player gets.
## Reads touches itself, because several fingers at once are normal here.

const STICK := 95.0

var _fingers: Dictionary = {}       ## touch index -> {what, start, at}
var _down: Dictionary = {}          ## button -> true
var _menu: VBoxContainer
var _shown := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	DisplayServer.screen_set_keep_on(true)
	Game.changed.connect(_refresh)
	Game.found.connect(_refresh)
	_refresh()


func _process(_dt: float) -> void:
	queue_redraw()


# --- Lists: PCs nearby, or options of a vote ---------------------------------------------------------------------------------------------

func _refresh() -> void:
	var key := str([Game.state, Game.nearby, Game.problem, Game.pad.get("phase"), Game.pad.get("options"), Game.pad.get("mine"), Game.pad.get("note")])
	if key == _shown:
		return
	_shown = key
	if _menu:
		_menu.queue_free()
		_menu = null
	if Game.state != "on" or Game.pad.get("phase") != "flight":
		_let_go()
	if Game.state == "on" and not Game.pad.has("options"):
		return
	var inset := Look.insets(self)
	var voting := Game.state == "on"
	_menu = Page.column(10)
	add_child(_menu)
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.anchor_right = 1.0
	_menu.anchor_bottom = 1.0
	_menu.offset_left = (size.x * 0.34 if voting else size.x * 0.2) + inset.x
	_menu.offset_right = -(40 if voting else size.x * 0.2) - inset.y
	_menu.offset_top = 16
	_menu.offset_bottom = -16
	if voting:
		_vote()
	else:
		_connect()


func _vote() -> void:
	var tone := Look.of_player(Game.pad.n)
	_menu.add_child(Look.label(Game.pad.title, 26, Look.TEXT, Look.bold, true))
	if Game.pad.note:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Look.flat(tone.darkened(0.72), tone, 2, 10, 14))
		p.add_child(Look.label("Only you notice: " + Game.pad.note, 20, tone.lightened(0.35), null, true))
		_menu.add_child(p)
	for i in Game.pad.options.size():
		var b := Look.button(Game.pad.options[i][0], Game.send_pick.bind(i), 20)
		b.disabled = Game.pad.options[i][1]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if Game.pad.mine == i:
			b.add_theme_stylebox_override("normal", Look.flat(tone.darkened(0.6), tone, 3, 10, 18))
		_menu.add_child(b)


func _connect() -> void:
	_menu.add_child(Look.label("Tandem", 54, Look.TEXT, Look.bold))
	if Game.state == "searching":
		_menu.add_child(Look.label("This phone is a controller. Start Tandem on the PC, in the same Wi-Fi.", 20, Look.DIM, null, true))
		if Game.problem:
			_menu.add_child(Look.label(Game.problem, 18, Look.RED, null, true))
		for address: String in Game.nearby:
			_menu.add_child(Look.button("Play on %s" % Game.nearby[address], Game.join.bind(address), 26))
		if Game.nearby.is_empty():
			_menu.add_child(Look.label("Searching...", 22, Look.AMBER, Look.bold))
		_menu.add_child(Look.label("Not found? The PC shows its address on the first page:", 16, Look.DIM, null, true))
		var line := Page.row(10)
		_menu.add_child(line)
		var edit := LineEdit.new()
		edit.text = Game.last_address
		edit.placeholder_text = "192.168.0.10"
		edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		edit.size_flags_horizontal = SIZE_EXPAND_FILL
		edit.custom_minimum_size.y = 52
		line.add_child(edit)
		line.add_child(Look.button("Join", func() -> void: Game.join(edit.text.strip_edges().replace(",", "."))))
	else:
		_menu.add_child(Look.label(Game.problem + ". Still trying." if Game.problem else "Connecting...", 22, Look.AMBER, Look.bold, true))
		_menu.add_child(Look.button("Look for another PC", Game.search))


# --- Fingers -----------------------------------------------------------------------------------------------------------------------------

## Middle and radius of the round buttons.
func _buttons() -> Dictionary:
	var right := size.x - 30.0 - Look.insets(self).y
	if Game.pad.has("options"):
		return {}
	return {"main": [Vector2(right - 130, size.y - 160), 118.0], "back": [Vector2(right - 330, size.y - 105), 68.0], "auto": [Vector2(right - 300, size.y - 285), 68.0],
		"menu": [Vector2(right - 40, 56), 34.0]}


func _input(event: InputEvent) -> void:
	if Game.state != "on":
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position)
		elif _fingers.has(event.index):
			_lift(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_fingers[event.index].at = event.position
		_steer()


func _touch(index: int, at: Vector2) -> void:
	var what := ""
	for id: String in _buttons():
		var b: Array = _buttons()[id]
		if at.distance_to(b[0]) < b[1] * 1.25 and (what == "" or at.distance_to(b[0]) - b[1] < at.distance_to(_buttons()[what][0]) - _buttons()[what][1]):
			what = id
	if what == "" and at.x < size.x * (0.3 if Game.pad.has("options") else 0.55):
		what = "stick"
		if _fingers.values().any(func(f: Dictionary) -> bool: return f.what == "stick"):
			return
	if what == "":
		return
	_fingers[index] = {"what": what, "start": at, "at": at}
	if what != "stick":
		_down[what] = true
		Game.send_button(what, true)
		Input.vibrate_handheld(12)
	_steer()


func _lift(index: int) -> void:
	var what: String = _fingers[index].what
	_fingers.erase(index)
	if what != "stick":
		_down.erase(what)
		Game.send_button(what, false)
	_steer()


func _let_go() -> void:
	for index: int in _fingers.keys():
		_lift(index)


func _steer() -> void:
	Game.phone_stick = Vector2.ZERO
	for f: Dictionary in _fingers.values():
		if f.what == "stick":
			var way: Vector2 = f.at - f.start
			if way.length() > STICK:
				# The stick follows a thumb that wanders.
				f.start = f.at - way.limit_length(STICK)
			Game.phone_stick = (way / STICK).limit_length(1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_let_go()


# --- Picture -----------------------------------------------------------------------------------------------------------------------------

func _draw() -> void:
	if Game.state != "on" or Game.pad.is_empty():
		return
	var pad: Dictionary = Game.pad
	var tone := Look.of_player(pad.n)
	var left := 30.0 + Look.insets(self).x
	Look.write(self, pad.name, Vector2(left, 40), 30, tone, 1)
	var stick := Vector2(left + 190, size.y - 210)
	var knob := stick
	for f: Dictionary in _fingers.values():
		if f.what == "stick":
			stick = f.start
			knob = f.start + (f.at - f.start).limit_length(STICK)
	draw_circle(stick, STICK + 24.0, Color(Look.PANEL, 0.9))
	draw_arc(stick, STICK + 24.0, 0, TAU, 64, Color(tone, 0.55), 4.0, true)
	draw_circle(knob, 52.0, Look.INK)
	draw_circle(knob, 47.0, tone)
	if pad.has("options"):
		return
	var p: Dictionary = pad.get("prompts", {"title": "", "main": "Choose", "back": "Back" if pad.phase == "lobby" else "", "auto": "", "p": 1.0, "back_p": 1.0, "auto_p": 1.0, "bad": false})
	for id: String in _buttons():
		var b: Array = _buttons()[id]
		if id == "menu":
			_round(b, "II", 1.0, false, Look.DIM, _down.has(id))
		elif id == "auto":
			_round(b, "Auto", p.auto_p, p.auto != "" and p.auto_p >= 1.0, tone, _down.has(id))
		else:
			var part: float = p.p if id == "main" else p.back_p
			_round(b, p[id], part, p[id] != "" and (id == "main" or part >= 1.0), tone if not p.bad or id == "back" else Look.RED, _down.has(id))
	var mid := size.x * 0.5
	Look.write(self, "Paused" if pad.wait else p.title, Vector2(mid, 44), 28, Look.RED if p.bad else Look.TEXT)
	var code: Array = p.get("code", [])
	if not code.is_empty() and p.done < 4:
		Look.write(self, "Only you see this. Say it out loud!", Vector2(mid, size.y * 0.5 - 92), 20, Look.AMBER, 0, Look.body)
		for i in 4:
			var done: bool = i < p.done
			Look.arrow(self, Vector2(mid + (i - 1.5) * 92.0 - 30.0, size.y * 0.5 - 20), 34.0 if not done else 22.0, Flight.WAYS[code[i]], Look.AMBER if not done else Color(Look.TEXT, 0.35))
	if pad.has("hull"):
		var bar := Rect2(mid - 130, 72, 260, 12)
		draw_rect(bar.grow(3), Look.INK)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * pad.hull[0] / pad.hull[1], 12)), Look.TWO.lerp(Color.WHITE, 0.25) if pad.hull[0] > pad.hull[1] * 0.3 else Look.RED)
	elif pad.phase != "flight":
		Look.write(self, "Look at the big screen: the stick moves your frame.", Vector2(mid, 84), 18, Look.DIM, 0, Look.body)


func _round(b: Array, text: String, p: float, on: bool, tone: Color, down: bool) -> void:
	var at: Vector2 = b[0]
	var r: float = b[1] - (5.0 if down else 0.0)
	draw_circle(at, r + 5.0, Look.INK)
	draw_circle(at, r, tone.darkened(0.15 if down else 0.45) if on else Look.PANEL)
	draw_arc(at, r - 4.0, 0, TAU, 64, Color(tone, 1.0 if on else 0.25), 5.0, true)
	if p < 1.0:
		draw_arc(at, r - 4.0, -PI / 2, -PI / 2 + TAU * p, 64, Look.AMBER, 8.0, true)
	var words := text.split(" ") if r > 100.0 and text.length() > 9 else PackedStringArray([text])
	# Long texts in two or three lines.
	var lines := []
	for word: String in words:
		if lines.is_empty() or str(lines[-1]).length() + word.length() > 9:
			lines.append(word)
		else:
			lines[-1] += " " + word
	for i in lines.size():
		Look.write(self, lines[i], at + Vector2(0, (i - (lines.size() - 1) * 0.5) * 32.0), 30 if r > 100.0 else 22, Look.TEXT if on else Look.DIM)
