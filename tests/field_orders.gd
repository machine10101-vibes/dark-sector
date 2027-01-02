extends SceneTree
## One deterministic fixture per field system. No account or live world required.
const Sortie := preload("res://surface/sortie.gd")
const Nav := preload("res://surface/field_nav.gd")
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		failed = true


func _run() -> void:
	for body in root.get_node("Game").defs.system.planets:
		_combat(body)
		_orders(body)
		_navigation(body)
	await _touch()
	if not failed:
		print("FIELD ORDERS PASS")
	quit(1 if failed else 0)


func _combat(body: Dictionary) -> void:
	var run := Sortie.new(body)
	run.units.clear()
	run.herd.clear()
	run.pos = Vector2.ZERO
	run.hp = 76
	run.shield = 16
	run.hurt = 2.8
	run.medkit()
	check(run.hurt==0. and run.meds==1 and run.shield==34,"Medkit resumes recovery after a hit")
	run.tick(1.,Vector2.ZERO,Vector2.ZERO,false)
	check(run.shield==43.,"Shield recharge after one second")
	run.magazine[1] = 0
	run.swap(1)
	check(run.loading==run.reload_duration(),"Empty gun starts reloading")
	run.swap(0)
	check(run.loading==0. and run.reserve[1]==32,"Swap cancels reload without spending ammo")
	var guard := {"hp":105,"pos":Vector2.UP*9.6,"tile":Vector2i.ZERO,"slot":0,"heavy":true}
	run.units = [guard]
	run.pulses = 2
	run.pulse()
	run.pulse()
	check(run.pulses==1 and guard.stun==3.,"A second pulse preserves its charge")
	run.magazine[0] = 5
	run.reload_clip()
	run.loading = run.reload_duration()*.5
	run.reload_clip()
	run.face = Vector2.UP
	run._shoot()
	check(guard.hp==76 and run.charged==-1,"Perfect reload primes exactly one round")
	run._shoot()
	check(guard.hp==57,"Ordinary follow-up")
	run.events.clear()
	run.grenade()
	check(run.pos.distance_to(run.events[0][1])>9.59 and run.drops.size()==1,"Grenade reaches a clear lock")
	run.pos = guard.pos
	run.reserve = [110,27]
	run._collect_supplies(.1)
	check(run.reserve==[120,31] and run.drops[0].ammo==[8,0],"Partial pickup preserves leftovers")
	run._collect_supplies(46.)
	check(run.drops.is_empty(),"Expire unused ammunition")


func _orders(body: Dictionary) -> void:
	for i in 3:
		var run := Sortie.new(body)
		run.traveled = 75.
		run.take_order(i)
		run.take_order((i+1)%3)
		check(run.assignment==i and run.progress()==0,"One order starting at acceptance")
		run.traveled += 180.
		run.defeats = 3
		run.mapped = {1:true,2:true,3:true,4:true}
		run._check_order()
		run._check_order()
		check(run.completed and [run.beacons,run.pulses,run.overdrive]==[[1,0,0.],[0,2,0.],[0,0,30.]][i],"Single reward "+str(i))


func _navigation(body: Dictionary) -> void:
	var run := Sortie.new(body)
	var nav := Nav.new()
	run.pos = Vector2.ZERO
	run.room = 2
	nav.planning = true
	var id: String = run.atlas.biome(Vector2.ZERO).id
	for point in [Vector2(5,0),Vector2(-6,0),Vector2(5,6)]:
		nav.signals.append({"material":id,"at":point,"kind":"ridge","tile":Vector2i(point)})
	nav.suggest(run,true)
	check(nav.draft.size()==2 and nav.distance(run,nav.draft)<16.1,"Select a shorter circuit with equal yield")
	check(not run.send_pack() and run.courier_ready,"Empty pack keeps courier")
	run.samples = 2
	run.pack[id] = 2
	var stock := run.remaining(id)
	check(run.send_pack() and not run.send_pack(),"One courier per landing")
	check(run.pack.is_empty() and run.bay.locker[id]==2 and run.remaining(id)==stock and nav.free_space(run)==0,"Transfer preserves hold and stock limits")


func _touch() -> void:
	var tones = load("res://audio/tones.gd").new()
	root.add_child(tones)
	var trip = load("res://surface/expedition.gd").new()
	root.add_child(trip)
	ScreenKit.pinned = "touch"
	trip.open("",tones)
	trip.set_process(false)
	for dimensions in [Vector2i(390,844),Vector2i(844,390),Vector2i(1024,768)]:
		root.size = dimensions
		trip.touchdown()
		var run = trip.run
		run.pack[run.atlas.biome(Vector2.ZERO).id] = 1
		run.samples = 1
		for id in ["pause","missions","take_1","cargo_log","courier","survey","filter"]:
			trip.overlay.queue_redraw()
			for frame in 3:
				await process_frame
			var hud = trip.overlay
			var rect: Rect2 = hud.zones.get(id,Rect2())
			check(rect.has_area() and Rect2(0,0,hud.w,hud.h).encloses(rect) and hud.pick(rect.get_center()*hud.k)==id,"Touchable "+id+" at "+str(dimensions))
			trip._press(2,rect.get_center()*hud.k)
			trip._lift(2)
		check(run.assignment==1 and not run.courier_ready and trip.nav.filter_index==1,"Accept, send and filter")
		for item in trip.nav.signals:
			check(item.has("material") and run.remaining(item.material)>0,"Only stocked resources")
		trip.command("plan")
		check(trip.nav.filter_index==0,"Planning restores the full list")
	ScreenKit.pinned = ""
	trip.queue_free()
	tones.queue_free()
	await process_frame
