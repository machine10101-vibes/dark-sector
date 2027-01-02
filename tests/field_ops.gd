extends SceneTree
## Run with godot --headless -s tests/field_ops.gd after importing the project.
const Sortie := preload("res://surface/sortie.gd")
const Nav := preload("res://surface/field_nav.gd")
var failed := false
var trip


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _initialize() -> void:
	call_deferred("_run")


func _weapons(body: Dictionary) -> void:
	for slot in 2:
		var run := Sortie.new(body)
		run.swap(slot)
		if slot==1:
			run.bay.plans.cinder = true
		run.magazine[slot] = 1
		run.reserve[slot] = 3
		run.reload_clip()
		run.tick(run.reload_duration()*.55,Vector2.ZERO,Vector2.ZERO,false)
		check(run.snap_ready(),"Reload band scales with weapon and research")
		run.reload_clip()
		check(run.loading==0. and run.magazine[slot]==4 and run.reserve[slot]==0,"Quick reload conserves ammunition")
		run.reserve[slot] = 1
		run.reload_clip()
		run.reload_clip()
		run.tick(run.reload_duration()*.55,Vector2.ZERO,Vector2.ZERO,false)
		run.reload_clip()
		check(run.loading>0. and not run.snap_ready(),"One attempt per reload")
		run.tick(run.reload_duration()*.5,Vector2.ZERO,Vector2.ZERO,false)
		check(run.magazine[slot]==5 and run.reserve[slot]==0,"Ordinary reload still completes")


func _fight(body: Dictionary) -> void:
	var run := Sortie.new(body,Vector2(13,8))
	var hunter: Dictionary = run.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
	run.units = [hunter]
	run.pos = Vector2.ZERO
	hunter.pos = Vector2(0,-1)
	hunter.target = run.pos
	hunter.travel = .01
	run.evade(Vector2.RIGHT)
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	check(run.counter>0. and run.shield==60.,"Dash through a real impact on "+body.name)
	hunter.pos = run.pos+Vector2.UP*4.
	run.face = Vector2.DOWN
	run._shoot()
	check(run.counter>0.,"A miss does not spend the counter")
	run.face = Vector2.UP
	run._shoot()
	check(run.counter==0. and hunter.hp==hunter.max-38,"Double the first hit")
	run._shoot()
	check(hunter.hp==hunter.max-57,"Normal damage resumes")
	hunter.pos = Vector2(12,0)
	check(run.nearest(10.)==Vector2.ZERO and run.nearest(26.)==Vector2.RIGHT,"Respect each weapon's range")
	run.pulses = 1
	run.blocks.append(Rect2(3,-1,1,2))
	run.pulse()
	check(run.pulses==1 and not hunter.has("stun"),"Cover shields targets and saves the charge")
	run.blocks.pop_back()
	hunter.wind = .4
	hunter.travel = .25
	run.pulse()
	var point: Vector2 = hunter.pos
	run._enemy(hunter,.1)
	check(run.pulses==0 and hunter.travel==0. and hunter.wind==0. and hunter.pos==point,"Pulse interrupts attacks")
	run._enemy(hunter,3.)
	check(hunter.stun==0.,"Temporary stun")


func _recover(body: Dictionary) -> void:
	var run := Sortie.new(body,Vector2(13,8))
	var nav := Nav.new()
	var hunter: Dictionary = run.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
	var spot: Vector2 = hunter.pos
	var id: String = run.Atlas.EXTRAS[run.site][1].id
	run.samples = run.bay.capacity()
	run.pack[run.Atlas.EXTRAS[run.site][0].id] = run.samples
	run._damage(hunter,500)
	check(run.caches.size()==1 and not run.pack.has(id),"Full pack marks drop")
	run.pos = spot
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	run.scan()
	check(run.caches.size()==1,"Cannot recover into full pack")
	run.pos = Vector2(160,32)
	run._stream()
	check(nav.track(run,id) and nav.pin.kind=="cache" and nav.pin.at.is_equal_approx(spot),"Cache survives terrain unloading")
	check(nav.objective(run).kind=="home","Full pack redirects to jumper")
	run.pos = run.base+run.bay.RAMP
	run._stream()
	run.bay.operate(run,"store_all")
	check(nav.objective(run).kind=="cache","Resume recovery after unloading")
	run.pos = run.base+spot
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	run.scan()
	run.scan()
	check(run.caches.is_empty() and run.pack.get(id)==1 and run.bay.pack_size(run)==1,"Recover exactly once")


func redraw() -> void:
	for i in 3:
		await process_frame


func tap(id: String) -> void:
	var hud = trip.overlay
	if not hud.zones.has(id):
		check(false,"Missing control "+id)
		return
	var touch := InputEventScreenTouch.new()
	touch.position = hud.zones[id].get_center()*hud.k
	touch.index = 1
	touch.pressed = true
	trip._input(touch)
	touch.pressed = false
	trip._input(touch)
	await redraw()


func _settlement() -> void:
	var sim := SectorSim.new(root.get_node("Game").defs)
	sim.new_game("kestrel")
	var run := Sortie.new(sim.planet("vellum"),Vector2(13,8))
	run.use_hold(sim)
	var key := run.Atlas.stock_key("vellum","frost_pelt")
	var before: int = sim.deposits[key]
	var hunter = run.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
	run.room = 0
	run._damage(hunter,500)
	check(run.settle(sim)=="" and sim.deposits[key]==before,"No early charge for a marked trophy")
	run.room = 1
	run.pos = hunter.pos
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	run.scan()
	run.result = "orbit"
	check(run.settle(sim)=="ok" and run.settle(sim)=="","Settle recovered cargo exactly once")
	check(sim.deposits[key]==before-1 and sim.player.cargo.get("frost_pelt")==1 and sim.pdo_alert,"Preserve stock and heat")


func _run() -> void:
	var planets = root.get_node("Game").defs.system.planets
	_weapons(planets[0])
	_settlement()
	for body in planets:
		_fight(body)
		_recover(body)
	var tones = load("res://audio/tones.gd").new()
	root.add_child(tones)
	trip = load("res://surface/expedition.gd").new()
	root.add_child(trip)
	Engine.time_scale = 0.
	trip.open("",tones)
	trip.command("mire")
	trip.command("biome_1")
	trip.touchdown()
	await redraw()
	var run = trip.run
	var nav = trip.nav
	for dimensions in [Vector2i(390,844),Vector2i(844,390),Vector2i(1280,720)]:
		root.size = dimensions
		await redraw()
		await tap("survey")
		await tap("plan")
		await tap("pin_0")
		await tap("pin_1")
		await tap("pin_1")
		await tap("more")
		await tap("pin_5")
		check(nav.draft==[nav.signals[0],nav.signals[5]],"Add, remove and page through stops")
		await tap("optimize")
		check(nav.draft.size()==2,"Touch optimization preserves stops")
		var order: Array = nav.draft.duplicate()
		await tap("start_route")
		check(trip.screen=="walk" and nav.route.size()==3,"Launch route with jumper return")
		var first: Dictionary = nav.route[0]
		run.room = 0
		check(nav.objective(run).kind=="home","Pause route when full")
		run.room = 99
		check(nav.objective(run)==first,"Resume route after unloading")
		run.mapped[first.tile] = true
		check(nav.objective(run)==order[1],"Advance to second stop")
		run.mapped.erase(first.tile)
		await tap("survey")
		await tap("clear_pin")
		check(nav.route.is_empty(),"Clear route")
		run.pulses = 1
		run.beacons = 1
		run.beacon_time = 0.
		await redraw()
		for id in trip.overlay.zones:
			if id!="deploy":
				check(not trip.overlay.zones.deploy.intersects(trip.overlay.zones[id]),"Beacon clear of "+id)
		await tap("deploy")
		check(run.beacons==0 and run.beacon_time>0.,"Touch deployment")
		for id in trip.overlay.zones:
			if id!="pulse":
				check(not trip.overlay.zones.pulse.intersects(trip.overlay.zones[id]),"Pulse clear of "+id)
		# Each screen-size trial needs an eligible target while simulation time is frozen.
		for unit in run.units:
			unit.stun = 0.
		await tap("pulse")
		check(run.pulses==0,"Touch pulse")
	check(trip.yard.wave!=null and trip.yard.wave.visible,"Pulse wave rendered")
	var hunter = run.units.filter(func(u): return u.tile==Vector2i.ZERO).front()
	run.room = 0
	run._damage(hunter,500)
	var token := [hunter.tile,"cache"]
	await redraw()
	check(trip.yard.actors.has(token),"Cache model present")
	run.room = 99
	run.pos = hunter.pos
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	await redraw()
	await tap("scan")
	check(not trip.yard.actors.has(token) and run.pack.get("venom_sac")==1,"Collect and remove the case")
	var relay = run.regions[Vector2i.UP]
	run.pos = relay.pos
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	run.scan()
	run.scan()
	check(run.pulses==1,"Only one charge per relay")
	trip._key(KEY_F)
	run.magazine[0] = 2
	trip._key(KEY_R)
	run.loading = run.reload_duration()*.4
	await redraw()
	await tap("load")
	check(run.loading==0. and run.magazine[0]==30,"Quick reload by touch")
	trip.queue_free()
	tones.queue_free()
	await process_frame
	if not failed:
		print("FIELD OPS PASS")
	quit(1 if failed else 0)
