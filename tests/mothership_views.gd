extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _settle(capture := "") -> void:
	for i in 4:
		await process_frame
	if capture != "" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/" + capture + ".png")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	main.menu._choose("kestrel")
	var game = root.get_node("Game")
	var sim: SectorSim = game.sim
	var hud = main.hud
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	root.push_input(key)
	game.paused = true
	await _settle("boss_board")
	var board = hud.boss_board
	check(board.is_visible_in_tree() and board.rows.size() == 10, "M opens all ten ranks")
	check(root.get_visible_rect().encloses(hud.panel.get_global_rect()), "Board fits the viewport")
	check(hud.panel_scroll.get_v_scroll_bar().visible, "Can scroll to the last boss")
	var view = main.sector
	var stage = view.stage
	game.zoom = 0.33
	for row in board.rows:
		var boss: Dictionary = row.boss
		sim.player.pos = boss.home + Vector2(0, 360)
		sim.player.rot = -PI / 2
		sim.tick(0.05, {})
		await process_frame
		view.cam.follow(sim.player, game.zoom, 0.0)
		stage.sync(sim, view.cam)
		check(stage.fleet.has(boss.id) and stage.fleet[boss.id].obj.visible, "Missing " + boss.name)
		var screen: Vector2 = view.cam.unproject_position(stage.fleet[boss.id].obj.position)
		check(view.cam.pick(screen, stage.targets) == boss.pos, "Projected boss lock: " + boss.name)
	var last: Dictionary = board.rows.back()
	last.button.pressed.emit()
	check(not hud.panel.visible and sim.focus.id == last.boss.id, "Board tracks Crown of Night")
	for i in 45:
		sim.tick(0.05, {})
	check(last.boss.ai.charge > 0, "Final boss is charging")
	await _settle("boss_charge")
	for i in 28:
		sim.tick(0.05, {})
	await _settle("boss_salvo")
	sim.damage_unit(last.boss, 5000, sim.player.id)
	await _settle()
	var wreck: Dictionary = sim.wrecks[0]
	check(stage.fleet[wreck.id].obj.visible and not stage.fleet[last.boss.id].obj.visible, "Ship becomes wreck")
	hud._open("bosses")
	board.rows.back().button.pressed.emit()
	check(sim.focus.id == wreck.id, "Can track remaining loot")
	var first: Dictionary = board.rows.front().boss
	sim.player.pos = first.pos + Vector2(0, 300)
	sim.lock_actor(first.id)
	for frame in 150:
		sim.tick(0.05, {"fire": true})
		if not first.alive:
			break
	check(not first.alive, "Rust Matron falls to the Kestrel")
	for frame in 25:
		if sim.player.pos.distance_to(first.pos) < 310:
			break
		sim.tick(0.05, {"thrust": 1.0})
	await _settle()
	var pixel: Vector2 = view.cam.unproject_position(stage.fleet[sim.wrecks.back().id].obj.position)
	sim.tick(0.05, {"world_click": [view.cam.pick(pixel, stage.targets), "use"]})
	check(sim.player.modules.has("rust_heart") and sim.player.cargo.has("iron"), "Loot a projected wreck")
	hud._open("bosses")
	await _settle()
	check(board.rows.front().button.disabled, "Empty caches are marked recovered")
	if main.tones.player != null and main.tones.player.playing:
		await main.tones.player.finished
	if not failures:
		print("MOTHERSHIP VIEWS PASS")
	quit(failures)
