extends SceneTree

var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
		push_error(label)


const Model := preload("res://world/penetration.gd")


func tap(button: Button) -> void:
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = button.get_global_rect().get_center()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)


func _run() -> void:
	if DisplayServer.get_name() == "headless" and root.size.x < 128:
		root.size = Vector2i(1280,720)
	var front := Model.solve("anvil",0.,"pulse",9.)
	var aft := Model.solve("anvil",PI,"pulse",9.)
	check(front.result == "STOPPED" and front.module == 0. and front.hull < 9.,"bow deflection")
	check(aft.system == "Drive" and aft.module > 0.,"engine masks reactor")
	check(Model.solve("kestrel",PI/2,"seeker",9.).result == "INTERNAL BURST","missile fuze")
	check(Model.solve("anvil",.25,"arc",32.).armor > front.armor,"obliquity")
	for hull in ["kestrel","anvil","vesper","cutter"]:
		for i in 360:
			var sample := Model.solve(hull,deg_to_rad(i),"arc",32.)
			check(is_finite(sample.armor) and sample.stop.length() < .56,"finite path")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game = root.get_node("Game")
	for i in 3: await process_frame
	for button in main.menu.root_box.get_children():
		if button is Button and button.text == "Proving range":
			tap(button)
	await process_frame
	var lab = main.menu.lab
	if lab == null:
		push_error("Range did not open")
		quit(1)
		return
	for button in lab.buttons.values():
		check(lab.get_global_rect().encloses(button.get_global_rect()),button.text+" fits")
	tap(lab.buttons.anvil)
	lab._pick_system(lab._pos(Vector2(.30,0.)))
	check(lab.aim == "Sensors","projected system target")
	tap(lab.buttons.Sensors)
	tap(lab.buttons.kit)
	tap(lab.buttons.paint)
	for i in 3: tap(lab.buttons.fit)
	check(lab.weapon == 0 and lab.fit == 3,"select loaner lance")
	tap(lab.buttons["Arc lance"])
	tap(lab.buttons.Systems)
	var heard := []
	lab.cue.connect(func(kind): heard.append(kind))
	tap(lab.buttons.fire)
	lab._process(.36)
	lab._process(.1)
	check(heard == ["arc","hit"],"range plays one launch and one contact cue")
	check(lab.ship == "anvil" and lab.aim == "Sensors" and lab.layer == 1 and lab.paint == "Ember" and lab.kit == "Bulwark","controls")
	check(lab.test_result.contains("OFFLINE"),"predicted knockout")
	var expected: Dictionary = lab.shot
	var prior := float(lab.dummy.hp)
	tap(lab.buttons["Arc lance"])
	check(lab.charge == 0. and lab.power == 8.,"uncharged preview")
	tap(lab.buttons.fire)
	check(lab.dummy.hp < prior and lab.hits == 2,"follow-up damage")
	check(lab.dummy.trauma.Sensors == Model.LIMIT.Sensors,"damage capped at system integrity")
	tap(lab.buttons.reset)
	check(lab.dummy.hp == lab.dummy.max_hp and lab.dummy.trauma.is_empty() and lab.hits == 0,"fresh range target")
	for i in 4: tap(lab.buttons["Arc lance"])
	check(lab.charge == 1. and lab.shot == expected,"restore charge")
	tap(lab.buttons.launch)
	await process_frame
	var sim = game.sim
	check(game.duel and game.combat and main.sector.director.weapon == "arc","trial carries weapon")
	check(game.write_save().contains("do not change"),"isolated save")
	check(sim.player.modules.has("shard_lance") and Fit.stats(game.defs,sim.player).gun.damage == 23.,"loaner installed")
	var rival: Dictionary = sim.actors[0]
	check(rival.class_id == "anvil" and rival.paint == "Ember","trial carries hull and livery")
	var hud = main.hud.battle
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.position = hud.pins.Drive.get_center() * hud.unit
		touch.pressed = down
		root.push_input(touch,true)
	check(rival.pin == "Drive" and sim.trial.aim == "Sensors","tap to retarget without moving the objective")
	var change := InputEventKey.new()
	change.keycode = KEY_M
	change.pressed = true
	root.push_input(change,true)
	check(rival.pin == "Sensors","cycle aim by key")
	sim.retarget("Sensors")
	var forecast: Dictionary = sim.trial_solution("arc",1.)
	check(forecast.system == expected.system and is_equal_approx(forecast.hull,expected.hull) and forecast.face == expected.face and sim.armor_face(rival,sim.player.pos-rival.pos) == expected.face,"same plate and penetration forecast")
	sim.salvo.attack(sim,{"attack":"arc","target":rival.pos,"charge":1.}, {})
	check(Model.disabled(rival,"Sensors") and is_equal_approx(rival.max_hp-rival.hp,expected.hull),"live charged beam matches preview")
	rival.ion = 0.
	sim.salvo._enemy_cd = 0.
	sim._step_npc(rival,.03)
	check(sim.salvo.seekers.is_empty() and sim.trial_marks().count(true)==2,"disabled lock suppresses missiles")
	main.hud._toggle_deck()
	check(main.sector.cam.deck and not main.hud.root.visible,"deck camera")
	var tactical := float(game.zoom)
	main.hud._next_shot()
	main.sector._zoom(1.)
	check(main.sector.cam.deck_slot == 1 and main.sector.cam.deck_zoom > 1. and tactical == game.zoom,"independent deck optics")
	main.hud._toggle_deck()
	check(not main.sector.cam.deck and main.hud.root.visible,"return to instruments")
	sim.damage_unit(rival,500.,sim.player.agent_id,"arc",sim.player.pos-rival.pos)
	check(sim.trial_marks().count(true) == 5,"preemptive sensor takedown earns defense on victory")
	main.restart_fight()
	sim = game.sim
	rival = sim.actors[0]
	check(rival.class_id=="anvil" and not rival.has("trauma"),"repeat same trial with fresh systems")
	sim.salvo._enemy_cd = 0.
	sim._step_npc(rival,.02)
	check(sim.salvo.seekers.size() == 2,"working lock launches pair")
	sim.salvo.seekers[0].pos = sim.player.pos + Vector2.from_angle(PI-.36)*158.
	sim.salvo.seekers[1].pos = sim.player.pos + Vector2.from_angle(PI+.36)*160.
	var dir: Vector2 = sim.salvo.counter_direction(sim.player)
	check(sim.salvo.flak_targets(sim.player,dir).count == 2,"counter spans split torpedoes across angle wrap")
	sim.salvo._flak(sim,dir)
	check(sim.salvo.flak_kills == 2 and sim.trial_marks()[2],"flak can earn interception mark")
	sim.salvo.attack(sim,{"attack":"broadside","target":rival.pos},{})
	sim.retarget("Drive")
	check(sim.salvo.active.back().get("pin","") == "Sensors" and rival.pin == "Drive","in-flight volley retains launch order")
	main.hud.results.switch_mode.pressed.emit()
	check(main.menu.lab != null and main.menu.lab.fit == 3 and main.menu.lab.ship == "anvil" and game.mode == "menu","refit restores loadout")
	main.queue_free()
	for i in 4: await process_frame
	if fails == 0: print("PROVING RANGE PASS")
	quit(int(fails > 0))
