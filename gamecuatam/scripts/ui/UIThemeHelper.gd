class_name UIThemeHelper
extends RefCounted
## Tiện ích tạo StyleBox giao diện RPG Kiếm Hiệp – Tiên Hiệp (Đen Huyền Thạch & Viền Vàng Đồng / Ngọc Bích).

static func make_panel(bg: Color = Color(0.06, 0.06, 0.11, 0.92), border: Color = Color(0.88, 0.71, 0.34, 0.55), radius: int = 10, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func style_button(btn: Button, bg: Color = Color(0.15, 0.14, 0.24, 0.95), border: Color = Color(0.92, 0.75, 0.36, 0.65), font_col: Color = Color(0.98, 0.95, 0.86)) -> void:
	var normal := make_panel(bg, border, 7, 1)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := make_panel(bg.lightened(0.14), border.lightened(0.25), 7, 1)
	hover.content_margin_left = 10
	hover.content_margin_right = 10
	hover.content_margin_top = 6
	hover.content_margin_bottom = 6
	var pressed := make_panel(bg.darkened(0.15), border, 7, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

static func style_gold_button(btn: Button) -> void:
	style_button(btn, Color(0.68, 0.45, 0.10, 0.98), Color(1.0, 0.88, 0.52, 0.95), Color(1.0, 0.98, 0.90))

static func make_bar(fill_col: Color, h: float = 16.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(120.0, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.04, 0.08, 0.92)
	bg.set_corner_radius_all(6)
	bg.border_color = Color(1, 1, 1, 0.14)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

static func make_icon_box(tex: Texture2D, box_size: float = 44.0, border_col: Color = Color(0.88, 0.72, 0.36, 0.75), dimmed: bool = false) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(box_size, box_size)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.12, 0.96) if not dimmed else Color(0.04, 0.05, 0.09, 0.72)
	sb.border_color = border_col if not dimmed else Color(0.55, 0.55, 0.62, 0.30)
	sb.set_border_width_all(2 if not dimmed else 1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	frame.add_theme_stylebox_override("panel", sb)

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = tex
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if dimmed:
		tr.modulate = Color(0.65, 0.68, 0.75, 0.32)
	frame.add_child(tr)
	return frame

static func make_inline_icon(tex: Texture2D, icon_size: float = 20.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(icon_size, icon_size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.texture = tex
	return tr
