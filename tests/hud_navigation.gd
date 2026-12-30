extends SceneTree

var failed := false
var trip


func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)


func _initialize() -> void:
	call_deferred("_run")


func redraw() -> void:
	for i in 3:
		await process_frame


func tap(id: String) -> void:
	var hud = trip.overlay
	if not hud.zones.has(id):
		check(false,"Missing button "+id)
		return
	var event := InputEventScreenTouch.new()
	event.index = 2
	event.position = hud.zones[id].get_center()*hud.k
	event.pressed = true
	trip._input(event)
	event.pressed = false
	trip._input(event)
	await redraw()


func route_tap(ribbon, x: float) -> void:
	var event := InputEventScreenTouch.new()
	event.position = Vector2(x,48)*ribbon.unit
	event.pressed = true
	ribbon._gui_input(event)
	await redraw()


func _run() -> void:
	# Headless Godot otherwise reports a 64 px square and scales up touch targets.
	ScreenKit.pinned = "desk"
	root.size = Vector2i(1280,720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await redraw()
	Engine.time_scale = 0.
	main.menu.planetfall.emit()
	trip = main.expedition
	trip.command("mire")
	trip.command("biome_1")
	trip.command("land")
	trip.command("skip")
	await redraw()
	var run = trip.run
	await tap("log")
	await tap("track_venom_sac")
	check(trip.screen=="walk" and trip.nav.pin.has("hunt"),"Find the source of a creature drop")
	var hunter: Dictionary = run.units.filter(func(u): return u.tile==trip.nav.pin.hunt and u.has("species")).front()
	hunter.pos.x += 1.
	check(trip.nav.objective(run).at==hunter.pos-run.base,"Update bearing when a tracked hunter moves")
	await tap("stop_tracking")
	check(trip.nav.tracking=="" and trip.nav.pin.is_empty(),"Cancel guidance")
	await tap("log")
	await tap("track_spore_silk")
	check(trip.nav.tracking=="spore_silk" and run.samples==0,"Track without gathering remotely")
	var first: Dictionary = trip.nav.pin
	run.mapped[first.tile] = true
	run.outcrops[first.tile[0]].done = true
	check(trip.nav.objective(run).tile!=first.tile and trip.nav.pin.material=="spore_silk","Chain next matching source")
	run.mapped.erase(first.tile)
	run.outcrops[first.tile[0]].done = false
	run.room = 0
	check(trip.nav.objective(run).kind=="home","Full cargo overrides the hunt")
	run.room = 99
	var stock: int = run.stocks["mire/spore_silk"]
	run.stocks["mire/spore_silk"] = 0
	check(trip.nav.objective(run).get("material")!="spore_silk" and trip.nav.tracking=="","Ignore depleted deposits")
	await tap("log")
	check(not trip.overlay.zones.has("track_spore_silk"),"Empty deposits disabled")
	run.stocks["mire/spore_silk"] = stock
	await tap("resume")
	await tap("survey")
	check(trip.screen=="survey" and trip.nav.signals.size()>5,"Open local map")
	var clock: float = run.elapsed
	trip._process(.1)
	check(run.elapsed==clock and trip.fire_id==-5,"Survey freezes combat and releases fire")
	await tap("more")
	check(trip.nav.page==1,"Second page")
	await tap("pin_5")
	check(trip.screen=="walk" and trip.nav.pin==trip.nav.signals[5],"Choose a distant site")
	var direction: Vector2 = trip.nav.delta(run,trip.nav.pin)
	check(direction.rotated(trip.yard.yaw).normalized().is_equal_approx(Vector2.UP),"Point camera at signal")
	run.pos += Vector2(96,0)
	run._stream()
	var after: Vector2 = trip.nav.delta(run,trip.nav.objective(run))
	check((after+Vector2(96,0)).is_equal_approx(direction),"Stable waypoint after origin shift")
	run.pos = run.base+Vector2(0,5)
	run._stream()
	trip._key(KEY_M)
	await redraw()
	await tap("dot_0")
	check(trip.screen=="walk" and trip.nav.pin==trip.nav.signals[0],"Tap nearest signal")
	var item: Dictionary = trip.nav.pin
	run.pos = run.base+item.at
	run.tick(.01,Vector2.ZERO,Vector2.ZERO,false)
	trip.command("scan")
	check(run.mapped.has(item.tile) and trip.nav.objective(run)!=item,"Advance after harvest")
	trip._key(KEY_M)
	await redraw()
	await tap("home")
	check(trip.nav.pin.kind=="home" and trip.screen=="walk","Guide home")
	await tap("suit_log")
	check(trip.gear_log and trip.screen=="pause","Suit opens equipment")
	await tap("cargo_log")
	check(not trip.gear_log,"Cargo tab")
	await tap("survey")
	check(trip.screen=="survey","Log to radar")
	trip._key(KEY_ESCAPE)
	await redraw()
	run.magazine[0] = 2
	await tap("load")
	check(run.loading>0. and trip.fire_id==-5,"Tap active weapon to reload")
	await tap("two")
	check(run.weapon==1 and run.loading==0.,"Swap weapons")
	trip.command("exit")
	await redraw()
	main._on_start("kestrel")
	await redraw()
	var sim = root.get_node("Game").sim
	var console = main.hud.cluster
	var ribbon = main.hud.ribbon
	check(ribbon.visible and ribbon.displayed=="cinder","Show nearest destination on the helm")
	var focus: Dictionary = sim.focus.duplicate()
	await route_tap(ribbon,385.)
	check(console.route.id!="cinder" and sim.focus==focus and sim.helm.course.is_empty(),"Preview without changing helm or focus")
	await route_tap(ribbon,160.)
	check(console.preview=="" and console.route.id=="cinder","Dismiss preview")
	var planet = sim.planet("mire")
	sim.focus = {"kind":"planet","id":planet.id,"pos":planet.pos,"radius":planet.radius,"name":planet.name}
	console.read(sim)
	check(console.route_mode=="plot" and console.route.id=="mire" and sim.helm.course.is_empty(),"Passive preview")
	await redraw()
	await route_tap(ribbon,299.)
	check(sim.helm.course.get("id")=="mire","Plot from console")
	console.read(sim)
	check(console.route_mode=="cancel_course","Autopilot control")
	console.browse(sim,1)
	check(console.route.id=="mire" and console.preview=="","Do not browse away from an active course")
	console.command.emit("cancel_course","mire")
	check(sim.helm.course.is_empty(),"Cancel autopilot")
	sim.player.pos = planet.pos+Vector2(planet.radius+40.,0)
	console.command.emit("plot","mire")
	check(not is_instance_valid(main.expedition),"Reject stale course button")
	console.read(sim)
	check(console.route_mode=="land","Offer landing inside range")
	console.command.emit("land","mire")
	check(is_instance_valid(main.expedition) and main.expedition.body.id=="mire","Open landing map")
	main.queue_free()
	await process_frame
	if not failed:
		print("HUD NAVIGATION PASS")
	quit(1 if failed else 0)
