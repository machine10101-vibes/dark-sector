extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		failures += 1


func settle() -> void:
	for i in 3:
		await process_frame


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var game = root.get_node("Game")
	main._on_start("anvil")
	await settle()
	var sim = game.sim
	sim.hold_npc = true
	sim.craft.clear()
	for id in ["fighter","picket","maul","mender","survey_probe"]:
		sim.craft.append(sim._make_craft(id,1))
	var f: Dictionary = sim.craft[0]
	var picket: Dictionary = sim.craft[1]
	var bomber: Dictionary = sim.craft[2]
	var medic: Dictionary = sim.craft[3]
	var probe: Dictionary = sim.craft[4]
	probe.state = "outbound"
	probe.target = "cinder"
	probe.mission = {"kind":"survey"}
	sim.wing.order = "recall"
	main.hud._open("hangar")
	var bay = main.hud.fleet_bay
	bay.dispatch.pressed.emit()
	check(bay.dispatching and bay.settings[0].text.ends_with("2"),"Strike count")
	game.paused = true
	bay.settings[0].pressed.emit()
	check(f.state=="docked","Dispatched while paused")
	game.paused = false
	bay.settings[0].pressed.emit()
	check(f.state=="escort" and bomber.state=="escort" and picket.state=="docked" and medic.state=="docked","Strike group")
	check(sim.wing.order=="escort" and Wing.dispatch(sim,"strike")==0,"Repeated launch")
	bay.settings[1].pressed.emit()
	check(Wing.flying(sim).size()==4 and probe.has("mission"),"Guard group")
	bay.settings[4].pressed.emit()
	check(sim.wing.formation=="Diamond" and Wing.slot_of(sim,f).x>0 and Wing.slot_of(sim,medic).x<0,"Formation front and rear")
	check(Wing.slot_of(sim,picket).y*Wing.slot_of(sim,bomber).y<0,"Formation flanks")
	Wing.save_preset(sim.wing)
	var saved := Wing.restore(JSON.parse_string(JSON.stringify(Wing.out(sim.wing))))
	check(saved.formation=="Diamond" and Wing.apply_preset(saved),"Diamond persistence")
	probe.battery = probe.max_battery*.25
	f.battery = 1.
	picket.battery = picket.max_battery*.26
	bay.refresh()
	bay.settings[3].pressed.emit()
	check(f.state=="returning" and not f.sortie and probe.state=="returning" and not probe.has("mission"),"Low-charge recall")
	check(picket.state=="escort" and Wing.dispatch(sim,"low")==0,"Repeated recall")
	Wing.command(sim,"wing_home")
	for item in Wing.boats(sim):
		CraftOrders._dock(sim,item)
	check(Wing.command(sim,"scramble")=="out" and sim.wing.order=="recall","Scramble cancelled recall")
	medic.state = "lost"
	bay.refresh()
	bay.settings[2].pressed.emit()
	check(f.sortie and bomber.sortie and picket.sortie and not medic.sortie and Wing.dispatch(sim,"service")==0,"Batch queue")
	CraftOrders.recall(sim,f.uid)
	Wing.rack(sim,f,12.)
	Wing.rack(sim,picket,12.)
	check(f.state=="docked" and picket.state=="escort","Queue cancellation and launch")
	bay.tactics.pressed.emit()
	check(not bay.dispatching and not bay.managing,"Return to fleet")
	main.hud._close_panel()
	var routes := SectorSim.new(game.defs)
	routes.new_game("anvil")
	workers(routes)
	# Switch to a real, stable starter fleet to exercise the live layout.
	sim.craft = [sim._make_craft("fighter",1),sim._make_craft("mender",1)]
	main.hud._open("hangar")
	bay.dispatch.pressed.emit()
	for viewport in [Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		ScreenKit.pinned = "touch" if viewport.x<900 else "desk"
		root.size = viewport
		await settle()
		var frame: Rect2 = main.hud.panel.get_global_rect()
		check(root.get_visible_rect().encloses(frame),"Panel fits "+str(viewport))
		var boxes := []
		for button in bay.get_children():
			if not button.visible:
				continue
			var box: Rect2 = button.get_global_rect()
			check(frame.encloses(box),"Control fits "+button.text)
			for other in boxes:
				check(not box.intersects(other),"No overlap "+button.text)
			boxes.append(box)
		await tap(bay.tactics)
		check(not bay.managing,"Roster button at "+str(viewport))
		await tap(bay.dispatch)
		check(bay.dispatching,"Dispatch button at "+str(viewport))
		if viewport.y>viewport.x:
			await tap(bay.settings[0])
			check(sim.craft[0].state=="escort" and sim.craft[1].state=="docked","Touch sent only strike craft")
	ScreenKit.pinned = ""
	print("FAIL" if failures else "PASS"," wing dispatch")
	quit(1 if failures else 0)


func workers(sim) -> void:
	var drone: Dictionary = sim._make_craft("harvest_drone",1)
	var tender: Dictionary = sim._make_craft("salvage_tender",1)
	var miner: Dictionary = sim._make_craft("prospector",1)
	sim.craft = [drone,tender,miner]
	sim.player.cargo = {}
	var start: Vector2 = sim.player.pos
	sim.wrecks = [{"id":"far","name":"Far","stripped":false,"pos":start+Vector2(28000,0)}]
	sim.nodes = []
	for item in sim.craft:
		check(CraftOrders.work_order(sim,item).has("block") and CraftOrders.launch(sim,item.def_id)!="","Impossible launch "+item.def_id)
	sim.wrecks[0].pos = start+Vector2(120,0)
	sim.nodes = [{"id":"ore","name":"Ore","kind":"meteor","pos":start+Vector2(45,0),"loads":{"iron":2}}]
	for layer in CraftOrders.LAYERS:
		sim.reveal_layer("cinder",layer)
	sim.planet("cinder").pos = start+Vector2(300,0)
	sim.deposits.cinder = 2
	for item in sim.craft:
		var job := CraftOrders.work_order(sim,item)
		check(job.has("target") and CraftOrders.launch(sim,item.def_id)=="" and item.target==job.target.id,"Dispatch route "+item.def_id)
	check(CraftOrders.work_order(sim,miner).has("block") and CraftOrders.work_order(sim,tender).has("block"),"Claimed work offered twice")
	tender.pos = start-Vector2(820,0)
	sim.player.vel = Vector2(155,0)
	check(is_equal_approx(CraftOrders.return_eta(sim.player,tender),8.6),"Moving keel ETA")
	tender.battery = 0.
	check(is_equal_approx(CraftOrders.return_eta(sim.player,tender),774./70.),"Reserve power ETA")

func tap(button: Button) -> void:
	for pressed in [true,false]:
		var input := InputEventScreenTouch.new()
		input.position = root.get_screen_transform()*button.get_global_rect().get_center()
		input.pressed = pressed
		Input.parse_input_event(input)
		await settle()
