class_name ShopScreen extends Page
## The trader: what they have on the left, what they would buy from the hold on the right.
## A thing changes hands as soon as both have marked it, so nobody spends the money alone.

const GREY := Color("5d6888")
const MOST := 7                  ## Rows that fit beside each other.


func show_view(view: Dictionary) -> void:
	super(view)
	for child in get_children():
		if child is FitPanel:
			move_child(child, -1)
			child.refresh()


func build(view: Dictionary) -> void:
	var c := column(8)
	body.add_child(c)
	c.add_child(Look.label("Trader", 34, Look.TEXT, Look.bold))
	c.add_child(VoteScreen._purse(view))
	c.add_child(Look.label("\"Everything has been owned only once. Mark what you want; I sell when you both mean it.\"" if not view.solo else "\"Everything has been owned only once.\"", 19, Look.DIM, null, true))
	var halves := row(22)
	c.add_child(halves)
	var left := column(8)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.9
	halves.add_child(left)
	for i in view.shop.offers.size():
		left.add_child(_offer(view, i))
	var right := column(8)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	halves.add_child(right)
	right.add_child(Look.label("Sell from the hold", 18, Look.DIM))
	if view.cargo.is_empty():
		right.add_child(Look.label("The hold is empty. What sits in a slot has to be taken out first.", 17, Look.DIM, null, true))
	var shown := []
	for item: String in view.cargo:
		if not shown.has(item) and shown.size() < MOST:
			shown.append(item)
			right.add_child(_sale(view, item))
	c.add_child(stretch())
	var foot := row()
	c.add_child(foot)
	foot.add_child(Look.button("Slots and hold", func() -> void: add_child(FitPanel.new())))
	var info := InfoBox.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.custom_minimum_size.y = 116
	foot.add_child(info)
	foot.add_child(go_on(view, "Fly on"))


func _offer(view: Dictionary, i: int) -> Control:
	var offer: Dictionary = view.shop.offers[i]
	var repair: bool = offer.id == "repair"
	var plain: bool = offer.id in ["repair", "plate"]
	var shut: bool = offer.has("sold") or view.scrap < offer.price or (repair and view.ship.hull >= view.ship.hull_max)
	var send := func() -> void: Game.send({"c": "mark", "i": i})
	var price := "sold" if offer.has("sold") else "%d scrap" % offer.price
	if offer.id == "grow":
		var part := Ships.next_part(view.ship.id, view.ship.grown)
		var data := Ships.get_ship(view.ship.id)
		var title := "The ship is full" if part == "" else ("One more bay" if part == "bay" else "One more gun mount, %s" % data.more[view.ship.grown / 2].size)
		var after := Ships.next_part(view.ship.id, view.ship.grown + 1)
		var text := "" if part == "" else "Built onto your ship for good, with %d power for it.%s" % [Ships.GROW.power, " The next one is a %s." % ("bay" if after == "bay" else "gun mount") if after else ""]
		return _line(part if part else "empty", title, text, price, view.shop.marks.get(i, []), shut, send)
	return _line(offer.id, {"repair": "Mend the hull by 6", "plate": "A hull plate for the workshop"}[offer.id] if plain else Items.get_item(offer.id).name + ("  (%s weapon, power %d)" % [Items.WEAPONS[offer.id].size, Items.WEAPONS[offer.id].power] if Items.is_weapon(offer.id) else "  (module, power %d)" % Items.get_item(offer.id).power),
		{"repair": "Now, as often as you can pay.", "plate": "Mends %d when somebody finds the time in a flight." % Flight.PATCH_HULL}[offer.id] if plain else Items.get_item(offer.id).line, price, view.shop.marks.get(i, []), shut, send)


func _sale(view: Dictionary, item: String) -> Control:
	var many: int = view.cargo.count(item)
	return _line(item, Items.get_item(item).name + ("  x%d" % many if many > 1 else ""), "", "+%d scrap" % Items.resale(item), view.shop.sells.get(item, []), false, func() -> void: Game.send({"c": "sell", "item": item}))


func _line(icon: String, title: String, text: String, price: String, marks: Array, shut: bool, pressed: Callable) -> Button:
	var b := Look.button("", pressed)
	InfoBox.about(b, icon)
	b.custom_minimum_size.y = 62 if text else 50
	if shut:
		InfoBox.shut(b, icon)
	var r := row(14)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	b.add_child(r)
	r.add_child(picture(icon, 15, GREY if shut else Look.TEXT))
	var words := column(0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(words)
	words.add_child(Look.label(title, 20, GREY if shut else Look.TEXT, Look.bold))
	if text:
		words.add_child(Look.label(text, 16, GREY if shut else Look.DIM))
	r.add_child(stretch())
	for n: int in marks:
		var t := tag(n)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		r.add_child(t)
	var cost := Look.label(price, 20, GREY if shut else Look.AMBER, Look.bold)
	cost.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(cost)
	return b
