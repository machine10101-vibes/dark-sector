extends SceneTree
const Sortie := preload("res://surface/sortie.gd")
var failed := false


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.menu.planetfall.emit()
	var t = main.expedition
	t.command("land")
	check(t.shuttle != null and t.screen=="descent","Launch model")
	for i in 34:
		t._process(.1)
	check(t.screen=="landing" and not t.yard.pilot.visible,"Braking")
	for i in 36:
		t._process(.1)
	check(t.screen=="walk" and t.yard.pilot.visible and t.yard.jumper.ramp.rotation.x<0,"Ramp lowered")
	t.command("jumper")
	t.command("guard")
	t.command("armory")
	t.command("scatter")
	check(t.run.weapon==1 and t.run.bay.page==2,"Equip scattergun")
	var time: float = t.run.elapsed
	t._process(.1)
	check(t.run.elapsed==time,"Pause while servicing")
	t.command("leave")
	t.run.pos += Vector2.UP*12.
	t.command("jumper")
	check(t.screen=="walk","Proximity lock")
	t.command("exit")
	await process_frame
	main._on_start("kestrel")
	var sim = root.get_node("Game").sim
	var old: Dictionary = sim.to_dict()
	old.erase("jumper")
	sim.from_dict(old)
	check(sim.jumper.is_empty(),"Legacy profile")
	for body in sim.planets:
		var site: String = body.id
		var pins: Array = Sortie.Atlas.new(body).chart().pins
		var id: String = Sortie.Atlas.EXTRAS[site][0].id
		var key := Sortie.Atlas.stock_key(site,id)
		var start: int = sim.deposits[key]
		var run := Sortie.new(body,pins[0])
		run.use_hold(sim)
		var bay = run.bay
		bay.selection = 4
		run._pack(Sortie.Atlas.EXTRAS[site][0])
		bay.operate(run,"store")
		check(bay.locker.get(id)==1 and run.pack.is_empty() and run.remaining(id)==start-1,"Locked stock")
		bay.operate(run,"withdraw")
		check(run.pack.get(id)==1 and bay.locker.is_empty(),"Retrieve")
		run._pack(Sortie.Atlas.EXTRAS[site][0])
		bay.operate(run,"store_all")
		bay.operate(run,"study")
		bay.operate(run,"study")
		check(bay.locker.get(id)==1 and bay.plans.has(site) and run.remaining(id)==start-2,"Debit R&D once")
		check(sim.deposits[key]==start and not sim.jumper.has(site),"No early campaign write")
		bay.operate(run,"guard")
		run.hp = 11.
		run.meds = 0
		bay.operate(run,"treat")
		check(run.hp==100. and run.meds==2 and bay.kits==2 and run.shield==bay.shield_cap(),"Medical locker")
		run.magazine[0] = 0
		run.reserve[0] = 6
		run.reload_clip()
		for frame in 36:
			run.tick(.05,Vector2.ZERO,Vector2.ZERO,false)
		check(run.magazine[0]==6 and run.reserve[0]==0,"Finite reload")
		bay.operate(run,"supply")
		check(run.magazine[0]==30 and run.reserve[0]==120 and bay.ammo[0]==96,"Accounted resupply")
		run.pos += Vector2(65,0)
		run._stream()
		bay.operate(run,"rounds")
		check(bay.locker.get(id)==1,"Remote fabrication refused")
		run.pos = run.base+bay.RAMP
		run._stream()
		check(bay.accessible(run),"Relocate jumper after rebase")
		run.result = "orbit"
		check(run.settle(sim)=="ok" and run.settle(sim)=="","Settle once")
		check(sim.deposits[key]==start-2 and sim.player.cargo.get(id)==1 and sim.jumper.has(site),"Consumed and stored accounting")
		var aborted := Sortie.new(body)
		aborted.use_hold(sim)
		aborted.bay.selection = 4
		aborted.bay.operate(aborted,"meds")
		aborted.result = "down"
		check(aborted.settle(sim)=="" and sim.player.cargo.get(id)==1,"Abort restores cargo")
		var make := Sortie.new(body)
		make.use_hold(sim)
		make.bay.selection = 4
		make.bay.operate(make,"barrel" if site=="cinder" else "rounds")
		make.result = "orbit"
		make.settle(sim)
		check(not sim.player.cargo.has(id) and sim.jumper.has("barrel"),"Forge uses one hold unit")
		var saved: Dictionary = sim.to_dict()
		sim.from_dict(saved)
		check(sim.jumper.has(site) and sim.jumper.rig==1,"Saved upgrades")
	var loaded := Sortie.new(sim.planet("vellum"))
	loaded.use_hold(sim)
	check(loaded.shield==105.,"Suit and research bonuses")
	main.queue_free()
	await process_frame
	if not failed:
		print("JUMPER PASS")
	quit(1 if failed else 0)
