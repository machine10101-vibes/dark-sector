extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func settle() -> void:
	for i in 3:
		await process_frame


func click(button: Control) -> void:
	var point := root.get_screen_transform() * button.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(event)
		await settle()


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var game = root.get_node("Game")
	for hull in ["kestrel","anvil","vesper"]:
		main._on_start(hull)
		await settle()
		var hud = main.hud
		var sim = game.sim
		sim.hold_npc = true
		sim.player.pos = sim.city_pos + Vector2(310,0)
		sim.player.cargo = {"iron":2,"copper":2,"gold":1}
		hud._open("city")
		await settle()
		await click(hud.spindle.upgrades)
		var dock = hud.dock
		if dock == null:
			push_error("Spindle did not open the upgrade bay")
			quit(1)
			return
		check(dock.world.camera.current and not main.sector.stage.visible, "Dock uses its own camera")
		check(dock.world.vessel.mesh == main.sector.stage.model(hull), "Wrong mothership")
		for viewport in [Vector2i(844,390),Vector2i(390,844),Vector2i(1280,720)]:
			root.size = viewport
			await settle()
			for group in dock.GROUPS:
				dock._expand(group)
				var rects := []
				for b in dock.get_children():
					if b is Button and b.visible:
						check(root.get_visible_rect().grow(1.).encloses(b.get_global_rect()), "Offscreen " + b.text)
						for frame in rects:
							check(not frame.intersects(b.get_global_rect()),"Overlap " + b.text)
						rects.append(b.get_global_rect())
		await click(dock.headers.Engines)
		check(dock.shapes.has("booster") and not dock.world.jets.is_empty(),"Engine preview missing")
		await click(dock.choices.grudge_relic)
		check(dock.confirm.disabled,"Locked relic was available")
		await click(dock.restore)
		check(dock.shapes.is_empty() and sim.player.modules.is_empty() and sim.player.cargo.iron == 2,"Preview spent stock")
		await click(dock.headers.Paint)
		await click(dock.choices.Ember)
		check(not sim.player.has("paint"),"Preview changed the live paint")
		await click(dock.confirm)
		var restored := SectorSim.new(game.defs)
		restored.from_dict(sim.to_dict())
		check(restored.player.get("paint") == "Ember","Lost paint on reload")
		var before: float = dock.world.yaw
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = Vector2(640,340)
		dock._gui_input(touch)
		var motion := InputEventScreenDrag.new()
		motion.position = Vector2(740,340)
		dock._gui_input(motion)
		check(before != dock.world.yaw and dock.reset_camera.visible,"Touch orbit did not move")
		touch.index = 1
		touch.position = Vector2(540,340)
		dock._gui_input(touch)
		motion.position = Vector2(800,340)
		dock._gui_input(motion)
		check(dock.world.zoom < 1., "Pinch did not zoom in")
		await click(dock.reset_camera)
		check(dock.world.yaw == before and dock.world.zoom == 1.,"View did not reset")
		await click(dock.headers.Weapons)
		await click(dock.choices.coil_cannon)
		check(dock.compare.gun.damage == dock.quote.gun.damage+8,"Incorrect weapon comparison")
		await click(dock.confirm)
		check(sim.player.modules == ["coil_cannon"] and sim.player.cargo.is_empty(),"Did not install exactly one cannon")
		check(dock.confirm.disabled,"Duplicate purchase enabled")
		dock._choose(sim.player.yard[0])
		await click(dock.confirm)
		check(sim.player.modules.size() == 2, "Included fitting missing")
		await click(dock.exit)
		check(hud.dock == null and main.sector.cam.current and main.sector.stage.visible and not main.sector.mapping, "Flight not restored")
		check(main.sector.stage.fleet[sim.player.id].paint == "Ember","Flight paint stale")
	if failures == 0:
		print("UPGRADE DOCK PASS")
	quit(failures)
