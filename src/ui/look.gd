class_name Look
## Colours, fonts, theme and icons. Everything on screen is drawn by code from here: flat colours, dark ink, one light from above.
## Coral is always player 1 and teal always player 2. Amber means "about to happen", red means "broken or burning".

const INK := Color("15111f")
const SPACE := Color("0b0e1a")
const PANEL := Color("1b2138")
const PANEL_UP := Color("2a3354")
const TEXT := Color("eef1fa")
const DIM := Color("93a0c0")
const ONE := Color("ff6b57")
const TWO := Color("4fe0c8")
const AMBER := Color("ffb84d")
const RED := Color("ff3d52")
const SHIELD := Color("6fc3ff")
const SYMBOLS := [Color("ffb84d"), Color("6fc3ff"), Color("ff7fb0"), Color("a6e36b")]

const FLOORS := {"W": "4a3646", "V": "4a3646", "S": "2b4664", "E": "4c3f38", "R": "25494c", "H": "403b68", "G": "4b3a5e", "N": "4b3a5e", "A": "34484d", "B": "34484d"}

## Strokes in a box from -1 to 1. l: open line, p: filled shape, o: ring (x, y, radius), c: disc.
const ICONS := {
	"pulse": [["l", -0.8, -0.35, 0.1, -0.35], ["l", -0.1, 0.35, 0.8, 0.35], ["c", 0.45, -0.35, 0.18], ["c", -0.5, 0.35, 0.18]],
	"breaker": [["p", -0.7, -0.35, 0.2, -0.35, 0.8, 0, 0.2, 0.35, -0.7, 0.35]],
	"needle": [["p", -0.8, -0.12, 0.9, 0, -0.8, 0.12], ["o", -0.2, 0, 0.45]],
	"mortar": [["c", 0, 0.25, 0.5], ["l", 0.1, -0.3, 0.35, -0.6, 0.65, -0.55], ["c", 0.7, -0.6, 0.14]],
	"lance": [["l", -0.8, -0.3, 0.7, -0.3], ["l", -0.8, 0.3, 0.7, 0.3], ["p", 0.45, -0.7, 0.95, 0, 0.45, 0.7]],
	"medbay": [["p", -0.22, -0.75, 0.22, -0.75, 0.22, -0.22, 0.75, -0.22, 0.75, 0.22, 0.22, 0.22, 0.22, 0.75, -0.22, 0.75, -0.22, 0.22, -0.75, 0.22, -0.75, -0.22, -0.22, -0.22]],
	"capacitor": [["l", -0.8, 0, -0.2, 0], ["l", 0.2, 0, 0.8, 0], ["l", -0.2, -0.65, -0.2, 0.65], ["l", 0.2, -0.65, 0.2, 0.65]],
	"drone": [["c", 0, 0, 0.35], ["l", -0.8, -0.6, -0.25, -0.2], ["l", 0.8, -0.6, 0.25, -0.2], ["l", -0.3, 0.8, 0, 0.3, 0.3, 0.8]],
	"sprinkler": [["l", -0.6, -0.6, 0.6, -0.6], ["c", 0, 0, 0.13], ["c", -0.5, 0.15, 0.13], ["c", 0.5, 0.15, 0.13], ["c", -0.25, 0.6, 0.13], ["c", 0.25, 0.6, 0.13]],
	"thrusters": [["l", -0.1, -0.7, -0.7, 0, -0.1, 0.7], ["l", 0.6, -0.7, 0, 0, 0.6, 0.7]],
	"loader": [["l", -0.7, 0.7, -0.7, -0.4, 0.2, -0.4, 0.2, 0], ["l", -0.1, 0.4, 0.2, 0, 0.5, 0.4]],
	"scanner": [["o", 0, 0, 0.7], ["l", 0, 0, 0.5, -0.5], ["c", -0.25, 0.25, 0.13]],
	"shell": [["p", -0.3, 0.75, -0.3, -0.2, 0, -0.8, 0.3, -0.2, 0.3, 0.75]],
	"foam": [["p", -0.3, 0.8, -0.3, -0.25, 0.3, -0.25, 0.3, 0.8], ["l", 0, -0.25, 0, -0.6, 0.6, -0.6], ["l", -0.3, -0.7, 0, -0.6]],
	"patch": [["p", -0.65, -0.65, 0.65, -0.65, 0.65, 0.65, -0.65, 0.65]],
	"helm": [["o", 0, 0, 0.62], ["l", 0, -0.9, 0, 0.9], ["l", -0.9, 0, 0.9, 0]],
	"engine": [["p", 0.6, -0.55, 0.6, 0.55, -0.1, 0.3, -0.1, -0.3], ["l", -0.35, 0, -0.9, 0], ["l", -0.35, -0.3, -0.7, -0.45], ["l", -0.35, 0.3, -0.7, 0.45]],
	"shields": [["l", 0, -0.8, 0.65, -0.5, 0.55, 0.3, 0, 0.85, -0.55, 0.3, -0.65, -0.5, 0, -0.8]],
	"gunnery": [["o", 0, 0, 0.5], ["l", 0, -0.9, 0, -0.3], ["l", 0, 0.9, 0, 0.3], ["l", -0.9, 0, -0.3, 0], ["l", 0.9, 0, 0.3, 0]],
	"reactor": [["c", 0, 0, 0.25], ["o", 0, 0, 0.75], ["l", 0, -0.25, 0, -0.75], ["l", 0.22, 0.12, 0.65, 0.37], ["l", -0.22, 0.12, -0.65, 0.37]],
	"valve": [["o", 0, 0, 0.6], ["l", -0.42, -0.42, 0.42, 0.42], ["l", 0.42, -0.42, -0.42, 0.42]],
	"empty": [["l", -0.4, -0.4, 0.4, 0.4], ["l", 0.4, -0.4, -0.4, 0.4]],
	"bridge": [["l", -0.7, 0.5, -0.4, -0.4, 0.4, -0.4, 0.7, 0.5, -0.7, 0.5]],
	"weapons": [["o", 0, 0, 0.5], ["l", 0, -0.9, 0, -0.3], ["l", 0, 0.9, 0, 0.3], ["l", -0.9, 0, -0.3, 0], ["l", 0.9, 0, 0.3, 0]],
	"engines": [["p", -0.6, -0.55, -0.6, 0.55, 0.1, 0.3, 0.1, -0.3], ["l", 0.35, 0, 0.9, 0], ["l", 0.35, -0.3, 0.7, -0.45], ["l", 0.35, 0.3, 0.7, 0.45]],
	"repair": [["l", -0.7, 0.7, 0.2, -0.2], ["o", 0.42, -0.42, 0.34]],
	"fight": [["l", -0.7, -0.7, 0.7, 0.7], ["l", 0.7, -0.7, -0.7, 0.7], ["l", -0.75, 0.35, -0.35, 0.75], ["l", 0.75, 0.35, 0.35, 0.75]],
	"event": [["l", -0.4, -0.4, -0.2, -0.75, 0.25, -0.75, 0.45, -0.4, 0, 0, 0, 0.3], ["c", 0, 0.68, 0.14]],
	"shop": [["o", 0, 0, 0.7], ["l", 0.25, -0.35, -0.2, -0.3, -0.2, 0, 0.2, 0, 0.2, 0.32, -0.25, 0.35]],
	"sym0": [["p", 0, -0.75, 0.8, 0.6, -0.8, 0.6]],
	"sym1": [["c", 0, 0, 0.7]],
	"sym2": [["p", -0.62, -0.62, 0.62, -0.62, 0.62, 0.62, -0.62, 0.62]],
	"sym3": [["l", -0.55, -0.55, 0.55, 0.55], ["l", 0.55, -0.55, -0.55, 0.55]],
}

static var body: Font = load("res://assets/fonts/ChakraPetch-Medium.ttf")
static var _boxes: Dictionary = {}       ## Style boxes drawn every frame.
static var bold: Font = load("res://assets/fonts/ChakraPetch-Bold.ttf")


static func of_player(n: int) -> Color:
	return ONE if n == 1 else TWO


static func icon(on: CanvasItem, id: String, at: Vector2, r: float, color: Color, width := 0.0) -> void:
	var w := width if width > 0.0 else maxf(2.0, r * 0.22)
	if id == "sym3":
		w *= 1.8
	for stroke: Array in ICONS.get(id, ICONS.empty):
		match stroke[0]:
			"c":
				on.draw_circle(at + Vector2(stroke[1], stroke[2]) * r, stroke[3] * r, color, true, -1.0, true)
			"o":
				on.draw_arc(at + Vector2(stroke[1], stroke[2]) * r, stroke[3] * r, 0.0, TAU, 28, color, w, true)
			_:
				var points := PackedVector2Array()
				for i in range(1, stroke.size(), 2):
					points.append(at + Vector2(stroke[i], stroke[i + 1]) * r)
				if stroke[0] == "p":
					on.draw_colored_polygon(points, color)
				else:
					on.draw_polyline(points, color, w, true)


## Text around a point: `side` 0 centred, -1 to the left of it, 1 to the right of it.
static func write(on: CanvasItem, text: String, at: Vector2, size: int, color: Color, side := 0, font: Font = null) -> float:
	var f := font if font else bold
	var width := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := at.x - width * (0.5 if side == 0 else (1.0 if side < 0 else 0.0))
	on.draw_string(f, Vector2(x, at.y + f.get_ascent(size) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return width


static func box(on: CanvasItem, rect: Rect2, fill: Color, line := Color.TRANSPARENT, width := 0.0, radius := 8) -> void:
	var key := [fill, line, int(width), radius]
	if not _boxes.has(key):
		_boxes[key] = flat(fill, line, int(width), radius, 0)
	on.draw_style_box(_boxes[key], rect)


static func flat(fill: Color, line := Color.TRANSPARENT, width := 0, radius := 8, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = line
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", flat(PANEL_UP, Color("46527e"), 2, 10, 18))
	t.set_stylebox("hover", "Button", flat(PANEL_UP.lightened(0.07), Color("6a78ac"), 2, 10, 18))
	t.set_stylebox("pressed", "Button", flat(PANEL_UP.darkened(0.2), AMBER, 2, 10, 18))
	t.set_stylebox("disabled", "Button", flat(PANEL, Color("2b3352"), 2, 10, 18))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("5d6888"))
	t.set_font("font", "Button", bold)
	t.set_stylebox("normal", "LineEdit", flat(SPACE, Color("46527e"), 2, 10, 14))
	t.set_stylebox("focus", "LineEdit", flat(SPACE, AMBER, 2, 10, 14))
	t.set_stylebox("panel", "PanelContainer", flat(PANEL, Color("2f3a5e"), 2, 14, 22))
	return t


## Space to keep free on the left and right, for camera holes and round corners.
static func insets(node: Control) -> Vector2:
	var screen := Vector2(DisplayServer.window_get_size())
	if screen.x <= 0.0 or not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var scale := node.get_viewport_rect().size.x / screen.x
	return Vector2(safe.position.x, maxf(0.0, screen.x - safe.end.x)) * scale


static func label(text: String, size := 20, color := TEXT, font: Font = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A button that answers when it is touched, not when it is let go: the screens are rebuilt while a vote runs.
static func button(text: String, pressed: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size.y = 56
	b.pressed.connect(func() -> void:
		Sfx.play("tap")
		pressed.call())
	return b
