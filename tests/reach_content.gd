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
	_market()
	_seam()
	_shade()
	_vane()
	_warn()
	if fails == 0:
		print("REACH CONTENT PASS")
	else:
		print("REACH CONTENT FAIL %d" % fails)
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
	sim.player.pos = sim.pocket_pos + Vector2(40, 20)
	sim.player.vel = Vector2.ZERO
	return sim


func _market() -> void:
	var sim := make("anvil")
	sim.player.cargo["iron"] = 3
	check(PlasmaHarvest.sell(sim, "iron") == "", "the latch buys the iron")
	check(int(sim.player.scrip) == 24, "the sale still pays the board price")
	check(PlasmaHarvest.price_of(sim, "iron") == 5, "iron falls after the haul")
	check(PlasmaHarvest.price_of(sim, "aluminum") == 11, "the next metal lifts")
	var saved: Dictionary = sim.to_dict()
	var copy := SectorSim.new(defs)
	copy.from_dict(saved)
	check(PlasmaHarvest.price_of(copy, "iron") == 5, "the moved board survives the log")


func _seam() -> void:
	var sim := make("vesper")
	var cache: Dictionary = PlasmaHarvest.by_id(sim, "lamp_cache")
	check(not cache.is_empty() and PlasmaHarvest.remaining(cache) == 3, "a lamp cache hangs off the Latch")
	check(PlasmaHarvest.siphon(sim, "lamp_cache") == "", "the cache can be cut")
	check(int(sim.player.cargo.get("lamp_lichen", 0)) == 1, "lichen comes aboard")
	check(str(sim.lines[0].text).find("2 left") >= 0, "the cut names what is left")


func _shade() -> void:
	var sim := make("anvil")
	sim.player.cargo["cinder_ore"] = 6
	check(PocketRules.print_core(sim) != "", "a core prints")
	check(PocketRules.plant(sim) != "", "the core plants")
	QuestLog.advance(sim)
	check(str(sim.quest_flags.get("shade_charter", "")) == "open", "the shade charter opens on a live stake")
	check(PocketRules.raise_dome(sim) != "", "the dome rises")
	check(PocketRules.sow_shade(sim) != "", "lichen is sown in the lee")
	check(str(sim.claim.crop.id) == "", "the cinder-heat bed stays empty")
	QuestLog.advance(sim)
	check(int(sim.quest_flags.get("shade_charter_step", 0)) == 2, "the sowing is the second step")
	PocketRules.tick(sim, 14.0)
	check(bool(sim.claim.shade.ready), "ash-shade lichen ripens")
	check(PocketRules.harvest_shade(sim) != "", "the cutting comes aboard")
	check(PocketRules.stock_moth(sim) != "", "a lamp moth stocks")
	check(PocketRules.feed_moth(sim) != "", "the moth eats")
	QuestLog.advance(sim)
	check(str(sim.quest_flags.get("shade_charter", "")) == "done", "feeding the moth pays the charter")
	check(int(sim.player.scrip) == 40, "the charter pays forty scrip")
	check(str(sim.beacon.get("name", "")) == "Moth roost", "a roost marks the lee")
	var card := PocketRules.describe(sim)
	check(card.find("Ready in") >= 0 or card.find("until she starves") >= 0, "the homestead names the time left")


func _vane() -> void:
	var sim := make("anvil")
	var before := float(Fit.stats(defs, sim.player).sensor)
	sim.player.cargo["copper"] = 1
	sim.player.cargo["aluminum"] = 1
	check(PlasmaHarvest.fabricate(sim, "signal_vane") == "", "the vane bolts onto a spare utility hardpoint")
	check(sim.player.modules.has("signal_vane"), "the vane stays on the keel")
	check(float(Fit.stats(defs, sim.player).sensor) == before + 240.0, "the vane hears farther")
	check(float(Fit.stats(defs, sim.player).gun.damage) == float(defs.ships.anvil.gun.damage), "the vane does not change the gun")


func _warn() -> void:
	var sim := make("anvil")
	sim.player.cargo["cinder_ore"] = 4
	PocketRules.print_core(sim)
	PocketRules.plant(sim)
	PocketRules.raise_dome(sim)
	PocketRules.stock_animal(sim)
	sim.claim.animal.hunger = 16.0
	PocketRules.tick(sim, 1.0)
	check(bool(sim.claim.animal.warned) and bool(sim.claim.animal.alive), "the hen warns before she starves")
