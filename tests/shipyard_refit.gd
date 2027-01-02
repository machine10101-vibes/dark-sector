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
	ship.cargo = {"copper":1,"iron":1}
	ship.scrip = 600
	var hud = main.hud
	hud._open("city")
	await settle()
	hud.spindle.upgrades.pressed.emit()
	await settle()
	var dock = hud.dock
	var plan = dock.plan
	var buttons: Dictionary = dock.tools
	dock._choose("pulse_relay")
	buttons.add.pressed.emit()
	dock._choose("coil_cannon")
	check(buttons.add.disabled and buttons.add.text=="Slot full","Second weapon allowed")
	dock._choose("aegis_frame")
	dock.hardpoints[ship.slots.find("Plate")].pressed.emit()
	check(dock.current=="aegis_frame","Preview shortcut changed part")
	buttons.add.pressed.emit()
	buttons.review.pressed.emit()
	check(dock.reviewing and dock.compare.power_spare==29 and dock.compare.sensor==720,"Combined stats")
	check(plan.bill.need=={"copper":2,"iron":3,"gold":2,"wreck_plate":2} and plan.bill.seconds==14,"Shared bill")
	for id in ["pulse_relay","aegis_frame"]:
		check(dock.world.vessel.has_node(id),"Combined preview lost "+id)
	check(not dock.confirm.visible and not dock.pin.visible and not dock.buy.visible,"Review allows spending")
	buttons.next.pressed.emit()
	check(dock.current=="pulse_relay" and not dock.reviewing,"First missing part")
	check(ship.modules.is_empty() and ship.scrip==600 and ship.cargo=={"copper":1,"iron":1},"Dry run spent stock")
	ship.cargo = dock.recipes.aegis_frame.cost.duplicate()
	buttons.review.pressed.emit()
	buttons.next.pressed.emit()
	check(dock.current=="aegis_frame" and not sim.works.active,"First ready part")
	buttons.review.pressed.emit()
	buttons.clear.pressed.emit()
	check(plan.ids.is_empty() and not dock.reviewing and dock.confirm.visible,"Clear did not restore controls")
	plan.toggle(sim,dock.recipes,"ember_relic")
	check(plan.ids.is_empty(),"Locked print allowed")
	var hull: Dictionary = sim.defs.ships.anvil
	var power = hull.power
	hull.power = hull.power_draw+6
	plan.toggle(sim,dock.recipes,"pulse_relay")
	plan.toggle(sim,dock.recipes,"aegis_frame")
	check(plan.ids==["pulse_relay"],"Ignored combined reactor draw")
	hull.power = power
	plan.toggle(sim,dock.recipes,"pulse_relay")
	ship.cargo = {"alloy_billet":1}
	plan.toggle(sim,dock.recipes,"bond_plate")
	plan.toggle(sim,dock.recipes,"shard_lance")
	check(plan.bill.pours==2 and plan.bill.cost.alloy_billet==1,"Shared billet counted twice")
	plan.ids.clear()
	dock._choose("vector_drive")
	dock.inspect.pressed.emit()
	check(absf(cos(dock.world.yaw))>.99,"Engine nozzle angle")
	dock._orbit(Vector2(95,42))
	dock._zoom(.76)
	var pose := [dock.world.yaw,dock.world.elevation,dock.world.zoom]
	dock.restore.pressed.emit()
	dock.restore.pressed.emit()
	check(dock.world.focus=="vector_drive" and pose==[dock.world.yaw,dock.world.elevation,dock.world.zoom],"Lost inspection pose")
	for yaw in [PI*.5,0.,-PI*.5]:
		buttons.view.pressed.emit()
		check(is_equal_approx(dock.world.yaw,yaw) and dock.world.focus=="","Camera preset")
	dock._reset()
	ship.modules = ["pulse_relay","survey_pod","aegis_frame"]
	ship.sheared = ["pulse_relay","aegis_frame"]
	dock._choose("pulse_relay")
	check(not dock.world.vessel.has_node("pulse_relay"),"Offline part visible")
	dock.inspect.pressed.emit()
	check(dock.world.vessel.has_node("pulse_relay") and ship.sheared.size()==2,"Offline inspection")
	dock._reset()
	check(not dock.world.vessel.has_node("pulse_relay"),"Offline inspection leaked")
	dock._pin()
	ship.sheared = ["pulse_relay","survey_pod"]
	buttons.service.pressed.emit()
	check(ship.scrip==600 and ship.sheared.size()==2 and dock.pinned.is_empty(),"Stale quote or pin")
	ship.pos = sim.city_pos+Vector2(4000,0)
	buttons.service.pressed.emit()
	check(ship.scrip==600 and ship.sheared.size()==2,"Repair outside city")
	ship.pos = sim.city_pos+Vector2(310,0)
	ship.scrip = 7
	dock.refresh()
	check(buttons.service.disabled,"Insufficient funds")
	ship.scrip = 600
	dock.refresh()
	buttons.service.pressed.emit()
	buttons.service.pressed.emit()
	check(ship.sheared.is_empty() and ship.scrip==592,"Batch service charged incorrectly")
	dock.exit.pressed.emit()
	await settle()
	print("FAIL" if failures else "PASS"," shipyard refit")
	quit(1 if failures else 0)
