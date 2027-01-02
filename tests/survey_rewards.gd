extends SceneTree
## Run after import with godot --headless -s tests/survey_rewards.gd
const Sortie := preload("res://surface/sortie.gd")
const Nav := preload("res://surface/field_nav.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _route(run) -> void:
	var nav := Nav.new()
	nav.planning = true
	for x in [1,9,2,7,4]:
		nav.toggle_stop({"kind":"ridge","tile":Vector2i(x,0),"at":Vector2(x,5)})
	var before := nav.distance(run,nav.draft)
	nav.optimize(run)
	var best := nav.distance(run,nav.draft)
	check(best<before and is_equal_approx(best,9.+Vector2(9,5).distance_to(run.bay.RAMP)),"Shortest closed route")
	nav.start_route(run)
	var first: Dictionary = nav.route[0]
	run.pos = Vector2(10,5)
	nav.detour = true
	check(nav.objective(run).kind=="home" and nav.route.size()==6,"Detour keeps the stops")
	run.pos = run.bay.RAMP
	check(nav.objective(run)==first and not nav.detour,"Resume route at ramp")
	nav.select({})
	nav.planning = true
	nav.toggle_stop(first)
	nav.start_route(run)
	check(nav.route.size()==2,"Can plan again after optimization")


func _combat(run) -> void:
	run.units.clear()
	var guard := {"id":999,"slot":0,"tile":Vector2i.ZERO,"pos":Vector2(6.3,5),"hp":105}
	run.units.append(guard)
	run.face = Vector2.RIGHT
	run.grenade()
	check(guard.hp==105,"A solid cargo container stops splash damage")
	run.grenade_cd = 0.
	guard.pos = Vector2(2,5)
	run.grenade()
	check(run.units.is_empty(),"Exposed target takes blast damage")
	run.hp = 84.
	run.shield = 5.
	run.medkit()
	run.medkit()
	check(run.shield==27. and run.hp==100. and run.meds==1,"Medkit converts half of surplus once")
	run.magazine[0] = 1
	run.reserve[0] = 0
	run._shoot()
	check(run.weapon==1 and run.magazine[1]==8,"Last round switches without firing spare")
	run.bay.operate(run,"rack0")
	run.magazine[1] = 1
	run.reserve[1] = 0
	run._shoot()
	check(run.weapon==1,"Never retrieve a stowed weapon remotely")


func _survey(run) -> void:
	var first = run.regions[Vector2i.ZERO]
	var relay = run.regions[Vector2i.UP]
	var extra = run.outcrops[Vector2i.UP]
	for entry in [first,relay,extra]:
		run.pos = entry.pos
		run.tick(0.,Vector2.ZERO,Vector2.ZERO,false)
		run.scan()
		run.scan()
	check(run.survey_paid and run.pulses==2 and run.beacons==1,"Three different surveys pay once")
	run.shield = 0.
	run.hurt = 2.
	run.deploy()
	run.tick(.5,Vector2.ZERO,Vector2.ZERO,false)
	check(run.beacons==0 and run.shield==6.,"Shield repaired while under fire")
	var point: Vector2 = run.beacon_at
	run.pos = run.base+point+Vector2.RIGHT*70
	run.tick(.25,Vector2.ZERO,Vector2.ZERO,false)
	check(run.shield==6.,"No remote shield repair")
	run.pos = run.base+point
	run.tick(.25,Vector2.ZERO,Vector2.ZERO,false)
	check(run.shield==9.,"Beacon stays at the same world position")
	run.beacon_time = .05
	run.tick(.25,Vector2.ZERO,Vector2.ZERO,false)
	check(is_equal_approx(run.shield,9.6) and run.beacon_time==0.,"Final repair limited to remaining time")
	var found := {}
	for x in range(25):
		run.pos = run.base+Vector2(x*32,0)
		run._stream()
		for entry in run.regions.values():
			if found.has(entry.kind) or entry.kind not in ["ruin","vent"]:
				continue
			found[entry.kind] = true
			run.pos = entry.pos
			run.nearby = entry
			if entry.kind=="ruin":
				run.scan()
				check(not entry.done,"Ruin locked while guarded")
				for unit in run.units.duplicate():
					if unit.tile==entry.tile:
						run._damage(unit,999)
				run.reserve = [0,30]
				run.scan()
				run.scan()
				check(run.meds==3 and run.reserve==[30,32],"Salvage once and respect reserve limit")
			else:
				run.dash_cd = 2.
				run.scan()
				check(run.overdrive==20. and run.dash_cd==0.,"Vent refreshes dash")
		if found.size()==2:
			break
	check(found.size()==2 and run.beacons==0,"Both landmarks spawn without duplicate survey rewards")
	run.tick(.01,Vector2.RIGHT,Vector2.ZERO,false)
	check(is_equal_approx(run.velocity.length(),run.bay.speed()*1.35),"Vent sprint speed")
	run.overdrive = .005
	run.tick(.01,Vector2.RIGHT,Vector2.ZERO,false)
	check(is_equal_approx(run.velocity.length(),run.bay.speed()),"Sprint expires")


func _forge(sim) -> void:
	var run := Sortie.new(sim.planet("cinder"))
	run.use_hold(sim)
	run.bay.operate(run,"beacon")
	check(run.beacons==0,"No free fabrication")
	var stock: int = sim.deposits.cinder
	run.pos = run.regions[Vector2i.ZERO].pos
	run.tick(0.,Vector2.ZERO,Vector2.ZERO,false)
	run.scan()
	run.pos = run.bay.RAMP
	run.bay.operate(run,"beacon")
	check(run.beacons==1 and run.samples==0 and sim.deposits.cinder==stock,"Stage fabrication until extraction")
	run.result = "orbit"
	check(run.settle(sim)=="ok" and run.settle(sim)=="" and sim.deposits.cinder==stock-1,"Charge only once on extraction")


func _run() -> void:
	var defs = root.get_node("Game").defs
	var sim := SectorSim.new(defs)
	sim.new_game("kestrel")
	_forge(sim)
	_combat(Sortie.new(sim.planet("cinder")))
	_route(Sortie.new(sim.planet("cinder")))
	for body in defs.system.planets:
		_survey(Sortie.new(body))
	if not failures:
		print("SURVEY REWARDS PASS")
	quit(1 if failures else 0)
