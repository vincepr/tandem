class_name TitleScreen extends Page
## The hangar: who is here and with what in their hands, and what to play.


func build(view: Dictionary) -> void:
	var halves := row(48)
	body.add_child(halves)
	var left := column(8)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	halves.add_child(left)
	left.add_child(Look.label("Tandem", 92, Look.TEXT, Look.bold))
	left.add_child(Look.label("One ship. Two people. Not enough hands.", 22, Look.DIM))
	left.add_child(_crew_picture())
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = SIZE_EXPAND_FILL
	halves.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 540
	centre.add_child(panel)
	var c := column(12)
	panel.add_child(c)
	c.add_child(Look.label("Who is flying?", 28, Look.TEXT, Look.bold))
	for n: int in Game.seats:
		c.add_child(_seat(n))
	if Game.seats.values().has(""):
		c.add_child(_ways_in())
	if not Game.aboard().is_empty():
		var start := Look.button("Start a journey", _play.bind("run"), 26)
		start.custom_minimum_size.y = 68
		c.add_child(start)
		var tests := row(10)
		c.add_child(tests)
		for one: Array in [["One flight", "flight"], ["An event", "event"], ["The trader", "shop"]]:
			var b := Look.button(one[0], _play.bind(one[1]), 18)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			tests.add_child(b)
	c.add_child(Look.button("How it works", func() -> void: add_child(HelpPanel.new()), 18))
	if Game.problem:
		c.add_child(Look.label(Game.problem, 16, Look.RED, null, true))


func _play(mode: String) -> void:
	Game.send({"c": "mode", "id": mode})


func _seat(n: int) -> Control:
	var device: String = Game.seats[n]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.flat(Look.of_player(n).darkened(0.72) if device else Look.SPACE, Look.of_player(n) if device else Color("46527e"), 2, 10, 14))
	var r := row(12)
	p.add_child(r)
	if device == "":
		r.add_child(Look.label("Free place", 20, Look.DIM))
		return p
	r.add_child(tag(n))
	r.add_child(Look.label(Hands.title_of(device), 20, Look.TEXT, Look.bold))
	r.add_child(stretch())
	var out: String = Hands.key_for(device, "back")
	if out:
		r.add_child(Look.label("%s to leave" % out, 16, Look.DIM))
	if Game.old_apps.has(n):
		r.add_child(Look.label("Old app. Get %s: github.com/vincepr/tandem" % Game.APP, 16, Look.AMBER))
	return p


func _ways_in() -> Control:
	var c := column(4)
	var taken: Array = Game.seats.values()
	c.add_child(Look.label("Press to come aboard:", 17, Look.AMBER, Look.bold))
	if not taken.has("left"):
		c.add_child(Look.label("Space  -  keyboard, WASD side", 17, Look.TEXT))
	if not taken.has("right"):
		c.add_child(Look.label("Enter or Num 0  -  keyboard, arrows or numpad", 17, Look.TEXT))
	c.add_child(Look.label("A  -  controller", 17, Look.TEXT))
	var list := Game.addresses()
	c.add_child(Look.label("Phone  -  open Tandem on it, same Wi-Fi. It finds this PC%s." % (" (" + list[0] + ")" if list else ""), 17, Look.TEXT, null, true))
	return c


func _crew_picture() -> Control:
	var p := Control.new()
	p.custom_minimum_size = Vector2(300, 190)
	p.set_script(load("res://src/ui/redrawn.gd"))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.draw.connect(func() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		for n: int in [1, 2]:
			var here: bool = Game.seats[n] != ""
			Stage.person(p, Vector2(75 + (n - 1) * 145, 100), 0.25 if n == 1 else PI - 0.25, Look.of_player(n) if here else Color("39415f"), t * 1.1 + n if here else 0.0, 2.6))
	return p
