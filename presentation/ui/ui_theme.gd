class_name UiTheme extends RefCounted
# Общий вид панелей.

static func box(color: Color, radius := 8, pad := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func make() -> Theme:
	var t := Theme.new()
	var panel := box(Color(0.09, 0.08, 0.07, 0.86), 12, 4)
	panel.border_color = Color(0.55, 0.42, 0.25, 0.8)
	panel.set_border_width_all(1)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", Color(0.93, 0.89, 0.80))
	t.set_stylebox("normal", "Button", box(Color(0.20, 0.17, 0.13)))
	t.set_stylebox("hover", "Button", box(Color(0.30, 0.25, 0.18)))
	t.set_stylebox("pressed", "Button", box(Color(0.62, 0.42, 0.18)))
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.45), 5, 0))
	return t
