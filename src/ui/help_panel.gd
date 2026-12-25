class_name HelpPanel extends ColorRect
## How a flight works, on one page. Reached from the hangar.

const PAGE := [
	["pod", "Fly", "Find the pods, stay next to each for a moment, then fly through the gate. Arrows at the edge show the way."],
	["helm", "Helm", "The stick steers the ship. Main button: a dash, during which nothing hits you."],
	["shield", "Shield", "The stick turns it. It stops everything, but only on one side. Main button: a burst that closes the whole ring."],
	["pulse", "Guns", "The stick aims, holding the main button fires. Each gun only covers its own side of the ship."],
	["chip", "Automatic", "Get up with \"auto\" and the station goes on by itself for ten seconds. Then you have to wait before you can do it again."],
	["repair", "Repairs", "A broken station blinks red: hold the main button there. Let go while the needle is in the bright part, and it goes much faster. In the workshop you turn hull plates into hull."],
	["core", "Nova", "Charges slowly and hits everything around you. One sits at the core and enters four directions with the stick, the other reads them out at the lever. Then you both hold the main button."],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(Look.SPACE, 0.9)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	var c := Page.column(7)
	c.custom_minimum_size.x = 980
	panel.add_child(c)
	c.add_child(Look.label("There is always one station more than you have hands", 28, Look.TEXT, Look.bold))
	for line: Array in PAGE:
		var r := Page.row(16)
		c.add_child(r)
		r.add_child(Page.picture(line[0], 16, Look.AMBER))
		var words := Page.column(0)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(words)
		words.add_child(Look.label(line[1], 20, Look.TEXT, Look.bold))
		words.add_child(Look.label(line[2], 17, Look.DIM, null, true))
	var keys := GridContainer.new()
	keys.columns = 5
	keys.add_theme_constant_override("h_separation", 34)
	c.add_child(keys)
	for text: String in ["", "Move", "Main", "Get up", "Auto", "Keyboard left", "WASD", "Space", "Q", "E", "Keyboard right", "Arrows / numpad", "Enter / Num 0", ". / Num 7", "%s / Num 9" % Hands._printed(KEY_SLASH), "Controller", "Stick", "A or RT", "B", "X or Y"]:
		keys.add_child(Look.label(text, 16, Look.TWO if keys.get_child_count() % 5 else Look.TEXT))
	c.add_child(Look.button("Understood", queue_free))
