class_name Page extends Control
## Base of all screens made of panels: `build()` fills `body` anew whenever something has changed.

var body: MarginContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func show_view(view: Dictionary) -> void:
	if body:
		body.queue_free()
	body = MarginContainer.new()
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var pad := Look.insets(self)
	body.add_theme_constant_override("margin_left", int(40 + pad.x))
	body.add_theme_constant_override("margin_right", int(40 + pad.y))
	body.add_theme_constant_override("margin_top", 24)
	body.add_theme_constant_override("margin_bottom", 24)
	body.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(body)
	build(view)


func build(_view: Dictionary) -> void:
	pass


static func column(gap := 14) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


static func row(gap := 14) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r


static func stretch() -> Control:
	var c := Control.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


## A coloured name tag of a player.
static func tag(n: int, text := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.flat(Look.of_player(n), Look.INK, 2, 9, 9))
	p.add_child(Look.label(text if text else str(Game.names[n]), 16, Look.INK, Look.bold))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


static func picture(id: String, r: float, color: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(r * 2.4, r * 2.4)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: Look.icon(c, id, c.size * 0.5, r, color))
	return c


static func ship_picture(id: String, box: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = box
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = SIZE_SHRINK_CENTER
	var art := ShipArt.new().setup(id, ShipArt.tile_for(id, box))
	art.position = box * 0.5 - art.middle()
	c.add_child(art)
	return c


## The "go on" button that needs everybody aboard, with tags of who has pressed it.
static func go_on(view: Dictionary, text: String) -> HBoxContainer:
	var r := row()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	var waiting: bool = view.ready.values().has(true)
	for n: int in view.ready:
		if view.ready[n]:
			r.add_child(tag(n, str(Game.names[n]) + " is ready"))
	var b := Look.button(text if not waiting else "Both have to agree", func() -> void: Game.send({"c": "ready", "on": not Game.view.ready.get(Game.hand, false)}))
	b.custom_minimum_size = Vector2(240, 60)
	r.add_child(b)
	return r
