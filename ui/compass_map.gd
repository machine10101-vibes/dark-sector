extends Control

## The compass borrows the flight stage, never its camera or controls.
signal picked(entry: Dictionary)
signal crowded(entries: Array)
signal touched
const Eye := preload("res://world/flight_camera.gd")
const Catalog := preload("res://ui/compass_catalog.gd")
var eye := Eye.new()
var catalog: Catalog
var stage
var guides := MeshInstance3D.new()
var selected := {}
var center := Vector3.ZERO
var span := 1.
var home_span := 1.
var yaw := 0.
var pitch := 1.04
var unit := 1.
var pan_mode := false
var pointers := {}
var press := Vector2.ZERO
var moved := false
var labels := []
var points := []
var reserved: Array[Rect2] = []
var dirty := true
var show_markers := [true, true, true, true]
var show_names := true
var show_orbits := true
var matches := {}
var filtering := false
var filter_tab := 3
var route := PackedVector3Array()
var previous_view := {}
var close_view := {}
const PlanetView := preload("res://ui/planet_view.gd")
var planet: PlanetView


func inspecting() -> bool:
	return planet != null and planet.active and route.is_empty()


func _snapshot() -> Dictionary:
	return {"center": center, "yaw": yaw, "pitch": pitch, "span": span}


func _restore(view: Dictionary) -> void:
	if not view.is_empty():
		center = view.center
		yaw = view.yaw
		pitch = view.pitch
		span = view.span
	dirty = true


func unfocus() -> void:
	if planet != null:
		planet.stop()
	_restore(previous_view)
	previous_view = {}
	selected = {}
	route.clear()


func filter_markers(group: Array, active: bool, tab := 3) -> void:
	filter_tab = tab
	matches.clear()
	filtering = active
	if filtering:
		for entry in group:
			matches[entry.number] = true
	queue_redraw()


func toggle_route(mark: Dictionary) -> void:
	if not route.is_empty():
		route.clear()
		if planet != null:
			planet.changed = true
		_restore(close_view)
		return
	if selected.is_empty() or mark.is_empty():
		return
	close_view = _snapshot()
	var origin: Vector3 = catalog.ship.point
	var destination: Vector3 = selected.point
	var turn := HelmAssist._around(catalog.sim, mark)
	route.append(origin)
	if not turn.is_equal_approx(mark.pos):
		route.append(Eye.world(turn))
	route.append(destination)
	center = origin.lerp(destination, .5)
	var leg := destination - origin
	yaw = atan2(-leg.z, leg.x)
	pitch = 1.22
	var reach := maxf(250., selected.radius + leg.length() * .5)
	for point in route:
		reach = maxf(reach, center.distance_to(point))
	span = reach * 2.7
	dirty = true


func _marked(entry: Dictionary) -> bool:
	if is_same(entry, selected) or entry.kind == "flagship":
		return true
	if not route.is_empty():
		return entry.tab == 0
	if filtering and entry.tab == filter_tab:
		return matches.has(entry.number)
	return show_markers[entry.tab]


func start(index: Catalog, flight_stage) -> void:
	catalog = index
	stage = flight_stage
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	add_child(eye)
	eye.mode = "compass"
	eye.fov = 38.
	eye.make_current()
	_guides()
	_belt()
	reset()


# The Slat's non-mineable rocks have separate coordinates from the harvest nodes.
func _belt() -> void:
	var rocks := catalog.sim.asteroids
	if rocks.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = stage._rock("rock_3")
	batch.instance_count = rocks.size()
	for i in rocks.size():
		var rock: Dictionary = rocks[i]
		var basis := Basis(Vector3.UP, float(i)).scaled(Vector3(1., .8, .93) * rock.size)
		batch.set_instance_transform(i, Transform3D(basis, Eye.world(rock.pos)))
	var belt := MultiMeshInstance3D.new()
	belt.multimesh = batch
	belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(belt)


func _guides() -> void:
	var lines := ImmediateMesh.new()
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.vertex_color_use_as_albedo = true
	lines.surface_begin(Mesh.PRIMITIVE_LINES, ink)
	var sim := catalog.sim
	var system: Dictionary = sim.defs.system
	for body in sim.planets:
		_loop(lines, Vector2.ZERO, body.pos.length(), Color("79c9ff6e"))
		if body.moon:
			_loop(lines, body.pos, body.radius * 1.35, Color("adecff66"))
	for edge in [-1., 1.]:
		_loop(lines, Vector2.ZERO, system.belt.radius + edge * system.belt.width, Color("ffcb8244"), true)
	_loop(lines, sim.pocket_pos, system.pocket.radius, Color("87f9eb99"))
	_loop(lines, sim.nest_pos, system.zones.amber.radius, Color("ff985bb0"), true)
	var vellum = sim.planet("vellum")
	if vellum != null:
		_loop(lines, vellum.pos, system.zones.green.radius, Color("58f8bc99"), true)
	for region in sim.chart_regions:
		_loop(lines, region.pos, region.radius, Color("83e8fbaa"), true)
	if sim.helm.course.has("pos"):
		lines.surface_set_color(Catalog.JADE)
		lines.surface_add_vertex(catalog.ship.point)
		lines.surface_add_vertex(Eye.world(sim.helm.course.pos))
	lines.surface_end()
	guides.mesh = lines
	guides.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(guides)


func _loop(lines: ImmediateMesh, pos: Vector2, radius: float, color: Color, dashed := false) -> void:
	lines.surface_set_color(color)
	for i in range(0, 240, 2 if dashed else 1):
		lines.surface_add_vertex(Eye.world(pos + Vector2.from_angle(i * TAU / 240.) * radius))
		lines.surface_add_vertex(Eye.world(pos + Vector2.from_angle((i+1) * TAU / 240.) * radius))


func reset() -> void:
	unfocus()
	center = Vector3.ZERO
	yaw = 0.
	pitch = 1.04
	span = home_span
	dirty = true


func focus(entry: Dictionary) -> void:
	if selected.is_empty():
		previous_view = _snapshot()
	route.clear()
	selected = entry
	if entry.kind == "planet":
		if planet == null:
			planet = PlanetView.new()
			add_child(planet)
		planet.inspect(entry.source)
		planet.pixels = size
	elif planet != null:
		planet.stop()
	center = entry.point
	var sun := -center.normalized()
	yaw = atan2(sun.x, sun.z) + .64 if center.length() > 0. else .4
	pitch = .42
	span = maxf(80., entry.radius * (5.4 if entry.source.get("ring", false) else 3.4))
	if entry.kind in ["field", "beacon", "course"]:
		span = maxf(span, 1800.)
	dirty = true


func fit(scale_by: float) -> void:
	unit = scale_by
	if planet != null:
		planet.changed = true
	var overview := selected.is_empty() and is_equal_approx(span, home_span)
	# Horizontal and vertical margins include labels and the nearest rim.
	home_span = catalog.extent * 2.19
	if overview:
		span = home_span
	pointers.clear()
	dirty = true


func _focal() -> float:
	return get_viewport_rect().size.y * .5 / tan(deg_to_rad(eye.fov) * .5)


func _refresh() -> void:
	dirty = false
	var focal := _focal()
	var distance := span * focal / minf(size.x, size.y)
	var offset := get_global_rect().get_center() - get_viewport_rect().get_center()
	# Aim the off-centre ray at the pivot, leaving the ledger outside the orbit.
	var ray := Vector3(offset.x, -offset.y, -focal).normalized()
	var orbit := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	eye.global_transform = Transform3D(orbit * Basis(Quaternion(ray, Vector3.FORWARD)), center + orbit.z * distance)
	eye.near = clampf(distance * .001, .25, 45.)
	eye.far = maxf(280000., distance + catalog.extent * 5.)
	eye.observer = center
	eye.travel = eye.global_position / 4900.
	guides.visible = show_orbits and span > 450. and (selected.is_empty() or selected.tab != 0 or span > selected.radius * 7.)
	stage.sync(catalog.sim, eye)
	queue_redraw()


func _process(_delta: float) -> void:
	if dirty and catalog != null and size.x > 0. and size.y > 0.:
		_refresh()
	if inspecting() and planet.changed and size.x > 1. and size.y > 1.:
		planet.refresh(size)
		queue_redraw()


func zoom(factor: float, anchor := Vector2.INF) -> void:
	if inspecting():
		# Cover the range from planetary radii to metres in a few wheel turns.
		planet.zoom(pow(factor,2.6),anchor)
		return
	var before := span
	var minimum := 36.
	if not selected.is_empty() and selected.kind in ["planet", "moon", "star"]:
		minimum = maxf(minimum, selected.radius * 1.15)
	span = clampf(span * factor, minimum, home_span * 3.)
	if anchor.is_finite() and selected.is_empty():
		_pan((anchor - size * .5) * (1. - before / span))
	dirty = true


func _pan(delta: Vector2) -> void:
	var shift := Vector3(-delta.x, delta.y, 0.) * span / minf(size.x, size.y)
	center = (center + eye.global_basis * shift).limit_length(catalog.extent * 2.)
	dirty = true


func _pointer(id: int, at: Vector2, down: bool) -> void:
	if down:
		touched.emit()
		pointers[id] = at
		moved = pointers.size() > 1 or id == -2
		press = at
	elif pointers.has(id):
		pointers.erase(id)
		if not moved and at.distance_to(press) < 8. * unit:
			_pick(at)
		moved = true


func _drag(id: int, at: Vector2) -> void:
	if not pointers.has(id):
		return
	var previous: Vector2 = pointers[id]
	if not moved and press.distance_to(at) < 6. * unit:
		return
	moved = true
	pointers[id] = at
	var delta := at - previous
	if pointers.size() >= 2:
		for other in pointers:
			if other != id:
				var fixed: Vector2 = pointers[other]
				var factor := maxf(previous.distance_to(fixed), 8.) / maxf(at.distance_to(fixed), 8.)
				if inspecting():
					planet.zoom(factor,(fixed+previous)*.5)
					planet.drag((fixed+previous)*.5,(fixed+at)*.5)
					return
				zoom(factor, (fixed + at) * .5)
				_pan(delta * .5)
				break
	elif inspecting():
		planet.drag(previous,at)
	elif pan_mode or id == -2:
		_pan(delta)
	else:
		yaw = wrapf(yaw - delta.x * .008 / unit, -PI, PI)
		pitch = wrapf(pitch + delta.y * .008 / unit, -PI, PI)
		dirty = true


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			moved = true
		_pointer(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_pointer(-1, event.position, event.pressed)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_pointer(-2, event.position, event.pressed)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					zoom(.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25, event.position)
	elif event is InputEventMouseMotion:
		_drag(-2 if pointers.has(-2) else -1, event.position)
	accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		pointers.clear()


func _pick(at: Vector2) -> void:
	if inspecting():
		if at.distance_to(Vector2(size.x-43.*unit,43.*unit)) < 32.*unit:
			planet.north_up()
		else:
			planet.select_point(at)
		return
	if at.distance_to(Vector2(size.x - 43. * unit, 43. * unit)) < 32. * unit:
		yaw = 0.
		pitch = PI / 2.
		dirty = true
		return
	for label in labels:
		if label.rect.has_point(at):
			picked.emit(label.entry)
			return
	var hits := []
	for item in points:
		var gap: float = item.at.distance_to(at)
		if gap > maxf(item.radius, 15. * unit):
			continue
		# Large discs and labels should still be one-tap destinations.
		var direct: bool = gap <= item.radius and (item.entry.tab == 0 or item.radius >= 12. * unit)
		var score := gap / maxf(item.radius, 4. * unit) if direct else gap / unit
		hits.append({"entry": item.entry, "score": score - 100. if direct else score})
	if hits.is_empty():
		return
	hits.sort_custom(func(a, b): return a.score < b.score)
	if hits.size() == 1 or hits[0].score < 0.:
		picked.emit(hits[0].entry)
		return
	# Keep all overlapping contacts accessible, including the smallest deposits.
	crowded.emit(hits.map(func(hit): return hit.entry))


func _draw_route() -> void:
	for i in range(1, route.size()):
		var a := route[i-1]
		var b := route[i]
		if eye.is_position_behind(a) or eye.is_position_behind(b):
			continue
		var start := eye.unproject_position(a) - global_position
		var end := eye.unproject_position(b) - global_position
		draw_line(start, end, Color("001424dc"), 5. * unit, true)
		draw_dashed_line(start, end, Catalog.JADE, 2. * unit, 8. * unit)
		if i < route.size() - 1:
			draw_circle(end, 4. * unit, Catalog.GOLD)
		if start.distance_to(end) > 45. * unit:
			var tip := start.lerp(end, .46)
			var v := start.direction_to(end) * 7. * unit
			draw_polyline([tip-v+v.orthogonal(), tip, tip-v-v.orthogonal()], Catalog.JADE, 2. * unit, true)


func _draw_planet() -> void:
	var area := Rect2(Vector2.ZERO,size)
	draw_rect(area,Color("020815"))
	var sky := planet.stars
	var crop := size*minf(sky.get_width()/size.x,sky.get_height()/size.y)
	draw_texture_rect_region(sky,area,Rect2((sky.get_size()-crop)*.5,crop),Color(.35,.42,.55))
	draw_texture_rect(planet.get_texture(),area,false)
	var pivot := size*.5
	for i in 4:
		var axis := Vector2.from_angle(i*PI*.5)*unit
		draw_line(pivot+axis*6.,pivot+axis*15.,Color("001021bb"),3.5*unit,true)
		draw_line(pivot+axis*6.,pivot+axis*15.,Color("ceffff"),1.4*unit,true)
	draw_circle(pivot,1.6*unit,Color.WHITE)
	var pin := planet.pin()
	var habitat := planet.atlas.at_pin(pin)
	var text := "%s   /   %s" % [selected.title.to_upper(),habitat.label]
	var coords := "%.5f° %s    %.5f° %s" % [absf(pin.y),"S" if pin.y<0 else "N",absf(pin.x),"W" if pin.x<0 else "E"]
	var w := minf(size.x-100.*unit,272.*unit)
	draw_rect(Rect2(10.*unit,10.*unit,w,55.*unit),Color("03101ee8"))
	draw_rect(Rect2(10.*unit,10.*unit,2.*unit,55.*unit),selected.tint)
	draw_string(ThemeKit.CONSOLE,Vector2(21,32)*unit,text,HORIZONTAL_ALIGNMENT_LEFT,w-16.*unit,roundi(17*unit),selected.tint)
	draw_string(ThemeKit.CONSOLE,Vector2(21,54)*unit,coords,HORIZONTAL_ALIGNMENT_LEFT,w-16.*unit,roundi(15*unit),Color.WHITE)
	_instruments()


func _instruments() -> void:
	# Scale at the camera pivot, measured across the chart in screen space.
	var per_pixel := planet.metres_per_pixel() if inspecting() else -eye.to_local(center).z / _focal()
	if per_pixel <= 0. or not is_finite(per_pixel):
		return
	var limit := 104. * unit * per_pixel
	var base := pow(10., floor(log(maxf(.001, limit)) / log(10.)))
	var metres: float = base * (5. if limit >= 5. * base else 2. if limit >= 2. * base else 1.)
	var start := Vector2(18. * unit, size.y - 17. * unit)
	var end := start + Vector2.RIGHT * metres / per_pixel
	var tick := Vector2.UP * 5. * unit
	draw_rect(Rect2(start - Vector2(8., 28.) * unit, Vector2(maxf(end.x - start.x, 62. * unit) + 16. * unit, 38. * unit)), Color("03101ecc"))
	draw_polyline([start+tick, start, end, end+tick], Catalog.CYAN, 1.6 * unit, true)
	var label := "%d km" % roundi(metres/1000.) if metres >= 1000. else str(metres)+" m"
	draw_string(ThemeKit.CONSOLE, start + tick * 1.9, label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15 * unit), Color.WHITE)
	var hub := Vector2(size.x - 43. * unit, 43. * unit)
	var needle := Vector2.from_angle(yaw - PI * .5)
	if inspecting():
		var north := Vector3.UP.slide(planet.normal())
		needle = Vector2(north.dot(planet.axes.x),-north.dot(planet.axes.y)).normalized()
		if needle.is_zero_approx():
			needle = Vector2.UP
	var side := needle.orthogonal()
	draw_circle(hub, 31. * unit, Color("03101ee6"))
	draw_circle(hub, 30. * unit, Color("46869a"), false, 1.3 * unit, true)
	for i in 24:
		var axis := needle.rotated(i * TAU / 24.)
		draw_line(hub + axis * (24. if i % 6 == 0 else 27.) * unit, hub + axis * 30. * unit, Catalog.CYAN, unit, true)
	for sign_value in [-1., 1.]:
		draw_colored_polygon([hub + needle * 19. * unit * sign_value, hub + side * 5. * unit, hub - side * 5. * unit], Catalog.GOLD if sign_value > 0 else Color("578496"))
	draw_circle(hub, 2.4 * unit, Color.WHITE)


func _draw() -> void:
	if catalog == null:
		return
	points.clear()
	labels.clear()
	reserved.clear()
	if inspecting():
		_draw_planet()
		return
	var bounds := Rect2(Vector2.ZERO, size)
	var focal := _focal()
	reserved.append(Rect2(size.x - 78.*unit, 0, 78.*unit, 78.*unit))
	reserved.append(Rect2(0, size.y - 50.*unit, 135.*unit, 50.*unit))
	var inverse := eye.global_transform.affine_inverse()
	for entry in catalog.entries:
		if not _marked(entry):
			continue
		var local: Vector3 = inverse * entry.point
		if local.z >= -eye.near:
			continue
		var at := Vector2(local.x, -local.y) * (focal / -local.z) + get_viewport_rect().get_center() - global_position
		var pixel_radius: float = entry.radius * focal / -local.z
		var body: bool = entry.tab == 0
		var radius := pixel_radius if body or entry.tab >= 2 or entry.kind in ["city", "station"] else 7. * unit
		if not bounds.grow(radius).has_point(at):
			continue
		points.append({"entry": entry, "at": at, "radius": radius, "pixels": pixel_radius})
		if body or entry.kind in ["flagship", "station", "city"]:
			var reach := maxf(radius, 7. * unit)
			reserved.append(Rect2(at - Vector2.ONE * reach, Vector2.ONE * 2. * reach))
	_draw_route()
	# Plot the symbols first. Text goes on last, clear of the actual globes.
	var candidates := []
	for item in points:
		var entry: Dictionary = item.entry
		var at: Vector2 = item.at
		var body: bool = entry.tab == 0
		var radius: float = item.radius
		var pixel_radius: float = item.pixels
		var active := is_same(entry, selected)
		var tint: Color = entry.tint
		var highlighted := filtering and matches.has(entry.number)
		if entry.kind in ["node", "asteroid"]:
			if highlighted and not active:
				draw_circle(at, maxf(3.5 * unit, radius + unit), Catalog.GOLD, false, 1.5 * unit, true)
			if pixel_radius < 3. * unit:
				draw_circle(at, clampf(pixel_radius, .95 * unit, 2. * unit), Color(tint, .74))
			if not active and not (highlighted and matches.size() < 15):
				continue
		elif (not body and pixel_radius < 14. * unit) or (entry.tab == 1 and entry.kind not in ["city", "station"]):
			_symbol(at, entry, tint)
		if active or body or entry.kind == "flagship":
			var r := maxf(radius + 4. * unit, 9. * unit)
			for i in 4:
				draw_arc(at, r, i * PI/2. + .42, i * PI/2. + 1.15, 18, Color(tint, .84), 1.6 * unit, true)
		if not show_names:
			continue
		if not route.is_empty() and not (active or entry.kind == "flagship"):
			continue
		if active or (highlighted and matches.size() < 15) or (entry.kind != "moon" and entry.tab <= 1) or entry.kind == "flagship" or span < 8500.:
			if not active and not body and route.is_empty() and span > 8500. and minf(size.x, size.y) < 360. * unit:
				continue
			if selected.is_empty() or active or not route.is_empty() or span > 8000. or entry.tab == 0:
				candidates.append(item)
	for item in candidates:
		_label(item.entry, item.at, item.radius, bounds)
	_instruments()
	draw_rect(bounds, Color("31526b"), false, 1.5)


func _symbol(at: Vector2, entry: Dictionary, tint: Color) -> void:
	var r := (6. if entry.tab == 1 else 4.) * unit
	if entry.tab == 2:
		var ahead := Eye.world(Vector2.from_angle(float(entry.source.get("rot", 0.))))
		var projected: Vector3 = eye.global_basis.inverse() * ahead
		var dir := Vector2(projected.x, -projected.y).normalized()
		if dir.is_zero_approx():
			dir = Vector2.UP
		draw_colored_polygon([at + dir * r * 1.6, at - dir * r + dir.orthogonal() * r, at - dir * r - dir.orthogonal() * r], tint)
	else:
		var x := Vector2.RIGHT * r
		var y := Vector2.DOWN * r
		draw_polyline([at-y, at+x, at+y, at-x, at-y], tint, 2. * unit, true)


func _label(entry: Dictionary, at: Vector2, radius: float, bounds: Rect2) -> void:
	var font: Font = ThemeKit.CONSOLE
	var short := size.y < 360. * unit
	var px := roundi((16 if short else 18 if entry.tab == 0 else 15) * unit)
	var title := str(entry.title).to_upper()
	var box := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px) + Vector2(14, 5) * unit
	for dir in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		var offset: Vector2 = dir * (box * .5 + Vector2.ONE * (radius + unit * 9.))
		var rect := Rect2((at + offset - box * .5).round(), box)
		if not bounds.encloses(rect) or reserved.any(func(other): return other.intersects(rect)):
			continue
		if labels.any(func(other): return other.rect.grow(3).intersects(rect)):
			continue
		labels.append({"rect": rect, "entry": entry})
		draw_rect(rect, Color("03101eee"))
		draw_rect(Rect2(rect.position, Vector2(2. * unit, box.y)), entry.tint)
		draw_string(font, rect.position + Vector2(7. * unit, font.get_ascent(px) + 2. * unit), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, entry.tint)
		break
