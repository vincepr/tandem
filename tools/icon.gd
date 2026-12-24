extends SceneTree
## Draws the app icons: `tools/godot.sh -s res://tools/icon.gd`. The figures are the two helmets of the crew.

const FIGURES := """<g stroke="#15111f" stroke-width="14" stroke-linejoin="round">
<circle cx="168" cy="262" r="92" fill="#ff6b57"/><circle cx="344" cy="250" r="92" fill="#4fe0c8"/></g>
<circle cx="140" cy="226" r="20" fill="#ffc4ba"/><circle cx="316" cy="214" r="20" fill="#c6fff4"/>
<path d="M196 214a62 62 0 0 1 0 96" stroke="#15111f" stroke-width="40" fill="none" stroke-linecap="round"/><path d="M196 214a62 62 0 0 1 0 96" stroke="#cfe8ff" stroke-width="18" fill="none" stroke-linecap="round"/>
<path d="M316 202a62 62 0 0 0 0 96" stroke="#15111f" stroke-width="40" fill="none" stroke-linecap="round"/><path d="M316 202a62 62 0 0 0 0 96" stroke="#cfe8ff" stroke-width="18" fill="none" stroke-linecap="round"/>"""
const BACK := """<rect width="512" height="512" fill="#1b2138"/><path d="M0 330L512 210V512H0Z" fill="#2a3354"/><circle cx="90" cy="80" r="6" fill="#fff"/><circle cx="400" cy="70" r="8" fill="#fff"/><circle cx="450" cy="420" r="6" fill="#fff"/><circle cx="60" cy="430" r="8" fill="#fff"/>"""


func _initialize() -> void:
	_save("icon", BACK + FIGURES, 192)
	_save("icon_back", BACK, 432)
	_save("icon_front", "<g transform=\"translate(77 77) scale(0.7)\">%s</g>" % FIGURES, 432)
	quit()


func _save(id: String, inside: String, size: int) -> void:
	var image := Image.new()
	image.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 512 512\" width=\"512\" height=\"512\">%s</svg>" % inside, size / 512.0)
	image.save_png("res://assets/%s.png" % id)
