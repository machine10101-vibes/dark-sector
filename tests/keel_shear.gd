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
	_guns()
	_shear()
	_hail()
	if fails == 0:
		print("KEEL SHEAR PASS")
	else:
		print("KEEL SHEAR FAIL %d" % fails)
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


func _guns() -> void:
	check(int(defs.ships.vesper.gun.damage) == 5, "Needle gun stays 5")
	check(int(defs.ships.anvil.gun.damage) == 4, "Barn gun stays 4")
	check(int(defs.ships.kestrel.gun.damage) == 9, "Beak gun stays 9")
	check(int(defs.modules.coil_cannon.effects.gun_damage) == 8, "coil bonus stays 8")
	check(int(defs.modules.shard_lance.effects.gun_damage) == 14, "lance bonus stays 14")
	check(int(defs.modules.gun_sponson.effects.gun_damage) == 6, "sponson bonus stays 6")


func _shear() -> void:
	var sim := make()
	sim.player.modules = ["coil_cannon", "plate_belt"]
	sim.player.sheared = []
	sim._sync_hull(sim.player)
	sim.player.hp = float(sim.player.max_hp)
	var armed := float(Fit.stats(defs, sim.player).gun.damage)
	check(is_equal_approx(armed, 13.0), "an intact coil still adds its bonus")
	var plated := int(sim.player.max_hp)
	sim.damage_unit(sim.player, 4.0, "test", "pulse")
	check(sim.player.sheared.is_empty(), "a light hit does not shear the keel")
	sim.player.hp = float(sim.player.max_hp)
	sim.damage_unit(sim.player, 6.0, "test", "raider")
	check(sim.player.sheared.has("plate_belt"), "a heavy hit shears the heaviest part")
	check(not sim.player.sheared.has("coil_cannon"), "the lighter coil stays live")
	check(int(sim.player.max_hp) == plated - 48, "sheared plate stops adding hull")
	check(is_equal_approx(float(Fit.stats(defs, sim.player).gun.damage), 13.0), "the live coil still hits")
	sim.player.shear_cd = 0.0
	sim.player.hp = float(sim.player.max_hp)
	sim.damage_unit(sim.player, 6.0, "test", "raider")
	check(sim.player.sheared.has("coil_cannon"), "a second heavy hit shears the coil")
	check(is_equal_approx(float(Fit.stats(defs, sim.player).gun.damage), 5.0), "a sheared coil drops back to the hull gun")
	sim.player.fire_cd = 0.0
	sim.try_fire(sim.player, Fit.stats(defs, sim.player).gun)
	check(str(sim.projectiles[0].style) == "pulse", "a sheared coil no longer throws a coil bolt")
	check(is_equal_approx(float(sim.projectiles[0].damage), 5.0), "the shot uses the hull gun, not a retuned number")
	var saved: Dictionary = sim.to_dict()
	var copy := SectorSim.new(defs)
	copy.from_dict(saved)
	check(copy.player.sheared.has("coil_cannon") and copy.player.sheared.has("plate_belt"), "sheared parts survive the log")
	check(is_equal_approx(float(Fit.stats(defs, copy.player).gun.damage), 5.0), "a loaded log keeps the sheared gun offline")
	sim.player.scrip = 3
	check(not sim.reseat(), "a short purse cannot reseat")
	sim.player.scrip = 20
	check(sim.reseat(), "reseat spends the purse")
	check(sim.player.sheared.is_empty(), "reseated parts are live")
	check(int(sim.player.scrip) == 12, "two sheared parts cost 8 scrip")
	check(is_equal_approx(float(Fit.stats(defs, sim.player).gun.damage), 13.0), "the coil bonus returns")
	check(int(sim.player.max_hp) == plated, "the plate rating returns")


func _hail() -> void:
	var sim := make()
	sim.open_hail("test hail")
	check(sim.hail_open, "a hail opens the choice")
	sim.player.vel = Vector2(80, 0)
	sim.heat["vellum_compact"] = 8.0
	check(sim.answer_hail("submit"), "heave to answers the hail")
	check(sim.player.vel.length() < 0.01, "heaving to kills the drift")
	check(float(sim.hail_hold) > 5.0, "guns stay cold after heaving to")
	check(is_equal_approx(float(sim.heat.vellum_compact), 0.0), "heaving to drops 8 heat")
	sim.player.fire_cd = 0.0
	check(not sim.try_fire(sim.player, Fit.stats(defs, sim.player).gun), "a cold gun does not fire")
	sim.tick(6.2, {})
	sim.player.fire_cd = 0.0
	check(sim.try_fire(sim.player, Fit.stats(defs, sim.player).gun), "the gun returns when the hold ends")

	var paid := make()
	paid.open_hail("test hail")
	paid.player.scrip = 4
	check(not paid.answer_hail("pay"), "a short purse cannot pay the fine")
	check(paid.hail_open, "a short purse leaves the hail open")
	paid.player.scrip = 40
	paid.heat["vellum_compact"] = 8.0
	var fine := paid.hail_fine()
	check(fine == 24, "the fine is 3 scrip a heat point, at least 12")
	check(paid.answer_hail("pay"), "paying closes the hail")
	check(int(paid.player.scrip) == 40 - fine, "the fine leaves the purse")
	check(is_equal_approx(float(paid.heat.vellum_compact), 0.0), "paying clears Compact heat")
	check(not paid.pdo_alert, "paying stands the patrol down")

	var refused := make()
	refused.open_hail("test hail")
	check(refused.answer_hail("refuse"), "refuse closes the hail")
	check(refused.hail_refused and refused.pdo_alert, "refuse frees the cutters")
	check(float(refused.heat.vellum_compact) >= 12.0, "refuse writes heat")

	var shot := make()
	shot.open_hail("test hail")
	shot.player.fire_cd = 0.0
	check(shot.try_fire(shot.player, Fit.stats(defs, shot.player).gun), "firing during a hail still shoots")
	check(shot.hail_refused, "firing during a hail is a refusal")

	var hold := make()
	hold.hold_npc = false
	var cutter: Dictionary = {}
	for actor in hold.actors:
		if str(actor.team) == "vellum_compact":
			cutter = actor
			break
	var vellum = hold.planet("vellum")
	hold.player.pos = vellum.pos + Vector2(float(vellum.radius) + 240.0, 0)
	hold.player.vel = Vector2.ZERO
	hold.pdo_alert = true
	cutter.pos = hold.player.pos + Vector2(300, 0)
	cutter.vel = Vector2.ZERO
	cutter.fire_cd = 0.0
	hold.tick(0.2, {})
	check(hold.hail_open, "a cutter in the green opens the hail")
	var shots_before := hold.projectiles.size()
	cutter.rot = (hold.player.pos - cutter.pos).angle()
	cutter.fire_cd = 0.0
	hold.tick(0.4, {})
	var cutter_shots := 0
	for bolt in hold.projectiles:
		if str(bolt.team) == "vellum_compact":
			cutter_shots += 1
	check(cutter_shots == 0, "cutters hold fire while the hail is open")
	check(hold.projectiles.size() >= shots_before, "the hold does not invent shots")
	hold.answer_hail("refuse")
	cutter.pos = hold.player.pos + Vector2(220, 0)
	cutter.rot = (hold.player.pos - cutter.pos).angle()
	cutter.fire_cd = 0.0
	hold.player.vel = Vector2.ZERO
	var hp_before: float = hold.player.hp
	# At 220 m a cutter's bolt lands well before its next firing window.
	hold.tick(0.05, {})
	check(hold.projectiles.any(func(bolt): return bolt.agent_id == cutter.agent_id), "a refused hail lets the cutter fire")
	for _i in 29:
		hold.tick(0.05, {})
		cutter.rot = (hold.player.pos - cutter.pos).angle()
	check(hold.player.hp < hp_before, "the cutter's salvo reaches the stationary keel")
