extends Control

## Three steps share a frame so the controls stay put as a pilot moves from
## an account to a ship and then to an available world.
const ICE := Color("72e7ff")
const WHITE := Color("edf8ff")
const FAINT := Color("abc6dd")
const GOLD := Color("ffbf71")
const GREEN := Color("89f8cd")
const PANEL := Vector2(480, 524)
const STEPS := ["ACCOUNT", "SHIP", "WORLD"]
var step := 0
var creating := false
var ship_name := ""
var hull := {}
var stats := {}
var unit := 1.
var origin := Vector2.ZERO
var resting_origin := Vector2.ZERO
var keyboard_open := false
var visible_top := 0.
var tall := false
var shade := GradientTexture2D.new()
var body := Control.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	shade.width = 512
	shade.height = 2
	shade.fill_to = Vector2.RIGHT
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("020815"), Color("041125e8"), Color("03112000")])
	shade.gradient.offsets = PackedFloat32Array([0., .52, 1.])


func show_hull(id: String) -> void:
	hull = Game.defs.ships[id]
	stats = Fit.stats(Game.defs, {"class_id":id, "modules":[]})
	queue_redraw()


func fit(screen: Vector2) -> void:
	if screen.x < 64 or screen.y < 64:
		return
	size = screen
	tall = screen.aspect() < 1.15
	if tall:
		unit = minf(screen.x * .875 / PANEL.x, screen.y * .60 / PANEL.y)
		origin = Vector2((screen.x - PANEL.x * unit) * .5, screen.y * .955 - PANEL.y * unit)
	else:
		unit = minf(screen.x * .39 / PANEL.x, screen.y * .76 / PANEL.y)
		origin = Vector2(screen.x * .061, (screen.y - PANEL.y * unit) * .56)
	origin = origin.round()
	resting_origin = origin
	keyboard_open = false
	visible_top = 0.
	body.position = origin
	body.size = (PANEL * unit).round()
	for page in body.get_children():
		page.size = body.size
		for item in page.get_children():
			if item.has_meta("frame"):
				_place(item)
			if item is ScrollContainer:
				var list := item.get_child(0)
				list.add_theme_constant_override("separation", roundi(8 * unit))
				for row in list.get_children():
					row.fit(unit)
	queue_redraw()


## Visible bounds are in canvas units. Move the controls and their painted
## labels together, always measuring from the unshifted layout.
func avoid_keyboard(field: LineEdit, bounds: Vector2) -> void:
	var raised := field != null and bounds.y > bounds.x and bounds.y-bounds.x < size.y-1.
	var next := resting_origin
	if raised:
		var gap := 14.*unit
		# Prefer to keep every action accessible. On smaller screens let the
		# heading scroll away before sacrificing the active input or its label.
		var top := bounds.x+gap
		var bottom := bounds.y-gap
		var input_bottom := field.position.y+field.size.y
		var panel_y := minf(next.y,bottom-body.size.y)
		var first_label := 108.*unit
		next.y = roundf(minf(maxf(panel_y,top-first_label),bottom-input_bottom))
	var edge := roundf(bounds.x) if raised else 0.
	if keyboard_open == raised and origin == next and edge == visible_top:
		return
	keyboard_open = raised
	visible_top = edge
	origin = next
	body.position = origin
	queue_redraw()


func page() -> Control:
	var group := Control.new()
	body.add_child(group)
	group.hide()
	return group


func put(group: Control, item: Control, frame: Rect2, px := 20) -> void:
	if item.get_parent() == null:
		group.add_child(item)
	item.set_meta("frame", frame)
	item.set_meta("pixels", px)
	_place(item)


func _place(item: Control) -> void:
	var frame: Rect2 = item.get_meta("frame")
	var px: int = item.get_meta("pixels")
	item.add_theme_font_size_override("font_size", roundi(px * unit))
	if item is LineEdit and item.get_meta("skin_scale", 0.) != unit:
		item.set_meta("skin_scale", unit)
		for state in ["normal","focus"]:
			var skin := item.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			skin.content_margin_left = roundf(59 * unit)
			skin.set_border_width_all(maxi(1, roundi(unit)))
			skin.border_width_left = roundi(3*unit)
			skin.border_color = ICE if state == "focus" else Color("40647a")
			item.add_theme_stylebox_override(state, skin)
	if item is Button and item.clip_text:
		for state in ["normal","hover","pressed"]:
			var skin := item.get_theme_stylebox(state) as StyleBoxFlat
			skin.content_margin_left = 72 * unit
			skin.content_margin_right = 72 * unit
	item.position = (frame.position * unit).round()
	item.size = (frame.size * unit).round()


func _label(pos: Vector2, value: String, px: int, color: Color, wide := -1., display := false) -> void:
	draw_set_transform(origin)
	draw_string(ThemeKit.DISPLAY if display else ThemeKit.CONSOLE, (pos * unit).round(), value,
		HORIZONTAL_ALIGNMENT_LEFT, wide * unit if wide > 0 else -1., roundi(px * unit), color)
	draw_set_transform(origin, 0., Vector2.ONE * unit)


func _draw() -> void:
	if hull.is_empty():
		return
	if not tall:
		draw_texture_rect(shade, Rect2(0, 0, origin.x + unit * 719, size.y), false)
	draw_set_transform(Vector2(0, size.y), -PI*.5)
	var length := size.y - origin.y + 185 * unit if tall else size.y * .37
	draw_texture_rect(shade, Rect2(0, 0, length, size.x), false)
	draw_set_transform(origin, 0., Vector2.ONE * unit)
	if keyboard_open:
		draw_rect(Rect2(-18,-14,516,556),Color("020c1ae8"))
	else:
		var mark_y := (minf(size.y * .065, 51 * unit) - origin.y) / unit
		draw_texture_rect(preload("res://ui/brand/emblem.png"), Rect2(0, mark_y-21, 42, 42), false)
		draw_texture_rect(preload("res://ui/brand/wordmark.png"), Rect2(52, mark_y-13, 204, 26), false)
		if not tall:
			_label(Vector2(280, mark_y+7),"A S H E N   R E A C H", 16, FAINT)
	if not keyboard_open or origin.y >= visible_top:
		for i in 3:
			var ink := ICE if i == step else (GREEN if i < step else FAINT)
			draw_rect(Rect2(i*163, 0, 154, 3), ink if i <= step else Color("335067"))
			_label(Vector2(i*163, 27),"0%d    %s" % [i+1, STEPS[i]], 18, ink)
	var heading := ["Create account" if creating else "Pilot login","Motherships","Choose a world"]
	if not keyboard_open or origin.y+44.*unit >= visible_top:
		_label(Vector2(0, 85), heading[step], 37, WHITE, 480, true)
	if step == 0:
		_label(Vector2(0, 135),"EMAIL", 18, ICE)
		_label(Vector2(0, 234),"PASSWORD", 18, ICE)
		if creating:
			_label(Vector2(0, 333),"CONFIRM PASSWORD", 18, ICE)
	elif step == 2:
		_label(Vector2(0, 127),"DEPARTING WITH   /   " + ship_name.to_upper(), 19, ICE, 480)
	if not keyboard_open:
		_specs()


func _specs() -> void:
	# A compact version sits above the form in portrait. Never use live module
	# stats here, since the saved ship is only loaded after world selection.
	var at := Vector2(0, -116) if tall else (size-origin)/unit - Vector2(558, 151)
	draw_rect(Rect2(at-Vector2(15, 12), Vector2(510, 114)), Color("041324dd"))
	draw_rect(Rect2(at-Vector2(15, 12), Vector2(4, 114)), GOLD)
	for i in 3:
		var p := at+Vector2(450+10*i, 9)
		draw_line(p+Vector2(-4, 8), p+Vector2(4, -8), Color(GOLD, 1.0-i*.25), 3., true)
	_label(at+Vector2(0, 20), str(hull.callsign).to_upper(), 25, WHITE, 180, true)
	_label(at+Vector2(182, 18), str(hull.class_name), 21, ICE, 255)
	draw_line(at+Vector2(0, 33), at+Vector2(480, 33), Color("36607b"))
	var values := [str(int(hull.hp)), str(int(stats.cargo_cap)),"%.0f°/s" % stats.yaw_deg, str(int(stats.gun.damage))]
	for i in 4:
		var x := i * 124
		_label(at+Vector2(x, 58), ["BASE HULL","HOLD","YAW","GUN"][i], 16, FAINT)
		_label(at+Vector2(x, 91), values[i], 30, WHITE)
		if i > 0:
			draw_line(at+Vector2(x-20, 48), at+Vector2(x-20, 91), Color("32546b"))


class FieldIcon extends Control:
	var secret := false

	func _draw() -> void:
		var k := size.y / 54.
		draw_set_transform(Vector2(26*k, size.y*.5), 0., Vector2.ONE*k)
		var ink := ICE if get_parent().has_focus() else FAINT
		draw_line(Vector2(20, -12), Vector2(20, 12), Color(ink, .42), 1.2)
		if secret:
			draw_rect(Rect2(-9, -2, 18, 13), ink, false, 1.8)
			draw_arc(Vector2(0, -2), 6, PI, TAU, 28, ink, 2., true)
			draw_circle(Vector2(0, 4), 2., ink)
		else:
			draw_rect(Rect2(-11, -8, 22, 16), ink, false, 1.8)
			draw_polyline([Vector2(-10, -7), Vector2(0, 1), Vector2(10, -7)], ink, 1.8, true)


## Draw inside a real button so keyboard, focus, scrolling and touch use
## the same activation path. Names are bounded independently of the badge.
class Choice extends Button:
	var ship_id := ""
	var class_id := ""
	var title := ""
	var subtitle := ""
	var badge := ""
	var art: Texture2D
	var unit := 1.
	var selected := false
	var world := false

	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flat = true
		clip_text = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","disabled","focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func fit(k: float) -> void:
		unit = k
		custom_minimum_size.y = roundi(78 * k)
		queue_redraw()

	func _line(at: Vector2, words: String, px: int, ink: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		draw_string(ThemeKit.CONSOLE, (at*unit).round(), words, align, width*unit, roundi(px*unit), ink)

	func _draw() -> void:
		var hot := not disabled and (selected or is_hovered() or has_focus())
		var w := size.x / unit
		var ink := ICE if hot else Color("385773")
		draw_rect(Rect2(Vector2.ZERO, size), Color("13394ffa") if hot else Color("081a2eee"))
		draw_rect(Rect2(Vector2.ZERO, size), ink, false, maxf(1., unit))
		if hot:
			draw_rect(Rect2(0, 0, 4*unit, size.y), ICE)
		var box := Rect2(Vector2(10, 6)*unit, Vector2(89, 66)*unit)
		Silhouette.light(self, box, Color("3285a484"))
		if art != null:
			var extent := art.get_size()
			extent *= minf(box.size.x/extent.x, box.size.y/extent.y)
			draw_texture_rect(art, Rect2(box.get_center()-extent*.5, extent), false)
		var color := FAINT if disabled else (GREEN if world else (ICE if selected else FAINT))
		if selected or world:
			draw_rect(Rect2(Vector2(w-119, 12)*unit, Vector2(109, 26)*unit), Color(color, .1))
		_line(Vector2(110, 34), title, 25, WHITE, w-245)
		_line(Vector2(110, 59), subtitle, 18, FAINT, w-129)
		_line(Vector2(w-119, 31), badge, 16, color, 109, HORIZONTAL_ALIGNMENT_CENTER)
		if world and not disabled:
			_line(Vector2(w-121, 60),"Join  >", 20, ICE, 104, HORIZONTAL_ALIGNMENT_RIGHT)
