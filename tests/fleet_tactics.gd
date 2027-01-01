extends SceneTree
## Exercise real launches, combat AI, live orders and JSON campaign saves.
var failed := 0
var game


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)


func fresh() -> SectorSim:
	var sim := SectorSim.new(game.defs)
	sim.new_game("vesper")
	sim.actors.clear()
	sim.hold_npc = true
	sim.player.pos = sim.planet("cinder").pos+Vector2(1200,0)
	return sim


func restore(sim) -> SectorSim:
	var copy := SectorSim.new(game.defs)
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	return copy


func _run() -> void:
	game = root.get_node("Game")
	var sim := fresh()
	var f := sim._make_craft("fighter",1)
	var m := sim._make_craft("mender",1)
	var drone := sim._make_craft("harvest_drone",1)
	sim.craft = [f,m,drone]
	Wing.command(sim,"scramble")
	sim.wing.formation = "Bow arc"
	sim.wing.priority = "Intercept"
	sim.wing.retreat = 50
	check(Wing.slot_of(sim,f).x>0 and Wing.slot_of(sim,m).x>0 and Wing.slot_of(sim,f).y*Wing.slot_of(sim,m).y<0,"Bow arc spacing")
	Wing.save_preset(sim.wing)
	sim.wing.formation = "Trail"
	sim.wing.priority = "Nearest"
	sim.wing.retreat = 0
	var saved := restore(sim)
	check(Wing.apply_preset(saved.wing) and saved.wing.formation=="Bow arc" and saved.wing.priority=="Intercept" and saved.wing.retreat==50,"Campaign preset")
	check(not Wing.apply_preset(Wing.restore({"preset":{"formation":"Trail"}})),"Partial preset")
	check(Wing.apply_preset(sim.wing),"Apply")
	var near := Raiders.spawn(sim,"skiff","Near",sim.player.pos+Vector2(90,0))
	var rush := Raiders.spawn(sim,"skiff","Rush",sim.player.pos+Vector2(550,0))
	sim.actors=[near,rush]
	near.vel=sim.player.vel+Vector2(-10,0)
	rush.vel=sim.player.vel+Vector2(-150,0)
	check(Wing.foe_for(sim,f)==rush,"Target closes sooner")
	rush.vel=sim.player.vel+Vector2(150,0)
	check(Wing.foe_for(sim,f)==near,"Receding contact")
	drone.state="outbound"
	drone.mission={"kind":"mine","trip":1}
	f.hp-=1
	check(Wing.recall_group(sim,true)==1 and f.state=="returning" and not f.sortie and m.state=="escort" and drone.has("mission"),"Damage recall")
	check(Wing.recall_group(sim,false)==1 and drone.state=="returning" and not drone.has("mission") and m.state=="escort","Civilian recall")
	CraftOrders._dock(sim,f)
	check(Wing.queue_launch(sim,f) and f.sortie,"Queue launch")
	Wing.rack(sim,f,12.)
	check(f.state=="escort","Queued sortie")
	f.state="lost"
	sim.wing.order="hold"
	check(Wing.command(sim,"attack",near.id)=="none" and sim.wing.order=="hold","Lost gunship and support-only attack")
	sim = fresh()
	var t := sim._make_craft("salvage_tender",1)
	var u := sim._make_craft("salvage_tender",2)
	var v := sim._make_craft("salvage_tender",3)
	sim.craft = [t,u,v]
	sim.wrecks=[{"name":"Relay","id":"one","pos":sim.player.pos+Vector2(90,0),"stripped":false},{"name":"Torch","id":"two","pos":sim.player.pos+Vector2(105,0),"stripped":false}]
	check(CraftOrders.launch(sim,t.def_id,t.uid)=="" and t.target=="one","First wreck")
	check(CraftOrders.send(sim,u.def_id,"one")!="" and u.state=="docked","Explicit duplicate blocked")
	check(CraftOrders.launch(sim,u.def_id,u.uid)=="" and u.target=="two","Next free wreck")
	check(CraftOrders.launch(sim,v.def_id,v.uid)!="" and v.state=="docked","No duplicates")
	CraftOrders.recall(sim,t.uid)
	check(CraftOrders.launch(sim,v.def_id,v.uid)=="" and v.target=="one","Recall releases assignment")
	var detail = load("res://world/wing_detail.gd").new()
	for id in ["harvest_drone","salvage_tender","away_shuttle","pathfinder","prospector"]:
		var ship := MeshInstance3D.new()
		detail.fit(ship,id)
		check(ship.has_node("WingDetail") and ship.get_node("WingDetail").mesh.get_surface_count()==1,"Missing hardware "+id)
		ship.free()
	print("FLEET TACTICS ","PASS" if failed==0 else "FAIL")
	quit(1 if failed else 0)
