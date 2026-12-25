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

const FLOORS := {"U": "4b3a5e", "D": "4b3a5e", "A": "4b3a5e", "S": "2b4664", "K": "4c3f38", "H": "403b68", "C": "25494c", "W": "4a3646", "E": "4c3f38"}

## Strokes in a box from -1 to 1. l: open line, p: filled shape, o: ring (x, y, radius), c: disc.
const ICONS := {
	"pulse": [["l", -0.8, -0.35, 0.1, -0.35], ["l", -0.1, 0.35, 0.8, 0.35], ["c", 0.45, -0.35, 0.18], ["c", -0.5, 0.35, 0.18]],
	"breaker": [["p", -0.7, -0.35, 0.2, -0.35, 0.8, 0, 0.2, 0.35, -0.7, 0.35]],
	"needle": [["p", -0.8, -0.12, 0.9, 0, -0.8, 0.12], ["o", -0.2, 0, 0.45]],
	"mortar": [["c", 0, 0.25, 0.5], ["l", 0.1, -0.3, 0.35, -0.6, 0.65, -0.55], ["c", 0.7, -0.6, 0.14]],
	"lance": [["l", -0.8, -0.3, 0.7, -0.3], ["l", -0.8, 0.3, 0.7, 0.3], ["p", 0.45, -0.7, 0.95, 0, 0.45, 0.7]],
	"capacitor": [["l", -0.8, 0, -0.2, 0], ["l", 0.2, 0, 0.8, 0], ["l", -0.2, -0.65, -0.2, 0.65], ["l", 0.2, -0.65, 0.2, 0.65]],
	"drone": [["c", 0, 0, 0.35], ["l", -0.8, -0.6, -0.25, -0.2], ["l", 0.8, -0.6, 0.25, -0.2], ["l", -0.3, 0.8, 0, 0.3, 0.3, 0.8]],
	"chip": [["l", -0.5, -0.5, 0.5, -0.5, 0.5, 0.5, -0.5, 0.5, -0.5, -0.5], ["c", 0, 0, 0.2], ["l", -0.9, 0, -0.5, 0], ["l", 0.9, 0, 0.5, 0], ["l", 0, -0.9, 0, -0.5], ["l", 0, 0.9, 0, 0.5]],
	"press": [["l", -0.8, -0.7, 0.8, -0.7], ["l", 0, -0.7, 0, -0.1], ["p", -0.55, -0.1, 0.55, -0.1, 0.55, 0.15, -0.55, 0.15], ["l", -0.8, 0.65, 0.8, 0.65]],
	"scrap": [["p", -0.7, 0.1, -0.2, -0.7, 0.7, -0.3, 0.4, 0.6, -0.3, 0.7]],
	"plate": [["p", -0.65, -0.5, 0.65, -0.5, 0.65, 0.5, -0.65, 0.5]],
	"pod": [["o", 0, 0, 0.6], ["c", 0, 0, 0.25]],
	"gate": [["o", 0, 0, 0.75], ["o", 0, 0, 0.35]],
	"thrusters": [["l", -0.1, -0.7, -0.7, 0, -0.1, 0.7], ["l", 0.6, -0.7, 0, 0, 0.6, 0.7]],
	"loader": [["l", -0.7, 0.7, -0.7, -0.4, 0.2, -0.4, 0.2, 0], ["l", -0.1, 0.4, 0.2, 0, 0.5, 0.4]],
	"scanner": [["o", 0, 0, 0.7], ["l", 0, 0, 0.5, -0.5], ["c", -0.25, 0.25, 0.13]],
	"patch": [["p", -0.65, -0.65, 0.65, -0.65, 0.65, 0.65, -0.65, 0.65]],
	"helm": [["o", 0, 0, 0.62], ["l", 0, -0.9, 0, 0.9], ["l", -0.9, 0, 0.9, 0]],
	"shield": [["l", 0, -0.8, 0.65, -0.5, 0.55, 0.3, 0, 0.85, -0.55, 0.3, -0.65, -0.5, 0, -0.8]],
	"core": [["c", 0, 0, 0.3], ["l", 0, -0.9, 0, -0.5], ["l", 0, 0.9, 0, 0.5], ["l", -0.9, 0, -0.5, 0], ["l", 0.9, 0, 0.5, 0], ["l", -0.62, -0.62, -0.38, -0.38], ["l", 0.62, 0.62, 0.38, 0.38], ["l", 0.62, -0.62, 0.38, -0.38], ["l", -0.62, 0.62, -0.38, 0.38]],
	"lever": [["l", -0.6, 0.7, 0.6, 0.7], ["l", -0.1, 0.7, 0.35, -0.35], ["c", 0.42, -0.5, 0.27]],
	"battery": [["l", -0.75, -0.4, 0.6, -0.4, 0.6, 0.4, -0.75, 0.4, -0.75, -0.4], ["p", 0.6, -0.18, 0.88, -0.18, 0.88, 0.18, 0.6, 0.18], ["p", 0.1, -0.3, -0.4, 0.06, -0.05, 0.06, -0.2, 0.3, 0.28, -0.06, -0.05, -0.06]],
	"lock": [["o", 0, 0, 0.75], ["l", -0.35, 0, 0.35, 0], ["l", 0.08, -0.3, 0.4, 0, 0.08, 0.3]],
	"empty": [["l", -0.4, -0.4, 0.4, 0.4], ["l", 0.4, -0.4, -0.4, 0.4]],
	"repair": [["l", -0.7, 0.7, 0.2, -0.2], ["o", 0.42, -0.42, 0.34]],
	"fight": [["l", -0.7, -0.7, 0.7, 0.7], ["l", 0.7, -0.7, -0.7, 0.7], ["l", -0.75, 0.35, -0.35, 0.75], ["l", 0.75, 0.35, 0.35, 0.75]],
	"event": [["l", -0.4, -0.4, -0.2, -0.75, 0.25, -0.75, 0.45, -0.4, 0, 0, 0, 0.3], ["c", 0, 0.68, 0.14]],
	"shop": [["o", 0, 0, 0.7], ["l", 0.25, -0.35, -0.2, -0.3, -0.2, 0, 0.2, 0, 0.2, 0.32, -0.25, 0.35]],
}

static var body: Font = load("res://assets/fonts/ChakraPetch-Medium.ttf")
static var _dot: ImageTexture
static var _boxes: Dictionary = {}       ## Style boxes drawn every frame.
static var bold: Font = load("res://assets/fonts/ChakraPetch-Bold.ttf")


static func of_player(n: int) -> Color:
	return ONE if n == 1 else TWO


## A filled circle. Much cheaper than `draw_circle`: all of them share one picture and go to the graphics card together.
static func dot(on: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	if _dot == null:
		var image := Image.create(128, 128, true, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				image.set_pixel(x, y, Color(1, 1, 1, clampf(63.0 - Vector2(x - 63.5, y - 63.5).length(), 0.0, 1.0)))
		image.generate_mipmaps()
		_dot = ImageTexture.create_from_image(image)
	var full := r * 64.0 / 62.5
	on.draw_texture_rect(_dot, Rect2(at.x - full, at.y - full, full * 2.0, full * 2.0), false, color)


## An arrow in one of the four directions, for the code of the nova.
static func arrow(on: CanvasItem, at: Vector2, r: float, way: Vector2, color: Color) -> void:
	var side := way.orthogonal()
	on.draw_line(at - way * r * 0.8, at + way * r * 0.2, color, r * 0.42)
	on.draw_colored_polygon(PackedVector2Array([at + way * r, at + side * r * 0.75, at - side * r * 0.75]), color)


static func icon(on: CanvasItem, id: String, at: Vector2, r: float, color: Color, width := 0.0) -> void:
	var w := width if width > 0.0 else maxf(2.0, r * 0.22)
	for stroke: Array in ICONS.get(id, ICONS.empty):
		match stroke[0]:
			"c":
				dot(on, at + Vector2(stroke[1], stroke[2]) * r, stroke[3] * r, color)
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
