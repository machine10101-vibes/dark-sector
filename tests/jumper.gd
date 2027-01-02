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
	t._key(KEY_2)
	t.command("guard")
	t._process(.1)
	check(t.yard.pilot.visible and t.yard.pilot.armor.visible,"Preview heavy suit")
	t._key(KEY_3)
	t.command("scatter")
	check(t.run.weapon==1 and t.run.bay.page==2,"Equip scattergun")
	var time: float = t.run.elapsed
	t._process(.1)
	check(t.run.elapsed==time,"Pause while servicing")
	check(t.yard.jumper.workshop.visible and t.yard.jumper.workshop.lids[0].rotation.x>1.5,"Cabinets fully open")
	t.command("unload")
	check(t.run.reserve[1]==24 and t.run.bay.ammo[1]==72,"Store one clip")
	t.command("top_up")
	check(t.run.reserve[1]==32 and t.run.bay.ammo[1]==64,"Take one clip")
	t.command("rack1")
	t._process(.02)
	check(t.run.weapon==0 and t.run.bay.stowed[1] and t.yard.jumper.workshop.cradles[1].visible,"Weapon in rack")
	check(t.run.bay.ammo[1]==104 and t.run.reserve[1]==0 and t.run.magazine[1]==0,"Store gun and rounds")
	t.command("rack0")
	check(not t.run.bay.stowed[0],"Cannot store last weapon")
	t.command("leave")
	t.command("two")
	check(t.run.weapon==0 and t.run.bay.speed()>4.9,"No remote retrieval")
	t.command("jumper")
	t.command("rack1")
	check(t.run.weapon==1 and t.run.bay.ammo[1]==64 and t.run.reserve[1]==32 and t.run.magazine[1]==8,"Take weapon and ammunition")
	t.command("leave")
	check(t.yard.pilot.armor.visible and t.yard.pilot.shotgun.visible and not t.yard.pilot.rifle.visible,"Pilot shows equipment")
	t.run.pos += Vector2.UP*12.
	t.command("jumper")
	check(t.screen=="walk","Proximity lock")
	t.run.pos = t.run.base+t.run.bay.RAMP
	t.command("jumper")
	t.command("return")
	check(t.screen=="ascent" and t.run.result=="","No early extraction")
	for j in 18:
		t._process(.1)
	check(not t.yard.jumper.workshop.visible and not t.yard.pilot.visible,"Secure workshop")
	t.command("skip")
	t.command("skip")
	check(t.screen=="closed" and t.run.result=="orbit","Extract exactly once")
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
		var limit: int = bay.reserve_cap(0)
		check(run.magazine[0]==30 and run.reserve[0]==limit and bay.ammo[0]==240-limit-24,"Accounted resupply")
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
		var lab := Sortie.new(body,pins[0])
		lab.use_hold(sim)
		lab._pack(Sortie.Atlas.EXTRAS[site][0])
		lab.bay.operate(lab,"advanced")
		check(lab.samples==1 and lab.bay.used.is_empty(),"Partial project takes nothing")
		lab.bay.operate(lab,"store_all")
		lab._pack(Sortie.Atlas.EXTRAS[site][1])
		lab.bay.operate(lab,"advanced")
		lab.bay.operate(lab,"advanced")
		check(lab.bay.plans.has(site+"_2") and lab.samples==0 and lab.bay.used.size()==2,"Two inputs exactly once")
		lab.result = "orbit"
		check(lab.settle(sim)=="ok" and sim.deposits[key]==start-3,"Debit developed materials")
		var saved: Dictionary = sim.to_dict()
		sim.from_dict(saved)
		check(sim.jumper.has(site) and sim.jumper.rig==1,"Saved upgrades")
	var loaded := Sortie.new(sim.planet("vellum"))
	loaded.use_hold(sim)
	check(loaded.bay.capacity()==12 and loaded.bay.reserve_cap(0)==180 and loaded.bay.reserve_cap(1)==48,"Researched capacities")
	loaded.evade(Vector2.UP)
	check(loaded.dash_cd==1.8,"Dash regulator")
	check(loaded.shield==105.,"Suit and research bonuses")
	main.queue_free()
	await process_frame
	if not failed:
		print("JUMPER PASS")
	quit(1 if failed else 0)
