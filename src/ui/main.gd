extends Control
## Shows the screen that fits `Game.view.phase`, and what lies above all of them: leaving, and waiting for a lost partner.
##
## Started with arguments after `--` it needs no hands: `host`, `join=127.0.0.1`, `solo`, `name=Ada`, `bot` (plays by itself), `mode=fight`,
## `seconds=60` (then prints the state and quits).

var _screen: Control
var _kind := ""
var _over := Control.new()
var _back: ColorRect
var _asking := false


func _ready() -> void:
	theme = Look.theme()
	get_tree().quit_on_go_back = false
	_back = ColorRect.new()
	_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sky := ShaderMaterial.new()
	sky.shader = load("res://src/ui/space.gdshader")
	_back.material = sky
	_back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_back)
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.z_index = 10
	add_child(_over)
	resized.connect(_fit)
	_fit()
	Game.changed.connect(_refresh)
	_refresh()
	_start_by_arguments()


func _fit() -> void:
	(_back.material as ShaderMaterial).set_shader_parameter("size", size)


func _start_by_arguments() -> void:
	var args := OS.get_cmdline_user_args()
	var bot: Autopilot = null
	for arg: String in args:
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"name":
				Game.my_name = value
			"bot":
				bot = Autopilot.new()
				add_child(bot)
			"mode":
				bot.mode = value
			"seconds":
				get_tree().create_timer(float(value)).timeout.connect(func() -> void:
					print("STATE %s phase=%s ship=%s stops=%d scrap=%s" % [Game.state, Game.view.get("phase"), Game.view.get("ship"), Game.view.get("battles", 0), Game.view.get("scrap")])
					get_tree().quit())
	if "host" in args or "solo" in args:
		Game.host()
		if "solo" in args:
			Game.play_alone()
	for arg: String in args:
		if arg.begins_with("join="):
			Game.join(arg.get_slice("=", 1))


func _refresh() -> void:
	var kind := "title"
	if Game.state == "on" or Game.paused():
		kind = Game.view.get("phase", "lobby")
	elif Game.state in ["waiting", "joining", "lost"]:
		kind = "wait"
	if kind == "end":
		kind = "told"
	if kind != _kind or _screen == null:
		_kind = kind
		if _screen:
			_screen.queue_free()
		match kind:
			"title", "wait", "lobby":
				_screen = TitleScreen.new()
			"battle":
				_screen = BattleScreen.new()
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
		_ask_leave()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_ask_leave()


func _ask_leave() -> void:
	if _kind == "title":
		get_tree().quit()
		return
	_asking = not _asking
	_draw_over()


func _draw_over() -> void:
	for child in _over.get_children():
		child.queue_free()
	if _kind not in ["title", "wait"]:
		var leave := Look.button("Leave", _ask_leave, 16)
		leave.custom_minimum_size = Vector2(84, 38)
		leave.position = Vector2(size.x - 98 - Look.insets(self).y, 84 if _kind == "battle" else 14)
		_over.add_child(leave)
	if _asking:
		var lines := ["Leave the ship?", "The journey ends for both of you." if Game.state == "on" and not Game.view.get("solo", true) else "The journey is not saved."]
		_dialog(lines[0], lines[1], [["Stay", func() -> void: _asking = false; _draw_over()], ["Leave", func() -> void: _asking = false; Game.leave()]])
	elif Game.paused():
		if Game.hosting:
			_dialog(Game.names[2] + " is gone", "The ship stands still until they are back. They can join again: %s" % ", ".join(Game.addresses().slice(0, 2)), [["End the journey", Game.leave]])
		else:
			_dialog("The line is dead", "Trying to reach %s again..." % Game.last_address, [["Give up", Game.leave]])


func _dialog(title: String, text: String, buttons: Array) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Look.SPACE, 0.75)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 520
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	column.add_child(Look.label(title, 30, Look.TEXT, Look.bold))
	column.add_child(Look.label(text, 20, Look.DIM, null, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	for b: Array in buttons:
		var button := Look.button(b[0], b[1])
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(button)
