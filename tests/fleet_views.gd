extends SceneTree

## Check the actual menu after Godot resolves the wrapped labels' minimum sizes.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _has_button(node: Node, caption: String) -> bool:
	if node is Button and str(node.text) == caption:
		return true
	for child in node.get_children():
		if _has_button(child, caption):
			return true
	return false


func _settle() -> void:
	for i in 5:
		await process_frame


func _tap(control: Control) -> void:
	var pos := root.get_screen_transform() * control.get_global_rect().get_center()
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = pos
		mouse.global_position = pos
		mouse.pressed = down
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(mouse)
		await _settle()

func _touch(control: Control, point := Vector2.INF) -> void:
	var pos := root.get_screen_transform() * (control.get_global_rect().get_center() if point == Vector2.INF else point)
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = pos
		touch.pressed = pressed
		Input.parse_input_event(touch)
		await _settle()


func _keyboard(menu, fields: Array) -> void:
	var dock = menu.dock
	var rest: Vector2 = dock.body.position
	var height: float = dock.size.y
	for window in [Vector2(0,.555),Vector2(.14,.57),Vector2(0,.32)]:
		var bounds: Vector2 = window*height
		for field in fields:
			field.grab_focus()
			dock.avoid_keyboard(field,bounds)
			var frame: Rect2 = field.get_global_rect()
			_check(frame.position.y >= bounds.x and frame.end.y < bounds.y,"Covered input "+field.placeholder_text)
			_check(dock.origin == dock.body.position,"Field labels must follow the form")
		# The keyboard can disappear without a blur event.
		dock.avoid_keyboard(fields.back(),Vector2(0,height))
		_check(dock.body.position == rest and not dock.keyboard_open,"Keyboard left the form raised")
	fields.back().release_focus()


func _departure(menu) -> void:
	var online = root.get_node("Online")
	var initial_size := root.size
	var initial_ship: String = menu.stage.featured
	# Keep the requests in the local queue and supply sample responses.
	online.busy = true
	for size in [Vector2i(360, 740), Vector2i(412, 915), Vector2i(844, 390), Vector2i(1280, 720)]:
		root.size = size
		ScreenKit.pinned = "touch" if size.x < 900 else "desk"
		menu._show_login()
		await _settle()
		_check(menu.login_plate.get_global_rect().encloses(menu.sign_in_button.get_global_rect()),"Sign in visible at %s" % size)
		_keyboard(menu,[menu.email_edit,menu.password_edit])
		menu._begin_create()
		await _settle()
		_keyboard(menu,[menu.email_edit,menu.password_edit,menu.confirm_edit])
		for field in [menu.email_edit, menu.password_edit, menu.confirm_edit, menu.create_button, menu.login_back]:
			_check(field.is_visible_in_tree() and root.get_visible_rect().encloses(field.get_global_rect()), "Form control at %s" % size)
		_check(not menu.create_button.get_global_rect().intersects(menu.login_back.get_global_rect()), "Account actions clear")
		menu._login_back()
		menu._show_ships()
		menu._fill_ships(true, {"motherships":[]})
		_check(menu.commission.visible and not menu.fly.visible, "First ship uses commission")
		var fleet := []
		for i in 8:
			fleet.append({"id":"s%d"%i,"class_id":"anvil" if i == 1 else "kestrel","name":"Pilot ship %d"%i})
		menu._fill_ships(true, {"motherships":fleet})
		await _settle()
		_check(not menu.commission.visible and menu.ships_list.get_child_count() == 8, "All eight ships reachable")
		_check(root.get_visible_rect().encloses(menu.sign_out.get_global_rect()), "Sign out on screen")
		var scroll := menu.ships_list.get_parent() as ScrollContainer
		scroll.ensure_control_visible(menu.ships_list.get_child(7))
		await _settle()
		_check(scroll.scroll_vertical > 0,"Scroll to eighth ship")
		scroll.scroll_vertical = 0
		await _settle()
		await _tap(menu.ships_list.get_child(1))
		_check(menu.selected_id == "s1" and menu.dock.hull.id == "anvil" and menu.ships_box.visible, "Preview without entering a world")
		await _tap(menu.fly)
		_check(menu.worlds_box.visible and menu.chosen_ship == "s1","Fly selects the previewed ID")
		menu._fill_worlds(true, {"worlds":[{"id":"one","name":"World 1","status":"offline"}, {"id":"two","name":"World 2","status":"available"}]})
		await _settle()
		_check(menu.worlds_list.get_child(0).disabled and not menu.worlds_list.get_child(1).disabled,"Respect world availability")
		await _tap(menu.worlds_list.get_child(1))
		var request: Dictionary = online._queue.back()
		_check(request.path == "/api/worlds/two/enter" and request.body.get("mothership_id") == "s1","Correct ship and destination at %s" % size)
		_check(menu.stage.featured == initial_ship, "Duel ship unchanged")
		online._queue.clear()
	online.busy = false
	online.mothership_id = ""
	ScreenKit.pinned = ""
	root.size = initial_size
	menu._show_root()
	await _settle()


func _check_flight(view, sim) -> void:
	var cam = view.cam
	var stage = view.stage
	_check(root.get_camera_3d() == cam, "The helm must use the live 3D eye")
	_check(cam.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(cam.fov, 50), "Perspective FOV")
	_check(cam.mode == "orbit" and is_equal_approx(cam.rotation.x, -0.74), "Published orbit pitch")
	var keel = stage.fleet[sim.player.id].obj
	_check(keel.mesh.get_surface_count() > 1, "Expected a modeled hull with multiple paints")
	var center := root.get_visible_rect().get_center()
	_check(cam.unproject_position(keel.position).distance_to(center) < 1, "Orbit must centre on keel")
	var dock = cam.unproject_position(stage.station.position)
	_check(sim.point_at(cam.pick(dock, stage.targets)).get("kind") == "latch", "Projected dock selection")
	var cycle := InputEventKey.new()
	cycle.keycode = KEY_QUOTELEFT
	cycle.pressed = true
	for mode in ["chase", "tactical", "orbit"]:
		view._unhandled_input(cycle)
		await _settle()
		_check(cam.mode == mode, "Backtick must switch to " + mode)
		var screen = cam.unproject_position(keel.position)
		_check(cam.pick(screen, stage.targets).is_equal_approx(sim.player.pos), "Keel selection in " + mode)
		if mode == "chase":
			_check(is_equal_approx(cam.rotation.x, -0.36), "Published chase pitch")
			var facing := Vector2(-cam.basis.z.x, -cam.basis.z.z).normalized()
			_check(facing.dot(Vector2.from_angle(sim.player.rot)) > 0.999, "Chase must face along bow")
			_check(screen.y > center.y, "Chase must leave space ahead of the ship")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.relative = Vector2(40, -30)
	view._unhandled_input(drag)
	await _settle()
	_check(is_equal_approx(cam.rotation.y, -0.3) and is_equal_approx(cam.rotation.x, -0.56), "Orbit drag")
	var picked_ore := false
	for id in stage.fields:
		var node := PlasmaHarvest.by_id(sim, id)
		if node.kind != "meteor":
			continue
		var screen = cam.unproject_position(stage.fields[id].position)
		if root.get_visible_rect().has_point(screen) and cam.pick(screen, stage.targets) == node.pos:
			picked_ore = true
			break
	_check(picked_ore, "No visible ore could be picked after orbiting")


func _commission(menu) -> void:
	var online = root.get_node("Online")
	var picker = menu.select_box
	var initial_size := root.size
	online.token = "test-token"
	online.busy = true
	var final := 0
	for size in [Vector2i(360,714), Vector2i(412,915), Vector2i(844,390), Vector2i(1280,720)]:
		root.size = size
		ScreenKit.pinned = "touch" if size.x < 900 else "desk"
		menu._show_ships()
		online._queue.clear()
		menu._fill_ships(true, {"motherships":[]})
		await _settle()
		await _tap(menu.commission)
		_check(picker.is_visible_in_tree(), "Cannot open commission screen at %s" % size)
		for action in picker.buttons + [picker.confirm, picker.back]:
			_check(root.get_visible_rect().encloses(action.get_global_rect()), "Clipped %s at %s" % [action.text, size])
		for i in [1,2,0,2,final]:
			var button: Button = picker.buttons[i]
			var id: String = menu.Yard.HULLS[i]
			var hull: Dictionary = root.get_node("Game").defs.ships[id]
			var pos: Vector3 = menu.stage.hulls[id].root.global_position
			var point: Vector2 = menu.stage.camera.unproject_position(pos) / menu.stage_view.get_visible_rect().size * picker.size
			_check(button.get_global_rect().has_point(point), "Misaligned model for %s at %s" % [id,size])
			if size.x >= 900:
				await _tap(button)
			else:
				await _touch(button,point)
			_check(button.button_pressed and picker.selected == id, "Could not select %s at %s" % [id,size])
			_check(picker.art == Silhouette.portrait(id) and picker.confirm.text == "Commission " + hull.callsign, "Wrong preview for " + id)
			_check(picker.stats.yaw_deg == Fit.stats(root.get_node("Game").defs, {"class_id":id,"modules":[]}).yaw_deg,"Wrong stats for " + id)
			_check(online._queue.is_empty(), "Preview must never create a ship")
		var chosen: String = menu.Yard.HULLS[final]
		await _touch(picker.confirm)
		await _touch(picker.confirm)
		_check(picker.pending and online._queue.size() == 1, "Commission exactly once at %s" % size)
		if not online._queue.is_empty():
			var job: Dictionary = online._queue.pop_front()
			_check(job.method == "POST" and job.path == "/api/motherships" and job.body.class_id == chosen, "Wrong class sent")
		if final == 1:
			menu._on_online("/api/motherships",false,{"error":"Try again"})
			_check(not picker.pending and picker.selected == chosen and not picker.confirm.disabled, "Keep selection for retry")
			await _touch(picker.confirm)
			online._queue.clear()
		var built := {"id":"built","class_id":chosen}
		menu._on_online("/api/motherships",true,{"mothership":built})
		_check(menu.ships_box.visible and online._queue.size() == 1 and online._queue[0].method == "GET","Refresh after commission")
		online._queue.clear()
		menu._on_online("/api/motherships",true,{"motherships":[{"id":"old","class_id":"vesper"},built]})
		await _settle()
		_check(menu.selected_id == "built" and menu.selected_class == chosen, "Select newly commissioned ship")
		final = (final+1)%3
	online.busy = false
	online.token = ""
	root.size = initial_size
	ScreenKit.pinned = ""
	await _settle()


func _run() -> void:
	# Some headless drivers start with a 64px window, triggering phone scaling.
	if DisplayServer.get_name() == "headless" and root.size.x < 128:
		root.size = Vector2i(1280, 720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	var menu = main.menu
	var defs: Dictionary = root.get_node("Game").defs
	for id in ["vesper", "anvil", "kestrel"]:
		menu.preview.get_child(2).pressed.emit()
		await _settle()
		_check(menu.stage.featured == id, "Wrong featured mothership: " + id)
		_check(menu.preview_label.text.contains(str(defs.ships[id].callsign).to_upper()), "Wrong preview label")
		_check(menu.preview_stats.text.contains("HULL  %d" % int(defs.ships[id].hp)), "Preview armor matches the selected starter")
		var hull = menu.stage.hulls[id].hull
		_check(hull.get_surface_override_material(0) is ShaderMaterial, "Missing hull finish: " + id)
	menu._show_login()
	menu._set_create_mode(true)
	await _settle()
	_check(menu.confirm_edit.visible and menu.create_button.visible, "Account form missing")
	_check(root.get_visible_rect().encloses(menu.login_plate.get_global_rect()), "Account form clipped")
	menu._login_back()
	menu._login_back()
	await _departure(menu)
	menu._show_register()
	await _settle()
	var register = menu.register
	_check(root.get_visible_rect().encloses(register.get_global_rect()), "Fleet register clipped")
	for id in defs.ships.keys() + defs.craft.keys():
		_check(register.buttons.has(id), "No register entry for " + id)
		if not register.buttons.has(id):
			continue
		register.buttons[id].pressed.emit()
		await process_frame
		_check(register.plate.image == Silhouette.portrait(id), "Wrong portrait for " + id)
		register.toggle.pressed.emit()
		await process_frame
		_check(register.plate.image == Silhouette.texture(id), "Wrong top view for " + id)
		register.toggle.pressed.emit()
		if Silhouette.TRAFFIC.has(id):
			for i in Silhouette.TRAFFIC[id].size():
				var art: String = Silhouette.TRAFFIC[id][i]
				_check(register.plate.image == Silhouette.portrait(art), "Wrong individual portrait: " + art)
				register.toggle.pressed.emit()
				_check(register.plate.image == Silhouette.texture(art), "Wrong overhead hull: " + art)
				register.toggle.pressed.emit()
				register.next_hull.pressed.emit()
			_check(register.variant == 0, "Hull selector must wrap")
	register.closed.emit()
	_check(menu.root_box.visible and not register.visible, "Back must return to the menu")
	_check(_has_button(menu.root_box, "Reach chart") and menu.chart != null, "Reach chart is on the menu")
	await _commission(menu)
	menu.start_game.emit("kestrel")
	var game = root.get_node("Game")
	game.paused = true
	var sim = game.sim
	await _settle()
	await _check_flight(main.sector, sim)
	var hulls := {}
	for actor in sim.actors:
		var hull := Silhouette.hull_of(actor)
		_check(not hulls.has(hull), "Duplicate traffic render: " + hull)
		hulls[hull] = true
	for offset in [Vector2.ZERO, Vector2(-49, -39), Vector2(82, 20), Vector2(-45, 58)]:
		_check(sim.point_at(sim.pocket_pos + offset).get("kind") == "latch", "Unreachable Latch dock")
	for id in defs.harvest.prices.keys() + ["reach", "latch", "ash_lamp", "rings", "moon", "lamp_moth", "cinder_newt", "rime_hare"]:
		_check(SectorArt.texture(id) != null, "Missing sector render: " + id)
	for id in defs.harvest.materials:
		_check(main.sector.stage.model(id) != null, "Missing chartable deposit: " + id)
	var cache := PlasmaHarvest.by_id(sim, "lamp_cache")
	_check(not cache.is_empty() and cache.visual.ore[0].mat == "lamp_lichen", "Lamp cache needs visible lichen")
	for planet in sim.planets:
		_check(SectorArt.texture(planet.id) != null, "Missing planet: " + str(planet.id))
	for node in sim.nodes:
		if node.kind != "derelict":
			_check(SectorArt.texture(node.visual.image) != null, "Missing node: " + str(node.id))
	if failures == 0:
		print("FLEET VIEWS PASS")
	quit(failures)
