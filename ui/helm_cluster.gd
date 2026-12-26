extends Control

## Bottom instrument row: ship-status dial, module slots, hold grid, and a sensor radar.
signal command(action: String, id: String)

const CYAN := Color("71e5fa")
const PALE := Color("e4f5ff")
const MUTED := Color("93b7ca")
const AMBER := Color("ffbf72")
const WARN := Color("ff7561")
const RULE := Color("25475d")
const COMMANDS := [
	["Dossier", "dossier"], ["Home", "claim"], ["Heat", "heat"], ["Quests", "quest"],
	["Build", "bay"], ["Hangar", "hangar"], ["Zoom −", "zoom_out"], ["Zoom +", "zoom_in"],
]
const TOUCH_COMMANDS := COMMANDS + [["Options", "options"], ["Cycle", "cycle"]]

var active := ""
var hull_frac := 1.0
var power_frac := 1.0
var speed := 0.0
var callsign := ""
var hull_id := ""
var shapes: Array = []
var solution: Dictionary = {}
var sweep := 0.0
var touch := false
var compact := false
var modules: Array = []
var free_slots: Array = []
var cargo: Array = []
var cargo_used := 0
var cargo_cap := 0
var contacts: Array = []
var sensor := 980.0
var facing := 0.0
var slots: Array = []
var font: Font
var route := {}
var preview := ""
var preview_focus := ""
var route_mode := ""
var offset_angle := 0.
var surface_range := 0.
var closing_speed := 0.
var cargo_page := 0


func _ready() -> void:
	font = get_theme_default_font()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().size_changed.connect(_check_touch)
	_check_touch()


func _check_touch() -> void:
	touch = ScreenKit.wants_touch()
	compact = touch and ScreenKit.view_per_window() > 1.25


func read(sim) -> void:
	var stats: Dictionary = Fit.stats(sim.defs, sim.player)
	var max_hp := maxf(1.0, float(stats.hp_max))
	hull_frac = clampf(float(sim.player.hp) / max_hp, 0.0, 1.0)
	var power := maxf(1.0, float(stats.power))
	power_frac = clampf(float(stats.power_spare) / power, 0.0, 1.0)
	speed = float(sim.player.vel.length())
	hull_id = str(sim.player.class_id)
	shapes = Silhouette.shapes_of(sim.defs, Fit.live_modules(sim.player))
	callsign = str(sim.defs.ships[sim.player.class_id].callsign)
	sensor = maxf(200.0, float(stats.sensor))
	facing = float(sim.player.rot)
	sweep = float(sim.time) * 1.25 - PI * 0.5
	modules = []
	free_slots = Fit.free_slots(sim.defs, sim.player)
	for module_id in sim.player.get("modules", []):
		var spec: Dictionary = sim.defs.modules.get(module_id, {})
		var shape := str(spec.get("shape", ""))
		var art := Silhouette.fitting_id(sim.player.class_id, shape)
		var sheared: Array = sim.player.get("sheared", [])
		modules.append({
			"id": str(module_id),
			"name": str(spec.get("name", module_id)),
			"value": _module_value(spec),
			"shape": shape,
			"texture": Silhouette.texture(art) if Silhouette.catalog.has(art) else null,
			"sheared": sheared.has(module_id),
		})
	cargo = []
	cargo_used = Fit.cargo_used(sim.player)
	cargo_cap = int(stats.cargo_cap)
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
	cargo_page = mini(cargo_page,maxi(0,ceili(cargo.size()/8.)-1))
	solution = sim.solution()
	_route(sim)
	queue_redraw()


func browse(sim, step: int) -> void:
	if not sim.helm.course.is_empty() or route.is_empty():
		return
	var worlds := []
	for body in sim.planets:
		if body.has("radius_km"):
			worlds.append(body.id)
	if worlds.size()<2:
		return
	preview_focus = sim.focus.get("id","")
	preview = worlds[posmod(worlds.find(route.id)+step,worlds.size())]
	read(sim)


func _route(sim) -> void:
	route = {}
	var course: Dictionary = sim.helm.course
	var mark: Dictionary = course if not course.is_empty() else sim.focus
	if not course.is_empty() or preview_focus!=sim.focus.get("id","") or Game.combat:
		preview = ""
	if preview!="":
		mark = {"kind":"planet","id":preview}
	if mark.get("kind","")=="planet":
		var world = sim.planet(mark.id)
		if world!=null and world.has("radius_km"):
			route = world
	elif mark.is_empty():
		var nearest := INF
		for body in sim.planets:
			if not body.has("radius_km"):
				continue
			var distance: float = body.pos.distance_to(sim.player.pos)-body.radius
			if distance<nearest:
				route = body
				nearest = distance
	if route.is_empty():
		return
	var relative: Vector2 = route.pos-sim.player.pos
	offset_angle = wrapf(relative.angle()-facing,-PI,PI)
	surface_range = maxf(0.,relative.length()-float(route.radius))
	var in_range := preload("res://surface/sortie.gd").in_range(sim,route)
	route_mode = "land" if in_range else ("cancel_course" if not course.is_empty() else "plot")
	closing_speed = sim.player.vel.dot(relative.normalized())


func _route_button(rect: Rect2) -> void:
	var hot := not touch and rect.has_point(get_local_mouse_position())
	var ink := CYAN if route_mode=="land" else AMBER
	draw_rect(rect,Color(ink,.26 if hot else .11))
	draw_rect(rect,Color(ink,1. if hot else .58),false,1.)
	var title: String = {"plot":"Plot course","cancel_course":"Cancel course","land":"Landing map"}[route_mode]
	if compact:
		_text(rect.position.x,rect.position.y+28,route.name.to_upper(),ink,20,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		_text(rect.position.x,rect.position.y+58,title,PALE,19,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(rect.position.x,rect.position.y+20,title,ink,14,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	slots.append({"rect":rect,"action":route_mode,"id":route.id})


func _bearing(center: Vector2, radius: float) -> void:
	if route.is_empty():
		return
	var axis := Vector2.from_angle(facing+offset_angle)
	var edge := center+axis*(radius-7.)
	draw_dashed_line(center+axis*10.,edge,Color(AMBER,.67),1.4,4.)
	var side := axis.orthogonal()*5.
	draw_colored_polygon([edge+axis*8.,edge+side-axis*4.,edge-axis*1.,edge-side-axis*4.],AMBER)


func _art(id: String) -> Texture2D:
	var path := "res://world/renders/%s.webp" % preload("res://surface/atlas.gd").find_resource(id).get("art",id)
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
	if event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION or event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif not (event is InputEventScreenTouch):
		return
	if not event.pressed:
		return
	for slot in slots:
		var rect: Rect2 = slot.rect
		if rect.has_point(event.position):
			if slot.action=="next_stack":
				cargo_page = (cargo_page+1)%maxi(1,ceili(cargo.size()/8.))
				queue_redraw()
			else:
				command.emit(str(slot.action),str(slot.id))
			accept_event()
			return


func _deck() -> Rect2:
	# The expanding canvas is at least 1280 wide. Keep instruments grouped
	# around the centre on ultrawide screens instead of stretching the dials.
	var w := minf(size.x, 1480)
	return Rect2(roundf((size.x - w) * 0.5), 0, w, size.y)


func _has_point(point: Vector2) -> bool:
	return _deck().has_point(point)


func _draw() -> void:
	slots.clear()
	if size.x < 1 or hull_id == "":
		return
	var deck := _deck()
	var w := deck.size.x
	var x := deck.position.x
	draw_rect(deck, Color("030b14ee"))
	draw_rect(deck, RULE, false, 1)
	draw_rect(Rect2(x, 0, w, 2), Color("478199"))
	Silhouette.corners(self, deck, CYAN, 13)
	if compact:
		_touch_deck(x, w)
		return
	var helm := roundf(w * 0.24)
	var rack := roundf(w * 0.17)
	var commands := roundf(w * 0.15)
	_flight(x + 14, helm - 28)
	x += helm
	_modules(x + 12, rack - 24)
	_inventory(x + rack + 12, rack - 24)
	x += rack * 2
	_controls(x + 12, commands - 24)
	x += commands
	_tracking(x + 12, deck.end.x - x - 24)


func _text(x: float, y: float, value: String, ink: Color, pixels := 13, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, Vector2(x, y).round(), value, align, width, pixels, ink)


func _section(x: float, width: float, title: String, info := "", ink := MUTED) -> void:
	draw_rect(Rect2(x - 12, 12, 1, size.y - 24), RULE)
	draw_rect(Rect2(x, 13, 3, 12), CYAN)
	_text(x + 10, 24, title, CYAN, 13)
	_text(x, 24, info, ink, 13, width, HORIZONTAL_ALIGNMENT_RIGHT)


static func meter(ci: CanvasItem, box: Rect2, level: float, ink: Color) -> void:
	ci.draw_rect(box, Color("183447"))
	ci.draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(level, 0, 1), box.size.y)), ink)
	for i in range(1, 10):
		var pos := box.position + Vector2(roundf(box.size.x * i / 10.0), 0)
		ci.draw_rect(Rect2(pos, Vector2(2, box.size.y)), Color("05111d"))


func _flight(x: float, width: float) -> void:
	var center := Vector2(x + 65, 91)
	var start := PI * 0.75
	var span := PI * 1.5
	var fraction := clampf(speed / Fit.VMAX, 0, 1)
	draw_circle(center, 65, Color("081e2c"))
	Silhouette.light(self, Rect2(center - Vector2(65, 65), Vector2(130, 130)), Color("228bb54d"))
	draw_arc(center, 65, 0, TAU, 80, RULE, 1.5, true)
	draw_arc(center, 52, start, start + span, 72, Color("215068"), 5, true)
	if fraction > 0:
		draw_arc(center, 52, start, start + span * fraction, 72, CYAN, 5, true)
	for i in 41:
		var dir := Vector2.from_angle(start + span * i / 40.0)
		draw_line(center + dir * 57, center + dir * (64 if i % 5 == 0 else 60), CYAN if i % 5 == 0 else MUTED, 1, true)
	var needle := Vector2.from_angle(start + span * fraction)
	draw_line(center + needle * 44, center + needle * 65, AMBER, 3, true)
	_text(x, 98, str(int(speed)), PALE, 33, 130, HORIZONTAL_ALIGNMENT_CENTER)
	_text(x, 119, "m/s", CYAN, 14, 130, HORIZONTAL_ALIGNMENT_CENTER)
	_text(x, 148, "SPEED", MUTED, 12, 130, HORIZONTAL_ALIGNMENT_CENTER)
	x += 143
	width -= 143
	_text(x, 27, callsign.to_upper(), PALE, 16)
	var plate := Rect2(x, 37, width, 59)
	Silhouette.light(self, plate, Color("195476b0"))
	Silhouette.corners(self, plate, RULE, 7)
	Silhouette.preview(self, hull_id, shapes, hull_frac, Vector2.ZERO, plate)
	slots.append({"rect":plate,"action":"flight","id":""})
	if not touch and plate.has_point(get_local_mouse_position()):
		Silhouette.corners(self,plate,CYAN,10.)
	_reading(x, 119, width, "Hull", hull_frac, CYAN if hull_frac > 0.35 else WARN)
	_reading(x, 157, width, "Spare power", power_frac, AMBER)


func _reading(x: float, y: float, width: float, label: String, value: float, ink: Color) -> void:
	_text(x, y, label, MUTED)
	_text(x, y, "%d%%" % roundi(value * 100), PALE, 13, width, HORIZONTAL_ALIGNMENT_RIGHT)
	meter(self, Rect2(x, y + 7, width, 6), value, ink)


func _controls(x: float, width: float) -> void:
	_section(x, width, "COMMAND")
	var step := roundf((width + 6) / 2)
	_chip(Rect2(x + step, 5, step - 6, 27), "Options", "options")
	for i in COMMANDS.size():
		var rect := Rect2(x + (i % 2) * step, 37 + floori(i / 2.0) * 36, step - 6, 31)
		_chip(rect, COMMANDS[i][0], COMMANDS[i][1])


func _chip(rect: Rect2, text: String, action: String, pixels := 14) -> void:
	var hot := not touch and rect.has_point(get_local_mouse_position())
	var lit := action == active
	var accent := AMBER if action in ["bay", "hangar"] else CYAN
	draw_rect(rect, Color("102639"))
	if hot or lit:
		draw_rect(rect, Color(accent, .18))
	draw_rect(rect, accent if hot or lit else Color(accent,.32), false, 1)
	var center := rect.get_center()
	var ink := accent if lit or hot else PALE
	var icon := center + Vector2(0,-15) if compact else Vector2(rect.position.x+13, center.y)
	var k := 1.8 if compact else .9
	draw_set_transform(icon.round(), 0., Vector2.ONE * k)
	_symbol(action, accent)
	draw_set_transform(Vector2.ZERO)
	var label := text.trim_suffix("   [Tab]") if compact else text
	var start := 0 if compact else 21
	var px := 31 if compact else pixels + 2
	draw_string(ThemeKit.CONSOLE, Vector2(rect.position.x + start, center.y + (30 if compact else 6)).round(),
		label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - start - 2, px, ink)
	slots.append({"rect": rect, "action": action, "id": ""})


func _symbol(action: String, ink: Color) -> void:
	match action:
		"bay":
			draw_polyline([Vector2(-7,-4),Vector2(0,-8),Vector2(7,-4),Vector2(7,4),Vector2(0,8),Vector2(-7,4),Vector2(-7,-4),Vector2(0,0),Vector2(7,-4)],ink,1.6,true)
			draw_line(Vector2.ZERO,Vector2(0,8),ink,1.6,true)
		"hangar":
			for pos in [Vector2(0,-5),Vector2(-5,2),Vector2(5,2)]:
				draw_polyline([pos+Vector2(-3,3),pos+Vector2(0,-2),pos+Vector2(3,3)],ink,2.,true)
		"zoom_in","zoom_out":
			draw_circle(Vector2(-1,-1),6.,ink,false,1.6,true)
			draw_line(Vector2(3,3),Vector2(8,8),ink,2.,true)
			draw_line(Vector2(-4,-1),Vector2(2,-1),ink,1.6)
			if action == "zoom_in":
				draw_line(Vector2(-1,-4),Vector2(-1,2),ink,1.6)
		"claim":
			draw_circle(Vector2.ZERO,6.,ink,false,1.6,true)
			draw_line(Vector2(-9,4),Vector2(9,-4),ink,1.8,true)
		"dossier":
			draw_rect(Rect2(-6,-7,12,14),ink,false,1.5)
			for y in [-3,0,3]:
				draw_line(Vector2(-3,y),Vector2(3,y),ink,1.3)
		"options":
			for y in [-5,0,5]:
				draw_line(Vector2(-7,y),Vector2(7,y),ink,1.4)
				draw_circle(Vector2(3 if y == 0 else -3,y),2,ink)
		"heat":
			draw_polyline([Vector2(-7,6),Vector2(0,-7),Vector2(7,6),Vector2(-7,6)],ink,1.6,true)
			draw_line(Vector2(0,-2),Vector2(0,2),ink,2.)
			draw_circle(Vector2(0,4),.9,ink)
		"quest":
			draw_polyline([Vector2(0,-8),Vector2(7,0),Vector2(0,8),Vector2(-7,0),Vector2(0,-8)],ink,1.5,true)
			draw_circle(Vector2.ZERO,2,ink)
		"compass":
			draw_circle(Vector2.ZERO,8.,ink,false,1.4,true)
			draw_colored_polygon([Vector2(5,-6),Vector2(1,2),Vector2(-5,6),Vector2(-1,-2)],AMBER)
		"cycle":
			draw_circle(Vector2.ZERO,6.,ink,false,1.5,true)
			for dir in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				draw_line(dir*4,dir*9,ink,1.6)


func _touch_deck(x: float, width: float) -> void:
	# At phone scale the full rack would leave each key only ~10 px high.
	# Build still opens the same bay as the module and inventory cells.
	var left := x + 18
	_text(left, 44, "%d m/s" % int(speed), PALE, 34)
	_text(left, 83, "Hull   %d%%" % roundi(hull_frac * 100), CYAN if hull_frac > 0.35 else WARN, 26)
	meter(self, Rect2(left, 94, 192, 8), hull_frac, CYAN if hull_frac > 0.35 else WARN)
	_text(left, 135, "Spare   %d%%" % roundi(power_frac * 100), AMBER, 24)
	_text(left, 167, "Hold   %d/%d" % [cargo_used, cargo_cap], MUTED, 24)
	var step := (width - 568) / 5
	for i in TOUCH_COMMANDS.size():
		var key: Array = TOUCH_COMMANDS[i]
		var rect := Rect2(x + 230 + step * (i % 5), 11 + floori(i / 5.0) * 87, step - 8, 79)
		_chip(rect, key[0], key[1], 26)
	var right := x + width - 338
	_chip(Rect2(right, 5, 150, 79), "Compass", "compass", 24)
	if not route.is_empty() and not solution.get("has_hull",false):
		_route_button(Rect2(right,92,150,79))
	else:
		_text(right, 120, "%d m" % int(sensor) if solution.is_empty() else "%d m" % solution.distance, PALE, 28)
		_text(right, 160, "No lock" if solution.is_empty() else "Locked", MUTED if solution.is_empty() else AMBER, 24)
	_radar(Vector2(x + width - 91, 94), 74)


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


func _modules(x: float, width: float) -> void:
	var count := modules.size() + free_slots.size()
	_section(x, width, "MODULES", "%d / %d" % [modules.size(), count])
	var caption := "Select a slot to fit" if modules.is_empty() else str(modules[0].name)
	var sheared := false
	var step := (width + 5) / 4
	for i in mini(count, 8):
		var rect := Rect2(x + (i % 4) * step, 38 + floori(i / 4.0) * 56, step - 5, 52)
		var at := rect.get_center()
		var radius := minf(22, rect.size.x / 2 - 1)
		var fitted := i < modules.size()
		var offline := fitted and bool(modules[i].sheared)
		sheared = sheared or offline
		var rim := WARN if offline else (CYAN if fitted else Color("396079"))
		draw_circle(at, radius, Color("0b2130"))
		draw_arc(at, radius, 0, TAU, 48, RULE, 1, true)
		for j in 4:
			var angle := j * PI / 2
			draw_arc(at, radius - 2, angle - 0.50, angle + 0.50, 10, rim, 1.6, true)
		if not fitted:
			var kind := str(free_slots[i - modules.size()])
			slots.append({"rect":rect,"action":"bay","id":""})
			if not touch and rect.has_point(get_local_mouse_position()):
				caption = "Fit "+kind.replace("_"," ")+"  +"
				draw_circle(at,radius,CYAN,false,1.5,true)
			_text(rect.position.x, at.y + 4, kind.left(3).to_upper(), MUTED, 12, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var spec: Dictionary = modules[i]
		if spec.texture:
			_module_icon(at - Vector2(0, 5), spec.shape, spec.texture)
		else:
			_text(rect.position.x, at.y, spec.name.left(3), PALE, 12, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if offline:
			draw_line(at - Vector2(13, 13), at + Vector2(13, 13), WARN, 2, true)
		var value := "OFF" if offline else str(spec.value)
		draw_rect(Rect2(at + Vector2(-14, 8), Vector2(28, 16)), Color("05111d"))
		_text(rect.position.x, at.y + 21, value, rim, 12, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if rect.has_point(get_local_mouse_position()):
			caption = spec.name
		slots.append({"rect": rect, "action": "bay", "id": str(spec.id)})
	_text(x, 170, "Module shear" if sheared else caption, WARN if sheared else MUTED, 13, width)


func _inventory(x: float, width: float) -> void:
	var fill := float(cargo_used) / maxf(1, cargo_cap)
	var ink := AMBER if fill >= 0.9 else CYAN
	_section(x, width, "HOLD", "%d / %d" % [cargo_used, cargo_cap], ink)
	var step := (width + 5) / 4
	var caption := ""
	for i in 8:
		var rect := Rect2(x + (i % 4) * step, 38 + floori(i / 4.0) * 56, step - 5, 51)
		var at := rect.get_center()
		draw_rect(rect, Color("0b1c2b"))
		draw_rect(rect, RULE, false, 1)
		var index := cargo_page*8+i
		if index >= cargo.size():
			draw_line(at - Vector2(4, 0), at + Vector2(4, 0), RULE)
			draw_line(at - Vector2(0, 4), at + Vector2(0, 4), RULE)
			continue
		var stack: Dictionary = cargo[index]
		if not touch and rect.has_point(get_local_mouse_position()):
			caption = stack.name
			draw_rect(rect,Color(CYAN,.14))
		Silhouette.corners(self, rect, CYAN, 5)
		if stack.texture:
			draw_texture_rect(stack.texture, Rect2(at - Vector2(16, 24), Vector2(32, 32)), false)
		else:
			_text(rect.position.x, at.y, stack.name.left(3), MUTED, 12, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_text(rect.position.x, at.y + 20, str(stack.count), PALE, 13, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		slots.append({"rect": rect, "action": "bay", "id": str(stack.id)})
	if cargo.size()>8:
		var rect := Rect2(x+width-71,148,71,31)
		draw_rect(rect,Color("153347"))
		_text(rect.position.x,169,"%d / %d  >" % [cargo_page+1,ceili(cargo.size()/8.)],CYAN,14,71,HORIZONTAL_ALIGNMENT_CENTER)
		slots.append({"rect":rect,"action":"next_stack","id":""})
		width -= 78
	if caption!="":
		_text(x,170,caption,PALE,14,width)
	else:
		meter(self,Rect2(x,164,width,6),fill,ink)


func _radar(center: Vector2, radius: float) -> void:
	scope(self, center, radius, facing, sweep)
	_bearing(center,radius)
	for contact in contacts:
		var rel: Vector2 = contact.rel
		var at := center + (rel * radius / sensor).limit_length(radius - 4)
		var color := AMBER
		if str(contact.team) == "vellum_compact":
			color = Color("8eb7ff")
		elif str(contact.team) == "craft":
			color = Color("9fd0c8")
		blip(self, at, color, contact.locked)
		if str(contact.team) != "craft":
			var half := Vector2.ONE * (18 if touch else 8)
			slots.append({"rect": Rect2(at - half, half * 2), "action": "lock", "id": str(contact.id)})
	# Contact hit boxes take precedence over the rest of the compass face.
	slots.append({"rect": Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.), "action": "compass", "id": ""})


func _tracking(x: float, width: float) -> void:
	draw_rect(Rect2(x - 12, 12, 1, size.y - 24), RULE)
	_chip(Rect2(x, 5, width - 154, 27), "Compass" if touch else "Compass   [M]", "compass")
	_text(x + width - 144, 24, "%d m" % int(sensor), MUTED, 13, 144, HORIZONTAL_ALIGNMENT_CENTER)
	_radar(Vector2(x + width - 72, 106), 64)
	width -= 154
	if not route.is_empty() and not solution.get("has_hull",false):
		_text(x,54,route.name.to_upper(),PALE,17,width)
		var bearing := posmod(roundi(rad_to_deg(facing+offset_angle)+90),360)
		_text(x,75,"%d m   /   %03d°" % [ceili(surface_range),bearing],CYAN,14,width)
		var detail := "Contacts   %02d" % contacts.size()
		if route_mode=="cancel_course":
			detail = "Closing   %d m/s" % roundi(closing_speed)
		elif route_mode=="land":
			detail = "Jumper in range"
		_text(x,95,detail,MUTED,13,width)
		_route_button(Rect2(x,104,width,30))
	elif solution.is_empty():
		_text(x, 56, "No lock", PALE, 17)
		_text(x, 82, "Contacts   %02d" % contacts.size(), MUTED, 14)
		_text(x, 105, "Heading    %03d°" % posmod(roundi(rad_to_deg(facing) + 90), 360), MUTED, 14)
	else:
		var arc := "SOLUTION" if solution.in_arc else ("IN RANGE" if solution.in_range else "OUT OF RANGE")
		_text(x, 47, solution.name, PALE, 15, width)
		_text(x, 68, "%d m   %s" % [solution.distance, arc], CYAN if solution.in_arc else AMBER, 12, width)
		if solution.has_hull and solution.max_hp > 0:
			_text(x, 88, "Hull  %d / %d" % [solution.hp, solution.max_hp], MUTED)
		var gun := "Gun  %d" % int(solution.damage)
		if solution.shots > 0:
			gun += "   /   %d shots" % int(solution.shots)
		_text(x, 108, gun, MUTED)
		if solution.lead_m > 12:
			_text(x, 128, "Lead  %d m" % int(solution.lead_m), MUTED)
	_chip(Rect2(x, 141, width, 35), "Cycle target" if touch else "Cycle target   [Tab]", "cycle")


# Both panels plot simulation +X to the right and +Y down. The sweep follows
# simulation time; the heading arrow and contacts are independent of the scan.
static func scope(ci: CanvasItem, center: Vector2, radius: float, heading: float, sweep_angle: float) -> void:
	ci.draw_circle(center, radius + 4, Color("04121e"))
	var extent := Vector2.ONE * radius
	Silhouette.light(ci, Rect2(center - extent, extent * 2), Color("167a9b77"))
	for i in 4:
		var axis := Vector2.from_angle(i * PI / 4) * radius
		ci.draw_line(center - axis, center + axis, Color(CYAN, 0.17), 1, true)
	for i in range(1, 4):
		ci.draw_arc(center, radius * i / 3, 0, TAU, 80, Color(CYAN, 0.30 if i < 3 else 0.78), 1, true)
	for i in 48:
		var dir := Vector2.from_angle(i * TAU / 48)
		var tick := 6 if i % 4 == 0 else 2
		ci.draw_line(center + dir * (radius - tick), center + dir * (radius + (5 if i % 12 == 0 else 0)), Color(CYAN, 0.85 if tick == 6 else 0.42), 1.2, true)
	var beam := Vector2.from_angle(sweep_angle) * radius
	for i in 16:
		var edge := beam.rotated(-i * 0.075)
		ci.draw_colored_polygon([center, center + edge, center + edge.rotated(-0.075)], Color(CYAN, 0.26 * (1 - i / 16.0)))
	ci.draw_line(center, center + beam, Color(CYAN, 0.8), 1.2, true)
	var bow := Vector2.from_angle(heading)
	var side := bow.orthogonal()
	ci.draw_arc(center, radius + 3, heading - 0.35, heading + 0.35, 24, CYAN, 2.5, true)
	ci.draw_colored_polygon([center + bow * 8, center - bow * 6 + side * 5, center - bow * 3, center - bow * 6 - side * 5], PALE)


static func blip(ci: CanvasItem, at: Vector2, color: Color, locked: bool) -> void:
	Silhouette.light(ci, Rect2(at - Vector2(9, 9), Vector2(18, 18)), Color(color, 0.6))
	ci.draw_circle(at, 3, color, true, -1, true)
	if locked:
		Silhouette.corners(ci, Rect2(at - Vector2(7, 7), Vector2(14, 14)), color, 4)
