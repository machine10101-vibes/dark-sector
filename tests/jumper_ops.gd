extends SceneTree
## Deterministic bay visits. Exercise the same orders the touch HUD sends.
const Sortie := preload("res://surface/sortie.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, title: String) -> void:
	if not ok:
		failures += 1
		push_error(title)


func _logistics(body: Dictionary) -> void:
	var run := Sortie.new(body)
	var bay = run.bay
	var list: Array = bay.items(run.site)
	var a: String = list[1].id
	var b: String = list[2].id
	for i in 5:
		run._pack(list[1])
	for i in 3:
		run._pack(list[2])
	bay.operate(run,"ops")
	bay.operate(run,"duplicates")
	check(run.pack[a]==1 and run.pack[b]==1 and bay.locker[a]==4 and bay.locker[b]==2,"Retain one of each")
	bay.operate(run,"stack")
	bay.operate(run,"withdraw")
	bay.operate(run,"fill_pack")
	check(run.samples==8 and bay.pack_size(run)==8 and bay.locker.is_empty(),"Refill without duplicating")
	bay.operate(run,"store_all")
	bay.operate(run,"item_2")
	bay.operate(run,"withdraw")
	for i in 2:
		run._pack(list[2])
	bay.operate(run,"item_1")
	bay.operate(run,"withdraw")
	check(run.pack[a]==3 and bay.locker[a]==2 and "2 left" in bay.note,"Partial stack remainder")
	bay.operate(run,"meds")
	check(run.pack[a]==2 and bay.locker[a]==2 and bay.pack_size(run)==7,"Clear a slot when full")
	bay.operate(run,"store_all")
	bay.operate(run,"protect")
	bay.operate(run,"batch")
	bay.operate(run,"batch")
	check(bay.batch_size==5,"Five-unit batch")
	bay.operate(run,"beacon")
	check(run.beacons==0,"Blocked batch is atomic")
	bay.operate(run,"item_2")
	bay.operate(run,"beacon")
	check(run.beacons==5 and bay.locker.get(b,0)==0,"Five beacons issued")
	bay.operate(run,"item_1")
	bay.operate(run,"bundle")
	bay.operate(run,"pulses")
	check(run.beacons==6 and run.pulses==2 and bay.kits==8 and bay.spendable(run,a)==0,"Field kit and pulse costs")
	bay.operate(run,"pulses")
	check(run.pulses==2 and bay.locker[a]==1,"Keep one applies to Ops")
	run._pack(list[3])
	bay.operate(run,"forge")
	check(bay.selection==3,"Skip protected last item on entry")
	bay.operate(run,"ops")
	bay.operate(run,"courier")
	check(bay.kits==8,"Ready courier rejects repeat")
	run.send_pack()
	bay.operate(run,"courier")
	check(bay.kits==6 and run.courier_ready,"Courier restored")
	run._pack(list[3])
	check(run.send_pack(),"Second trip")
	bay.operate(run,"stim")
	bay.operate(run,"stim")
	check(bay.kits==5 and run.overdrive==20.,"No duplicate sprint")
	run.pos += Vector2.UP*12.
	bay.operate(run,"courier")
	check(not run.courier_ready and bay.kits==5,"No remote reset")


func _combat(body: Dictionary) -> void:
	var run := Sortie.new(body)
	var bay = run.bay
	run.hurt = 2.
	run.hp = 65.
	bay.operate(run,"treat")
	check(run.hurt==0. and run.hp==100.,"Clear recovery delay")
	run.magazine = [7,0]
	run.reserve = [24,0]
	bay.ammo = [60,0]
	run.reload_clip()
	bay.operate(run,"unload")
	check(run.loading==0. and bay.ammo[0]==84,"No reload without reserve")
	bay.operate(run,"rack0")
	check(not bay.stowed[0] and run.weapon==0,"Do not strand loaded gun")
	bay.operate(run,"rack1")
	bay.operate(run,"rack1")
	check(not bay.stowed[1] and run.weapon==0,"Dry retrieval keeps active weapon")
	bay.operate(run,"ops")
	bay.operate(run,"balance")
	bay.operate(run,"balance")
	check(bay.ammo==[54,0] and run.magazine==[7,8],"Single fair clip conversion")
	bay.operate(run,"prime")
	bay.operate(run,"prime")
	check(run.charged==0 and bay.ammo[0]==39,"One priming debit")
	run.face = Vector2.UP
	var target := {"pos":run.pos+Vector2.UP*2.,"heavy":false,"hp":100}
	run.units = [target]
	run._shoot()
	run._shoot()
	check(target.hp==52 and run.charged==-1,"Boost only first hit")
	run.magazine = [0,0]
	run.reserve = [0,8]
	bay.ammo = [0,0]
	bay.operate(run,"scatter")
	check(run.magazine[1]==8 and run.reserve[1]==0 and run.loading==0.,"Seat stored rounds")
	run.swap(0)
	bay.operate(run,"prep")
	check(run.weapon==1,"Leave fully serviced with a live weapon")
	bay.kits = 0
	run.courier_ready = false
	bay.operate(run,"courier")
	bay.operate(run,"stim")
	check(bay.kits==0 and not run.courier_ready and run.overdrive==0.,"No kit overdraft")


func _campaign(sim) -> void:
	var run := Sortie.new(sim.planet("mire"))
	run.use_hold(sim)
	var bay = run.bay
	var primary: Dictionary = bay.items(run.site)[1]
	for i in 7:
		run._pack(primary)
	var count: int = sim.deposits["mire/blue_resin"]
	bay.operate(run,"ops")
	bay.operate(run,"magnet")
	bay.operate(run,"magnet")
	check(run.samples==4 and not sim.jumper.has("magnet"),"One staged purchase")
	bay.operate(run,"protect")
	bay.operate(run,"anchor")
	check(not bay.plans.has("anchor") and run.samples==4,"Protect against partial install")
	bay.operate(run,"protect")
	bay.operate(run,"anchor")
	run.result = "orbit"
	check(run.settle(sim)=="ok" and sim.deposits["mire/blue_resin"]==count-7,"Commit both blueprints once")
	check(run.settle(sim)=="" and sim.deposits["mire/blue_resin"]==count-7,"No second debit")
	sim.from_dict(sim.to_dict())
	run = Sortie.new(sim.planet("vellum"))
	run.use_hold(sim)
	run.beacons = 1
	run.deploy()
	check(run.beacon_time==18.,"Cell persists to next planet")
	run.reserve = [0,0]
	run.drops = [{"at":run.pos+Vector2.UP*3.4,"life":4.,"ammo":[6,3]}]
	run.blocks = [Rect2(run.pos+Vector2(-1,-2),Vector2(2,1))]
	run._collect_supplies(.1)
	check(run.reserve==[0,0],"Magnet respects cover")
	run.blocks.clear()
	run._collect_supplies(.1)
	check(run.reserve==[6,3] and run.drops.is_empty(),"Magnet extends pickup")
	run._collect_supplies(.1)
	check(run.reserve==[6,3],"No duplicate pickup")


func _touch(main) -> void:
	main.menu.planetfall.emit()
	var trip = main.expedition
	trip.command("mire")
	trip.command("land")
	trip.touchdown(true)
	trip.command("skip")
	trip.command("jumper")
	var hud = trip.overlay
	for screen in [Vector2i(390,844),Vector2i(844,390),Vector2i(1024,768),Vector2i(1280,720)]:
		root.size = screen
		for tab in trip.run.bay.TABS:
			trip.command(tab)
			for i in 3:
				await process_frame
			for action in hud.zones:
				var rect: Rect2 = hud.zones[action]
				check(Rect2(0,0,hud.w,hud.h).encloses(rect),"Fits "+action)
				check(hud.pick(rect.get_center()*hud.k)==action,"Hit "+action)
				for other in hud.zones:
					if other!=action:
						check(not rect.intersects(hud.zones[other]),"Overlap "+action+" "+other)
		for action in trip.run.bay.OPS:
			check(hud.zones.has(action),"Missing order "+action)
	trip.command("storage")
	trip._key(KEY_6)
	check(trip.run.bay.page==5,"Keyboard shortcut")
	trip.run.courier_ready = false
	trip._press(1,hud.zones.courier.get_center()*hud.k)
	check(trip.run.courier_ready,"Tap restores courier")


func _landscapes() -> void:
	var grove := preload("res://surface/grove.gd").new()
	var detailed := 0
	for site in Sortie.Atlas.WORLDS:
		for item in Sortie.Atlas.WORLDS[site]:
			var mesh := grove._mesh(site,item.id,false)
			check(mesh == grove._mesh(site,item.id,false),"Shared crown "+item.id)
			check(mesh.get_surface_count()==1 and mesh.get_aabb().size.y>0.,"Renderable "+item.id)
			if not grove.trim.is_empty():
				detailed += 1
				var previous := 0
				for span in grove.trim:
					check(span.x>=previous and span.y>span.x and span.y<=mesh.surface_get_array_len(0),"Ordered detail spans")
					previous = span.y
	check(detailed==10,"Ten models with distance detail")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Engine.time_scale = 0.
	var game = root.get_node("Game")
	_landscapes()
	for body in game.defs.system.planets:
		_logistics(body)
		_combat(body)
	ScreenKit.pinned = "touch"
	await _touch(main)
	main.expedition.command("leave")
	main.expedition.command("pause")
	main.expedition.command("exit")
	await process_frame
	main._on_start("kestrel")
	_campaign(game.sim)
	main.queue_free()
	await process_frame
	print("JUMPER OPS PASS" if not failures else "JUMPER OPS FAIL")
	quit(int(failures>0))
