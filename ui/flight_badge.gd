extends BaseButton

## Primary flight readings stay visible even when the event feed fills up.
const ICE := Color("70e5ff")
const PALE := Color("ebf7ff")
const GOLD := Color("ffc474")
const MUTED := Color("9bbcd4")
const FRAME := Vector2(408, 114)
var unit := 1.
var portrait: Texture2D
var hull_id := ""
var callsign := ""
var location := ""
var status := ""
var hull := 0.
var hp := ""
var manifest := ""
var expanded := false


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Flight details and event log"
	focus_mode = Control.FOCUS_NONE


func fit(k: float) -> void:
	unit = k
	size = FRAME * k


func read(sim, stats: Dictionary, zone: String, alert: String, detail: bool) -> void:
	if hull_id != sim.player.class_id:
		hull_id = sim.player.class_id
		portrait = Silhouette.portrait(hull_id)
		callsign = str(sim.defs.ships[hull_id].callsign).to_upper()
	location = {"pocket":"Hollow Latch", "amber":"Red Keel", "green":"Vellum", "dark":"Deep space"}.get(zone, "")
	hull = clampf(float(sim.player.hp) / maxf(1., sim.player.max_hp), 0, 1)
	hp = "%d / %d" % [sim.player.hp, sim.player.max_hp]
	manifest = "HOLD   %d / %d      •      %d SCRIP" % [Fit.cargo_used(sim.player), stats.cargo_cap, sim.player.scrip]
	status = alert
	expanded = detail
	queue_redraw()


func _text(x: int, y: int, value: String, px: int, ink: Color, width: int, right := false, display := false) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_string(ThemeKit.DISPLAY if display else ThemeKit.CONSOLE, (Vector2(x, y) * unit).round(), value,
		HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, width * unit, roundi(px * unit), ink)
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * unit)


func _draw() -> void:
	if portrait == null:
		return
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * unit)
	var edge := PackedVector2Array([Vector2(0, 0), Vector2(391, 0), Vector2(408, 17), Vector2(408, 114), Vector2(0, 114), Vector2.ZERO])
	draw_colored_polygon(edge.slice(0, 5), Color("041021f5"))
	draw_polyline(edge, ICE if expanded or is_hovered() else Color("38637b"), 1., true)
	draw_rect(Rect2(0,0,118,3), ICE)
	var frame := Rect2(6, 6, 112, 88)
	Silhouette.light(self, Rect2(1, 3, 140, 110), Color("236997bb"))
	draw_arc(frame.get_center(), 38., -.8, 4.5, 56, Color("479fb45a"), 1., true)
	Silhouette.corners(self, frame.grow(-5.), Color("58879d"), 7.)
	var extent := portrait.get_size()
	extent *= minf(frame.size.x / extent.x, frame.size.y / extent.y)
	draw_texture_rect(portrait, Rect2(frame.get_center() - extent * .5, extent), false)
	_text(14, 106, "DETAILS  " + ("−" if expanded else "+"), 15, ICE, 105)
	_text(129, 30, callsign, 21, PALE, 144, false, true)
	_text(266, 29, location, 18, ICE, 127, true)
	draw_line(Vector2(129,40), Vector2(393,40), Color("29485c"))
	var color := Color("ff806f") if hull < .35 else ICE
	_text(129, 61, "HULL", 16, MUTED, 43)
	_text(173, 61, status, 16, GOLD, 132)
	_text(300, 61, hp, 18, PALE, 93, true)
	for i in 19:
		var bar := Rect2(129 + i * 14, 68, 12, 7)
		draw_rect(bar, Color("1d394e"))
		bar.size.x *= clampf(hull * 19 - i, 0, 1)
		draw_rect(bar, color)
	_text(129, 100, manifest, 18, PALE, 266)
