extends SceneTree
## Exercise real launches, combat AI, live orders and JSON campaign saves.
var failed := 0
var game


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func fresh() -> SectorSim:
	var sim := SectorSim.new(game.defs)
	sim.new_game("vesper")
	sim.actors.clear()
	sim.hold_npc = true
	sim.player.pos = sim.planet("cinder").pos+Vector2(1200,0)
	return sim


func restore(sim) -> SectorSim:
	var copy := SectorSim.new(game.defs)
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	return copy


func advance(sim, seconds: float) -> void:
	for i in roundi(seconds*20):
		for craft in sim.craft:
			CraftOrders.step(sim,craft,.05)


func survey() -> void:
	var sim := fresh()
	# Bring three planets into scanner reach so even the smaller probes can chain jobs.
	sim.planet("mire").pos = sim.player.pos+Vector2(0,1800)
	sim.planet("vellum").pos = sim.player.pos+Vector2(2300,0)
	check(CraftOrders.sweep(sim)==2,"Send both probes")
	check(sim.craft[0].target!=sim.craft[1].target and CraftOrders.sweep(sim)==0,"No duplicate assignments")
	advance(sim,40.)
	for planet in sim.planets:
		check(sim.dossier_complete(planet.id),"Survey completed for "+planet.name)
	check(CraftOrders.assigned(sim,"survey").is_empty(),"Sweep retires after final world")
	sim = fresh()
	check(CraftOrders.sweep(sim)==1,"Respect probe range")
	sim = restore(sim)
	check(CraftOrders.assigned(sim,"survey").size()==1,"Save a probe in flight")
	CraftOrders.stop_mission(sim,"survey")
	advance(sim,15.)
	check(not sim.dossier_complete("cinder") and sim.craft[0].state=="docked","Recall cancels future scans")


func surveyed() -> SectorSim:
	var sim := fresh()
	for layer in CraftOrders.LAYERS:
		sim.reveal_layer("cinder",layer)
	return sim


func first_return(sim) -> void:
	for i in 200:
		advance(sim,.05)
		if sim.craft[2].state=="returning":
			return
	check(false,"Drone did not start its return")


func mining() -> void:
	var sim := surveyed()
	check(CraftOrders.mine(sim,"cinder") and not CraftOrders.mine(sim,"cinder"),"Only one batch at once")
	advance(sim,5.)
	sim = restore(sim)
	advance(sim,48.)
	check(sim.player.cargo.get("cinder_ore")==3 and sim.deposits.cinder==1,"Save during the run and finish exactly three trips")
	check(CraftOrders.assigned(sim,"mine").is_empty(),"Release the drone")
	sim = surveyed()
	CraftOrders.mine(sim,"cinder")
	first_return(sim)
	check(sim.craft[2].state=="returning","Inbound with a completed cut")
	Wing.command(sim,"recall")
	advance(sim,20.)
	check(sim.deposits.cinder==3,"Recall while inbound keeps only the completed cut")
	sim = surveyed()
	sim.player.cargo = {"iron":int(Fit.stats(sim.defs,sim.player).cargo_cap)-1}
	CraftOrders.mine(sim,"cinder")
	advance(sim,20.)
	check(sim.deposits.cinder==3 and CraftOrders.mining_status(sim).action=="","Stop at cargo capacity")
	sim = surveyed()
	CraftOrders.mine(sim,"cinder")
	first_return(sim)
	sim.player.pos += Vector2(2400,0)
	advance(sim,30.)
	check(sim.deposits.cinder==3 and sim.craft[2].state=="docked","No repeat after leaving range")
	sim = fresh()
	var ice = sim.planet("vellum")
	sim.player.pos = ice.pos+Vector2(1500,0)
	sim.focus = {"kind":"planet","id":"vellum"}
	check(not CraftOrders.mine(sim,"vellum"),"Cannot mine before survey")
	for layer in CraftOrders.LAYERS:
		sim.reveal_layer("vellum",layer)
	check(CraftOrders.mining_status(sim).get("risk",false),"Show protected-world warning")
	check(not CraftOrders.mine(sim,"cinder"),"A stale input cannot choose a different planet")
	sim.deposits.vellum = 1
	CraftOrders.mine(sim,"vellum")
	advance(sim,18.)
	check(sim.pdo_alert and sim.deposits.vellum==0 and sim.player.cargo.get("vellum_rime")==1,"Respect seam stock and Compact heat")


func recovery() -> void:
	var sim := fresh()
	var probe: Dictionary = sim.craft[0]
	probe.state = "returning"
	probe.pos = sim.player.pos-Vector2(480,0)
	probe.battery = 0.
	sim.player.vel = Vector2(350,0)
	for i in 200:
		sim.player.pos += sim.player.vel*.05
		CraftOrders.step(sim,probe,.05)
		if probe.state=="docked":
			break
	check(probe.state=="docked","An exhausted probe can catch the moving keel")


func fighters() -> void:
	var sim := fresh()
	var first := sim._make_craft("fighter",1)
	var second := sim._make_craft("maul",1)
	var tug := sim._make_craft("mender",1)
	sim.craft = [first,second,tug]
	Wing.command(sim,"scramble")
	var start := Wing.slot_of(sim,first)
	Wing.command(sim,"formation")
	check(Wing.slot_of(sim,first).x>start.x+80.,"Forward screen")
	Wing.command(sim,"formation")
	var point := Wing.slot_of(sim,first)
	sim.time += 1.
	check(point.distance_to(Wing.slot_of(sim,first))>20.,"Rotating formation")
	var mite := Raiders.spawn(sim,"mite","Drone",first.pos+Vector2(40,0))
	var skiff := Raiders.spawn(sim,"skiff","Damaged",first.pos+Vector2(220,0))
	var big := Raiders.spawn(sim,"brood","Carrier",first.pos+Vector2(500,0))
	skiff.hp = 1.
	sim.actors = [mite,skiff,big]
	check(Wing.foe_for(sim,first)==mite and Wing.foe_for(sim,second)==skiff,"Maul bypasses mites")
	Wing.command(sim,"priority")
	check(Wing.foe_for(sim,first)==big,"Heaviest target")
	Wing.command(sim,"priority")
	check(Wing.foe_for(sim,first)==skiff,"Finish off a damaged hull")
	Wing.command(sim,"attack",big.id)
	check(Wing.foe_for(sim,first)==big,"Attack overrides priority")
	Wing.command(sim,"retreat")
	var copy := restore(sim)
	check(copy.wing.retreat==50 and copy.wing.formation=="Orbit" and copy.wing.priority=="Finish off","Persist wing settings")
	check(Wing.restore({"order":"hold","retreat":120,"priority":"bad"}).retreat==25,"Legacy defaults")
	first.hp = first.max_hp*.8
	second.hp = second.max_hp*.4
	Wing.step(sim,tug,.05)
	check(tug.beam==second.uid,"Mender triage")
	second.pos = sim.player.pos+Vector2(200,0)
	Wing.step(sim,second,.05)
	check(second.state=="returning","Fifty percent hull causes withdrawal")
	sim.actors.clear()
	advance(sim,12.)
	check(second.state=="escort" and second.hp>=second.max_hp*.69,"Repair and rejoin")
	second.hp = 1.
	second.pos = sim.player.pos
	Wing.step(sim,second,.05)
	Wing.command(sim,"recall")
	advance(sim,15.)
	check(second.state=="docked","Manual recall overrides automatic relaunch")


func _run() -> void:
	game = root.get_node("Game")
	survey()
	mining()
	recovery()
	fighters()
	await hangar()
	if failed==0:
		print("FLEET ORDERS PASS")
	quit(failed)


func settle() -> void:
	for i in 3:
		await process_frame


func tap(button: Button) -> void:
	check(button.is_visible_in_tree() and not button.disabled,"Reachable control "+button.text)
	for down in [true,false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		input.position = root.get_screen_transform()*button.get_global_rect().get_center()
		input.global_position = input.position
		input.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(input)
		await settle()


func hangar() -> void:
	ScreenKit.pinned = "desk"
	root.size = Vector2i(1280,720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	main._on_start("vesper")
	await settle()
	Engine.time_scale = 0.
	var sim = game.sim
	var bay = main.hud.fleet_bay
	sim.player.pos = sim.planet("cinder").pos+Vector2(1200,0)
	main.hud._open("hangar")
	await settle()
	await tap(bay.tactics)
	check(bay.managing and not bay.actions[0].visible,"Open orders from hangar")
	await tap(bay.settings[0])
	await tap(bay.settings[1])
	await tap(bay.settings[2])
	check(sim.wing.formation=="Vanguard" and sim.wing.priority=="Heavy first" and sim.wing.retreat==50,"Change all wing settings")
	check(bay.settings[4].disabled,"Mining locked until survey")
	for viewport in [Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		ScreenKit.pinned = "touch" if viewport.x<900 else "desk"
		root.size = viewport
		await settle()
		var frame: Rect2 = main.hud.panel.get_global_rect()
		check(root.get_visible_rect().encloses(frame),"Panel within viewport "+str(viewport))
		var boxes := []
		for button in bay.get_children():
			if not button.visible:
				continue
			var box: Rect2 = button.get_global_rect()
			check(frame.encloses(box),"Control fits "+button.text)
			for other in boxes:
				check(not box.intersects(other),"No overlap "+button.text)
			boxes.append(box)
		if viewport.y>viewport.x:
			await tap(bay.settings[3])
			check(CraftOrders.assigned(sim,"survey").size()==1,"Start sweep in portrait")
			await tap(bay.settings[3])
			check(CraftOrders.assigned(sim,"survey").is_empty(),"Stop sweep")
			for layer in CraftOrders.LAYERS:
				sim.reveal_layer("cinder",layer)
		elif viewport.x<900:
			await tap(bay.settings[4])
			check(CraftOrders.assigned(sim,"mine").size()==1,"Start mining in landscape")
			await tap(bay.settings[4])
			check(CraftOrders.assigned(sim,"mine").is_empty(),"Stop mining")
	await tap(bay.tactics)
	check(bay.actions[0].visible and not bay.settings[0].visible,"Return to roster")
	main.queue_free()
	await process_frame
