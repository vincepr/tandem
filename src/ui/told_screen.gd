class_name ToldScreen extends Page
## What came of a decision, a victory or the journey, until both have read it.


func _ready() -> void:
	super()
	if Game.view.phase == "told":
		Sfx.play("coin")


func build(view: Dictionary) -> void:
	var centre := CenterContainer.new()
	body.add_child(centre)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 780
	centre.add_child(panel)
	var c := column(18)
	panel.add_child(c)
	c.add_child(Look.label(view.told.title, 38, Look.TEXT if view.told.get("won", true) else Look.RED, Look.bold, true))
	c.add_child(Look.label(view.told.text, 22, Look.TEXT, null, true))
	for gain: String in view.told.gains:
		c.add_child(Look.label(gain, 22, Look.RED if gain.begins_with("-") or gain.begins_with("A fight") or gain.contains("hurt") else Look.AMBER, Look.bold))
	c.add_child(go_on(view, "Go on" if view.phase == "told" else "Back to the hangar"))
