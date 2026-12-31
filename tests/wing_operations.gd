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
	var fighter := sim._make_craft("fighter",1)
	var tug := sim._make_craft("mender",1)
	var scout := sim._make_craft("survey_probe",1)
	var ore := sim._make_craft("prospector",1)
	sim.craft = [fighter,tug,scout,ore]
	Wing.command(sim,"scramble")
	scout.state = "outbound"
	scout.mission = {"kind":"survey"}
	Wing.command(sim,"wing_home")
	check(scout.state=="outbound" and scout.has("mission"),"Survey interrupted by escort recall")
	check(fighter.state=="returning" and not fighter.sortie,"Fighter recall")
	Wing.command(sim,"recall")
	check(scout.state=="returning" and not scout.has("mission"),"All ships recall")
	CraftOrders._dock(sim,fighter)
	sim.wing.order = "escort"
	fighter.sortie = true
	fighter.hp = 4.
	fighter.rearm = 1.
	sim.wing.retreat = 50
	Wing.rack(sim,fighter,1.1)
	check(fighter.state=="docked" and fighter.rearm>0,"Early relaunch")
	CraftOrders.recall(sim,fighter.uid)
	Wing.rack(sim,fighter,12.)
	check(fighter.state=="docked" and not fighter.sortie,"Queued sortie not cancelled")
	fighter.state = "returning"
	fighter.sortie = true
	CraftOrders.recall(sim,fighter.uid)
	check(not fighter.sortie,"Inbound sortie not cancelled")
	fighter.hp = 2.
	fighter.pos = sim.player.pos+Vector2(60,0)
	tug.pos = sim.player.pos+Vector2(30,0)
	tug.state = "escort"
	sim.player.hp -= 1.
	Wing.step(sim,tug,.05)
	check(tug.beam==fighter.uid,"Critical escort ignored")
	sim.player.hp = 1.
	Wing.step(sim,tug,.05)
	check(tug.beam=="keel","Critical mothership ignored")
	var near := Raiders.spawn(sim,"mite","Close",sim.player.pos+Vector2(20,0))
	var shield := Raiders.spawn(sim,"skiff","Screened",sim.player.pos+Vector2(240,0))
	shield.screen = 75.
	sim.actors = [near,shield]
	fighter.state = "escort"
	fighter.pos = shield.pos
	sim.wing.priority = "Keel guard"
	check(Wing.foe_for(sim,fighter)==near,"Keel guard target")
	sim.wing.priority = "Strip screens"
	check(Wing.foe_for(sim,fighter)==shield,"Shield target")
	sim.wing.formation = "Trail"
	check(Wing.slot_of(sim,tug).x<Wing.slot_of(sim,fighter).x,"Trail geometry")
	sim.wing.formation = "Broadside"
	check(Wing.slot_of(sim,tug).y*Wing.slot_of(sim,fighter).y<0,"Broadside spacing")
	var copy := restore(sim)
	check(copy.wing.formation=="Broadside" and copy.wing.priority=="Strip screens","Wing save")
	sim.player.cargo = {"iron":Fit.stats(sim.defs,sim.player).cargo_cap}
	check(CraftOrders.launch(sim,"prospector").begins_with("Hold full") and ore.state=="docked","Ore overflow")
	if not failed:
		print("WING OPERATIONS PASS")
	quit(failed)
