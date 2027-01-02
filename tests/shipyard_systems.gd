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
	var ids := ["pulse_relay","aegis_frame","vector_drive","survey_pod","tender_bay"]
	var base := Fit.stats(game.defs,ship)
	dock._choose("coil_cannon")
	dock.inspect.pressed.emit()
	check(dock.world.focus=="coil_cannon","Imported geometry not inspectable")
	dock._pin()
	dock._choose("pulse_relay")
	check(dock.world.focus=="pulse_relay","Inspection lost on selection")
	dock.recall.pressed.emit()
	check(dock.current=="coil_cannon" and dock.world.focus=="coil_cannon","Missed pin")
	dock._pin()
	dock.stats_view.pressed.emit()
	check(dock.handling and ship.scrip==600 and ship.modules.is_empty(),"Preview mutated loadout")
	for id in ids:
		var recipe: Dictionary = dock.recipes[id]
		ship.cargo = recipe.cost.duplicate()
		dock._choose(id)
		check(dock.world.vessel.has_node(id),"Missing preview "+id)
		dock._apply()
		check(sim.works.active and sim.works.id==id and ship.cargo.is_empty(),"Wrong payment "+id)
		PlasmaHarvest._step_works(sim,15.)
		check(id in ship.modules and not sim.works.active,"Missing install "+id)
		check(PlasmaHarvest.fabricate(sim,id)=="have","Duplicate "+id)
	var fitted := Fit.stats(game.defs,ship)
	check(fitted.gun.damage==base.gun.damage+5 and fitted.sensor==base.sensor+340,"Telemetry")
	check(fitted.hp_max==base.hp_max+28 and ship.max_screen==base.screen+18,"Aegis")
	check(fitted.thrust==base.thrust+10 and fitted.strafe_accel>base.strafe_accel,"Drive")
	check(fitted.cargo_cap==base.cargo_cap+32 and fitted.rearm==.25,"Support")
	var restored := SectorSim.new(game.defs)
	restored.from_dict(sim.to_dict())
	check(restored.player.modules==ids and Fit.stats(game.defs,restored.player)==fitted,"Save round trip")
	ship.sheared=["pulse_relay","survey_pod"]
	dock._choose("pulse_relay")
	check(dock.compare.sensor==base.sensor+180 and dock.quote.sensor==base.sensor,"Single repair prediction")
	check(ship.sheared.size()==2 and ship.scrip==600,"Forecast spent scrip")
	dock._repair()
	check(ship.sheared==["survey_pod"] and ship.scrip==596,"Repair cost")
	dock.hardpoints[3].pressed.emit()
	check(dock.current=="tender_bay","Hangar shortcut")
	dock.hardpoints[0].pressed.emit()
	check(dock.current=="survey_pod" and dock.repair.visible,"Broken utility shortcut")
	dock._repair()
	dock.exit.pressed.emit()
	await settle()
	for id in ids:
		check(main.sector.stage.fleet[ship.id].obj.has_node(id),"Missing in flight "+id)
	print("FAIL" if failures else "PASS"," shipyard systems")
	quit(1 if failures else 0)
