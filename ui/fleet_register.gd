extends HBoxContainer

## Positions are fractions of each tightly cropped three-quarter portrait.
## The first two leaders run up, the third down.
const DETAILS := {
	"vesper": [["RADIATOR BANK", 0.39, 0.53], ["SURVEY ARRAY", 0.54, 0.16], ["DOCKING COLLAR", 0.75, 0.71]],
	"anvil": [["LOADING CRANE", 0.29, 0.21], ["BRIDGE", 0.80, 0.25], ["CARGO POD", 0.49, 0.56]],
	"kestrel": [["COMMUNICATIONS", 0.43, 0.10], ["FOREDECK", 0.77, 0.61], ["ARMOR BELT", 0.42, 0.80]],
	"skiff": [["AUXILIARY DRIVE", 0.09, 0.68], ["COCKPIT", 0.65, 0.51], ["OUTRIGGER", 0.45, 0.76]],
	"cutter": [["PATROL BRIDGE", 0.35, 0.23], ["SENSOR DOME", 0.50, 0.39], ["SEARCHLIGHT", 0.88, 0.65]],
	"survey_probe": [["SOLAR ARRAY", 0.41, 0.15], ["SPECTROMETER", 0.75, 0.58], ["POWER BUS", 0.48, 0.61]],
	"harvest_drone": [["THRUSTERS", 0.22, 0.12], ["SEAM SENSOR", 0.52, 0.16], ["GRAPPLE", 0.79, 0.78]],
	"salvage_tender": [["LIFTING BOOM", 0.35, 0.26], ["RECOVERY HOIST", 0.65, 0.44], ["SALVAGE BAY", 0.56, 0.53]],
	"away_shuttle": [["DORSAL HATCH", 0.42, 0.18], ["FLIGHT DECK", 0.80, 0.23], ["CABIN", 0.48, 0.56]],
	"fighter": [["MAIN DRIVE", 0.22, 0.40], ["CANOPY", 0.58, 0.40], ["SWEPT WING", 0.29, 0.78]],
	"pathfinder": [["SURVEY BRIDGE", 0.40, 0.30], ["SENSOR IRIS", 0.59, 0.44], ["SENSOR BOOM", 0.78, 0.78]],
	"prospector": [["ION DRIVE", 0.12, 0.30], ["CUTTER HEAD", 0.84, 0.52], ["DRIVE HOUSING", 0.43, 0.69]],
}
const REFITS := {
	"skiff_18": [["MAIN DRIVE", 0.12, 0.43], ["SERVICE WELL", 0.79, 0.64], ["SPLIT VANE", 0.27, 0.60]],
	"skiff_19": [["PONTOON", 0.54, 0.22], ["BOW PLATE", 0.84, 0.70], ["OUTRIGGER", 0.30, 0.71]],
	"cutter_53": [["PATROL BRIDGE", 0.34, 0.22], ["SENSOR DOME", 0.47, 0.40], ["AERIAL POD", 0.35, 0.74]],
}

signal closed

var plate := Illustration.new()
var buttons: Dictionary = {}
var toggle := ThemeKit.button("Top view")
var next_hull := ThemeKit.button("Next hull  →")
var variant := 0


func _ready() -> void:
	add_theme_constant_override("separation", 24)
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 1)
	rail.custom_minimum_size.x = 218
	add_child(rail)
	rail.add_child(ThemeKit.label("FLEET REGISTER", 21))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("13171d")
	normal.content_margin_left = 14
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("222a32")
	var selected := normal.duplicate() as StyleBoxFlat
	selected.bg_color = Color("243445")
	selected.border_color = Illustration.RULE
	selected.border_width_left = 3
	var section := {"vesper": "KEELS", "skiff": "LOCAL TRAFFIC", "survey_probe": "HANGAR"}
	for id in DETAILS:
		if section.has(id):
			var heading := ThemeKit.label(section[id], 12, Illustration.MUTED)
			heading.custom_minimum_size.y = 30
			heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rail.add_child(heading)
		var entry := ThemeKit.button(_name_of(id))
		entry.add_theme_stylebox_override("normal", normal)
		entry.add_theme_stylebox_override("hover", hover)
		entry.add_theme_stylebox_override("pressed", selected)
		entry.add_theme_stylebox_override("hover_pressed", selected)
		entry.add_theme_color_override("font_color", Illustration.INK)
		entry.toggle_mode = true
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.pressed.connect(_select.bind(id))
		rail.add_child(entry)
		buttons[id] = entry
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(space)
	toggle.pressed.connect(_toggle_view)
	rail.add_child(toggle)
	var back := ThemeKit.button("Back")
	back.pressed.connect(closed.emit)
	rail.add_child(back)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(plate)
	plate.add_child(next_hull)
	next_hull.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	next_hull.offset_left = -184
	next_hull.offset_right = -32
	next_hull.offset_top = -90
	next_hull.offset_bottom = -54
	next_hull.pressed.connect(_next_hull)
	_select("vesper")


func _name_of(id: String) -> String:
	if Game.defs.ships.has(id):
		var ship: Dictionary = Game.defs.ships[id]
		return ship.callsign if ship.playable else ship.class_name
	return Game.defs.craft[id].name


func _toggle_view() -> void:
	plate.plan = not plate.plan
	toggle.text = "Three-quarter view" if plate.plan else "Top view"
	_show_hull()


func _next_hull() -> void:
	variant = (variant + 1) % Silhouette.TRAFFIC[plate.id].size()
	_show_hull()


func _select(id: String) -> void:
	for key in buttons:
		buttons[key].set_pressed_no_signal(key == id)
	plate.id = id
	variant = 0
	_show_hull()


func _show_hull() -> void:
	var id := plate.id
	var art := id
	plate.title = _name_of(id).to_upper()
	var spec: Dictionary = Game.defs.ships.get(id, {})
	plate.subtitle = str(spec.get("class_name", "Hangar craft")).to_upper()
	next_hull.visible = Silhouette.TRAFFIC.has(id)
	if next_hull.visible:
		art = Silhouette.TRAFFIC[id][variant]
		plate.title += "  /  %02d" % (variant + 1)
		plate.subtitle = str(spec.role).to_upper()
	plate.notes = REFITS.get(art, DETAILS[id])
	plate.image = Silhouette.texture(art) if plate.plan else Silhouette.portrait(art)
	plate.queue_redraw()


class Illustration extends Control:
	var id: String
	var title: String
	var subtitle: String
	var image: Texture2D
	var notes: Array
	var plan := false
	const INK := Color("edf0f3")
	const MUTED := Color("aeb8c1")
	const RULE := Color("729fc5")

	func _draw() -> void:
		if image == null or size.y < 180:
			return
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color("171a1e"))
		var area := Rect2(40, 80, size.x - 80, size.y - 220)
		if plan:
			area = area.grow(26)
		var dimensions := image.get_size()
		dimensions *= minf(area.size.x / dimensions.x, area.size.y / dimensions.y)
		var rect := Rect2(area.get_center() - dimensions * 0.5, dimensions)
		draw_texture_rect(image, rect, false)
		if not plan:
			for i in notes.size():
				var note: Array = notes[i]
				var p := rect.position + rect.size * Vector2(note[1], note[2])
				_leader(font, note[0], p, rect.end.y + 38 if i == 2 else rect.position.y - 40)
		draw_string(font, Vector2(32, size.y - 58), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, INK)
		draw_line(Vector2(32, size.y - 45), Vector2(size.x - 32, size.y - 45), RULE, 2)
		draw_string(font, Vector2(32, size.y - 20), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
		var index := DETAILS.keys().find(id) + 1
		draw_string(font, Vector2(0, size.y - 20), "%02d  /  %02d" % [index, DETAILS.size()],
			HORIZONTAL_ALIGNMENT_RIGHT, size.x - 32, 14, MUTED)

	func _leader(font: Font, text: String, point: Vector2, y: float) -> void:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var sign_x := -1 if point.x < size.x * 0.5 else 1
		if point.x < width + 50 or point.x > size.x - width - 50:
			sign_x *= -1
		var elbow := Vector2(point.x, y)
		var end := elbow + Vector2(22 * sign_x, 0)
		var label := end + Vector2(7 if sign_x == 1 else -width - 7, 5)
		var line := PackedVector2Array([point, elbow, end])
		draw_polyline(line, Color("161a1ea6"), 2.6, true)
		draw_polyline(line, MUTED, 1.0, true)
		draw_circle(point, 4.0, Color("171a1e"), true, -1, true)
		draw_circle(point, 2.1, INK, true, -1, true)
		draw_string(font, label, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
