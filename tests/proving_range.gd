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
	tap(lab.buttons.Sensors)
	tap(lab.buttons.kit)
	tap(lab.buttons.paint)
	for i in 3: tap(lab.buttons.fit)
	check(lab.weapon == 0 and lab.fit == 3,"select loaner lance")
	tap(lab.buttons["Arc lance"])
	tap(lab.buttons.Systems)
	tap(lab.buttons.fire)
	check(lab.ship == "anvil" and lab.aim == "Sensors" and lab.layer == 1 and lab.paint == "Ember" and lab.kit == "Bulwark","controls")
	check(lab.test_result.contains("OFFLINE"),"predicted knockout")
	var expected: Dictionary = lab.shot
	tap(lab.buttons.launch)
	await process_frame
	var sim = game.sim
	check(game.duel and game.combat and main.sector.director.weapon == "arc","trial carries weapon")
	check(game.write_save().contains("do not change"),"isolated save")
	check(sim.player.modules.has("shard_lance") and Fit.stats(game.defs,sim.player).gun.damage == 23.,"loaner installed")
	var rival: Dictionary = sim.actors[0]
	check(rival.class_id == "anvil" and rival.paint == "Ember","trial carries hull and livery")
	sim.salvo.attack(sim,{"attack":"arc","target":rival.pos,"charge":1.}, {})
	check(Model.disabled(rival,"Sensors") and is_equal_approx(rival.max_hp-rival.hp,expected.hull),"live charged beam matches preview")
	rival.ion = 0.
	sim.salvo._enemy_cd = 0.
	sim._step_npc(rival,.03)
	check(sim.salvo.seekers.is_empty() and sim.trial_marks().count(true)==2,"disabled lock suppresses missiles")
	main.hud._toggle_deck()
	check(main.sector.cam.deck and not main.hud.root.visible,"deck camera")
	main.hud._toggle_deck()
	check(not main.sector.cam.deck and main.hud.root.visible,"return to instruments")
	main.restart_fight()
	sim = game.sim
	rival = sim.actors[0]
	check(rival.class_id=="anvil" and not rival.has("trauma"),"repeat same trial with fresh systems")
	sim.salvo._enemy_cd = 0.
	sim._step_npc(rival,.02)
	check(sim.salvo.seekers.size() == 2,"working lock launches pair")
	sim.salvo._flak(sim,rival.pos-sim.player.pos)
	check(sim.salvo.flak_kills == 2 and sim.trial_marks()[2],"flak can earn interception mark")
	main.hud.results.switch_mode.pressed.emit()
	check(main.menu.lab != null and main.menu.lab.fit == 3 and main.menu.lab.ship == "anvil" and game.mode == "menu","refit restores loadout")
	main.queue_free()
	for i in 4: await process_frame
	if fails == 0: print("PROVING RANGE PASS")
	quit(int(fails > 0))
