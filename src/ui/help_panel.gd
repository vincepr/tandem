class_name HelpPanel extends ColorRect
## How a flight works, on one page. Reached from the hangar.

const PAGE := [
	["pod", "Fly", "Bring the pods aboard, then fly through the gate. Arrows at the edge show the way. Rocks hurt: no shield stops them, and nothing else that rams you."],
	["hands", "Two buttons", "One takes and leaves a station, as soon as the ring around you is full again. The other one does the work."],
	["helm", "Helm", "The stick steers the ship. Work button: a dash, during which nothing hits you."],
	["control", "Control", "The stick turns the shield, and every gun nobody sits at turns with it. Hold the work button to fire them all."],
	["clock", "Shifts", "Ten seconds at the control station, then you need thirty to rest, less if you leave early. The other one can take over at once."],
	["pulse", "Guns", "The stick aims, holding the work button fires. Each gun only covers its own side of the ship."],
	["battery", "Battery", "Every hit makes the shield smaller. Charge it here: hold and let go of the work button to keep the needle in the band. It is back a few seconds later."],
	["lock", "Airlock", "Go out on the line, touch a pod and bring it to the hatch. Mind your air. A small shot stuns you, a big one sends you home."],
	["chip", "Leaving", "A station you leave goes on by itself for a while, slowly: as long as you sat there, ten seconds at most."],
	["repair", "Repairs", "Hold the work button at a broken station; let go in the bright part to be faster. The workshop turns plates into hull."],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(Look.SPACE, 0.9)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	var c := Page.column(10)
	panel.add_child(c)
	var halves := GridContainer.new()
	halves.columns = 2
	halves.add_theme_constant_override("h_separation", 34)
	halves.add_theme_constant_override("v_separation", 9)
	c.add_child(halves)
	for line: Array in PAGE:
		var r := Page.row(14)
		r.custom_minimum_size.x = 540
		halves.add_child(r)
		r.add_child(Page.picture(line[0], 16, Look.AMBER))
		var words := Page.column(0)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(words)
		words.add_child(Look.label(line[1], 20, Look.TEXT, Look.bold))
		words.add_child(Look.label(line[2], 17, Look.DIM, null, true))
	var keys := GridContainer.new()
	keys.columns = 4
	keys.add_theme_constant_override("h_separation", 34)
	c.add_child(keys)
	for text: String in ["", "Move", "Work", "Take / leave", "Keyboard left", "WASD", "Space", "Q", "Keyboard right", "Arrows / numpad", "Enter / Num 0", ". / Num 7", "Controller", "Stick", "A or RT", "B"]:
		keys.add_child(Look.label(text, 16, Look.TWO if keys.get_child_count() % 4 else Look.TEXT))
	c.add_child(Look.button("Understood", queue_free))
