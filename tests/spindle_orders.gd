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
	ship.pos = sim.city_pos+Vector2(310,0)
	Engine.time_scale = 0.
	ship.scrip = 960
	ship.cargo = {"iron":8,"copper":4,"steel":1,"scrap":3,"gold":1,"aluminum":2,"titanium":1,"platinum":1}
	sim.market = {}
	main.hud._open("city")
	await settle()
	var deck = main.hud.spindle
	deck._adjust(4)
	check(deck.quote==120 and deck.amount==5,"Cost scales with quantity")
	deck._submit()
	check(ship.scrip==840 and ship.cargo.iron==13,"Buy five")
	check(PlasmaHarvest.city_buy(sim,"iron",0)=="quantity","Reject zero order")
	check(PlasmaHarvest.city_sell(sim,"iron",14)=="quantity","Reject missing inventory")
	await touch(deck.action,true)
	sim.market.iron = 2
	deck.refresh()
	await touch(deck.action,false)
	check(ship.scrip==840 and deck.receipt.begins_with("Quote changed"),"Reject price change during press")
	sim.market = {}
	deck.browse(1)
	deck.step(1)
	var last = deck.selected
	deck.browse(0)
	deck.browse(1)
	check(deck.page==1 and deck.selected==last,"Remember sale page")
	deck.step(-1)
	ship.cargo.iron += 4
	deck.refresh()
	check(deck.quantity==13 and deck.quote==104,"Arrivals stay out of sale")
	deck._adjust(-10)
	deck._submit()
	deck._submit()
	check(ship.cargo.iron==14 and ship.scrip==864,"Partial sale once")
	deck.browse(2)
	deck._select(2)
	deck._adjust(2)
	deck._protect()
	deck.browse(1)
	check(deck.quantity==8 and deck.reserved.iron==6,"Protect three steel bills")
	deck._submit()
	check(ship.cargo.iron==6,"Protected sale limit")
	deck.open()
	check(deck.reserved.is_empty(),"Protection ends on reopen")
	ship.cargo = {"gold":1,"copper":1}
	ship.scrip = 960
	sim.market = {}
	deck.browse(2)
	deck._select(4)
	var order: Dictionary = deck.supplies
	check(order.get("total")==108 and order.need=={"gold":1},"Quote only missing inputs")
	sim.market.gold = 1
	check(not PlasmaHarvest.buy_forge_supplies(sim,order) and ship.scrip==960,"Reject stale supply order")
	sim.market = {}
	deck.refresh()
	deck._supply()
	check(ship.scrip==852 and ship.cargo.gold==2 and not deck.action.disabled,"Buy missing gold")
	deck._submit()
	PlasmaHarvest._step_works(sim,30.)
	check(ship.cargo.get("platinum")==1,"Restocked forge finishes")
	ship.cargo = {"scrap":6,"copper":3}
	deck._select(3)
	deck._adjust(0)
	check(deck.amount==6 and deck.quantity==3,"Max by limiting ingredient")
	deck._submit()
	check(sim.works.active and sim.works.seconds==15 and Fit.cargo_used(ship)==0,"Charge all batches")
	deck.browse(0)
	deck.resume.pressed.emit()
	check(deck.mode==2 and deck.selected==sim.works.id and deck.amount==6,"Find active job")
	PlasmaHarvest._step_works(sim,3.)
	var restored := SectorSim.new(sim.defs)
	restored.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check(PlasmaHarvest.pending_output(restored)==6 and restored.works.progress==3.,"Restore paid batches")
	restored.player.cargo = {"iron":135}
	check(PlasmaHarvest.city_buy(restored,"iron")=="full","Reserve six spaces")
	PlasmaHarvest._step_works(restored,20.)
	check(restored.works.waiting,"Hold overflow pauses delivery")
	restored.player.cargo.iron = 134
	PlasmaHarvest._step_works(restored,20.)
	PlasmaHarvest._step_works(restored,20.)
	check(restored.player.cargo.get("aluminum")==6 and not restored.works.active,"Deliver exactly once")
	PlasmaHarvest._step_works(sim,20.)
	deck.browse(0)
	for i in 5:
		deck._select(i)
		deck._inspect()
		var before: Basis = deck.view.model.basis
		deck.view._orbit(Vector2(60,-20))
		check(deck.view.model.mesh!=null and deck.view.model.basis!=before,"Orbit "+deck.selected)
		deck._inspect()
	check(deck.view.cache.size()==5 and ship.scrip==852,"Inspect five without charging")
	for viewport in [Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		ScreenKit.pinned = "touch" if viewport.x<900 else "desk"
		root.size = viewport
		await settle()
		for tab in 3:
			deck.browse(tab)
			var frame: Rect2 = main.hud.panel.get_global_rect()
			check(root.get_visible_rect().encloses(frame),"Panel fits "+str(viewport))
			var boxes := []
			for button in deck.get_children():
				if not button is Button or not button.visible:
					continue
				var box: Rect2 = button.get_global_rect()
				check(frame.encloses(box),"Control fits "+button.text)
				for other in boxes:
					check(not box.intersects(other),"Overlap "+button.text+str(viewport)+str(box)+str(other))
				boxes.append(box)
		deck.browse(0)
		await tap(deck.plus)
		check(deck.quantity==2,"Touch increments at "+str(viewport))
		await tap(deck.inspect)
		check(deck.inspecting,"Touch opens model at "+str(viewport))
		await tap(deck.done)
		check(not deck.inspecting and deck.quantity==2,"Return retains order")
	ScreenKit.pinned = ""
	Engine.time_scale = 1.
	print("FAIL" if failures else "PASS"," Spindle orders")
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
