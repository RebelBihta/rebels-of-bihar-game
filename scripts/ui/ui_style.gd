extends RefCounted
## Small helper for the dark-military / red-accent UI look.

const RED := Color(0.9, 0.12, 0.18)
const DARK := Color(0.05, 0.06, 0.08)


static func box(bg: Color, border: Color, radius: int = 6) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_color = border
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(radius)
    sb.set_content_margin_all(12)
    return sb


static func panel_style() -> StyleBoxFlat:
    return box(Color(0.08, 0.09, 0.12, 0.96), RED, 10)


static func style_button(b: Button, font_size: int = 22) -> void:
    b.add_theme_stylebox_override("normal", box(Color(0.1, 0.11, 0.14), Color(0.3, 0.3, 0.36)))
    b.add_theme_stylebox_override("hover", box(Color(0.17, 0.1, 0.12), RED))
    b.add_theme_stylebox_override("pressed", box(RED.darkened(0.5), RED))
    b.add_theme_stylebox_override("disabled", box(Color(0.08, 0.08, 0.1), Color(0.18, 0.18, 0.22)))
    b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    b.add_theme_font_size_override("font_size", font_size)
    b.add_theme_color_override("font_color", Color.WHITE)
    b.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.5))


static func make_label(text: String, font_size: int = 18, color: Color = Color.WHITE) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", font_size)
    l.add_theme_color_override("font_color", color)
    return l
