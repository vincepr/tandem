class_name FitPanel extends ColorRect
## What sits in which slot. Lies over the map and the trader; both can have it open and see each other's changes.
## Tap a slot, then something from the hold that fits. Below the hold it says what the thing under the frame can do.

const MOST := 5                  ## Kinds of items that fit above the description.

var _slot := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(Look.SPACE, 0.82)
	refresh()


func refresh() -> void:
	for child in get_children():
		child.queue_free()
	var view: Dictionary = Game.view
	if view.get("phase", "") not in ["vote", "shop"]:
		queue_free()
		return
	var lay := ShipLayout.of(view.ship.id, view.ship.grown)
	var data := lay.data
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	var c := Page.column(12)
	c.custom_minimum_size = Vector2(1020, 560)
	panel.add_child(c)
	var top := Page.row()
	c.add_child(top)
	top.add_child(Look.label(data.name, 30, Look.TEXT, Look.bold))
	var used := Items.power_used(view.ship.fit)
	top.add_child(Page.stretch())
	top.add_child(Look.label("Power %d of %d used" % [used, data.power], 20, Look.AMBER, Look.bold))
	top.add_child(Look.button("Done", queue_free))
	var halves := Page.row(24)
	halves.size_flags_vertical = SIZE_EXPAND_FILL
	c.add_child(halves)
	var left := Page.column(5)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	halves.add_child(left)
	left.add_child(Look.label("Slots", 18, Look.DIM))
	for i in data.mounts.size():
		left.add_child(_slot_button("w%d" % i, "%s, %s mount" % [lay.room_name(lay.room(lay.stations["w%d" % i])), data.mounts[i].size], view))
	for i in data.aux:
		left.add_child(_slot_button("a%d" % i, "Bay %d" % (i + 1), view))
	var right := Page.column(5)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	halves.add_child(right)
	# What fits comes first, there is only room for a few.
	var kinds := []
	for fitting in [true, false]:
		for item: String in view.cargo:
			if not kinds.has(item) and (_slot == "" or Items.fits(data, _slot, item)) == fitting:
				kinds.append(item)
	right.add_child(Look.label(("In the hold" if _slot == "" else "What goes in there?") + ("  (and %d more)" % (kinds.size() - MOST) if kinds.size() > MOST else ""), 18, Look.DIM))
	if view.cargo.is_empty():
		right.add_child(Look.label("Nothing. The trader sells parts, and wrecks hold some.", 18, Look.DIM, null, true))
	for item: String in kinds.slice(0, MOST):
		right.add_child(_item_button(item, view, data))
	if _slot != "" and view.ship.fit.has(_slot):
		right.add_child(Look.button("Take it out", func() -> void: _put(""), 18))
	right.add_child(Page.stretch())
	right.add_child(InfoBox.new())


func _put(item: String) -> void:
	Game.send({"c": "fit", "slot": _slot, "item": item})
	_slot = ""
	refresh()


func _slot_button(slot: String, title: String, view: Dictionary) -> Button:
	var item: String = view.ship.fit.get(slot, "")
	var b := _wide(item, Items.get_item(item).name if item else "Empty", "%s%s" % [title, ", power %d" % Items.get_item(item).power if item else ""], func() -> void:
		_slot = slot if _slot != slot else ""
		refresh())
	if _slot == slot:
		b.add_theme_stylebox_override("normal", Look.flat(Look.PANEL_UP, Look.AMBER, 3, 10, 18))
	return b


func _item_button(item: String, view: Dictionary, data: Dictionary) -> Button:
	var info := Items.get_item(item)
	var why := ""
	if _slot != "":
		var next: Dictionary = view.ship.fit.duplicate()
		next[_slot] = item
		if not Items.fits(data, _slot, item):
			why = "does not fit there"
		elif Items.power_used(next) > data.power:
			why = "too little power"
	var kind: String = "%s weapon" % info.size if Items.is_weapon(item) else "module"
	var b := _wide(item, info.name, "%s, power %d%s" % [kind, info.power, ": " + why if why else ""], func() -> void: _put(item))
	if _slot == "" or why:
		InfoBox.shut(b, item)
	b.tooltip_text = info.line
	return b


func _wide(item: String, title: String, line: String, pressed: Callable) -> Button:
	var b := Look.button("", pressed)
	InfoBox.about(b, item)
	b.custom_minimum_size.y = 58
	var r := Page.row(12)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	b.add_child(r)
	r.add_child(Page.picture(item if item else "empty", 14, Look.TEXT if item else Look.DIM))
	var words := Page.column(0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(words)
	words.add_child(Look.label(title, 19, Look.TEXT, Look.bold))
	words.add_child(Look.label(line, 15, Look.DIM))
	return b
