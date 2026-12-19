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
	_rime()
	_hare()
	_log()
	if fails == 0:
		print("RIME CLIMATE PASS")
	else:
		print("RIME CLIMATE FAIL %d" % fails)
	quit(fails)


func check(cond: bool, message: String) -> void:
	if cond:
		print("ok: %s" % message)
	else:
		fails += 1
		print("FAIL: %s" % message)


func make() -> SectorSim:
	var sim := SectorSim.new(defs)
	sim.new_game("anvil")
	sim.hold_npc = true
	sim.player.pos = sim.pocket_pos
	sim.player.vel = Vector2.ZERO
	sim.player.cargo["cinder_ore"] = 6
	PocketRules.print_core(sim)
	PocketRules.plant(sim)
	PocketRules.raise_dome(sim)
	return sim


func _guns() -> void:
	check(int(defs.ships.vesper.gun.damage) == 5, "Needle gun stays 5")
	check(int(defs.ships.anvil.gun.damage) == 4, "Barn gun stays 4")
	check(int(defs.ships.kestrel.gun.damage) == 9, "Beak gun stays 9")


func _rime() -> void:
	var sim := make()
	check(str(defs.claim.rime.climate) == "rime-cold", "the windward face is rime-cold")
	check(PocketRules.sow_rime(sim) != "", "rime reed is sown")
	check(str(sim.claim.crop.id) == "" and str(sim.claim.kiln.id) == "", "the other beds stay empty")
	check(bool(sim.quest_flags.get("rime_sown", false)), "the sowing writes the tally flag")
	QuestLog.advance(sim)
	PocketRules.tick(sim, 15.0)
	check(bool(sim.claim.rime.ready), "the reed ripens in the cold")
	check(PocketRules.harvest_rime(sim) != "", "the reed comes aboard")
	check(int(sim.player.cargo.get("rime_reed", 0)) == 1, "the hold has rime reed")
	check(PlasmaHarvest.sell(sim, "rime_reed") == "", "the Latch buys the reed")
	QuestLog.advance(sim)
	QuestLog.advance(sim)
	check(str(sim.quest_flags.get("rime_tally", "")) == "done", "the rime tally is paid")
	check(int(sim.player.scrip) == 56, "the sale and the tally both pay")
	check(str(sim.beacon.get("name", "")) == "Rime mark", "a rime mark hangs off the Latch")
	check(PocketRules.board(sim).find("Rime-cold") >= 0, "the homestead board names the cold face")


func _hare() -> void:
	var sim := make()
	check(PocketRules.stock_hare(sim) != "", "a rime hare stocks")
	sim.claim.hare.hunger = 15.0
	PocketRules.tick(sim, 1.0)
	check(bool(sim.claim.hare.warned) and bool(sim.claim.hare.alive), "the hare warns before she starves")
	sim.claim.rime = {"id": "rime_reed", "growth": 15.0, "ready": true}
	PocketRules.harvest_rime(sim)
	check(PocketRules.feed_hare(sim) != "", "the hare eats the reed")
	check(float(sim.claim.hare.hunger) == 0.0, "feeding clears the hunger")
	sim.claim.frozen = true
	sim.claim.hare.hunger = 4.0
	PocketRules.tick(sim, 8.0)
	check(is_equal_approx(float(sim.claim.hare.hunger), 4.0) and bool(sim.claim.hare.alive), "a freeze pauses the hare")


func _log() -> void:
	var sim := make()
	PocketRules.sow_rime(sim)
	PocketRules.stock_hare(sim)
	var saved: Dictionary = sim.to_dict()
	var copy := SectorSim.new(defs)
	copy.from_dict(saved)
	check(str(copy.claim.rime.id) == "rime_reed", "the reed survives the log")
	check(bool(copy.claim.hare.alive), "the hare survives the log")
	var old := PocketRules.normalize({"core": true, "dome": true})
	check(str(old.rime.id) == "" and not bool(old.hare.alive), "an older log wakes with an empty cold face")
