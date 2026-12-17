extends Control

## Bottom instrument row: ship-status dial, module slots, hold grid, and a sensor radar.
signal command(action: String, id: String)

var hull_frac := 1.0
var power_frac := 1.0
var speed := 0.0
var callsign := ""
var lock_line := "No lock. Click a contact or press Tab."
var modules: Array = []
var cargo: Array = []
var contacts: Array = []
var sensor := 980.0
var facing := 0.0
var objective := ""
var hail_open := false
var hail_fine := 0
var slots: Array = []
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP


func read(sim) -> void:
	var stats: Dictionary = Fit.stats(sim.defs, sim.player)
	var max_hp := maxf(1.0, float(stats.hp_max))
	hull_frac = clampf(float(sim.player.hp) / max_hp, 0.0, 1.0)
	var power := maxf(1.0, float(stats.power))
	power_frac = clampf(float(stats.power_spare) / power, 0.0, 1.0)
	speed = float(sim.player.vel.length())
	callsign = str(sim.defs.ships[sim.player.class_id].callsign)
	sensor = maxf(200.0, float(stats.sensor))
	facing = float(sim.player.rot)
	modules = []
	for module_id in sim.player.get("modules", []):
		var spec: Dictionary = sim.defs.modules.get(module_id, {})
		var shape := str(spec.get("shape", ""))
		var art := Silhouette.fitting_id(sim.player.class_id, shape)
		var dark: Array = sim.player.get("sheared", [])
		modules.append({
			"id": str(module_id),
			"name": str(spec.get("name", module_id)),
			"value": _module_value(spec),
			"shape": shape,
			"dark": dark.has(module_id),
			"texture": Silhouette.texture(art) if Silhouette.catalog.has(art) else null,
		})
	cargo = []
	for goods_id in sim.player.cargo.keys():
		var count := int(sim.player.cargo[goods_id])
		if count <= 0:
			continue
		cargo.append({
			"id": str(goods_id),
			"name": sim.resource_name(str(goods_id)),
			"count": count,
			"texture": _art(str(goods_id)),
		})
	contacts = []
	for actor in sim.actors:
		if not bool(actor.alive):
			continue
		var rel: Vector2 = actor.pos - sim.player.pos
		if rel.length() > sensor:
			continue
		contacts.append({
			"id": str(actor.id),
			"rel": rel,
			"team": str(actor.team),
			"locked": str(sim.focus.get("id", "")) == str(actor.id),
		})
	for item in sim.craft:
		if str(item.state) == "docked":
			continue
		var rel: Vector2 = item.pos - sim.player.pos
		if rel.length() > sensor:
			continue
		contacts.append({
			"id": str(item.uid),
			"rel": rel,
			"team": "craft",
			"locked": false,
		})
	var solved: Dictionary = sim.solution()
	if solved.is_empty():
		lock_line = "No lock. Click a contact or press Tab."
	else:
		var arc := "SOLUTION" if bool(solved.in_arc) else ("IN RANGE" if bool(solved.in_range) else "OUT OF RANGE")
		var hull := ""
		if bool(solved.has_hull) and int(solved.max_hp) > 0:
			hull = "  hull %d/%d" % [int(solved.hp), int(solved.max_hp)]
		lock_line = "%s  %d m  %s  gun %d%s" % [
			str(solved.name), int(solved.distance), arc, int(solved.damage), hull,
		]
	objective = QuestLog.headline(sim.defs, sim)
	hail_open = sim.hail_open()
	hail_fine = sim.fine_amount()
	queue_redraw()


func _art(id: String) -> Texture2D:
	var path := "res://world/renders/%s.webp" % id
	if not ResourceLoader.exists(path):
		return null
	return SectorArt.texture(id)


func _module_value(spec: Dictionary) -> String:
	var best := 0.0
	for key in spec.get("effects", {}).keys():
		var amount := absf(float(spec.effects[key]))
		if amount >= 1.0 and amount > best:
			best = amount
	if best < 1.0:
		return ""
	return str(int(best))


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var button := event as InputEventMouseButton
	if not button.pressed or button.button_index != MOUSE_BUTTON_LEFT:
		return
	for slot in slots:
		var rect: Rect2 = slot.rect
		if rect.has_point(button.position):
			command.emit(str(slot.action), str(slot.id))
			accept_event()
			return


func _draw() -> void:
	slots.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.045, 0.07, 0.94))
	var dial := Rect2(8, 28, 150, 150)
	_dial(dial)
	_caption(Vector2(dial.position.x, 8), "Ship status")
	_chip(Rect2(dial.position.x - 2, dial.position.y + 18, 22, 22), "‹", "cycle", "")
	_chip(Rect2(dial.end.x - 20, dial.position.y + 8, 22, 22), "Opt", "options", "")
	_chip(Rect2(dial.position.x + 18, dial.end.y - 8, 36, 20), "Bay", "bay", "")
	_chip(Rect2(dial.end.x - 54, dial.end.y - 8, 52, 20), "Hangar", "hangar", "")
	var modules_at := Vector2(dial.end.x + 28, 28)
	_caption(modules_at + Vector2(0, -20), "Modules")
	_modules(modules_at)
	var hold_at := Vector2(modules_at.x + 248, 28)
	_caption(hold_at + Vector2(0, -20), "Inventory")
	_inventory(hold_at)
	var tools := hold_at + Vector2(124, 8)
	var names := [["Dossier", "dossier"], ["Home", "claim"], ["Heat", "heat"], ["Quests", "quest"], ["Zoom out", "zoom_out"], ["Zoom in", "zoom_in"]]
	for i in names.size():
		_chip(Rect2(tools + Vector2(0, i * 24), Vector2(88, 20)), names[i][0], names[i][1], "")
	var radar := Rect2(size.x - 168, 22, 150, 150)
	_caption(Vector2(radar.position.x, 4), "Sensors")
	_radar(radar)
	_lock_line()
	_hail_row(tools + Vector2(100, 28))


func _caption(at: Vector2, text: String) -> void:
	draw_string(font, at + Vector2(0, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("c5cbd5"))


func _dial(rect: Rect2) -> void:
	var center := rect.get_center()
	var radius := rect.size.x * 0.46
	draw_circle(center, radius, Color("10141c"))
	draw_arc(center, radius - 2.0, 0, TAU, 80, Color("d5dbe4"), 7.0, true)
	var hull_color := Color("e7c56a") if hull_frac > 0.35 else Color("ff6954")
	draw_arc(center, radius - 11.0, -PI * 0.15, -PI * 0.15 + TAU * 0.72 * hull_frac, 48, hull_color, 5.0, true)
	draw_arc(center, radius - 11.0, PI * 0.72, PI * 0.72 + 0.7 * power_frac, 16, Color("3ec6e0"), 6.0, true)
	draw_circle(center, radius * 0.42, Color("1a1408"))
	draw_arc(center, radius * 0.34, 0, TAU, 40, Color("f0c14a"), 3.0, true)
	draw_circle(center, 7, Color("f6d56a"))
	var text := "%d m/s" % int(speed)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, center + Vector2(-width * 0.5, radius * 0.72), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("e6d7bf"))
	for i in 8:
		var angle := i * TAU / 8.0
		draw_line(center + Vector2.from_angle(angle) * 10.0, center + Vector2.from_angle(angle) * (radius * 0.28), Color("e7b15a"), 1.2, true)


func _chip(rect: Rect2, text: String, action: String, id: String) -> void:
	draw_rect(rect, Color("141820"))
	draw_rect(rect, Color("8a7344"), false, 1.0)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, rect.position + Vector2((rect.size.x - width) * 0.5, 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("e6d7bf"))
	slots.append({"rect": rect, "action": action, "id": id})


func _module_icon(center: Vector2, shape: String, image: Texture2D) -> void:
	# Show one pod or a section of a long spine rather than squeezing both
	# flanks and the empty space between them into a square.
	var source := Rect2(Vector2.ZERO, image.get_size())
	match shape:
		"mast", "coil", "lance":
			source.size.x = source.size.y * 2.7
		"plate", "composite":
			source.position.x = source.size.x * 0.32
			source.size.x *= 0.38
			source.size.y = source.size.x * 0.65
		"booster":
			source.size.y *= 0.33
		"sponson":
			source.size.y *= 0.4
		"blister":
			source.size.y = source.size.x * 0.87
	var extent := source.size * minf(36.0 / source.size.x, 27.0 / source.size.y)
	draw_texture_rect_region(image, Rect2(center - extent * 0.5, extent), source)


func _modules(origin: Vector2) -> void:
	for i in 8:
		var col := i % 4
		var row := int(i / 4.0)
		var rect := Rect2(origin + Vector2(col * 58, row * 62), Vector2(52, 52))
		var center := rect.get_center()
		draw_circle(center, 24, Color("12161e"))
		var ring := Color("ff5a4a") if i < modules.size() and hull_frac < 0.35 else Color("9aa3b0")
		draw_arc(center, 24, 0, TAU, 40, ring, 1.5, true)
		if i < modules.size():
			var spec: Dictionary = modules[i]
			var image: Texture2D = spec.texture
			if image != null:
				_module_icon(center - Vector2(0, 3), spec.shape, image)
			if bool(spec.get("dark", false)):
				draw_line(center + Vector2(-14, -14), center + Vector2(14, 14), Color("ff5a4a"), 2.0, true)
				draw_string(font, center + Vector2(-12, 22), "OFF", HORIZONTAL_ALIGNMENT_CENTER, 26, 11, Color("ff5a4a"))
			else:
				var value := str(spec.value)
				if value != "":
					draw_rect(Rect2(center + Vector2(-13, 12), Vector2(26, 14)), Color("12161e"))
					draw_string(font, center + Vector2(-13, 22), value, HORIZONTAL_ALIGNMENT_CENTER, 26, 11, Color("e6d7bf"))
			var action := "seat" if bool(spec.get("dark", false)) else "bay"
			slots.append({"rect": rect, "action": action, "id": str(spec.id)})


func _inventory(origin: Vector2) -> void:
	for i in 8:
		var col := i % 2
		var row := int(i / 2.0)
		var rect := Rect2(origin + Vector2(col * 54, row * 32), Vector2(50, 28))
		draw_rect(rect, Color("12161e"))
		draw_rect(rect, Color("3a4250"), false, 1.0)
		if i < cargo.size():
			var stack: Dictionary = cargo[i]
			var image: Texture2D = stack.texture
			if image != null:
				draw_texture_rect(image, Rect2(rect.position + Vector2(2, 4), Vector2(20, 20)), false)
			draw_string(font, rect.position + Vector2(24, 18), str(int(stack.count)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e6d7bf"))
			slots.append({"rect": rect, "action": "bay", "id": str(stack.id)})


func _radar(rect: Rect2) -> void:
	var center := rect.get_center()
	var radius := rect.size.x * 0.46
	draw_circle(center, radius, Color(0.04, 0.06, 0.08, 1.0))
	draw_arc(center, radius, 0, TAU, 72, Color("c5cbd5"), 2.0, true)
	draw_arc(center, radius * 0.62, 0, TAU, 48, Color("8a93a0"), 1.0, true)
	draw_arc(center, radius * 0.32, 0, TAU, 32, Color("8a93a0"), 1.0, true)
	for i in 24:
		var angle := i * TAU / 24.0
		var inner := radius - 6.0 if i % 2 == 0 else radius - 3.0
		var color := Color("e07a3a") if i % 6 == 0 else Color("9aa3b0")
		draw_line(center + Vector2.from_angle(angle) * inner, center + Vector2.from_angle(angle) * radius, color, 1.2, true)
	var bow := Vector2.from_angle(facing - PI * 0.5)
	draw_colored_polygon(PackedVector2Array([
		center,
		center + bow.rotated(0.35) * radius * 0.9,
		center + bow * radius,
		center + bow.rotated(-0.35) * radius * 0.9,
	]), Color(0.25, 0.65, 0.85, 0.28))
	for contact in contacts:
		var rel: Vector2 = contact.rel
		var plotted := Vector2(rel.x, rel.y) / sensor * radius
		var at := center + Vector2(plotted.x, plotted.y)
		if at.distance_to(center) > radius - 4.0:
			at = center + (at - center).limit_length(radius - 4.0)
		var color := Color("ff5a4a")
		if str(contact.team) == "vellum_compact":
			color = Color("8eb7ff")
		elif str(contact.team) == "craft":
			color = Color("9fd0c8")
		draw_circle(at, 4.0 if bool(contact.locked) else 3.0, color)
		if bool(contact.locked):
			draw_arc(at, 7.0, 0, TAU, 16, Color("ffca7e"), 1.4, true)
		if str(contact.team) != "craft":
			slots.append({"rect": Rect2(at - Vector2(8, 8), Vector2(16, 16)), "action": "lock", "id": str(contact.id)})
	draw_circle(center, 2.0, Color("f4ecdf"))


func _lock_line() -> void:
	draw_string(font, Vector2(176, size.y - 28), lock_line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 190, 13, Color("e7b15a"))
	if objective != "":
		draw_string(font, Vector2(176, size.y - 8), objective, HORIZONTAL_ALIGNMENT_LEFT, size.x - 190, 12, Color("d7e6c8"))


func _hail_row(origin: Vector2) -> void:
	if not hail_open:
		return
	var span := 72.0 + 6.0 + 96.0 + 6.0 + 72.0
	if origin.x + span > size.x - 176.0:
		origin.x = maxf(176.0, size.x - 176.0 - span)
	_chip(Rect2(origin, Vector2(72, 20)), "Submit", "hail_submit", "")
	_chip(Rect2(origin + Vector2(78, 0), Vector2(88, 20)), "Pay %d" % hail_fine, "hail_pay", "")
	_chip(Rect2(origin + Vector2(172, 0), Vector2(72, 20)), "Refuse", "hail_refuse", "")
