extends SceneTree
const Sortie := preload("res://surface/sortie.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._on_start("kestrel")
	var sim = root.get_node("Game").sim
	for site in ["cinder","mire","vellum"]:
		var run := Sortie.new(sim.planet(site))
		run.use_hold(sim)
		var bay = run.bay
		var list: Array = bay.items(site)
		var id: String = list[1].id
		bay.selection = 1
		for i in 3:
			run._pack(list[1])
		bay.operate(run,"stack")
		bay.operate(run,"store")
		check(bay.locker.get(id)==3 and run.samples==3 and run.pack.is_empty(),"stack preserves samples")
		bay.operate(run,"withdraw")
		bay.operate(run,"protect")
		bay.operate(run,"batch")
		bay.operate(run,"beacon")
		check(run.beacons==0 and run.pack[id]==3 and bay.used.is_empty(),"reject protected batch atomically")
		bay.operate(run,"protect")
		bay.operate(run,"beacon")
		check(run.beacons==3 and run.samples==0 and bay.used[id]==3,"batch cost and yield")
		run._pack(list[2])
		bay.operate(run,"next")
		check(bay.selection==2,"skip depleted stock")
		bay.operate(run,"master")
		check(not bay.plans.has(site+"_3") and run.samples==1,"prerequisite")
		bay.plans[site]=true
		bay.operate(run,"advanced")
		check(list[4].name in bay.note and list[5].name in bay.note,"all missing ingredients")
		run._pack(list[4])
		run._pack(list[5])
		bay.operate(run,"advanced")
		run._pack(list[1])
		bay.operate(run,"master")
		check(run.samples==2 and run.pack[id]==1,"insufficient materials do not debit")
		run._pack(list[1])
		bay.operate(run,"master")
		bay.operate(run,"master")
		check(run.samples==0 and bay.plans.get(site+"_3",false) and not sim.jumper.has(site+"_3"),"install once, stage until extraction")
		var start: int = sim.deposits[Sortie.Atlas.stock_key(site,id)]
		run.result = "orbit"
		check(run.settle(sim)=="ok" and sim.deposits[Sortie.Atlas.stock_key(site,id)]==start-5,"settle consumed stock once")
		sim.from_dict(sim.to_dict())
		check(sim.jumper.has(site+"_3"),"saved "+site)
	var run := Sortie.new(sim.planet("mire"))
	run.use_hold(sim)
	var bay = run.bay
	run.shield=0.
	run.tick(.1,Vector2.ZERO,Vector2.ZERO,false)
	check(is_equal_approx(run.shield,1.3),"flux recovery")
	run.grenade()
	check(run.grenade_cd==5.,"grenade regulator")
	run.hp=33.
	run.meds=0
	run.magazine=[8,2]
	run.reserve=[18,4]
	bay.ammo=[0,64]
	bay.operate(run,"top_up")
	check(run.magazine[0]==26 and run.reserve[0]==0 and bay.ammo[0]==0,"dry locker reload")
	bay.operate(run,"convert")
	check(bay.ammo==[30,56],"clip conversion")
	bay.operate(run,"scatter")
	bay.operate(run,"convert")
	bay.operate(run,"convert")
	check(bay.ammo==[0,64],"no clip creation")
	bay.operate(run,"rack0")
	bay.operate(run,"prep")
	check(run.hp==100. and run.meds==3 and bay.kits==1 and run.shield==bay.shield_cap(),"pouch and treatment")
	check(run.magazine[0]==0 and bay.ammo[0]==26 and run.magazine[1]==8 and run.reserve[1]==48,"prep skips stored weapon")
	run.pos += Vector2.RIGHT*20.
	var ammo: Array = bay.ammo.duplicate()
	bay.operate(run,"convert")
	check(ammo==bay.ammo,"no remote conversion")
	main.queue_free()
	await process_frame
	if not failures:
		print("JUMPER SERVICE PASS")
	quit(int(failures>0))
