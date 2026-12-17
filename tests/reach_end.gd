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
	_patch()
	_pardon()
	_vault()
	_purse()
	_bond()
	_plate()
	if fails == 0:
		print("REACH END PASS")
	else:
		print("REACH END FAIL %d" % fails)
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


func _live(sim: SectorSim) -> void:
	sim.player.cargo["cinder_ore"] = 6
	PocketRules.print_core(sim)
	PocketRules.plant(sim)
	PocketRules.raise_dome(sim)


func _patch() -> void:
	var sim := make("anvil")
	_live(sim)
	sim.claim.integrity = 40
	sim.claim.defense.cooldown = 2.0
	sim.claim.defense.online = true
	check(PocketRules.describe(sim).find("recharging") >= 0, "the turret names its recharge")
	var refused := PocketRules.patch_core(sim)
	check(refused.find("wants") >= 0 and float(sim.claim.integrity) == 40.0, "a patch without a billet does nothing")
	sim.player.cargo["alloy_billet"] = 1
	check(PocketRules.patch_core(sim).find("patched") >= 0, "the patch takes a billet")
	check(float(sim.claim.integrity) == 70.0, "the patch restores thirty")
	check(bool(sim.quest_flags.get("core_patched", false)), "a patch is remembered")
	var wreck := {"id": "wreck_test", "name": "Old Skiff", "stripped": false, "cargo": {}, "pos": sim.player.pos}
	sim.wrecks.append(wreck)
	check(sim.try_salvage("wreck_test") == "ok", "the tender strips the wreck")
	check(int(sim.player.scrip) == 6, "salvage posts six scrip")
	var skiff := {"alive": true, "hp": 1.0, "team": "red_keel", "name": "Skiff", "agent_id": "agent:skiff", "controller": "npc", "class_id": "skiff", "pos": sim.player.pos, "cargo": {}}
	sim._kill(skiff, sim.player.agent_id)
	check(int(sim.player.scrip) == 10, "a skiff the captain kills posts four scrip")


func _pardon() -> void:
	var sim := make("vesper")
	sim.heat.vellum_compact = 10.0
	sim.memory.vellum_compact = ["fired_in_green_lane"]
	sim.player.scrip = 40
	check(HeatWords.pardon(sim, "vellum_compact").find("clean") >= 0, "the latch writes a pardon")
	check(float(sim.heat.vellum_compact) == 0.0, "the heat is gone")
	check(int(sim.player.scrip) == 10, "the pardon costs three scrip a point")
	check(sim.memory.vellum_compact.has("fired_in_green_lane"), "the memory stays")


func _vault() -> void:
	var sim := make("anvil")
	sim.player.cargo["ember_kale"] = 1
	check(PocketRules.store_seed(sim) != "", "kale goes into the vault")
	check(int(sim.claim.vault) == 1 and int(sim.player.cargo.get("ember_kale", 0)) == 0, "the hold gave the kale up")
	sim.claim.frozen = true
	check(PocketRules.take_seed(sim) != "", "a freeze does not eat the vault")
	check(int(sim.player.cargo.get("ember_kale", 0)) == 1 and int(sim.claim.vault) == 0, "the kale comes back")


func _purse() -> void:
	var sim := make("anvil")
	sim.quest_flags["glass_tithe"] = "done"
	check(QuestLog.purse(sim) == 28, "a finished charter stays in the kept purse")


func _bond() -> void:
	var sim := make("anvil")
	_live(sim)
	sim.player.cargo["lamp_lichen"] = 1
	sim.player.cargo["salvage_parts"] = 1
	sim.player.cargo["alloy_billet"] = 1
	PocketRules.stake_ward(sim)
	PocketRules.stake_turret(sim)
	sim.claim.integrity = 50
	PocketRules.patch_core(sim)
	for _i in 4:
		QuestLog.advance(sim)
	check(str(sim.quest_flags.get("ash_bond", "")) == "done", "the ash bond is kept")
	check(int(sim.player.scrip) == 36, "the bond pays thirty-six")
	check(str(sim.beacon.get("name", "")) == "Bond mark", "a bond mark hangs off the Latch")
	check(QuestLog.purse(sim) == 36, "the kept purse counts the bond")


func _plate() -> void:
	var sim := make("anvil")
	var before := int(sim.player.max_hp)
	var gun := float(Fit.stats(defs, sim.player).gun.damage)
	sim.player.cargo["alloy_billet"] = 1
	sim.player.cargo["iron"] = 1
	check(PlasmaHarvest.fabricate(sim, "bond_plate") == "", "the bond plate bolts on")
	check(int(sim.player.max_hp) == before + 40, "the plate thickens the hull")
	check(is_equal_approx(float(Fit.stats(defs, sim.player).gun.damage), gun), "the plate does not change the gun")
