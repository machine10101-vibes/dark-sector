extends SceneTree

## Drive a disposable run with deterministic kills and real HUD input.
var main
var game
var sim
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func settle() -> void:
	for i in 4:
		await process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		event.physical_keycode = code
		Input.parse_input_event(event)
		await settle()


func kill(actor: Dictionary) -> void:
	actor.screen = 0.
	sim.damage_unit(actor, 999., sim.player.agent_id, "arc")
	Raiders.sweep(sim)
	Gauntlet.step(sim, .02)
	sim._track_focus()


func finish() -> void:
	for actor in sim.actors.duplicate():
		kill(actor)


func launch() -> void:
	check(Gauntlet.order(sim, "next"), "Can skip the remaining lull")
	Gauntlet.step(sim, .01)
	check(sim.gauntlet.state == "fight", "Next wave is live")


func layout() -> void:
	var hud = main.hud
	for screen in [Vector2i(844, 390), Vector2i(390, 844), Vector2i(1280, 720)]:
		ScreenKit.pinned = "desk" if screen.x > 1000 else "touch"
		root.size = screen
		await settle()
		var battle = hud.battle
		for action in ["next", "patch", "reserve"]:
			check(battle.commands.has(action), "Button missing at %s / %s" % [screen, action])
			if not battle.commands.has(action):
				continue
			var slot: Rect2 = battle.commands[action]
			var rect := Rect2(slot.position * battle.unit, slot.size * battle.unit)
			check(battle._has_point(rect.get_center()), "Button has a hit target")
			check(Rect2(Vector2.ZERO, battle.size).encloses(rect), "Button within viewport")
			for btn in [hud.full_button, hud.hold_button]:
				check(not btn.get_rect().intersects(rect), "Header clear at %s" % screen)
			for chip in hud.strip.chips:
				var other := Rect2(chip.rect.position * hud.strip.unit, chip.rect.size * hud.strip.unit)
				check(not other.intersects(rect), "Wing orders clear at %s / %s" % [screen, action])


func _run() -> void:
	ScreenKit.pinned = "desk"
	game = root.get_node("Game")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	main.start_gauntlet("kestrel")
	Engine.time_scale = 0.
	await settle()
	sim = game.sim
	var run: Dictionary = sim.gauntlet
	await key(KEY_N)
	Gauntlet.step(sim, .01)
	check(run.wave == 1 and run.state == "fight", "N launches wave one")
	if sim.actors.size() != 2:
		quit(1)
		return
	await key(KEY_B)
	check(run.pulse == 1, "An empty pulse costs nothing")
	var rival = sim.actors[0]
	rival.pos = sim.player.pos + Vector2.RIGHT * 550.
	rival.ai.charge = .75
	await key(KEY_E)
	check(run.pulse == 1, "Right strafe leaves EMP in reserve")
	await key(KEY_B)
	check(run.pulse == 0 and rival.ion > 1.9 and rival.ai.charge == 0., "EMP stops a charge")
	check(sim.actors[1].get("ion", 0.) == 0., "EMP respects range")
	kill(rival)
	check(sim.focus.get("id") == sim.actors[0].id, "Lock transfers after a kill")
	sim.player.hp = sim.player.max_hp * .28
	sim.player.fire_cd = 1.
	sim.player.breach = "PORT"
	sim.craft[0].hp = 1.
	sim.salvo.launch_seeker(sim, sim.actors[0], "keel", {})
	sim.projectiles.append({})
	sim.salvo.active.append({})
	finish()
	check(run.pulse == 1 and run.marks == [true], "Time objective gives one EMP")
	check(sim.salvo.seekers.is_empty() and sim.salvo.active.is_empty() and sim.projectiles.is_empty(), "Ceasefire")
	check(sim.craft[0].hp == 1. + sim.craft[0].max_hp * .5, "Survivor repairs")
	check(sim.player.fire_cd == 0. and not sim.player.has("breach"), "Refit resets the gun and breach")
	await layout()
	var hp: float = sim.player.hp
	await key(KEY_J)
	check(is_equal_approx(sim.player.hp, hp + sim.player.max_hp * .2), "J adds a fifth of max hull")
	check(not Gauntlet.order(sim, "reserve"), "No second choice")
	launch()
	sim.lock_actor(sim.actors[2].id)
	Gauntlet.step(sim, .05)
	check(sim.focus.id == sim.actors[2].id, "A live manual lock survives")
	kill(sim.actors[0])
	Gauntlet.step(sim, 5.1)
	check(run.chain == 0, "Chain expires")
	sim.salvo.remaining.boost = 5.
	for i in 3:
		kill(sim.actors[0])
	check(run.chain == 3 and sim.salvo.remaining.boost == 0., "Chain refreshes boost")
	finish()
	await settle()
	var charges: int = run.pulse
	var hud = main.hud.battle
	if hud.commands.has("reserve"):
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = hud.commands.reserve.get_center() * hud.unit
		hud._gui_input(touch)
	check(run.pulse == charges + 1, "Touch loads a reserve")
	launch()
	sim.damage_unit(sim.player, 8., "attacker", "scrape")
	finish()
	launch()
	sim.craft[0].state = "escort"
	sim.craft[0].ammo = 0
	sim.damage_unit(sim.craft[0], 999., "attacker")
	finish()
	check(sim.craft[0].state == "docked" and sim.craft[0].ammo == 2, "Replacement is armed")
	launch()
	var barge = sim.actors[0]
	check(sim.focus.id == barge.id and barge.class_id == "brood", "Open on the boss")
	for i in 3:
		sim.actors.append(Raiders.spawn(sim, "mite", "Mite", barge.pos))
	for i in 2:
		barge.ai.charge = .999
		Raiders._brood(sim, barge, sim.player, .02)
	check(sim.arrivals.size() == 1 and Raiders._mites(sim) == 6, "Drone cap counts queued launches")
	sim.actors.append_array(sim.arrivals)
	sim.arrivals.clear()
	Gauntlet.step(sim, 76.)
	finish()
	check(run.state == "won" and run.times.size() == 5, "All wave times recorded")
	check(run.marks == [true, true, false, false, false], "Independent bonus results")
	check(not Gauntlet.order(sim, "next"), "Run ended")
	check(game.write_save().contains("do not change"), "Campaign save isolated")
	main.restart_fight()
	await settle()
	check(game.sim.gauntlet.pulse == 1 and game.sim.gauntlet.times.is_empty(), "Clean restart")
	print("PASS gauntlet_ops" if not failures else "FAILED gauntlet_ops")
	quit(int(failures > 0))
