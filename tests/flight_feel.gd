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
	_helm()
	_brake()
	_pose()
	_lead()
	_weapons()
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
	sim.player.vel = foe.vel
	check(sim.solution().lead.is_equal_approx(foe.pos), "no drift correction with matched velocity")
	sim.player.vel = Vector2(-65, -81)
	var gun: Dictionary = Fit.stats(defs, sim.player).gun
	var time := HelmAssist.intercept_time(foe.pos - sim.player.pos, foe.vel - sim.player.vel, sim.player.get("muzzle", 28.), gun)
	var point: Vector2 = sim.solution().lead
	sim.try_fire(sim.player, gun, sim.player.pos.direction_to(point))
	var shot: Dictionary = sim.projectiles.back()
	var miss: float = (shot.pos + shot.vel * time).distance_to(foe.pos + foe.vel * time)
	check(is_finite(time) and miss < .05, "predicted shot accounts for muzzle and inherited velocity")
	var slow := {"speed": 100., "ttl": 1.}
	check(is_inf(HelmAssist.intercept_time(Vector2(80, 0), Vector2(100, 0), 20, slow)), "no false lead when receding at shot speed")
	check(is_equal_approx(HelmAssist.intercept_time(Vector2(80, 0), Vector2(-100, 0), 20, slow), .3), "closing at shot speed handles linear case")
	check(is_inf(HelmAssist.intercept_time(Vector2(150, 0), Vector2.ZERO, 20, slow)), "sight rejects expired shot")


func _weapons() -> void:
	var sim := make()
	var gun: Dictionary = Fit.stats(defs, sim.player).gun
	sim.player.fire_cd = 0.0
	sim.try_fire(sim.player, gun)
	check(str(sim.projectiles[0].style) == "pulse", "the stock gun is a pulse")
	sim.player.modules = ["coil_cannon"]
	sim.player.fire_cd = 0.0
	sim.try_fire(sim.player, gun)
	check(str(sim.projectiles[1].style) == "coil", "a coil cannon throws a coil bolt")
	sim.player.modules = ["shard_lance"]
	sim.player.fire_cd = 0.0
	sim.try_fire(sim.player, gun)
	check(str(sim.projectiles[2].style) == "lance", "a shard lance throws a lance")
	sim.player.modules = ["gun_sponson"]
	sim.player.fire_cd = 0.0
	sim.try_fire(sim.player, gun)
	check(str(sim.projectiles[3].style) == "sponson", "a sponson throws a paired bolt")
	var boss := false
	var wing := false
	for actor in sim.actors:
		if str(actor.team) != "red_keel":
			continue
		if bool(actor.boss):
			boss = true
			actor.fire_cd = 0.0
			sim.try_fire(actor, Fit.stats(defs, actor).gun)
		else:
			wing = true
	check(boss and wing, "the Red Keel pack has a boss and wing ships")
	check(str(sim.projectiles[sim.projectiles.size() - 1].style) == "boss_raider", "the Red Keel boss fires a heavier bolt")
	var foe: Dictionary = {}
	for actor in sim.actors:
		if str(actor.team) == "red_keel" and not bool(actor.boss):
			foe = actor
			break
	var hp := float(foe.max_hp)
	sim.damage_unit(foe, 6.0, "test", "pulse")
	check(is_equal_approx(float(sim.impacts[0].frac), 6.0 / hp), "a hit keeps its damage factor")
	sim.damage_unit(foe, hp, "test", "lance")
	check(not bool(foe.alive) and sim.blasts.size() == 1, "a kill leaves an explosion")
	check(float(sim.blasts[0].power) >= hp * 0.9, "the explosion scales with the hull")
	check(str(sim.blasts[0].style) == "lance", "the killing weapon names the blast")
	var cutter_boss := false
	for actor in sim.actors:
		if str(actor.team) == "vellum_compact" and SectorSim.is_boss(actor):
			cutter_boss = true
	check(cutter_boss, "the Compact patrol has a boss cutter")


func _helm() -> void:
	var sim := make()
	var limit := float(Fit.stats(defs, sim.player).turn)
	sim.tick(.05, {"rot": 1.0})
	var first := float(sim.player.yaw_rate)
	check(first > 0 and first < .4 * limit, "steering builds torque gradually")
	sim.tick(.35, {"rot": 1.0})
	check(is_equal_approx(sim.player.yaw_rate, limit), "held steering reaches rated turn speed")
	sim.tick(.05, {"rot": -1.0})
	check(sim.player.yaw_rate > 0 and sim.player.yaw_rate < limit, "reversal brakes before changing direction")
	sim.tick(.25, {})
	check(is_zero_approx(sim.player.yaw_rate), "counter-thrust arrests spin on release")
	var angles := []
	for fps in [30, 60, 120]:
		var run := make()
		for frame in fps:
			run.tick(1.0 / fps, {"rot": 1.0, "thrust": 1.0})
		angles.append(run.player.rot)
	check(absf(angles.max() - angles.min()) < .005, "one-second turn agrees at 30, 60 and 120 Hz")
	for i in 60:
		sim.tick(.05, {"thrust": 1.0})
	check(is_equal_approx(sim.player.vel.length(), Fit.VMAX) and Fit.VMAX < 200, "cruise speed is capped independently of boost")
	var gun: Dictionary = Fit.stats(defs, sim.player).gun
	sim.try_fire(sim.player, gun, Vector2.DOWN)
	check(is_equal_approx(sim.player.fire_angle, PI / 2), "pivot flash follows the line of fire")
	sim.damage_unit(sim.player, 1000, "test")
	check(is_equal_approx(sim.wrecks.back().rot, sim.player.rot), "wreck inherits heading")
	check(sim.blasts.back().life > 2.0, "hull breakup lasts beyond the initial shock")
