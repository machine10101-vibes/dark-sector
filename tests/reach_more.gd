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
	_stipend()
	_heat()
	_prospector()
	_tithe()
	_newt()
	_ward()
	_net()
	if fails == 0:
		print("REACH MORE PASS")
	else:
		print("REACH MORE FAIL %d" % fails)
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


func _stipend() -> void:
	var sim := make("vesper")
	for layer in ["orbit", "atmosphere", "surface", "crust", "biosign", "ruins", "legal"]:
		sim.reveal_layer("cinder", layer)
	check(sim.dossier_complete("cinder"), "the dossier seals")
	check(int(sim.player.scrip) == 15, "a sealed dossier posts 15 scrip")
	sim.reveal_layer("cinder", "legal")
	check(int(sim.player.scrip) == 15, "the stipend is paid once")


func _heat() -> void:
	var sim := make("vesper")
	sim.heat.vellum_compact = 10.0
	sim.tick(1.0, {})
	check(float(sim.heat.vellum_compact) < 9.0 and float(sim.heat.vellum_compact) > 7.0, "compact heat cools in the pocket")
	sim.player.pos = sim.planet("vellum").pos
	sim.heat.vellum_compact = 10.0
	sim.tick(1.0, {})
	check(float(sim.heat.vellum_compact) >= 10.0, "compact heat holds in the green lane")


func _prospector() -> void:
	var sim := make("anvil")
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
	check(int(sim.player.cargo.get("lamp_lichen", 0)) == 2, "a rich seam gives the prospector two cuts")


func _tithe() -> void:
	var sim := make("anvil")
	sim.player.cargo["cinder_ore"] = 6
	PocketRules.print_core(sim)
	PocketRules.plant(sim)
	PocketRules.raise_dome(sim)
	QuestLog.advance(sim)
	check(PocketRules.sow_kiln(sim) != "", "glasswheat is sown")
	check(str(sim.claim.crop.id) == "" and str(sim.claim.shade.id) == "", "the other beds stay empty")
	QuestLog.advance(sim)
	PocketRules.tick(sim, 12.0)
	check(bool(sim.claim.kiln.ready), "the kiln ripens")
	check(PocketRules.harvest_kiln(sim) != "", "the wheat comes aboard")
	check(PlasmaHarvest.sell(sim, "glasswheat") == "", "the latch buys the tithe")
	QuestLog.advance(sim)
	check(str(sim.quest_flags.get("glass_tithe", "")) == "done", "the tithe is paid")
	check(int(sim.player.scrip) == 50, "the sale and the tithe both pay")
	check(str(sim.beacon.get("name", "")) == "Glass mark", "a glass mark hangs off the Latch")


func _newt() -> void:
	var sim := make("anvil")
	sim.player.cargo["cinder_ore"] = 4
	PocketRules.print_core(sim)
	PocketRules.plant(sim)
	PocketRules.raise_dome(sim)
	check(PocketRules.stock_newt(sim) != "", "a cinder newt stocks")
	sim.claim.newt.hunger = 12.0
	PocketRules.tick(sim, 1.0)
	check(bool(sim.claim.newt.warned) and bool(sim.claim.newt.alive), "the newt warns before she starves")


func _ward() -> void:
	var open := make("anvil")
	var warded := make("anvil")
	for sim in [open, warded]:
		sim.player.cargo["cinder_ore"] = 4
		sim.player.cargo["lamp_lichen"] = 1
		PocketRules.print_core(sim)
		PocketRules.plant(sim)
		sim.actors.append({"alive": true, "team": "red_keel", "name": "Skiff", "pos": sim.pocket_pos + Vector2(20, 0)})
	check(PocketRules.stake_ward(warded) != "", "the lamp ward lights")
	PocketRules.tick(open, 1.0)
	PocketRules.tick(warded, 1.0)
	check(float(warded.claim.integrity) > float(open.claim.integrity), "the ward slows a crack")


func _net() -> void:
	var sim := make("anvil")
	var before := int(Fit.stats(defs, sim.player).cargo_cap)
	sim.player.cargo["iron"] = 2
	check(PlasmaHarvest.fabricate(sim, "hold_net") == "", "the hold net bolts on")
	check(int(Fit.stats(defs, sim.player).cargo_cap) == before + 24, "the net adds hold")
	check(float(Fit.stats(defs, sim.player).gun.damage) == float(defs.ships.anvil.gun.damage), "the net does not change the gun")
