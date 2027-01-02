class_name CommandStrip
extends Control

## The wing roster down the left edge and the helm computers above the keys.
## One control draws both, in the helm and in battle, so an order looks and
## sits the same wherever it is given.
signal ordered(kind: String, value: String)

const Instruments := preload("res://ui/helm_cluster.gd")
const CYAN := Instruments.CYAN
const PALE := Instruments.PALE
const MUTED := Instruments.MUTED
const AMBER := Instruments.AMBER
const WARN := Instruments.WARN
const TEAL := Color("9ff0d4")
const ROW := 35.0
const WIDE := 236.0
const ORDERS := [
	["Attack", "attack", "T"], ["Escort", "escort", "Y"], ["Hold", "hold", "U"],
	["Scramble", "scramble", "L"], ["Recall", "recall", "R"],
]
const BUSES := [["GUNS", "guns", "7"], ["DRIVES", "drives", "8"], ["SCREENS", "screens", "9"], ["EVEN", "balanced", "0"]]

var unit := 1.0
var touch := false
var battle := false
var roster := Rect2()
var bar := Rect2()
var chips: Array = []
var font: Font
var braking := -2
var portraits := {}
## Where the touch rows start. Off to the right when the stick needs the left.
var left := 12.0


func _ready() -> void:
	font = get_theme_default_font()
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## roof and floor bound the roster; keys is where the helm bar rests.
func fit(screen: Vector2, scale_by: float, combat: bool, roof: float, floor_y: float, keys: Vector2, room := INF) -> void:
	size = screen
	battle = combat
	touch = ScreenKit.wants_touch()
	unit = scale_by
	roster = Rect2(12, roof / unit, WIDE, (floor_y - roof) / unit)
	bar = Rect2(keys / unit, Vector2(minf(room / unit, bar_width()), 32))
	_lay()
	queue_redraw()


func shown(sim) -> Array:
	return Wing.boats(sim) if battle else sim.craft


func rows() -> int:
	if Game.sim == null or touch:
		return 0
	return mini(shown(Game.sim).size(), maxi(0, int((roster.size.y - 100.0) / ROW)))


func _lay() -> void:
	chips.clear()
	if Game.sim == null or size.x < 1.0:
		return
	var armed := not Wing.boats(Game.sim).is_empty()
	if touch:
		_lay_touch(armed)
		return
	var x := roster.position.x
	var y := roster.position.y + 28.0
	var list := shown(Game.sim)
	for i in rows():
		_chip(Rect2(x + 4, y + i * ROW, WIDE - 8, ROW - 3), "boat", str(list[i].uid), "")
	y += rows() * ROW + 4.0
	if armed:
		var step := (WIDE - 8.0) / 3.0
		for i in ORDERS.size():
			var wide_by := step if i < 3 else (WIDE - 8.0) / 2.0
			var at := Vector2(x + 4 + (i % 3) * step, y) if i < 3 else Vector2(x + 4 + (i - 3) * wide_by, y + 29)
			_chip(Rect2(at, Vector2(wide_by - 3, 26)), "wing", ORDERS[i][1], ORDERS[i][0], ORDERS[i][2])
	x = bar.position.x
	y = bar.position.y
	for row in _helm_keys():
		_chip(Rect2(x, y, 78, 28), row[1], row[2], row[0], row[3])
		x += 81
	if bar.end.x - bar.position.x < bar_width():
		# The sheet is open. Stack the bus over the helm keys.
		x = bar.position.x
		y -= 31.0
	else:
		x += 10
	for row in BUSES:
		_chip(Rect2(x, y, 74, 28), "power", row[1], row[0], row[2])
		x += 75


func _helm_keys() -> Array:
	var keys := [["Brake", "brake", "", "X"], ["Track", "track", "", "V"]]
	if not battle:
		keys.append(["Cruise", "cruise", "", "Z"])
		keys.append(["Course", "course", "", "G"])
	return keys


func _lay_touch(armed: bool) -> void:
	var x := left
	var y := roster.position.y
	var spread := not battle and size.y > size.x
	var step := (size.x / unit - 2 * x + 3.) / 5 if spread else 77.
	if armed:
		for row in ORDERS:
			_chip(Rect2(x, y, step - 3, 34), "wing", row[1], row[0])
			x += step
		y += 38
	x = left
	for row in _helm_keys():
		_chip(Rect2(x, y, step - 3, 34), row[1], row[2], row[0])
		x += step
	_chip(Rect2(x, y, step - 3 if spread else 100., 34), "power", "next", "Bus")


func _chip(rect: Rect2, kind: String, value: String, label: String, key := "") -> void:
	chips.append({"rect": rect, "kind": kind, "value": value, "label": label, "key": key})


func bar_width() -> float:
	return (2 if battle else 4) * 81.0 + 10.0 + 4 * 75.0


func _has_point(point: Vector2) -> bool:
	for chip in chips:
		if chip.rect.has_point(point / unit):
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	var id := -1
	if event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION or event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif event is InputEventScreenTouch:
		id = event.index
	else:
		return
	if not event.pressed:
		if id == braking:
			_release()
		return
	for chip in chips:
		if not chip.rect.has_point(event.position / unit):
			continue
		if chip.kind == "brake":
			braking = id
			Game.helm.brake = 1.0
		else:
			var value := str(chip.value)
			if value == "next":
				value = _next_bus()
			ordered.emit(str(chip.kind), value)
		accept_event()
		return


func _release() -> void:
	braking = -2
	Game.helm.brake = 0.0


func _input(event: InputEvent) -> void:
	# A held brake can leave the chip before the finger lifts.
	if braking == -2:
		return
	if event is InputEventMouseButton and braking == -1 and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release()
	elif event is InputEventScreenTouch and event.index == braking and not event.pressed:
		_release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		if braking != -2:
			_release()


func _next_bus() -> String:
	var now := str(Game.sim.helm.power)
	for i in BUSES.size():
		if BUSES[i][1] == now:
			return BUSES[(i + 1) % BUSES.size()][1]
	return "balanced"


func _process(_dt: float) -> void:
	if visible and Game.sim != null:
		_lay()
		queue_redraw()


func _draw() -> void:
	if Game.sim == null:
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	var sim = Game.sim
	if not touch and not shown(sim).is_empty():
		_plate(sim)
	for chip in chips:
		if chip.kind == "boat":
			_boat(sim, chip.rect, chip.value)
		else:
			_button(sim, chip)


func _plate(sim) -> void:
	var armed := not Wing.boats(sim).is_empty()
	var tall := 32.0 + rows() * ROW + (62.0 if armed else 0.0)
	var box := Rect2(roster.position, Vector2(WIDE, tall))
	draw_rect(box, Color("061420d9"))
	draw_rect(box, Color(CYAN, 0.2), false, 1)
	Silhouette.corners(self, box, Color(CYAN, 0.8), 8)
	_text(box.position + Vector2(10, 18), "WING" if battle else "FLEET", CYAN, 13)
	if armed:
		var order := str(sim.wing.order)
		var line := "ON THE KEEL"
		var ink := TEAL
		match order:
			"attack":
				line = "ATTACKING"
				ink = AMBER
				for actor in sim.actors:
					if str(actor.id) == str(sim.wing.target):
						line = str(actor.name).to_upper()
			"hold":
				line = "HOLDING"
			"recall":
				line = "RECALLED"
				ink = MUTED
		_text(box.position + Vector2(0, 18), line, ink, 12, WIDE - 10, HORIZONTAL_ALIGNMENT_RIGHT)


static func state_word(sim, item: Dictionary) -> String:
	if item.state not in ["docked","lost","returning"] and item.has("mission"):
		if item.mission.kind=="mine":
			return "TRIP %d/%d" % [item.mission.trip,CraftOrders.MINING_TRIPS]
		return str(item.target).to_upper()
	match str(item.state):
		"docked":
			var left := float(item.get("rearm", 0.0))
			return "REARM %d" % int(ceil(left)) if left > 0.0 else "READY"
		"lost":
			return "LOST"
		"returning":
			return "INBOUND"
		"escort":
			if str(item.get("beam", "")) != "":
				return "WELDING"
			return {"attack": "ATTACK", "hold": "HOLD"}.get(str(sim.wing.order), "ESCORT")
	return str(item.state).to_upper()


func _boat(sim, rect: Rect2, uid: String) -> void:
	for item in sim.craft:
		if str(item.uid) != uid:
			continue
		var state := str(item.state)
		var lost := state == "lost"
		var out := state not in ["docked", "lost"]
		var hot := not touch and rect.has_point(get_local_mouse_position() / unit)
		draw_rect(rect, Color("12374a") if hot else (Color("0c2737") if out else Color("081a27")))
		draw_rect(Rect2(rect.position, Vector2(3, rect.size.y)), WARN if lost else (TEAL if out else Color("2c5369")))
		if not portraits.has(item.def_id):
			portraits[item.def_id] = Silhouette.portrait(item.def_id)
		var art: Texture2D = portraits[item.def_id]
		if art != null:
			var room := Vector2(43, 29)
			var fit_to := art.get_size() * minf(room.x / art.get_width(), room.y / art.get_height())
			draw_texture_rect(art, Rect2(rect.position + Vector2(6, 1) + (room - fit_to) * 0.5, fit_to), false, Color(1, 1, 1, 0.3 if lost else 1.0))
		var ink := MUTED if lost else PALE
		_text(rect.position + Vector2(52, 14), str(item.name), ink, 13, 106)
		var word := state_word(sim, item)
		if hot and not lost and float(item.get("rearm",0)) <= 0 and state != "returning":
			word = "RECALL" if out else "LAUNCH"
		_text(rect.position + Vector2(0, 14), word, CYAN if hot else (WARN if lost else (TEAL if out else CYAN)), 11, rect.size.x - 7, HORIZONTAL_ALIGNMENT_RIGHT)
		var hull := float(item.hp) / maxf(1.0, float(item.max_hp))
		var charge := float(item.battery) / maxf(1.0, float(item.max_battery))
		_gauge(Rect2(rect.position + Vector2(52, 20), Vector2(84, 5)), hull, CYAN if hull > 0.4 else WARN)
		_gauge(Rect2(rect.position + Vector2(140, 20), Vector2(82, 5)), charge, AMBER)
		return


func _gauge(box: Rect2, level: float, ink: Color) -> void:
	draw_rect(box, Color("183447"))
	draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(level, 0, 1), box.size.y)), ink)


func _lit(sim, chip: Dictionary) -> bool:
	match str(chip.kind):
		"wing":
			return str(sim.wing.order) == str(chip.value) and not Wing.flying(sim).is_empty()
		"power":
			return str(sim.helm.power) == str(chip.value)
		"brake":
			return bool(sim.helm.braking)
		"cruise":
			return bool(sim.helm.cruise)
		"course":
			return not sim.helm.course.is_empty()
		"track":
			return bool(sim.helm.track)
	return false


func _button(sim, chip: Dictionary) -> void:
	var rect: Rect2 = chip.rect
	var on := _lit(sim, chip)
	var hot := not touch and rect.has_point(get_local_mouse_position() / unit)
	var tint := AMBER if chip.kind == "power" else CYAN
	draw_rect(rect, Color("08192df5"))
	draw_line(rect.position + Vector2(3, 1), rect.position + Vector2(rect.size.x * .35, 1), Color(tint, .85 if on else .38), 2.)
	if on or hot:
		draw_rect(rect, Color(tint, 0.24 if on else 0.1))
	draw_rect(rect, Color(tint, 0.95 if on else (0.6 if hot else 0.26)), false, 1)
	var label := str(chip.label)
	if chip.value == "next":
		var bus := str({"balanced": "even"}.get(str(sim.helm.power), str(sim.helm.power)))
		label = bus.to_upper() if rect.size.x < 90 else "Bus: %s" % bus
	var ink := tint if on or hot else PALE
	var pixels := 11 if chip.kind == "power" else 13
	var key := str(chip.key)
	if key == "" or touch:
		_text(Vector2(rect.position.x, rect.get_center().y + 5), label, ink, pixels, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(Vector2(rect.position.x + 7, rect.get_center().y + 5), key, MUTED, 11)
		_text(Vector2(rect.position.x + 14, rect.get_center().y + 5), label, ink, pixels, rect.size.x - 16, HORIZONTAL_ALIGNMENT_CENTER)
	if chip.kind == "cruise" and float(sim.helm.spool) > 0.0:
		draw_rect(Rect2(rect.position.x, rect.end.y - 3, rect.size.x * float(sim.helm.spool), 3), CYAN)


func _text(at: Vector2, value: String, ink: Color, pixels := 13, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	# Draw at the final size: a scaled glyph is a blurred glyph on a phone.
	draw_set_transform(Vector2.ZERO)
	draw_string(font, (at * unit).round(), value, align, width * unit if width > 0.0 else -1.0, roundi(pixels * unit), ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
