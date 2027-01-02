extends SceneTree

## Short breaks, timed refits and the shared EMP pool.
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


func layout(expected: Array) -> void:
	var hud = main.hud
	for screen in [Vector2i(844,390),Vector2i(390,844),Vector2i(1280,720)]:
		ScreenKit.pinned = "desk" if screen.x > 1000 else "touch"
		root.size = screen
		await settle()
		var battle = hud.battle
		for action in expected:
			check(battle.commands.has(action), "Missing %s on %s" % [action, screen])
		for action in battle.commands:
			var box: Rect2 = battle.commands[action]
			var rect := Rect2(box.position * battle.unit, box.size * battle.unit)
			check(battle._has_point(rect.get_center()), "Touchable " + action)
			check(Rect2(Vector2.ZERO,battle.size).encloses(rect), "On screen " + action)
			for other in battle.commands:
				if other != action:
					check(not box.intersects(battle.commands[other]), "%s covers %s" % [action,other])
			for button in [hud.full_button,hud.hold_button]:
				check(not button.get_rect().intersects(rect), "Header covers " + action)
			for chip in hud.strip.chips:
				var wing := Rect2(chip.rect.position * hud.strip.unit, chip.rect.size * hud.strip.unit)
				check(not wing.intersects(rect), "Wing orders cover %s on %s" % [action,screen])


func clear_wave() -> void:
	sim.actors.clear()
	sim.focus = {}
	Gauntlet.step(sim,.25)


func launch() -> void:
	check(Gauntlet.order(sim,"next"),"Skip break")
	check(not Gauntlet.order(sim,"extend"),"No late extensions")
	Gauntlet.step(sim,.01)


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
	var left: float = run.clock
	await key(KEY_H)
	await key(KEY_H)
	check(is_equal_approx(run.clock,left+5.), "One extension per break")
	await key(KEY_I)
	check(Gauntlet.manifest(run).size()==3 and Gauntlet.WAVES[0].hulls.size()==2,"Immutable wave template")
	check(Gauntlet.order(sim,"risk") and not run.risk,"Can cancel risk")
	Gauntlet.order(sim,"risk")
	Gauntlet.step(sim,2.)
	launch()
	check(sim.actors.size()==3 and sim.actors.back().name=="Black Talon","Risk adds Black Talon")
	check(not Gauntlet.order(sim,"risk") and not Gauntlet.order(sim,"overdrive"),"No mid-wave reroll")
	sim.player.hp = sim.player.max_hp*.58
	for i in 2:
		sim.craft[i].state = "lost"
		sim.craft[i].hp = 0.
	clear_wave()
	check(run.pulse==3 and run.risks==[true] and not run.risk and not run.extended,"Double payout and reset")
	check(is_equal_approx(Gauntlet.patched_hp(sim.player),sim.player.max_hp),"Patch caps at full")
	check(is_equal_approx(Gauntlet.combat_time(run),.25),"Break excluded from score")
	await layout(["next","patch","reserve","risk","rescue","overdrive","extend"])
	await key(KEY_M)
	check(run.choice=="rescue" and sim.craft[1].hp==sim.craft[1].max_hp,"Second replacement")
	check(not Gauntlet.order(sim,"reserve"),"Service choices are exclusive")
	Gauntlet.order(sim,"risk")
	launch()
	check(Wing.flying(sim).size()==5,"Both fresh craft launch on skip")
	clear_wave()
	check(run.pulse==3 and not run.marks[1],"Extra skiff alone gives no bonus")
	check(not Gauntlet.order(sim,"rescue"),"Empty rescue preserves the slot")
	await key(KEY_O)
	check(run.choice=="overdrive" and run.surge==0.,"Hold overdrive until fight")
	launch()
	var gun: float = HelmAssist.POWER[sim.helm.power].guns
	sim.salvo.remaining.flak = 3.
	sim.player.fire_cd = 3.
	sim._step(.02,{})
	check(is_equal_approx(sim.salvo.remaining.flak,3.-.02*gun*1.35),"Salvo reload")
	check(is_equal_approx(sim.player.fire_cd,3.-.02*gun*1.35),"Pivot reload")
	check(HelmAssist.rate(sim,"screens")==1. and HelmAssist.rate(sim,"drives")==1.,"Other buses unchanged")
	var heavy = sim.actors[0]
	var mite = sim.actors[1]
	mite.pos = sim.player.pos + Vector2.RIGHT*100.
	heavy.pos = sim.player.pos + Vector2.RIGHT*550.
	heavy.ai.charge = .9
	sim.lock_actor(mite.id)
	Gauntlet.step(sim,.1)
	check(sim.focus.id==mite.id,"Do not override manual lock")
	sim.lock_actor(sim.actors[2].id)
	sim.actors[2].alive = false
	Gauntlet.step(sim,.1)
	check(sim.focus.id==heavy.id,"Prioritize charging heavy on transfer")
	check(Gauntlet.pulse_targets(sim).size()==2,"Range includes boundary")
	check(Gauntlet.order(sim,"pulse") and not Gauntlet.order(sim,"pulse") and run.pulse==2,"No duplicate spend")
	var shots := []
	for i in 5:
		var shot = sim.salvo.launch_seeker(sim,heavy,"keel",{})
		shot.pos = sim.player.pos + Vector2.RIGHT*[350.,190.,351.,95.,110.][i]
		shots.append(shot)
	shots[3].team = "captain"
	shots[4].team = "pilot"
	check(sim.salvo.nearest_seeker(sim.player.pos,150.,"captain").is_empty(),"Pickets leave allied rounds alone")
	sim.craft[2].fire_cd = 3. # Isolate chaff from the picket during layout checks.
	await layout(["chaff","pulse"])
	await key(KEY_K)
	check(run.intercepts==2 and run.pulse==1,"Chaff spends one EMP for two intercepts")
	check(shots[0].dead and shots[1].dead,"Incoming rounds intercepted")
	for i in [2,3,4]:
		check(not shots[i].get("dead",false),"Protect distant and friendly rounds")
	check(not Gauntlet.order(sim,"chaff") and run.pulse==1,"No repeat chaff")
	Gauntlet.step(sim,12.)
	check(HelmAssist.rate(sim,"guns")==gun and run.surge==0.,"Boost expires without changing bus defaults")
	sim.craft[0].state = "lost"
	sim.craft[1].state = "lost"
	Wing.command(sim,"recall")
	clear_wave()
	launch()
	check(sim.craft[0].state=="docked","Rebuilt craft obey recall")
	check(run.loss,"Missing ship counts against full wing")
	clear_wave()
	check(not run.marks[3],"No false intact wing award")
	launch()
	var completed := Gauntlet.combat_time(run)
	Gauntlet.step(sim,1.2)
	sim.player.alive = false
	check(is_equal_approx(Gauntlet.combat_time(run),completed+1.2),"Final partial wave counted")
	check(not Gauntlet.order(sim,"pulse"),"No post-loss abilities")
	main.restart_fight()
	await settle()
	check(game.sim.gauntlet.risks.is_empty() and game.sim.gauntlet.intercepts==0,"Fresh rematch")
	print("PASS gauntlet_tactics" if not failures else "FAILED gauntlet_tactics")
	quit(int(failures > 0))
