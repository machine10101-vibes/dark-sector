class_name ThemeKit
extends RefCounted

const DISPLAY := preload("res://ui/fonts/orbitron.ttf")
const CONSOLE := preload("res://ui/fonts/rajdhani.ttf")


static func build() -> Theme:
	var theme := Theme.new()
	theme.set_font("font", "Button", CONSOLE)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.03, 0.09, 0.14, 0.82)
	normal.border_color = Color("386076")
	normal.set_border_width_all(1)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.06, 0.18, 0.26, 0.9)
	hover.border_color = Color("8aecff")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.08, 0.28, 0.36, 0.94)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.04, 0.08, 0.12, 0.7)
	disabled.border_color = Color("2a5d6c")
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_color", "Button", Color("e7f7ff"))
	theme.set_color("font_hover_color", "Button", Color("ffffff"))
	theme.set_color("font_disabled_color", "Button", Color("6f93a0"))
	theme.set_color("font_color", "Label", Color("e7f7ff"))
	theme.set_font_size("font_size", "Label", 15)
	theme.set_font_size("font_size", "Button", 17)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.02, 0.06, 0.1, 0.78)
	panel.border_color = Color("355a70")
	panel.set_border_width_all(1)
	panel.content_margin_left = 14
	panel.content_margin_right = 14
	panel.content_margin_top = 12
	panel.content_margin_bottom = 12
	theme.set_stylebox("panel", "PanelContainer", panel)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.015, 0.05, 0.08, 0.92)
	field.border_color = Color("385265")
	field.set_border_width_all(1)
	field.content_margin_left = 12
	field.content_margin_right = 12
	field.content_margin_top = 8
	field.content_margin_bottom = 8
	theme.set_stylebox("normal", "LineEdit", field)
	var focus := field.duplicate() as StyleBoxFlat
	focus.border_color = Color("7de5fd")
	theme.set_stylebox("focus", "LineEdit", focus)
	return theme


static func login_panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("040f1bec")
	box.border_color = Color("456680")
	box.set_border_width_all(1)
	box.border_width_top = 3
	box.shadow_size = 18
	box.shadow_color = Color("00061066")
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 22
	box.content_margin_bottom = 22
	return box


static func slot(accent: Color = Color("3ec8e0")) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("041221ed")
	box.border_color = accent
	box.border_width_top = 3
	box.border_width_bottom = 1
	box.set_content_margin_all(16)
	return box


static func glass() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.015, 0.045, 0.07, 0.88)
	box.border_color = Color("386076")
	box.set_border_width_all(1)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	return box


static func card(accent: Color = Color("3ec8e0")) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.07, 0.11, 0.92)
	box.border_color = accent
	box.border_width_top = 3
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	return box


static func primary(text: String) -> Button:
	var node := button(text)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("66d9f0")
	normal.border_color = Color("baf6ff")
	normal.border_width_top = 1
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("adf6ff")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("43b3d1")
	node.add_theme_stylebox_override("normal", normal)
	node.add_theme_stylebox_override("hover", hover)
	node.add_theme_stylebox_override("pressed", pressed)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(key, Color("041524"))
	return node


static func heading(text: String, size: int, color := Color("f4fdff")) -> Label:
	var node := label(text, size, color)
	node.add_theme_font_override("font", DISPLAY)
	return node


static func label(text: String, size: int = 15, color: Color = Color("e7f7ff")) -> Label:
	var node := Label.new()
	node.text = text
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


static func button(text: String) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node
