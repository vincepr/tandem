class_name TitleScreen extends Page
## From starting the game until both are aboard: name, host or join, and what to play.

var _typing := ""                  ## Address being typed; kept while the page is rebuilt.


func _ready() -> void:
	super()
	_typing = Game.last_address
	Game.found.connect(func(_games: Dictionary) -> void: show_view(Game.view))


func build(view: Dictionary) -> void:
	var halves := row(48)
	body.add_child(halves)
	var left := column(8)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	halves.add_child(left)
	left.add_child(Look.label("Tandem", 92, Look.TEXT, Look.bold))
	left.add_child(Look.label("One ship. Two phones. Not enough hands.", 22, Look.DIM))
	left.add_child(_crew_picture())
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = SIZE_EXPAND_FILL
	halves.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 500
	centre.add_child(panel)
	var c := column()
	panel.add_child(c)
	match Game.state:
		"off":
			_start(c)
		"waiting":
			_waiting(c)
		"joining", "lost":
			c.add_child(Look.label("Looking for %s" % Game.last_address, 26, Look.TEXT, Look.bold))
			c.add_child(Look.label(Game.problem + ". Still trying." if Game.problem else "One moment.", 18, Look.DIM, null, true))
			c.add_child(Look.button("Cancel", Game.leave))
		"on":
			_aboard(c, view)


func _crew_picture() -> Control:
	var p := Control.new()
	p.custom_minimum_size = Vector2(300, 190)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.draw.connect(func() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		Stage.person(p, Vector2(75, 100), 0.25, Look.ONE, t * 1.1, 2.6, "shell")
		Stage.person(p, Vector2(220, 100), PI - 0.25, Look.TWO, t * 1.1 + 1.0, 2.6, "foam"))
	p.set_script(load("res://src/ui/redrawn.gd"))
	return p


func _start(c: VBoxContainer) -> void:
	if Game.problem:
		c.add_child(Look.label(Game.problem, 18, Look.RED, null, true))
	c.add_child(Look.label("Your name", 18, Look.DIM))
	var name_edit := LineEdit.new()
	name_edit.text = Game.my_name
	name_edit.placeholder_text = "Ada"
	name_edit.max_length = 12
	name_edit.custom_minimum_size.y = 52
	name_edit.text_changed.connect(func(text: String) -> void:
		Game.my_name = text.strip_edges()
		Game.remember())
	c.add_child(name_edit)
	c.add_child(Look.button("Open a ship", Game.host, 26))
	c.add_child(Look.button("Join a ship", func() -> void:
		Game.search(true)
		_join_page(), 26))
	c.add_child(Look.label("Both phones have to be in the same Wi-Fi. Without Wi-Fi: one of you turns on the hotspot, the other connects to it. No internet needed.", 16, Look.DIM, null, true))
	c.add_child(Look.button("How a fight works", func() -> void: add_child(HelpPanel.new()), 18))
	if Game._searching:
		_join_page()


func _join_page() -> void:
	var centre := body.get_child(0).get_child(1)
	var panel := centre.get_child(0)
	for child in panel.get_children():
		child.queue_free()
	var c := column()
	panel.add_child(c)
	c.add_child(Look.label("Ships nearby", 26, Look.TEXT, Look.bold))
	if Game._games.is_empty():
		c.add_child(Look.label("Searching... The other phone has to press \"Open a ship\".", 18, Look.DIM, null, true))
	for address: String in Game._games:
		c.add_child(Look.button("%s  (%s)" % [Game._games[address], address], Game.join.bind(address), 24))
	c.add_child(Look.label("Nothing shows up? Type the address from the other phone:", 16, Look.DIM, null, true))
	var line := row(10)
	c.add_child(line)
	var edit := LineEdit.new()
	edit.text = _typing
	edit.placeholder_text = "192.168.0.10"
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	edit.custom_minimum_size.y = 52
	edit.text_changed.connect(func(text: String) -> void: _typing = text)
	line.add_child(edit)
	line.add_child(Look.button("Join", func() -> void: Game.join(_typing.strip_edges().replace(",", "."))))
	c.add_child(Look.button("Back", Game.leave, 18))


func _waiting(c: VBoxContainer) -> void:
	c.add_child(Look.label("The airlock is open", 30, Look.TEXT, Look.bold))
	c.add_child(Look.label("On the other phone: \"Join a ship\". It should show up there by itself. If not, type this address:", 18, Look.DIM, null, true))
	var list := Game.addresses()
	for address: String in list.slice(0, 3):
		c.add_child(Look.label(address, 34, Look.AMBER, Look.bold))
	if list.is_empty():
		c.add_child(Look.label("This device is in no network. Connect to a Wi-Fi or turn on the hotspot.", 18, Look.RED, null, true))
	c.add_child(Look.button("Fly alone, to practise", Game.play_alone, 20))
	c.add_child(Look.button("Cancel", Game.leave, 18))


func _aboard(c: VBoxContainer, view: Dictionary) -> void:
	var tags := row()
	c.add_child(tags)
	tags.add_child(tag(1))
	if not view.get("solo", true):
		tags.add_child(tag(2))
	c.add_child(Look.label("Both aboard" if not view.get("solo", true) else "Alone aboard", 30, Look.TEXT, Look.bold))
	var start := Look.button("Start a journey", func() -> void: Game.send({"c": "mode", "id": "run"}), 26)
	start.custom_minimum_size.y = 72
	c.add_child(start)
	c.add_child(Look.label("Or try a single thing:", 18, Look.DIM))
	var tests := row(10)
	c.add_child(tests)
	for one: Array in [["A fight", "fight"], ["An event", "event"], ["The trader", "shop"]]:
		var b := Look.button(one[0], func() -> void: Game.send({"c": "mode", "id": one[1]}), 20)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tests.add_child(b)
	c.add_child(Look.button("How a fight works", func() -> void: add_child(HelpPanel.new()), 18))
