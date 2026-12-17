extends SceneTree

var defs: Dictionary
var failures: Array[String] = []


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
	_shear()
	_submit()
	_pay()
	_refuse()
	if failures.is_empty():
		print("HELM FIGHT PASS")
		quit(0)
	else:
		for line in failures:
			push_error(line)
		quit(1)


func _shear() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	check(bool(sim.install("sensor_mast").ok), "mast bolts before the fight")
	var live := float(Fit.stats(defs, sim.player).sensor)
	var max_hp := float(Fit.stats(defs, sim.player).hp_max)
	sim.player.hp = max_hp * 0.7
	sim.damage_unit(sim.player, max_hp * 0.2, "agent:red_keel:0")
	check(sim.player.sheared.has("sensor_mast"), "a deep hit shears the mast")
	check(float(Fit.stats(defs, sim.player).sensor) < live, "a dark mast leaves the sensor bus")
	sim.player.pos = sim.planet("cinder").pos
	sim.seat_module("sensor_mast")
	check(sim.player.sheared.has("sensor_mast"), "Cinder will not seat a sheared part")
	sim.player.pos = sim.pocket_pos
	sim.seat_module("sensor_mast")
	check(sim.player.sheared.is_empty(), "Hollow Latch seats the mast")
	check(is_equal_approx(float(Fit.stats(defs, sim.player).sensor), live), "the sensor bus returns")
	var saved := SectorSim.new(defs)
	sim.player.hp = max_hp * 0.5
	sim.player.shear_cd = 0.0
	sim.damage_unit(sim.player, 1.0, "agent:red_keel:0")
	saved.from_dict(sim.to_dict())
	check(saved.player.sheared.has("sensor_mast"), "a dark mast survives the log")


func _submit() -> void:
	var sim := _hailed()
	sim.player.vel = Vector2(90, 0)
	sim.answer_hail("submit")
	check(float(sim.heat.vellum_compact) > 8.0, "a fast keel cannot submit")
	sim.player.vel = Vector2.ZERO
	var before := _radius(sim)
	sim.answer_hail("submit")
	check(is_equal_approx(float(sim.heat.vellum_compact), 0.0), "submit clears the slate")
	check(not sim.pdo_alert, "submit stands the patrol down")
	sim.tick(0.05, {})
	sim.tick(0.05, {})
	check(str(sim.quest_flags.pale_fine) == "done", "settling the hail pays The Pale Fine")
	check(_radius(sim) < before, "a settled fine eases the patrol")
	check(not sim.hail_open(), "the channel closes")
	check(QuestLog.headline(defs, sim).find("survey mast") >= 0, "the helm shows the next objective")


func _pay() -> void:
	var sim := _hailed()
	var fine := sim.fine_amount()
	sim.answer_hail("pay")
	check(float(sim.heat.vellum_compact) > 0.0, "an empty purse cannot pay")
	sim.player.scrip = fine
	sim.answer_hail("pay")
	check(int(sim.player.scrip) == 0, "the fine leaves the purse")
	check(bool(sim.quest_flags.compact_paid), "paying writes the quest flag")


func _refuse() -> void:
	var sim := _hailed()
	var before := _radius(sim)
	sim.answer_hail("refuse")
	check(float(sim.heat.vellum_compact) >= 40.0, "a refusal makes the keel wanted")
	check(sim.pdo_alert, "a refusal alerts the patrol")
	sim.tick(0.05, {})
	sim.tick(0.05, {})
	check(str(sim.beacon.name) == "Warrant mark", "refusal hangs a warrant off Vellum")
	check(_radius(sim) > before, "refusal widens the patrol")


func _hailed() -> SectorSim:
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	sim.hailed = true
	sim.pdo_alert = true
	sim.heat["vellum_compact"] = 10.0
	sim.quest_flags["compact_hailed"] = true
	return sim


func _radius(sim: SectorSim) -> float:
	for actor in sim.actors:
		if str(actor.team) == "vellum_compact":
			return float(actor.ai.radius)
	return 0.0


func check(ok: bool, message: String) -> void:
	if ok:
		print("ok  ", message)
	else:
		failures.append(message)
		print("FAIL ", message)
