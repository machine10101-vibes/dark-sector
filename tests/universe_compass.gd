extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func click(point: Vector2, finger := false) -> void:
	for down in [true, false]:
		var event: InputEvent
		if finger:
			event = InputEventScreenTouch.new()
			event.index = 0
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event, true)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	main.menu._choose("vesper")
	for i in 5:
		await process_frame
	var game = root.get_node("Game")
	var sim = game.sim
	var hud = main.hud
	var sector = main.sector
	var zoom: float = game.zoom
	var scans: Dictionary = sim.scans.duplicate(true)
	var clock: float = sim.time
	var slots: Array = hud.cluster.slots.filter(func(slot): return slot.action == "compass")
	check(not slots.is_empty(), "Missing helm compass button")
	if slots.is_empty():
		quit(1)
		return
	click(hud.cluster.global_position + slots.front().rect.get_center(), ScreenKit.wants_touch())
	for i in 4:
		await process_frame
	var atlas = hud.compass
	check(atlas != null and game.paused and sector.mapping, "Compass did not hold the helm")
	if atlas == null:
		quit(1)
		return
	var map = atlas.chart
	var catalog = atlas.catalog
	print("Compass entries ", catalog.entries.size(), " labels ", map.labels.size(), " projected ", map.points.size(), " area ", map.size)
	check(map.eye.current and map.selected.is_empty(), "Compass must start on the full system")
	check(map.points.size() == catalog.entries.size(), "Overview omitted an object")
	check(catalog.groups[3].size() == sim.nodes.size() + sim.wrecks.size() + sim.asteroids.size(), "Salvage coverage")
	for query in ["Glass dunes","Blue resin","Aurora quartz","Bog mantis","Ash newt","Frost pelt"]:
		atlas.search.text = query
		atlas.search.text_changed.emit(query)
		var worlds: Array = atlas._group()
		check(worlds.size() == 1 and worlds[0].kind == "planet","World search "+query)
		check(map.filtering and map.matches.size() == 1,"World highlight "+query)
	atlas._overview()
	await process_frame
	for entry in catalog.entries:
		var facts: Array = catalog.facts(entry)
		check(not facts.is_empty(), "Missing data for " + entry.title)
	for entry in catalog.groups[0]:
		var point: Vector2 = map.eye.unproject_position(entry.point) - map.global_position
		print(entry.title, " at ", point, " / ", map.size)
		check(Rect2(Vector2.ZERO, map.size).has_point(point), "Off chart " + entry.title)
		if entry.kind == "moon":
			continue
		click(point + map.global_position, ScreenKit.wants_touch())
		check(is_same(map.selected, entry), "Picking failed for " + entry.title)
		await process_frame
		await process_frame
		check(map.eye.unproject_position(entry.point).distance_to(map.get_global_rect().get_center()) < 2., "Off-centre detail")
		if entry.kind == "planet":
			check(sector.stage.planets[entry.source.id].visible, "Hidden globe")
			var viewer = map.planet
			check(map.inspecting() and viewer.atlas.site == entry.source.id, "Wrong planet viewer")
			var middle: Vector2 = map.size*.5
			var r: float = viewer.atlas.radius/viewer.metres_per_pixel()
			var at := middle + Vector2(.45,-.32)*r
			var expected := Vector3(.45,.32,sqrt(1.-.45*.45-.32*.32))
			click(map.global_position+at,ScreenKit.wants_touch())
			check(viewer.normal().distance_to(expected)<.001,"Off-center surface pick")
			map._pointer(0,middle,true)
			map._drag(0,middle+Vector2(.25*r,0))
			map._pointer(0,middle+Vector2(.25*r,0),false)
			check(viewer.normal().distance_to(expected)>.15,"Surface drag did not rotate")
			var pin: Vector2 = viewer.pin()
			atlas.tools[2].pressed.emit()
			await process_frame
			await process_frame
			check(viewer.relief.visible and viewer.relief.ground.mesh != null,"Missing 3D terrain")
			check(viewer.pin().distance_to(pin)<.001,"Terrain jump moved the cursor")
			check(viewer.relief.cover.size()==9,"Habitat meshes missing")
			map.zoom(.01)
			check(viewer.span==12.,"Fine zoom limit")
			map._pointer(1,middle,true)
			map._drag(1,middle+Vector2(90,45))
			map._pointer(1,middle+Vector2(90,45),false)
			var moved_pin: Vector2 = viewer.pin()
			check(moved_pin!=pin,"Ground drag did not move")
			atlas.preview.pressed.emit()
			check(not map.inspecting(),"Route covered by viewer")
			atlas.preview.pressed.emit()
			check(map.inspecting() and viewer.pin()==moved_pin and viewer.span==12.,"Route lost pin")
			atlas.tools[2].pressed.emit()
			check(viewer.pin().distance_to(moved_pin)<.001,"Zooming out lost pin")
		atlas._overview()
		await process_frame
		await process_frame
	# At ship scale the Latch and the flagship overlap. Resolve the group
	# without locking or starting a course.
	var home: Vector2 = map.eye.unproject_position(catalog.ship.point)
	click(home, ScreenKit.wants_touch())
	check(atlas.cluster.has(catalog.ship) and atlas.cluster.size() >= 2, "Overlapping contact picker")
	var nearby: Array = atlas.cluster
	atlas._inspect(catalog.ship)
	key(KEY_BACKSPACE)
	check(is_same(atlas.cluster, nearby), "Back lost the nearby contacts")
	atlas._clear_crowd()
	atlas.switches[2].button_pressed = false
	atlas.switches[4].button_pressed = false
	await process_frame
	await process_frame
	check(map.points.all(func(point): return point.entry.tab != 3), "Hidden resources still pickable")
	check(not map.guides.visible, "Orbit switch did not update")
	atlas._overview()
	atlas.expand.pressed.emit()
	await process_frame
	await process_frame
	check(not atlas.ledger.visible and map.size.x == atlas.size.x, "Map only layout")
	click(map.global_position + Vector2(map.size.x - 43. * map.unit, 43. * map.unit))
	check(is_equal_approx(map.pitch, PI / 2.) and map.yaw == 0., "North-up reset")
	atlas.expand.pressed.emit()
	atlas._overview()
	await process_frame
	await process_frame
	var basis: Basis = map.eye.global_basis
	map._pointer(0, Vector2(100, 150), true)
	map._drag(0, Vector2(185, 200))
	await process_frame
	await process_frame
	check(not basis.is_equal_approx(map.eye.global_basis), "Touch orbit did not move")
	map._pointer(1, Vector2(280, 200), true)
	map._drag(1, Vector2(400, 200))
	check(map.span < map.home_span and map.center != Vector3.ZERO, "Pinch and two-finger pan")
	map._pointer(1, Vector2(400, 200), false)
	map._pointer(0, Vector2(185, 200), false)
	check(map.selected.is_empty(), "Drag selected a target")
	var view: Dictionary = map._snapshot()
	atlas._inspect(catalog.groups[0].front())
	key(KEY_RIGHT)
	check(map.selected.title == "Mire", "Next object")
	var close_up: Dictionary = map._snapshot()
	atlas.preview.pressed.emit()
	await process_frame
	await process_frame
	check(map.route.size() >= 2 and sim.helm.course.is_empty(), "Preview changed flight")
	for point in map.route:
		check(map.get_global_rect().has_point(map.eye.unproject_position(point)), "Route outside map")
	atlas.preview.pressed.emit()
	check(map._snapshot() == close_up, "Route did not return to close-up")
	key(KEY_BACKSPACE)
	check(map._snapshot() == view, "Index did not restore pan, zoom and orbit")
	atlas._browse(3)
	atlas.search.text = "The Slat"
	atlas.search.text_changed.emit(atlas.search.text)
	check(atlas._group().size() == sim.asteroids.size(), "Belt search")
	check(map.filtering and map.matches.size() == sim.asteroids.size(), "Search highlights")
	atlas._inspect(atlas._group().back())
	check(map.selected.kind == "asteroid" and atlas.page > 0, "Filtered index pages")
	key(KEY_BACKSPACE)
	check(atlas.search.text == "The Slat" and map.filtering and atlas.page == 0, "Filtered index restoration")
	atlas._overview()
	check(atlas.tab == 0 and atlas.search.text.is_empty(), "Search did not reset")
	atlas._inspect(catalog.ship)
	await process_frame
	await process_frame
	check(is_same(map.selected, catalog.ship), "Ship focus failed")
	check(sim.scans == scans and sim.time == clock, "Map changed survey progress or simulation time")
	click(atlas.back.get_global_rect().get_center())
	await process_frame
	check(not game.paused and not sector.mapping and sector.cam.current and game.zoom == zoom and hud.root.visible, "Flight did not resume")
	check(hud.compass == null, "Compass stayed open")
	key(KEY_M)
	await process_frame
	await process_frame
	check(hud.compass != null and hud.compass.chart.selected.is_empty(), "Keyboard reopen")
	if hud.compass != null:
		atlas = hud.compass
		var node: Dictionary = atlas.catalog.groups[3].filter(func(e): return e.kind == "node" and e.distance > 2000.).front()
		atlas._inspect(node)
		atlas.action.pressed.emit()
		check(hud.compass == null and sim.helm.course.get("id") == node.source.id, "Resource course handoff")
		sim.helm.course = {}
		hud._open_compass()
		atlas = hud.compass
		var mire: Dictionary = atlas.catalog.groups[0].filter(func(e): return e.title == "Mire").front()
		atlas._inspect(mire)
		await process_frame
		await process_frame
		check(sim.helm.course.is_empty(), "Inspecting a planet started navigation")
		atlas.action.pressed.emit()
		check(hud.compass == null and sim.helm.course.get("id") == "mire", "Planet course handoff")
		sim.helm.course = {}
		sim.player.pos = sim.planet("cinder").pos + Vector2(1500,0)
		await process_frame
		hud._open_compass()
		atlas = hud.compass
		atlas._inspect(atlas.catalog.groups[0].front())
		atlas.chart.planet.select_point(atlas.chart.size*Vector2(.59,.52))
		var selected_pin: Vector2 = atlas.chart.planet.pin()
		atlas.action.pressed.emit()
		check(game.mode == "surface" and main.expedition != null and hud.compass == null, "Landing map handoff")
		if main.expedition != null:
			check(selected_pin!=Vector2.ZERO and main.expedition.pin==selected_pin,"Landing pin handoff")
			main._leave_surface()
		await process_frame
		await process_frame
		key(KEY_M)
		await process_frame
		key(KEY_ESCAPE)
		check(game.mode == "sector" and not game.paused and not sector.mapping, "Escape did not restore flight")
	await process_frame
	print("COMPASS ", "PASS" if failures == 0 else "FAIL")
	quit(failures)
