extends Control

## In-flight panels share a 576-unit grid. Text and buttons are drawn
## at the final display size so scaling a touch panel keeps glyphs sharp.
signal close_requested

const ICE := Color("74e5ff")
const PALE := Color("eff8ff")
const DIM := Color("a1bdd5")
const AMBER := Color("ffc376")
const MINT := Color("85f1c4")
const RED := Color("ff8d80")
const RULE := Color("23455f")
const FILL := Color("0b2135")
const WIDTH := 576
var tall := false
var unit := 1.
var close: Button


func _button(label: String, callback: Callable, primary := false) -> Button:
	var button := ThemeKit.primary(label) if primary else ThemeKit.button(label)
	button.clip_text = true
	button.pressed.connect(callback)
	add_child(button)
	return button


func arrange(portrait: bool) -> void:
	tall = portrait
	custom_minimum_size = Vector2(WIDTH, 810 if tall else 416)


func _place(button: Button, frame: Rect2) -> void:
	button.position = frame.position
	button.scale = Vector2.ONE / unit
	# The font sets the minimum height, so resize it first on rotation.
	button.add_theme_font_size_override("font_size", roundi((23 if tall else 18) * unit))
	button.size = (frame.size * unit).round()


func _text(x: float, y: float, label: String, px: int, ink: Color, w: float, align := HORIZONTAL_ALIGNMENT_LEFT, title := false) -> void:
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	draw_string(ThemeKit.DISPLAY if title else ThemeKit.CONSOLE, (Vector2(x, y)*unit).round(),
		label, align, w*unit, roundi(px*unit), ink)
	draw_set_transform(Vector2.ZERO)


func _paragraph(rect: Rect2, value: String, px: int, ink: Color) -> void:
	var font := ThemeKit.CONSOLE
	var width := floorf(rect.size.x * unit)
	var pixels := roundi(px * unit)
	while pixels > roundi(13 * unit) and font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels).y > rect.size.y * unit:
		pixels -= 1
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	draw_multiline_string(font, (rect.position*unit).round() + Vector2(0, font.get_ascent(pixels)),
		value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, -1, ink)
	draw_set_transform(Vector2.ZERO)


func _meter(box: Rect2, portion: float, color: Color, segments: int) -> void:
	draw_rect(box, RULE)
	draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(portion, 0, 1), box.size.y)), color)
	for i in range(1, segments):
		draw_rect(Rect2(box.position + Vector2(roundf(box.size.x*i/segments)-1, 0), Vector2(2, box.size.y)), Color("061324"))


func _art(texture: Texture2D, box: Rect2, tint: Color) -> void:
	Silhouette.light(self, box, Color(tint, .24))
	var extent := texture.get_size()
	extent *= minf(box.size.x/extent.x, box.size.y/extent.y)
	draw_texture_rect(texture, Rect2(box.get_center()-extent*.5, extent), false)
