class_name HelpPanel extends ColorRect
## How a fight works, on one page. Reached from the title and before a journey starts.

const PAGE := [
	["gunnery", "Weapons are worked by hand", "Do the steps at a mount in the weapon room. Then somebody stands at Gunnery and taps a room of the enemy."],
	["lance", "Some steps need you both", "A key that only your partner's phone shows. A safety to hold at Gunnery while the other primes."],
	["helm", "Dodge at the helm", "One charge lets everything miss for two seconds. Pump the engine for the next one. Amber rooms are about to be hit."],
	["foam", "Fire, leaks, broken stations", "Take the extinguisher or a hull patch from its rack and carry it there. Broken stations are repaired by holding the button."],
	["valve", "Reactor surge", "Two valves at the two ends of the ship, held at the same time."],
	["medbay", "Down is not dead", "Your partner lifts you up. If you are both down, the ship is lost."],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(Look.SPACE, 0.86)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	var c := Page.column(10)
	c.custom_minimum_size.x = 980
	panel.add_child(c)
	c.add_child(Look.label("How a fight works", 30, Look.TEXT, Look.bold))
	for line: Array in PAGE:
		var r := Page.row(16)
		c.add_child(r)
		r.add_child(Page.picture(line[0], 16, Look.AMBER))
		var words := Page.column(0)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		r.add_child(words)
		words.add_child(Look.label(line[1], 20, Look.TEXT, Look.bold))
		words.add_child(Look.label(line[2], 17, Look.DIM, null, true))
	c.add_child(Look.label("Drag on the left to run, or tap a place on the ship. The big button does what the place offers. On a PC the keys are written on the buttons.", 17, Look.TWO, null, true))
	c.add_child(Look.button("Understood", queue_free))
