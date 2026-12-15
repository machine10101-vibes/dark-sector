extends SceneTree

## Check the actual menu after Godot resolves the wrapped labels' minimum sizes.
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _settle() -> void:
	for i in 5:
		await process_frame


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	var menu = main.menu
	var defs: Dictionary = root.get_node("Game").defs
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
	menu._show_select()
	await _settle()
	_check(root.get_visible_rect().encloses(menu.select_box.get_global_rect()), "Keel selector clipped")
	menu.start_game.emit("kestrel")
	var game = root.get_node("Game")
	game.paused = true
	var sim = game.sim
	var hulls := {}
	for actor in sim.actors:
		var hull := Silhouette.hull_of(actor)
		_check(not hulls.has(hull), "Duplicate traffic render: " + hull)
		hulls[hull] = true
	for offset in [Vector2.ZERO, Vector2(-49, -39), Vector2(82, 20), Vector2(-45, 58)]:
		_check(sim.point_at(sim.pocket_pos + offset).get("kind") == "latch", "Unreachable Latch dock")
	for id in defs.harvest.prices.keys() + ["reach", "latch", "ash_lamp", "rings", "moon"]:
		_check(SectorArt.texture(id) != null, "Missing sector render: " + id)
	for planet in sim.planets:
		_check(SectorArt.texture(planet.id) != null, "Missing planet: " + str(planet.id))
	for node in sim.nodes:
		if node.kind != "derelict":
			_check(SectorArt.texture(node.visual.image) != null, "Missing node: " + str(node.id))
	if failures == 0:
		print("FLEET VIEWS PASS")
	quit(failures)
