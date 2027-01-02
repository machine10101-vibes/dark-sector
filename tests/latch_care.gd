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
	root.size = Vector2i(1280,720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var game = root.get_node("Game")
	main._on_start("anvil")
	await settle()
	var sim = game.sim
	sim.hold_npc = true
	var ship: Dictionary = sim.player
	Engine.time_scale = 0.
	ship.cargo = {"cinder_ore":10,"alloy_billet":4}
	ship.pos = sim.pocket_pos
	var c: Dictionary = sim.claim
	var rules: Dictionary = sim.defs.claim
	var hud = main.hud
	hud._open("claim")
	var home = hud.homestead
	await settle()
	await tap(home.keys[0])
	await tap(home.keys[1])
	await tap(home.keys[3])
	check(c.core and c.dome and ship.cargo.cinder_ore==7,"Print, plant and raise")
	c.integrity = 17.
	home.refresh()
	await tap(home.keys[9])
	check(c.integrity==80 and ship.cargo.alloy_billet==1 and sim.quest_flags.get("core_patched",false),"Three patches, no waste")
	c.integrity = 66.
	PocketRules.act(sim,"patch_all")
	check(c.integrity==80 and not ship.cargo.has("alloy_billet"),"Clamp final repair")
	await tap(home.tabs[1])
	await tap(home.keys[8])
	for i in 4:
		check(c[PocketRules.BEDS[i]].id==rules[PocketRules.BEDS[i]].id,"Sow "+str(i))
	PocketRules.tick(sim,5.)
	PocketRules.act(sim,"sow_all")
	check(c.crop.growth==5.,"Sow keeps progress")
	PocketRules.tick(sim,12.)
	ship.cargo = {"iron":137}
	sim.works = {"kind":"forge","active":true,"id":"steel","seconds":6.,"progress":0.,"cost":{"iron":2,"copper":1}}
	PocketRules.act(sim,"harvest_all")
	check(Fit.cargo_used(ship)==139 and c.kiln.ready and c.rime.ready,"Partial harvest, one reserved slot")
	PocketRules.act(sim,"harvest_rime")
	check(c.rime.ready and not PocketRules.availability(sim).harvest_kiln,"Single harvest respects output")
	c.vault = 1
	PocketRules.act(sim,"take_seed")
	check(c.vault==1 and Fit.cargo_used(ship)==139,"Vault respects output")
	sim.works = PlasmaHarvest.fresh_works()
	ship.cargo.erase("iron")
	PocketRules.act(sim,"harvest_all")
	ship.cargo.cinder_ore = 5
	for i in 4:
		var crop: String = rules[PocketRules.BEDS[i]].yield_id
		PocketRules.act(sim,PocketRules.STORE[i])
		check(not ship.cargo.has(crop) and PocketRules.stored(c,i)>0,"Store "+crop)
		PocketRules.act(sim,PocketRules.TAKE[i])
		check(ship.cargo.get(crop)==1,"Retrieve "+crop)
		PocketRules.act(sim,PocketRules.STOCK[i])
		var pet: Dictionary = c[PocketRules.PENS[i]]
		pet.hunger = rules[PocketRules.PENS[i]].hunger_seconds*(.8 if i%2==0 else .2)
	PocketRules.act(sim,"feed_due")
	check(c.animal.hunger==0 and c.newt.hunger==0 and c.moth.hunger>0 and c.hare.hunger>0,"Only urgent pens")
	check(ship.cargo.get("lamp_lichen")==1 and ship.cargo.get("rime_reed")==1,"Safe food left aboard")
	PocketRules.act(sim,"store_shade")
	c.shade.ready = true
	PocketRules.act(sim,"feed_moth")
	check(not c.shade.ready and c.shade.growth==0 and sim.quest_flags.get("moth_fed",false),"Direct cut and quest")
	PocketRules.act(sim,"auto_moth")
	c.moth.hunger = 14.
	c.frozen = true
	c.core = false
	PocketRules.tick(sim,40.)
	check(c.moth.hunger==14. and c.pantry.shade==1,"Frozen feeder paused")
	ship.pos = sim.pocket_pos+Vector2(900,0)
	PocketRules.act(sim,"restore_core")
	check(c.frozen and ship.cargo.cinder_ore==1,"No remote restore")
	ship.pos = sim.pocket_pos
	PocketRules.act(sim,"restore_core")
	check(c.frozen and ship.cargo.cinder_ore==1,"No unpaid restore")
	ship.cargo.cinder_ore = 3
	PocketRules.act(sim,"restore_core")
	check(c.core and not c.frozen and c.dome and ship.cargo.cinder_ore==1,"Restore uses two ore")
	# A pen may empty while the Feed button is held. Never purchase a
	# replacement animal on release without a separate Stock command.
	c.animal.hunger = 15.
	c.crop.ready = true
	home.browse(2)
	await settle()
	await touch(home.keys[0],true)
	c.animal.alive = false
	home.refresh()
	await touch(home.keys[0],false)
	check(not c.animal.alive and ship.cargo.cinder_ore==1,"No purchase on stale tap")
	var restored := SectorSim.new(sim.defs)
	restored.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	var home2 := restored.claim
	check(home2.feeders.moth and home2.vault==1 and home2.pantry.shade==1,"Saved feeder and pantry")
	restored.player.cargo.lamp_lichen = 2
	PocketRules.tick(restored,.1)
	check(home2.moth.hunger==0 and home2.pantry.shade==0 and restored.player.cargo.lamp_lichen==2,"Auto never spends cargo")
	home2.moth.hunger = 14.
	home2.shade.ready = true
	home2.pantry.shade = 1
	PocketRules.tick(restored,.1)
	check(not home2.shade.ready and home2.pantry.shade==1,"Auto prioritizes the bed")
	var legacy := PocketRules.normalize({"vault":3})
	check(legacy.vault==3 and not legacy.feeders.moth and legacy.pantry.kiln==0,"Original save defaults")
	for viewport in [Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		ScreenKit.pinned = "touch" if viewport.x<900 else "desk"
		root.size = viewport
		await settle()
		for page in 4:
			await tap(home.tabs[page])
			check(home.page==page,"Touch tab "+str(page))
			var frame: Rect2 = hud.panel.get_global_rect()
			check(root.get_visible_rect().encloses(frame),"Panel fits "+str(viewport))
			var boxes := []
			for b in home.get_children():
				if not b.visible: continue
				var box: Rect2 = b.get_global_rect()
				check(frame.encloses(box),"Control fits "+b.text)
				for other in boxes:
					check(not box.intersects(other),"Overlap "+b.text+str(viewport))
				boxes.append(box)
		await tap(home.keys[9])
		check(home.page==2,"Return to pens")
		var prior: bool = c.feeders.moth
		await tap(home.keys[3])
		check(c.feeders.moth!=prior,"Switch feeder")
	ScreenKit.pinned = ""
	Engine.time_scale = 1.
	print("FAIL" if failures else "PASS"," Hollow Latch care")
	quit(1 if failures else 0)


func tap(button: Button) -> void:
	await touch(button,true)
	await touch(button,false)


func touch(button: Button, pressed: bool) -> void:
	var input := InputEventScreenTouch.new()
	input.position = root.get_screen_transform()*button.get_global_rect().get_center()
	input.pressed = pressed
	Input.parse_input_event(input)
	await settle()
