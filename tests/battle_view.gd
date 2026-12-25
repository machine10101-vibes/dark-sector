extends SceneTree

var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
		push_error(label)


func click(at: Vector2, down: bool, touch := false) -> void:
	if touch:
		var finger := InputEventScreenTouch.new()
		finger.position = at
		finger.index = 1
		finger.pressed = down
		root.push_input(finger, true)
	else:
		var mouse := InputEventMouseButton.new()
		mouse.position = at
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)


func tap(at: Vector2, touch := false) -> void:
	click(at, true, touch)
	click(at, false, touch)


func _run() -> void:
	if DisplayServer.get_name() == "headless" and root.size.x < 128:
		root.size = Vector2i(1280, 720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.start_duel.emit()
	for i in 3:
		await process_frame
	var game = root.get_node("Game")
	var sim = game.sim
	var view = main.sector
	var hud = main.hud
	var bar = hud.battle
	var screen_bounds := root.get_visible_rect()
	for hull in [sim.player, sim.actors[0]]:
		var deck := Vector3(hull.pos.x, 0, hull.pos.y)
		var projected: Vector2 = view.cam.unproject_position(deck)
		check(screen_bounds.grow(-40).has_point(projected), "Both duel ships start inside the camera frame")
		check(view.cam.pick(projected, []).distance_to(hull.pos) < .1, "Targeting round-trips through the tilted camera")
	check(game.duel and bar.visible and not hud.cluster.visible, "Clean duel HUD")
	check(view.stage.arena_globe != null and view.stage.arena_globe.position.y < -3500., "Arena globe stays below the flight plane")
	check(view.stage.arena_ring.position.is_equal_approx(view.stage.arena_globe.position), "Rings follow the practice globe")
	var axis: Vector3 = view.stage.arena_globe.material_override.get_shader_parameter("ring_axis")
	check(axis.is_equal_approx(view.stage.arena_ring.basis.y.normalized()), "Arena ring shadow stays aligned")
	check(view.stage.distant.instance_count > 0 and sim.nodes.is_empty(), "Backdrop rocks do not create mineable deposits")
	check(sim.focus.hp == sim.focus.max_hp, "Lock uses the duelist's actual armor")
	check(game.write_save().begins_with("Duels"), "Practice cannot replace a save")
	for action in bar.slots:
		var area: Rect2 = bar.slots[action]
		check(Rect2(Vector2.ZERO, bar.size / bar.unit).encloses(area), "Visible: " + action)
		for other in bar.slots:
			check(action == other or not area.intersects(bar.slots[other]), "Separate buttons: " + action + " / " + other)
	tap(bar.slots.starfall.get_center() * bar.unit, true)
	check(view.director.weapon == "starfall", "Finger selects Starfall")
	var screen: Vector2 = bar.size * Vector2(.65,.42)
	var dest: Vector2 = view.cam.pick(screen, [])
	click(screen, true, true)
	check(view.director.pointer == 1 and sim.salvo.active.is_empty(), "Touch previews without firing")
	click(screen, false, true)
	await process_frame
	check(sim.salvo.active.size() == 1, "Release commits a single volley")
	if not sim.salvo.active.is_empty():
		check(sim.salvo.active.front().target.distance_to(dest) < .1, "Exact flight plane placement")
	tap(bar.slots.aegis.get_center() * bar.unit)
	tap(bar.slots.broadside.get_center() * bar.unit)
	tap(screen)
	await process_frame
	check(sim.salvo.shield > 0 and sim.salvo.remaining.broadside > 0, "Mouse can defend and place a second pattern")
	tap(bar.slots.arc.get_center() * bar.unit)
	click(screen, true)
	await process_frame
	check(view.director.charge > 0, "Holding charges Arc")
	hud._toggle_pause()
	await process_frame
	click(screen, false)
	hud._toggle_pause()
	await process_frame
	check(view.director.pointer == -2 and sim.salvo.remaining.arc == 0, "Pause cancels charge")
	var flak: Vector2 = bar.slots.flak.get_center() * bar.unit
	tap(flak, true)
	tap(flak, true)
	await process_frame
	check(view.director.weapon == "flak" and sim.salvo.remaining.flak == 0., "empty counter leaves manual Flak ready")
	sim.salvo._launch("starfall", sim.actors[0], sim.player.pos, true)
	tap(flak, true)
	await process_frame
	check(view.director.weapon == "pivot" and sim.salvo.flak_kills == 6, "second touch intercepts a volley")
	var last_eye: Transform3D = view.cam.global_transform
	sim.damage_unit(sim.actors[0], 1000, "agent:captain")
	await process_frame
	check(view.cam.global_transform.is_equal_approx(last_eye) and sim.projectiles.is_empty(), "Final shot holds the camera and ends combat")
	sim.time += 1.5
	await process_frame
	check(not hud.results.visible, "The blast has time to expose the wreck")
	sim.time += 1.3
	await process_frame
	check(hud.results.visible and game.paused, "Duel ends")
	check(screen_bounds.encloses(hud.results.get_global_rect()), "entire flight report on screen")
	for button in [hud.results.retry, hud.results.switch_mode, hud.results.leave]:
		check(button.is_visible_in_tree() and screen_bounds.encloses(button.get_global_rect()), "visible report action")
	check(hud.results.values[2] == "6", "report counts the intercepted volley")
	hud.results.switch_mode.pressed.emit()
	await process_frame
	check(not game.sim.gauntlet.is_empty() and not hud.results.visible, "flight report opens Gauntlet")
	main.start_duel()
	await process_frame
	check(hud.battle.visible and hud.hold_button.visible and game.sim.salvo.flak_kills == 0, "new fight restores controls and resets score")
	check(not hud.results.visible and game.sim.actors[0].alive and not game.paused, "Clean rematch")
	hud._menu()
	main.menu._choose("vesper")
	await process_frame
	check(not game.duel and not game.combat and hud.cluster.visible, "Normal campaign unaffected")
	check(view.stage.arena_globe == null, "Practice scenery stays out of the campaign")
	var stage = view.stage
	check(stage.sun.mesh is SphereMesh and is_equal_approx(stage.sun.mesh.radius, game.sim.defs.system.star.radius), "Ash Lamp matches the flight hazard")
	check(not stage.moon.get_node("Atmosphere").visible, "Airless moon has no cloud halo")
	var vellum = stage.planets.vellum
	var band = stage.ring_bands.vellum
	axis = vellum.material_override.get_shader_parameter("ring_axis")
	check(axis.is_equal_approx(band.basis.y.normalized()) and band.position == vellum.position, "Vellum ring plane and shadow")
	check(is_equal_approx(band.scale.x, vellum.mesh.radius), "Ring gaps use planetary radii")
	var tested_rock := false
	for node in game.sim.nodes:
		if node.kind != "meteor" or node.size < 34. or node.visual.ore.is_empty():
			continue
		var rock = stage._body(node)
		var count := 0
		for piece in rock.get_children():
			if piece.has_meta("cluster"):
				count += 1
				check(piece.position.length() > .25 and piece.position.length() < 1.4, "Mineral attached to impact relief")
			else:
				check(piece is MultiMeshInstance3D, "Only decorative chips lack ore metadata")
		check(count == node.visual.ore.size(), "Debris preserves all deposits")
		rock.free()
		tested_rock = true
		break
	check(tested_rock, "Campaign includes a large ore body")
	hud.combat_button.pressed.emit()
	await process_frame
	check(game.combat and bar.visible, "Campaign combat switch")
	hud.combat_button.pressed.emit()
	await process_frame
	check(not game.combat and hud.cluster.visible, "Return to instruments")
	print("BATTLE VIEW PASS" if not fails else "BATTLE VIEW FAIL: %d" % fails)
	quit(fails)
