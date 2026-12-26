class_name ShopScreen extends Page
## The trader. A thing is bought as soon as both have marked it, so nobody spends the money alone.


func show_view(view: Dictionary) -> void:
	super(view)
	for child in get_children():
		if child is FitPanel:
			move_child(child, -1)
			child.refresh()


func build(view: Dictionary) -> void:
	var c := column(12)
	body.add_child(c)
	c.add_child(Look.label("Trader", 34, Look.TEXT, Look.bold))
	c.add_child(VoteScreen._purse(view))
	c.add_child(Look.label("\"Everything has been owned only once. Mark what you want; I sell when you both mean it.\"" if not view.solo else "\"Everything has been owned only once.\"", 19, Look.DIM, null, true))
	for i in view.shop.offers.size():
		c.add_child(_offer(view, i))
	c.add_child(stretch())
	var foot := row()
	c.add_child(foot)
	foot.add_child(Look.button("Slots and hold", func() -> void: add_child(FitPanel.new())))
	foot.add_child(stretch())
	foot.add_child(go_on(view, "Fly on"))


func _offer(view: Dictionary, i: int) -> Control:
	var offer: Dictionary = view.shop.offers[i]
	var repair: bool = offer.id == "repair"
	var plain: bool = offer.id in ["repair", "plate"]
	var b := Look.button("", func() -> void: Game.send({"c": "mark", "i": i}))
	b.custom_minimum_size.y = 68
	b.disabled = offer.has("sold") or view.scrap < offer.price or (repair and view.ship.hull >= view.ship.hull_max)
	var r := row(14)
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	b.add_child(r)
	var grey := Color("5d6888")
	r.add_child(picture("repair" if repair else offer.id, 15, Look.TEXT if not b.disabled else grey))
	var words := column(0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(words)
	words.add_child(Look.label({"repair": "Mend the hull by 6", "plate": "A hull plate for the workshop"}[offer.id] if plain else Items.get_item(offer.id).name + ("  (%s weapon, power %d)" % [Items.WEAPONS[offer.id].size, Items.WEAPONS[offer.id].power] if Items.is_weapon(offer.id) else "  (module, power %d)" % Items.get_item(offer.id).power),
		20, Look.TEXT if not b.disabled else grey, Look.bold))
	words.add_child(Look.label({"repair": "Now, as often as you can pay.", "plate": "Mends %d when somebody finds the time in a flight." % Flight.PATCH_HULL}[offer.id] if plain else Items.get_item(offer.id).line, 16, Look.DIM if not b.disabled else grey))
	r.add_child(stretch())
	for n: int in view.shop.marks.get(i, []):
		var t := tag(n)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		r.add_child(t)
	var price := Look.label("sold" if offer.has("sold") else "%d scrap" % offer.price, 20, Look.AMBER if not b.disabled else grey, Look.bold)
	price.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(price)
	return b
