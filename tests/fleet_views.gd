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
	menu._show_select()
	await _settle()
	_check(root.get_visible_rect().encloses(menu.select_box.get_global_rect()), "Keel selector clipped")
	if menu.select_row.columns == 3:
		_check(menu.select_scroll.size.y >= menu.select_row.size.y, "Commissioning actions clipped")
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
