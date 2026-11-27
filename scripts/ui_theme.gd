class_name UITheme
extends RefCounted
## One shared dark-glass visual language for every v4-UI panel/button.
## Transparent dark panels, subtle light borders, rounded corners.

static func panel_style(radius: int = 14, alpha: float = 0.62) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.07, 0.11, 0.19, alpha)
	s.border_color = Color(1, 1, 1, 0.28)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func button_style(bg: Color, radius: int = 12, border_alpha: float = 0.35) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(1, 1, 1, border_alpha)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func round_style(bg: Color, diameter: float, border: Color, width: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(int(diameter * 0.5))
	return s


static func accent() -> Color:
	return Color(0.25, 0.65, 1.0, 1.0)


static func apply_button(b: Button, font_size: int = 18, bg: Color = Color(0.08, 0.14, 0.26, 0.78), radius: int = 12) -> void:
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.96))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", button_style(bg, radius))
	b.add_theme_stylebox_override("hover", button_style(bg.lightened(0.12), radius))
	b.add_theme_stylebox_override("pressed", button_style(Color(1, 1, 1, 0.35), radius))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", button_style(Color(0.1, 0.1, 0.12, 0.5), radius))
