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
	atlas._browse(3)
	atlas.search.text = "The Slat"
	atlas.search.text_changed.emit(atlas.search.text)
	check(atlas._group().size() == sim.asteroids.size(), "Belt search")
	atlas._inspect(atlas._group().back())
	check(map.selected.kind == "asteroid" and atlas.page > 0, "Filtered index pages")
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
		var mire: Dictionary = atlas.catalog.groups[0].filter(func(e): return e.title == "Mire").front()
		atlas._inspect(mire)
		await process_frame
		await process_frame
		check(sim.helm.course.is_empty(), "Inspecting a planet started navigation")
		atlas.rows.get_child(3).pressed.emit()
		check(hud.compass == null and sim.helm.course.get("id") == "mire", "Planet course handoff")
		sim.helm.course = {}
		sim.player.pos = sim.planet("cinder").pos + Vector2(1500,0)
		await process_frame
		hud._open_compass()
		atlas = hud.compass
		atlas._inspect(atlas.catalog.groups[0].front())
		atlas.rows.get_child(3).pressed.emit()
		check(game.mode == "surface" and main.expedition != null and hud.compass == null, "Landing map handoff")
		if main.expedition != null:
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
