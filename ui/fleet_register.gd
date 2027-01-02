extends BoxContainer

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
	"picket": [["TRACKING DOME", 0.52, 0.33], ["BARREL CLUSTER", 0.79, 0.57], ["RATE JETS", 0.17, 0.47]],
	"maul": [["TORPEDO", 0.86, 0.36], ["CANOPY", 0.66, 0.36], ["LAUNCH RAIL", 0.51, 0.80]],
	"mender": [["WELDING ARM", 0.75, 0.17], ["FOAM TANK", 0.27, 0.69], ["SERVICE DECK", 0.40, 0.29]],
	"reaver": [["KEEL GUN", 0.82, 0.62], ["CONNING TOWER", 0.34, 0.37], ["FORWARD CLAW", 0.62, 0.79]],
	"mite": [["CORE LAMP", 0.45, 0.13], ["CUTTING BAR", 0.88, 0.80], ["DRIVE STUB", 0.07, 0.47]],
	"brood": [["LAUNCH CELLS", 0.36, 0.46], ["BRIDGE", 0.62, 0.23], ["CRADLE ARMS", 0.22, 0.83]],
}
const REFITS := {
	"skiff_18": [["MAIN DRIVE", 0.12, 0.43], ["SERVICE WELL", 0.79, 0.64], ["SPLIT VANE", 0.27, 0.60]],
	"skiff_19": [["PONTOON", 0.54, 0.22], ["BOW PLATE", 0.84, 0.70], ["OUTRIGGER", 0.30, 0.71]],
	"cutter_53": [["PATROL BRIDGE", 0.34, 0.22], ["SENSOR DOME", 0.51, 0.40], ["AERIAL POD", 0.35, 0.74]],
}

signal closed
signal guide_requested

var plate := Illustration.new()
var buttons: Dictionary = {}
var toggle := ThemeKit.button("Top view")
var back_key := ThemeKit.button("Back")
var next_hull := ThemeKit.button("Next hull  →")
var variant := 0
var rail := GridContainer.new()


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	rail.add_theme_constant_override("v_separation", 2)
	rail.custom_minimum_size.x = 232
	add_child(rail)
	rail.add_child(ThemeKit.label("FLEET REGISTER", 22))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("0c1c2a")
	normal.content_margin_left = 68
	normal.content_margin_top = 1
	normal.content_margin_bottom = 1
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("16364a")
	var selected := normal.duplicate() as StyleBoxFlat
	selected.bg_color = Color("164156")
	selected.border_color = Silhouette.CYAN
	selected.border_width_left = 3
	var section := {"vesper": "KEELS", "skiff": "LOCAL TRAFFIC", "survey_probe": "HANGAR", "reaver": "RED KEEL"}
	for id in DETAILS:
		if section.has(id):
			var heading := ThemeKit.label(section[id], 12, Silhouette.CYAN)
			heading.custom_minimum_size.y = 20
			heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			rail.add_child(heading)
		var entry := ThemeKit.button(_name_of(id))
		entry.custom_minimum_size.y = 23
		entry.add_theme_font_size_override("font_size", 14)
		entry.size_flags_vertical = Control.SIZE_EXPAND_FILL
		entry.add_theme_stylebox_override("normal", normal)
		entry.add_theme_stylebox_override("hover", hover)
		entry.add_theme_stylebox_override("pressed", selected)
		entry.add_theme_stylebox_override("hover_pressed", selected)
		entry.add_theme_color_override("font_color", Illustration.INK)
		entry.add_theme_color_override("font_pressed_color", Silhouette.CYAN)
		entry.toggle_mode = true
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.pressed.connect(_select.bind(id))
		var thumbnail := TextureRect.new()
		thumbnail.texture = Silhouette.texture(id)
		thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(thumbnail)
		thumbnail.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		thumbnail.position = Vector2(12, -10)
		thumbnail.size = Vector2(44, 20)
		rail.add_child(entry)
		buttons[id] = entry
	var guide := ThemeKit.button("3D field guide")
	guide.add_theme_font_size_override("font_size",16)
	guide.add_theme_color_override("font_color",Silhouette.CYAN)
	guide.custom_minimum_size.y = 34
	guide.pressed.connect(guide_requested.emit)
	rail.add_child(guide)
	toggle.pressed.connect(_toggle_view)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 4)
	rail.add_child(keys)
	toggle.add_theme_font_size_override("font_size", 13)
	keys.add_child(toggle)
	var back := back_key
	back.pressed.connect(closed.emit)
	back.add_theme_font_size_override("font_size", 13)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_child(back)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(plate)
	plate.add_child(next_hull)
	next_hull.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	next_hull.offset_left = -178
	next_hull.offset_right = -24
	next_hull.offset_top = 20
	next_hull.offset_bottom = 58
	next_hull.pressed.connect(_next_hull)
	_select("vesper")
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var stacked := size.y > size.x
	vertical = stacked
	rail.columns = 3 if stacked else 1
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for item in rail.get_children():
		item.visible = not stacked or item is Button or item is HBoxContainer
		if item is Button:
			item.custom_minimum_size.y = 64 if stacked else 23
	for key in [toggle, back_key]:
		key.custom_minimum_size.y = 64 if stacked else 30
	move_child(rail, 1 if stacked else 0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(36), Color("040c15"))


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
	plate.art = art
	plate.image = Silhouette.texture(art) if plate.plan else Silhouette.portrait(art)
	if spec.is_empty():
		var boat: Dictionary = Game.defs.craft[id]
		plate.readings = {"HULL": boat.hp, "SPEED": boat.speed, "BATTERY": boat.battery, "DRAIN / S": boat.drain}
	else:
		plate.readings = {"HULL": spec.hp, "MASS": spec.mass, "HOLD": spec.cargo, "SENSOR": spec.sensor}
	plate.queue_redraw()


class Illustration extends Control:
	var id: String
	var art: String
	var title: String
	var subtitle: String
	var image: Texture2D
	var notes: Array
	var readings: Dictionary
	var plan := false
	const INK := Color("effaff")
	const MUTED := Silhouette.STEEL
	const CYAN := Silhouette.CYAN
	const AMBER := Silhouette.AMBER
	const RULE := Color("305870")

	func _draw() -> void:
		if image == null or size.y < 260 or size.x < 300:
			return
		var font := get_theme_font("font", "Label")
		draw_rect(Rect2(Vector2.ZERO, size), Color("0a1b2a"))
		var index := DETAILS.keys().find(id) + 1
		draw_rect(Rect2(0, 18, 4, 42), CYAN)
		draw_string(font, Vector2(24, 37), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, INK)
		draw_string(font, Vector2(25, 60), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CYAN)
		if not Silhouette.TRAFFIC.has(id):
			draw_string(font, Vector2(0, 46), "%02d   /   %02d" % [index, DETAILS.size()],
				HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24, 16, MUTED)
		var board := Rect2(1, 80, size.x - 2, size.y - 162)
		Silhouette.drafting_grid(self, board, 32)
		_dial(board)
		var area := board.grow_individual(-38, -64, -38, -64)
		if plan:
			Silhouette.preview(self, art, [], 1.0, Vector2.ZERO, area)
			_measure(font, area)
		else:
			var dimensions := image.get_size()
			dimensions *= minf(area.size.x / dimensions.x, area.size.y / dimensions.y)
			var rect := Rect2(area.get_center() - dimensions * 0.5, dimensions)
			draw_texture_rect(image, Rect2(rect.position + Vector2(1, 14), dimensions), false, Color("00050d80"))
			draw_texture_rect(image, rect, false, Color(1.04, 1.07, 1.10))
			for i in notes.size():
				var note: Array = notes[i]
				var p := rect.position + rect.size * Vector2(note[1], note[2])
				_leader(font, note[0], p, rect, i)
		var unit := size.x / readings.size()
		var x := 0.0
		for label in readings:
			if x > 0:
				draw_line(Vector2(x, size.y - 61), Vector2(x, size.y - 21), RULE)
			draw_string(font, Vector2(x, size.y - 49), label, HORIZONTAL_ALIGNMENT_CENTER, unit, 13, MUTED)
			var value := String.num(readings[label], 1).trim_suffix(".0")
			draw_string(font, Vector2(x, size.y - 20), value, HORIZONTAL_ALIGNMENT_CENTER, unit, 21, INK)
			x += unit

	func _dial(board: Rect2) -> void:
		var center := board.get_center()
		var radius := minf(board.size.y, board.size.x) * 0.46
		var rule := Color(CYAN, 0.17)
		draw_arc(center, radius, 0, TAU, 160, rule, 1.0, true)
		for i in 120:
			var direction := Vector2.from_angle(TAU * i / 120.0)
			var length := 12 if i % 10 == 0 else 4
			draw_line(center + direction * (radius - length), center + direction * radius, rule, 1, true)

	func _measure(font: Font, area: Rect2) -> void:
		var span := Silhouette.bounds(art).size
		var scale_factor := minf(area.size.x / span.x, area.size.y / span.y) * 0.93
		var left := area.get_center().x - span.x * scale_factor * 0.5
		var right := size.x - left
		var y := area.end.y + 20
		draw_line(Vector2(left, y), Vector2(right, y), CYAN)
		for x in [left, right]:
			draw_dashed_line(Vector2(x, area.get_center().y), Vector2(x, y), Color(CYAN, 0.45), 1, 4)
			draw_line(Vector2(x - 4, y + 5), Vector2(x + 4, y - 5), AMBER, 2, true)
		draw_string(font, Vector2(0, y + 23), "PLAN SPAN   %.1f m   ×   %.1f m" % [span.x, span.y],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, INK)

	func _leader(font: Font, text: String, point: Vector2, rect: Rect2, i: int) -> void:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var y := rect.end.y + 32 if i == 2 else rect.position.y - 32
		var left := i == 0 or (i == 2 and point.x > size.x * 0.5)
		var x := clampf(point.x + (-width - 52 if left else 52), 28, size.x - width - 28)
		var end := Vector2(x + width if left else x, y)
		var elbow := Vector2(point.x, y + (-24 if i == 2 else 24))
		var line := PackedVector2Array([point, elbow, Vector2(point.x + (-24 if left else 24), y), end])
		draw_polyline(line, Color("03101bcc"), 3.0, true)
		draw_polyline(line, CYAN, 1.1, true)
		draw_circle(point, 6.5, Color("041320de"), true, -1, true)
		draw_circle(point, 6.5, AMBER, false, 1, true)
		draw_circle(point, 2.6, AMBER, true, -1, true)
		draw_rect(Rect2(x - 8, y - 14, width + 16, 28), Color("0c2435"))
		draw_rect(Rect2(x - 8, y + 14, width + 16, 1), CYAN)
		draw_string(font, Vector2(x, y + 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
