extends Control
## On the PC: shows the screen that fits `Game.view.phase`, and what lies above all of them: the menu, and waiting for somebody who is gone.
## Every player has a frame in their colour that moves over the buttons; pressing main presses the button under it (`Game.hand` says whose press it was).
## On a phone: only the `PadScreen`.
##
## Arguments after `--`: `pad` (be a phone, also on a PC, to try it out), `join=127.0.0.1` (straight to that PC), `thumbs` (a phone that plays with itself), `quiet` (no sound),
## `bots` (two bots fly), `cut=8` (the line dies after so many seconds, as when the network goes), `phones` (seats stay free for them), `sector=yard` and `ship=wren` (straight into a flight), `seconds=60` (then prints the state and quits).

var _screen: Control
var _kind := ""
var _over := Control.new()
var _back: ColorRect
var _asking := false
var _shut_until := 0                 ## Presses before that moment (ms) do not count: the dialog came up under a thumb that was firing.
var _at: Dictionary = {1: 0, 2: 0}   ## The button under each player's frame, counted from the top.
var _moved := 1                  ## Whose frame moved last.
var _mouse := false
var _frame := Control.new()          ## Draws the frames.
var _bots: Array = []


func _ready() -> void:
	theme = Look.theme()
	get_tree().quit_on_go_back = false
	_back = ColorRect.new()
	_back.name = "Sky"
	_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sky := ShaderMaterial.new()
	sky.shader = load("res://src/ui/space.gdshader")
	_back.material = sky
	_back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_back)
	resized.connect(_fit)
	_fit()
	var args := {}
	for arg: String in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	if args.has("seconds"):
		get_tree().create_timer(float(args.seconds)).timeout.connect(func() -> void:
			print("STATE role=%s line=%s seats=%s old=%s lost=%s phase=%s pad=%s" % [Game.role, Game.state, Game.seats, Game.old_apps, Game.lost, Game.run.phase, Game.pad])
			if Game.run.flight:
				print("FLIGHT time=%.1f crew=%s hands=%s" % [Game.run.flight.time, Game.run.flight.crew, Game.run.flight.hands])
			get_tree().quit())
	if args.has("cut"):
		get_tree().create_timer(float(args.cut)).timeout.connect(func() -> void: multiplayer.multiplayer_peer.close())
	if args.has("quiet"):
		AudioServer.set_bus_mute(0, true)
	if OS.has_feature("mobile") or args.has("pad"):
		Game.open("pad")
		var phone := PadScreen.new()
		add_child(phone)
		if args.has("join"):
			Game.join(args.join)
		if args.has("thumbs"):
			_thumbs(phone)
		return
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.z_index = 10
	add_child(_over)
	_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.z_index = 20
	_frame.draw.connect(_draw_frames)
	add_child(_frame)
	Game.changed.connect(_refresh)
	Game.menu.connect(_press)
	Game.open("screen")
	if args.has("bots") or args.has("sector"):
		if args.has("bots"):
			_bots = [FlightBot.new(1, 0.8, 1), FlightBot.new(2, 0.8, 2)]
		if not args.has("phones"):
			Game.sit("left")
			Game.sit("right")
		Game.run.mode = "flight"
		Game.run._launch(args.get("ship", "wren"))
		Game.run._fly(args.get("sector", "yard"))
	_refresh()


## Two fingers on the glass, for `tools/net.sh`: one circles on the stick, one taps the big button.
func _thumbs(phone: PadScreen) -> void:
	var tap := InputEventScreenTouch.new()
	tap.index = 1
	var stick := InputEventScreenTouch.new()
	stick.pressed = true
	stick.position = Vector2(200, size.y - 200)
	var turn := 0
	while true:
		await get_tree().create_timer(0.25).timeout
		turn += 1
		if turn % 8 == 1:
			phone._input(stick.duplicate())
		var drag := InputEventScreenDrag.new()
		drag.position = stick.position + Vector2.from_angle(turn * 0.4) * 80.0
		phone._input(drag)
		# Mostly the big button, now and then the one that takes and leaves a station.
		tap.position = Vector2(size.x - 160, size.y - 160) if turn % 12 < 10 else Vector2(size.x - 330, size.y - 330)
		tap.pressed = turn % 2 == 0
		phone._input(tap.duplicate())


func _physics_process(dt: float) -> void:
	# After `Game` has read the keys (autoloads come first), so the bots have the last word.
	if _bots and Game.run.phase == "flight":
		for bot: FlightBot in _bots:
			bot.step(Game.run.flight, dt)


func _fit() -> void:
	(_back.material as ShaderMaterial).set_shader_parameter("size", size)


# --- Menus -----------------------------------------------------------------------------------------------------------------------------

## Everything that can be pressed now: only what lies on top, from top to bottom.
func _buttons() -> Array:
	var top: Node = _screen
	if _asking or not Game.lost.is_empty():
		top = _over
	elif _screen:
		for child in _screen.get_children():
			if (child is FitPanel or child is HelpPanel) and not child.is_queued_for_deletion():
				top = child
	return top.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled and not _dying(b)) if top else []


func _dying(node: Node) -> bool:
	while node and node != self:
		if node.is_queued_for_deletion():
			return true
		node = node.get_parent()
	return false


func _press(n: int, what: String) -> void:
	if what == "menu":
		_ask_leave()
		return
	if what == "back":
		_go_back(n)
		return
	var all := _buttons()
	if all.is_empty():
		return
	_at[n] = clampi(_at[n], 0, all.size() - 1)
	match what:
		"up", "down", "left", "right":
			_at[n] = _next(all, _at[n], Hands.WAYS[what])
			_moved = n
			_mouse = false
		"main" when Time.get_ticks_msec() > _shut_until:
			(all[_at[n]] as Button).pressed.emit()


func _go_back(n: int) -> void:
	if _asking:
		_ask_leave()
		return
	if _screen:
		for child in _screen.get_children():
			if child is FitPanel or child is HelpPanel:
				child.queue_free()
				return
	if _kind == "lobby":
		Game.leave_seat(n)


## The nearest button in that direction; straight ahead counts more than sideways.
func _next(all: Array, now: int, way: Vector2) -> int:
	var from := (all[now] as Button).get_global_rect()
	var best := now
	var least := INF
	for i in all.size():
		var to := (all[i] as Button).get_global_rect()
		var gap := to.get_center() - from.get_center()
		var ahead := gap.dot(way)
		if i == now or ahead < 6.0:
			continue
		# Rows of different width: what counts sideways is the gap between them, not between their middles.
		var beside := maxf(0.0, maxf(to.position.x - from.end.x, from.position.x - to.end.x)) if way.x == 0.0 else maxf(0.0, maxf(to.position.y - from.end.y, from.position.y - to.end.y))
		var cost := ahead + beside * 3.0
		if cost < least:
			least = cost
			best = i
	return best


func _process(_dt: float) -> void:
	_frame.queue_redraw()


## What somebody looks at: under the mouse if that moved last, otherwise under the frame that moved last.
func _look(all: Array) -> void:
	var there: Button = null
	for b: Button in all:
		if _mouse and b.is_hovered():
			there = b
	if there == null and not _mouse and not all.is_empty():
		# The frame that moved last, or the other one if that is not on an item.
		for n: int in [3 - _moved, _moved]:
			var b: Button = all[clampi(_at[n], 0, all.size() - 1)]
			if n in Game.aboard() and (there == null or b.has_meta("item")):
				there = b
	if there or all.is_empty():
		InfoBox.item = there.get_meta("item", "") if there else ""


func _draw_frames() -> void:
	if _kind == "flight" and not _asking and Game.lost.is_empty():
		return
	var all := _buttons()
	_look(all)
	if all.is_empty():
		return
	for n: int in Game.aboard():
		_at[n] = clampi(_at[n], 0, all.size() - 1)
		var both: bool = Game.aboard().size() == 2 and _at[1] == _at[2] and n == 2
		Look.box(_frame, (all[_at[n]] as Button).get_global_rect().grow(11 if both else 6), Color.TRANSPARENT, Look.of_player(n), 4, 14)


func _refresh() -> void:
	var kind: String = Game.view.get("phase", "lobby")
	if kind == "end":
		kind = "told"
	if kind != _kind or _screen == null:
		_at = {1: 0, 2: 0}
		_kind = kind
		if _screen:
			_screen.queue_free()
		match kind:
			"lobby":
				_screen = TitleScreen.new()
			"flight":
				_screen = FlightScreen.new()
			"shop":
				_screen = ShopScreen.new()
			"told":
				_screen = ToldScreen.new()
			_:
				_screen = VoteScreen.new()
		add_child(_screen)
		move_child(_screen, 1)
	_screen.show_view(Game.view)
	_draw_over()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if Game.role == "pad":
			get_tree().quit()
		else:
			_ask_leave()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = true


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if Game.role == "pad":
			get_tree().quit()
		else:
			_ask_leave()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _ask_leave() -> void:
	_asking = not _asking
	Game.halt = _asking
	_at = {1: 0, 2: 0}
	_draw_over()


func _close() -> void:
	_asking = false
	Game.halt = false
	_draw_over()


func _draw_over() -> void:
	for child in _over.get_children():
		child.queue_free()
	if _asking:
		var buttons := [["Go on", _close]]
		if _kind != "lobby":
			buttons.append(["Back to the hangar", func() -> void:
				_close()
				Game.send({"c": "leave"})])
		buttons.append(["Quit the game", get_tree().quit])
		_dialog("Paused", "F11 switches full screen." + ("" if _kind == "lobby" else " A journey is not saved."), buttons)
	elif not Game.lost.is_empty():
		_shut_until = Time.get_ticks_msec() + 1200
		var text := "The ship stands still. Press the main button on any free controller, or join again with the phone."
		if Game.aboard().is_empty():
			_dialog("Nobody is at the controls", text, [])
		else:
			_dialog(Game.names[Game.lost[0]] + " is gone", text, [["Go on alone", Game.go_on_alone]])


func _dialog(title: String, text: String, buttons: Array) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Look.SPACE, 0.75)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560
	centre.add_child(panel)
	var column := Page.column(14)
	panel.add_child(column)
	column.add_child(Look.label(title, 30, Look.TEXT, Look.bold))
	column.add_child(Look.label(text, 20, Look.DIM, null, true))
	for b: Array in buttons:
		column.add_child(Look.button(b[0], b[1]))
