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
	_mass()
	_heat()
	_market()
	_extract()
	_prospector()
	_recall()
	_feed()
	_solution()
	if fails == 0:
		print("REACH TUNE PASS")
	else:
		print("REACH TUNE FAIL %d" % fails)
	quit(fails)


func check(cond: bool, message: String) -> void:
	if cond:
		print("ok: %s" % message)
	else:
		fails += 1
		print("FAIL: %s" % message)


func make(class_id: String) -> SectorSim:
	var sim := SectorSim.new(defs)
	sim.new_game(class_id)
	sim.hold_npc = true
	sim.player.pos = sim.pocket_pos + Vector2(30, 10)
	sim.player.vel = Vector2.ZERO
	return sim


func _mass() -> void:
	var light := make("anvil")
	light.tick(0.25, {"thrust": 1.0})
	var fast := float(light.player.vel.length())
	var heavy := make("anvil")
	var bolted: Dictionary = heavy.install("cargo_blister")
	check(bool(bolted.ok) and str(bolted.reason).find("Cargo") >= 0, "the yard names the cargo change")
	check(bool(Fit.stats(defs, heavy.player).keel_warn), "the blister still overloads the keel")
	heavy.player.vel = Vector2.ZERO
	heavy.tick(0.25, {"thrust": 1.0})
	check(float(heavy.player.vel.length()) < fast * 0.9, "an overloaded keel thrusts slower")


func _heat() -> void:
	var sim := make("vesper")
	var pocket: Array = HeatWords.lines(sim, defs)
	check(is_equal_approx(float(pocket[0].cool), 2.0), "the latch cools the compact at two a second")
	sim.player.pos = Vector2(80000, 80000)
	sim.heat.vellum_compact = 12.0
	sim.tick(1.0, {})
	check(float(sim.heat.vellum_compact) < 10.0 and float(sim.heat.vellum_compact) > 8.0, "the dark cools heat faster")
	var dark: Array = HeatWords.lines(sim, defs)
	check(is_equal_approx(float(dark[0].cool), 3.0), "the heat card names the dark rate")


func _market() -> void:
	var sim := make("anvil")
	sim.market["iron"] = -3
	check(PlasmaHarvest.price_of(sim, "iron") == 5, "a moved quote starts down")
	sim.tick(8.0, {})
	check(PlasmaHarvest.price_of(sim, "iron") == 6, "the latch eases the quote")
	var away := make("anvil")
	away.market["iron"] = -3
	away.player.pos = Vector2(80000, 80000)
	away.tick(8.0, {})
	check(PlasmaHarvest.price_of(away, "iron") == 5, "the board sleeps away from the latch")


func _extract() -> void:
	var sim := make("vesper")
	sim.deposits["cinder"] = 6
	check(sim.try_extract("cinder") == "ok", "the drone cuts a fat crust")
	check(int(sim.player.cargo.get("cinder_ore", 0)) == 2, "a fat crust gives two crates")
	check(int(sim.deposits.cinder) == 4, "the seam keeps the rest")
	sim.try_extract("cinder")
	check(int(sim.player.cargo.get("cinder_ore", 0)) == 3, "a shallow seam still gives one")
	sim.deposits["vellum"] = 6
	var heat := float(sim.heat.vellum_compact)
	sim.try_extract("vellum")
	check(is_equal_approx(float(sim.heat.vellum_compact), heat + 28.0), "a second crate does not write a second heat")


func _prospector() -> void:
	var sim := make("anvil")
	var cap := int(Fit.stats(defs, sim.player).cargo_cap)
	sim.player.cargo["iron"] = cap - 1
	var node: Dictionary = PlasmaHarvest.by_id(sim, "lamp_cache")
	node.loads["lamp_lichen"] = 5
	var craft := {
		"state": "working",
		"work": 10.0,
		"work_step": 1.0,
		"did_job": false,
		"target": "lamp_cache",
		"speed": 40.0,
		"pos": node.pos,
		"vel": Vector2.ZERO,
		"rot": 0.0,
	}
	CraftOrders._step_prospector(sim, craft, 0.05)
	check(int(sim.player.cargo.get("lamp_lichen", 0)) == 1, "one free slot keeps the first cut")
	check(str(sim.lines[0].text).find("second") >= 0, "the prospector does not call that cut empty")


func _recall() -> void:
	var sim := make("vesper")
	var probe: Dictionary = {}
	for item in sim.craft:
		if str(item.def_id) == "survey_probe":
			probe = item
			break
	probe.state = "outbound"
	probe.did_job = false
	CraftOrders.recall(sim, str(probe.uid))
	var line := str(sim.lines[0].text)
	check(line.find("survey") >= 0 and line.find("not finished") >= 0, "a recall names the unfinished survey")


func _feed() -> void:
	var sim := make("anvil")
	sim.claim.animal = {"id": "ash_hen", "alive": true, "hunger": 0.0}
	sim.player.cargo["ember_kale"] = 1
	var early := PocketRules.feed_animal(sim)
	check(early.find("not hungry") >= 0 and int(sim.player.cargo.get("ember_kale", 0)) == 0, "an early feeding says she was not hungry")
	sim.player.cargo["ember_kale"] = 1
	sim.claim.animal.hunger = 20.0
	var later := PocketRules.feed_animal(sim)
	check(later.find("ate") >= 0 and later.find("not hungry") < 0, "a hungry hen eats without that note")
	check(float(sim.claim.animal.hunger) == 0.0, "feeding still clears hunger")
	var node: Dictionary = PlasmaHarvest.by_id(sim, "lamp_cache")
	sim.beacon = {"source": "quest", "name": "Errand mark", "pos": node.pos, "line": "kept"}
	var craft := {
		"state": "outbound",
		"target": "lamp_cache",
		"speed": 40.0,
		"pos": node.pos,
		"vel": Vector2.ZERO,
		"rot": 0.0,
	}
	CraftOrders._step_pathfinder(sim, craft, 0.05)
	check(str(sim.beacon.name) == "Errand mark", "a charter mark stays put")
	check(str(sim.lines[0].text).find("Pathfinder sees") >= 0, "the pathfinder still reports the rock")


func _solution() -> void:
	var sim := make("vesper")
	var foe: Dictionary = {}
	for actor in sim.actors:
		if str(actor.team) == "red_keel":
			foe = actor
			break
	foe.pos = sim.player.pos + Vector2(240, 0)
	sim.player.rot = 0.0
	sim.cycle_target()
	var solved: Dictionary = sim.solution()
	var expect := int(ceil(float(foe.hp) / float(solved.damage)))
	check(int(solved.shots) == expect and expect > 0, "the solution names the shots to drop the hull")
	sim.player.pos = Vector2(80000, 80000)
	sim.focus = {}
	sim.cycle_target()
	check(str(sim.lines[0].text).find("No contact") >= 0, "tab says when the sensor is empty")
