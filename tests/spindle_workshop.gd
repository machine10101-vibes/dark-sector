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
	var ship: Dictionary = sim.player
	ship.pos = sim.city_pos+Vector2(310,0)
	ship.cargo = {"copper":1}
	ship.scrip = 600
	var hud = main.hud
	hud._open("city")
	await settle()
	hud.spindle.upgrades.pressed.emit()
	await settle()
	var dock = hud.dock
	dock._choose("signal_vane")
	var order: Dictionary = dock.order
	check(order.total == 30 and order.need == {"aluminum":1},"Incorrect shortage")
	sim.market.aluminum = 2
	check(not PlasmaHarvest.buy_supplies(sim,order),"Stale quote accepted")
	sim.market.erase("aluminum")
	ship.scrip = 29
	check(not PlasmaHarvest.buy_supplies(sim,order),"Insufficient funds")
	ship.scrip = 600
	ship.cargo.iron = Fit.stats(game.defs,ship).cargo_cap-1
	check(not PlasmaHarvest.buy_supplies(sim,order),"Hold overflow")
	ship.cargo.erase("iron")
	check(ship.scrip == 600 and ship.cargo == {"copper":1},"Partial transaction")
	dock.buy.pressed.emit()
	check(ship.scrip == 570 and ship.cargo.aluminum == 1 and not dock.buy.visible,"Purchase did not settle")
	check(not PlasmaHarvest.buy_supplies(sim,order),"Repeated purchase")
	dock._choose("rust_relic")
	check(not dock.buy.visible,"Locked shopping enabled")
	dock._expand("Paint")
	dock._preview_color("Iris")
	dock._restore()
	dock._restore()
	check(dock.paint == "Iris" and not ship.has("paint"),"Restore lost the paint preview")
	dock._expand("Hangar")
	check(dock.current == "rust_relic","Group selection lost")
	dock._next_ready()
	check(dock._available(dock.current),"No buildable option selected")
	dock._choose("plate_belt")
	dock._pin()
	dock._choose("composite_belt")
	check(dock.pinned.hp_max != dock.compare.hp_max and ship.modules.is_empty(),"Comparison changed ship")
	dock._pin()
	for id in ["screen_projector","signal_vane","hold_net","ready_rack","rust_relic"]:
		dock._choose(id)
		var vessel = dock.world.vessel
		check(vessel.has_node(id) and vessel.get_node(id).mesh.get_surface_count()==1,"Missing mesh "+id)
		dock._inspect()
		check(dock.world.focus == id and dock.world.camera.position.length()<20.5,"Inspection "+id)
		dock._reset()
	ship.modules = ["hold_net","ready_rack"]
	ship.sheared = ship.modules.duplicate()
	dock._choose("rust_relic")
	check(dock.displaced == "ready_rack" and dock.confirm.disabled,"Occupied mount")
	dock._choose("hold_net")
	check(not dock.world.vessel.has_node("hold_net"),"Disabled module visible")
	dock.repair.pressed.emit()
	check(ship.scrip==566 and ship.sheared==["ready_rack"] and dock.world.vessel.has_node("hold_net"),"Single repair")
	check(not sim.reseat("hold_net") and ship.scrip==566,"Double repair charged")
	check(sim.reseat() and ship.scrip==562,"Repair all regression")
	ship.cargo = {"circuit_lace":1,"copper":2,"gold":1}
	dock._choose("screen_projector")
	dock._apply()
	check(sim.works.active and ship.cargo.is_empty(),"Escrow")
	PlasmaHarvest._step_works(sim,10.)
	check(ship.max_screen == Fit.stats(game.defs,ship).screen and "screen_projector" in ship.modules,"Shield not live")
	dock._choose("cargo_blister")
	dock._apply()
	dock.exit.pressed.emit()
	await settle()
	var stage = main.sector.stage
	var vessel = stage.fleet[ship.id].obj
	check(vessel.has_node("screen_projector") and vessel.has_node("ready_rack"),"Flight lacks equipment")
	ship.sheared = ["ready_rack"]
	await settle()
	check(not stage.fleet[ship.id].obj.has_node("ready_rack"),"Flight did not remove sheared part")
	hud._open("city")
	await settle()
	hud.spindle.upgrades.pressed.emit()
	await settle()
	dock = hud.dock
	dock._expand("Cargo")
	check(dock.choices.has("cargo_blister") and not "cargo_blister" in ship.yard,"Missing bundled part")
	var defs: Dictionary = game.defs.duplicate(true)
	defs.ships.anvil.power = Fit.stats(defs,ship).power_draw + defs.modules.ion_booster.effects.power_draw
	check(not Fit.can_fit(defs,ship,"ion_booster"),"Disabled hardware released reactor reservation")
	if failures == 0:
		print("SPINDLE WORKSHOP PASS")
	quit(failures)
