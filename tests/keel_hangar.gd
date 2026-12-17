extends SceneTree

var fails := 0


func _init() -> void:
	var defs := {
		"ships": Serde.load_json("res://data/ships.json"),
		"modules": Serde.load_json("res://data/modules.json"),
		"craft": Serde.load_json("res://data/craft.json"),
		"system": Serde.load_json("res://data/system.json"),
		"factions": Serde.load_json("res://data/factions.json"),
		"quests": Serde.load_json("res://data/quests.json"),
		"claim": Serde.load_json("res://data/claim.json"),
		"harvest": Serde.load_json("res://data/harvest.json"),
	}
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	sim.player.cargo["cinder_ore"] = 4
	check(sim.berths.size() == 1 and sim.active_berth == "vesper", "a new log starts with the keel that was taken")
	check(sim.commission("anvil"), "the barn can be commissioned into the same log")
	check(sim.player.class_id == "anvil" and sim.berths.size() == 2, "commissioning swaps the live keel and keeps the needle")
	check(sim.adopt("vesper"), "the needle can be taken off the hook")
	check(int(sim.player.cargo.get("cinder_ore", 0)) == 4, "the needle's hold survives the swap")
	var parked: Dictionary = {}
	for row in sim.berths:
		if str(row.class_id) == "anvil":
			parked = row.ship
	check(str(parked.get("class_id", "")) == "anvil", "the barn stays in the berth")
	var saved: Dictionary = sim.to_dict()
	var again := SectorSim.new(defs)
	again.from_dict(saved)
	check(again.berths.size() == 2 and again.player.class_id == "vesper", "both keels round-trip")
	check(int(again.player.cargo.get("cinder_ore", 0)) == 4, "the hold round-trips with the active keel")
	saved.erase("berths")
	saved.erase("active_berth")
	var legacy := SectorSim.new(defs)
	legacy.from_dict(saved)
	check(legacy.berths.size() == 1 and str(legacy.berths[0].class_id) == str(legacy.player.class_id), "an older log grows one berth from its captain")
	if fails == 0:
		print("KEEL HANGAR PASS")
	else:
		print("KEEL HANGAR FAIL %d" % fails)
	quit(fails)


func check(cond: bool, message: String) -> void:
	if cond:
		print("ok: %s" % message)
	else:
		fails += 1
		print("FAIL: %s" % message)
