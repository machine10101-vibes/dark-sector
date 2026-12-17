extends SceneTree

var defs: Dictionary = {}
var fails := 0


func _init() -> void:
	defs = {
		"ships": Serde.load_json("res://data/ships.json"),
		"modules": Serde.load_json("res://data/modules.json"),
		"craft": Serde.load_json("res://data/craft.json"),
		"system": Serde.load_json("res://data/system.json"),
		"factions": Serde.load_json("res://data/factions.json"),
		"quests": Serde.load_json("res://data/quests.json"),
		"claim": Serde.load_json("res://data/claim.json"),
		"harvest": Serde.load_json("res://data/harvest.json"),
	}
	_brake()
	_pose()
	_lead()
	if fails == 0:
		print("FLIGHT FEEL PASS")
	else:
		print("FLIGHT FEEL FAIL %d" % fails)
	quit(fails)


func check(cond: bool, message: String) -> void:
	if cond:
		print("ok: %s" % message)
	else:
		fails += 1
		print("FAIL: %s" % message)


func make() -> SectorSim:
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	sim.hold_npc = true
	sim.player.pos = sim.pocket_pos
	sim.player.vel = Vector2.ZERO
	sim.player.rot = 0.0
	return sim


func _brake() -> void:
	var coast := make()
	coast.player.vel = Vector2(0, 90)
	coast.tick(0.45, {})
	var braked := make()
	braked.player.vel = Vector2(0, 90)
	braked.tick(0.45, {"retro": 1.0})
	check(absf(braked.player.vel.y) < absf(coast.player.vel.y) * 0.75, "retro kills sideways drift")
	check(braked.player.vel.x < -1.0, "retro still pushes back along the nose")


func _pose() -> void:
	var sim := make()
	sim.tick(0.45, {"thrust": 1.0, "strafe": 1.0, "rot": 1.0})
	check(float(sim.player.spool) > 0.55, "the plume spools up under thrust")
	check(float(sim.player.bank) < -0.05, "strafe and yaw roll the keel")
	var gun: Dictionary = Fit.stats(defs, sim.player).gun
	sim.player.fire_cd = 0.0
	check(sim.try_fire(sim.player, gun), "the gun fires")
	check(float(sim.player.flash) > 0.9 and float(sim.player.recoil) > 0.9, "a shot kicks the muzzle")
	sim.tick(0.25, {})
	check(float(sim.player.flash) < 0.5 and float(sim.player.recoil) < 0.5, "the muzzle flash fades")
	check(float(sim.player.spool) < 0.9, "the plume fades when thrust stops")


func _lead() -> void:
	var sim := make()
	var foe: Dictionary = {}
	for actor in sim.actors:
		if str(actor.team) == "red_keel":
			foe = actor
			break
	foe.pos = sim.player.pos + Vector2(240, 0)
	foe.vel = Vector2(0, 220)
	sim.player.rot = 0.0
	sim.cycle_target()
	var solved: Dictionary = sim.solution()
	var lead: Vector2 = solved.lead
	check(float(solved.lead_m) > 20.0, "a moving hull gets a lead")
	check(lead.y > foe.pos.y + 10.0, "the lead sits ahead of the skiff")
