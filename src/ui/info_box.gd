class_name InfoBox extends PanelContainer
## All there is to know about the item somebody is looking at (`Items.facts`), for the trader and the slots.
## A button says what it stands for with `about(button, id)`; `Main` finds out which one is looked at, by frame or by mouse.

static var item := ""

var _shown := "?"
var _lines: VBoxContainer


static func about(b: Button, id: String) -> void:
	if Items.WEAPONS.has(id) or Items.MODULES.has(id):
		b.set_meta("item", id)


## Greys out a button. One with an item can still be looked at, so frames and mouse have to reach it: it only does nothing.
static func shut(b: Button, id: String) -> void:
	about(b, id)
	if not b.has_meta("item"):
		b.disabled = true
		return
	for connection in b.pressed.get_connections():
		b.pressed.disconnect(connection.callable)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, Look.shut())


func _ready() -> void:
	add_theme_stylebox_override("panel", Look.flat(Color(Look.PANEL, 0.9), Look.PANEL_UP, 2, 10, 12))
	mouse_filter = MOUSE_FILTER_IGNORE
	_lines = Page.column(1)
	add_child(_lines)
	_process(0.0)


func _process(_dt: float) -> void:
	if item == _shown:
		return
	_shown = item
	for child in _lines.get_children():
		child.queue_free()
	if item == "":
		_lines.add_child(Look.label("Move your frame onto an item to read all about it.", 16, Look.DIM, null, true))
		return
	_lines.add_child(Look.label(Items.get_item(item).name, 18, Look.TEXT, Look.bold))
	var facts := Items.facts(item)
	for i in facts.size():
		# The special stands out, it is what makes guns different.
		_lines.add_child(Look.label(facts[i], 15, Look.AMBER if i == 3 else Look.DIM, null, true))
