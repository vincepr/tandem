class_name VoteScreen extends Page
## Every decision the two take together: ship, course, events. Shows who points at what, the clock and the coin.


func build(view: Dictionary) -> void:
	var vote: Dictionary = view.vote
	var c := column(12)
	body.add_child(c)
	var top := row()
	c.add_child(top)
	top.add_child(Look.label(vote.title, 34, Look.TEXT, Look.bold))
	if vote.what in ["map", "event"]:
		c.add_child(_purse(view))
	if vote.what == "map":
		c.add_child(_map(view))
	if vote.text:
		c.add_child(Look.label(vote.text, 21, Look.TEXT, null, true))
	if not vote.notes.is_empty():
		c.add_child(_note(vote, view))
	if vote.options[0].has("line"):
		c.add_child(_ships(vote))
	else:
		for i in vote.options.size():
			c.add_child(_option(vote, i))
	c.add_child(stretch())
	var foot := row()
	c.add_child(foot)
	foot.add_child(_state(view))
	if vote.what == "map":
		foot.add_child(stretch())
		foot.add_child(Look.button("Slots and hold", func() -> void: add_child(FitPanel.new())))


func show_view(view: Dictionary) -> void:
	super(view)
	for child in get_children():
		if child is FitPanel:
			move_child(child, -1)
			child.refresh()


static func _purse(view: Dictionary) -> Control:
	var r := row(22)
	r.add_child(Look.label("%d scrap" % view.scrap, 20, Look.AMBER, Look.bold))
	r.add_child(Look.label("%d plate%s" % [view.ship.plates, "" if view.ship.plates == 1 else "s"], 20, Look.SHIELD, Look.bold))
	r.add_child(Look.label("Hull %d of %d" % [view.ship.hull, view.ship.hull_max], 20, Look.TEXT if view.ship.hull > 8 else Look.RED, Look.bold))
	r.add_child(Look.label(Ships.OURS[view.ship.id].name, 20, Look.DIM))
	return r


## What each of them notices. Whoever holds a phone reads it there, and the other one has to ask.
func _note(vote: Dictionary, view: Dictionary) -> Control:
	var c := column(8)
	for n: int in view.crew:
		var text: String = "%s notices: %s" % [Game.names[n], vote.notes[n - 1]]
		if view.solo:
			text = " ".join(vote.notes)
		elif str(Game.seats[n]).begins_with("phone"):
			text = "%s has noticed something. It is on their phone: ask." % Game.names[n]
		c.add_child(_note_box(n, text))
	return c


func _note_box(n: int, text: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.flat(Look.of_player(n).darkened(0.72), Look.of_player(n), 2, 10, 14))
	p.add_child(Look.label(text, 18, Look.of_player(n).lightened(0.35), null, true))
	return p


func _option(vote: Dictionary, i: int) -> Control:
	var option: Dictionary = vote.options[i]
	var b := Look.button("", func() -> void: Game.send({"c": "vote", "i": i}))
	b.custom_minimum_size.y = 60
	b.disabled = option.has("shut")
	_mark_chosen(b, vote, i)
	var r := row(12)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
	r.alignment = BoxContainer.ALIGNMENT_BEGIN
	b.add_child(r)
	if vote.what == "map":
		r.add_child(picture(option.id, 13, Look.AMBER))
	var text := Look.label(option.say, 21, Look.TEXT if not b.disabled else Color("5d6888"), Look.bold)
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(text)
	if option.has("tag"):
		var need := Look.label("[%s]" % option.tag, 18, Look.AMBER if not b.disabled else Color("5d6888"))
		need.size_flags_vertical = SIZE_SHRINK_CENTER
		r.add_child(need)
	r.add_child(stretch())
	_add_tags(r, vote, i)
	return b


func _mark_chosen(b: Button, vote: Dictionary, i: int) -> void:
	if vote.done == i:
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, Look.flat(Color("5a4520"), Look.AMBER, 3, 10, 18))


func _add_tags(to: Control, vote: Dictionary, i: int) -> void:
	for n: int in vote.picks:
		if vote.picks[n] == i:
			var t := tag(n)
			t.size_flags_vertical = SIZE_SHRINK_CENTER
			t.size_flags_horizontal = SIZE_SHRINK_CENTER
			to.add_child(t)


func _ships(vote: Dictionary) -> Control:
	var r := row(18)
	r.size_flags_vertical = SIZE_EXPAND_FILL
	var wide: float = (get_viewport_rect().size.x - 80.0 - 18.0 * (vote.options.size() - 1)) / vote.options.size()
	for i in vote.options.size():
		var option: Dictionary = vote.options[i]
		var b := Look.button("", func() -> void: Game.send({"c": "vote", "i": i}))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 430
		_mark_chosen(b, vote, i)
		r.add_child(b)
		var c := column(8)
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
		b.add_child(c)
		if Sectors.ALL.has(option.id):
			var foe: String = Sectors.ALL[option.id].boss
			c.add_child(ship_picture(foe, Vector2(wide - 40, 170)) if foe else picture("pod", 70, Look.TWO))
		else:
			c.add_child(ship_picture(option.id, Vector2(wide - 40, 190)))
		c.add_child(Look.label(option.say, 28, Look.TEXT, Look.bold))
		c.add_child(Look.label(option.line, 17, Look.DIM, null, true))
		c.add_child(Look.label(_facts(option.id), 16, Look.AMBER, null, true))
		var tags := row(8)
		c.add_child(tags)
		_add_tags(tags, vote, i)
	return r


static func _facts(id: String) -> String:
	if Sectors.ALL.has(id):
		var sector: Dictionary = Sectors.ALL[id]
		return "Pods: %d. %s" % [sector.pods, "Waits there: " + Foes.ALL[sector.boss].name if sector.boss else "Nobody big around"]
	var data: Dictionary = Ships.OURS[id]
	var fit: Array = data.fit.values().map(func(item: String) -> String: return Items.get_item(item).name)
	return "Hull %d, speed %d%%, shield %s%d°, power %d. Guns: %d, bays: %d. Aboard: %s" % [data.hull, data.speed * 100, "2 x " if data.sides > 1 else "", data.shield, data.power, data.mounts.size(), data.aux, ", ".join(fit)]


func _map(view: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 250
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var spot := func(x: int, y: int) -> Vector2:
			if x < 0:
				return Vector2(40, 125)
			var rows: int = view.map[x].size()
			return Vector2(40 + (x + 1) * (c.size.x - 110) / view.map.size(), 125 + (y - (rows - 1) * 0.5) * 82)
		for x in view.map.size():
			for y in view.map[x].size():
				for from in (view.map[x - 1].size() if x > 0 else 1):
					var walked: bool = x < view.been.size() and view.been[x] == y and (x == 0 or view.been[x - 1] == from)
					var next: bool = x == view.at.x + 1 and (x == 0 or view.at.y == from)
					c.draw_line(spot.call(x - 1, from), spot.call(x, y), Look.TWO if walked else (Color(Look.AMBER, 0.7) if next else Color(Look.DIM, 0.22)), 4.0 if walked or next else 2.0, true)
		c.draw_circle(spot.call(-1, 0), 9, Look.TWO)
		for x in view.map.size():
			for y in view.map[x].size():
				var stop: Dictionary = view.map[x][y]
				var at: Vector2 = spot.call(x, y)
				var here: bool = view.at == Vector2i(x, y)
				var next: bool = x == view.at.x + 1
				c.draw_circle(at, 25, Look.INK)
				c.draw_circle(at, 22, Look.TWO if here else (Look.PANEL_UP if next else Look.PANEL))
				Look.icon(c, stop.kind, at, 11, Look.INK if here else (Look.AMBER if next else Look.DIM))
				Look.write(c, stop.name, at + Vector2(0, 37), 14, Look.TEXT if next or here else Look.DIM, 0, Look.body))
	return c


func _state(view: Dictionary) -> Control:
	var vote: Dictionary = view.vote
	var text := "Pick one."
	if not view.solo:
		text = "You both have to agree. If you cannot, %s holds the coin and decides. Then the coin goes to the other." % Game.names[view.coin]
		if vote.done >= 0:
			text = "Agreed." if vote.by_coin == 0 else "%s's coin decided. It now belongs to %s." % [Game.names[vote.by_coin], Game.names[3 - vote.by_coin]]
		elif vote.picks.size() == 2:
			text = "You disagree. In %d seconds %s's coin decides." % [vote.left, Game.names[view.coin]]
		elif vote.picks.size() == 1:
			text = "Waiting for %s." % Game.names[3 - vote.picks.keys()[0]]
	var l := Look.label(text, 18, Look.AMBER if vote.picks.size() == 2 else Look.DIM)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	return l
