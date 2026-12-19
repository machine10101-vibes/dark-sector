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
	_board()
	_scan()
	_burn()
	_haul()
	if fails == 0:
		print("LATCH CONTRACT PASS")
	else:
		print("LATCH CONTRACT FAIL %d" % fails)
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
	return sim


func _guns() -> void:
	check(int(defs.ships.vesper.gun.damage) == 5, "Needle gun stays 5")
	check(int(defs.ships.anvil.gun.damage) == 4, "Barn gun stays 4")
	check(int(defs.ships.kestrel.gun.damage) == 9, "Beak gun stays 9")


func _board() -> void:
	var sim := make()
	var first: Dictionary = Contracts.offer(sim)
	var again: Dictionary = Contracts.offer(sim)
	check(str(first.kind) == str(again.kind) and str(first.text) == str(again.text), "the posted contract stays put")
	sim.player.pos = sim.pocket_pos + Vector2(1400, 0)
	check(Contracts.accept(sim) == "The contract board is at Hollow Latch.", "the board will not open outside the Latch")
	check(str(sim.contract.get("state", "")) != "open", "a refused board leaves no contract")
	sim.player.pos = sim.pocket_pos
	check(Contracts.accept(sim).find("Contract taken") >= 0, "the Latch posts a contract")
	check(str(sim.contract.state) == "open", "the contract is open")
	var saved: Dictionary = sim.to_dict()
	var copy := SectorSim.new(defs)
	copy.from_dict(saved)
	check(str(copy.contract.get("kind", "")) == str(sim.contract.kind), "the open contract survives the log")


func _force(sim: SectorSim, kind: String) -> void:
	for index in 24:
		sim.quest_flags["contract_index"] = index
		sim.contract = {}
		if str(Contracts.offer(sim).kind) == kind:
			return
	check(false, "the board can post %s" % kind)


func _scan() -> void:
	var sim := make()
	_force(sim, "scan_belt")
	Contracts.accept(sim)
	var belt := str(sim.contract.belt)
	var need := int(sim.contract.need)
	var ore := false
	for row in sim.defs.harvest.belts:
		if str(row.id) == belt:
			ore = true
	check(ore and need >= 1, "a scan names an ore belt")
	var read := 0
	for node in sim.nodes:
		if str(node.get("belt", "")) != belt:
			continue
		Contracts.note_scan(sim, str(node.id))
		Contracts.note_scan(sim, str(node.id))
		read += 1
		if read >= need:
			break
	check(int(sim.contract.progress) == need, "each rock counts once")
	check(Contracts.ready(sim), "the scan is ready to turn in")
	var before := int(sim.player.scrip)
	check(Contracts.turn_in(sim).find("Contract paid") >= 0, "the Latch pays the scan")
	check(int(sim.player.scrip) == before + 18, "a scan pays 18 scrip")
	check(sim.contract.is_empty(), "a paid contract leaves the board")


func _burn() -> void:
	var sim := make()
	_force(sim, "burn_nest")
	Contracts.accept(sim)
	var killed := 0
	for actor in sim.actors:
		if str(actor.team) != "red_keel" or not bool(actor.alive):
			continue
		sim.damage_unit(actor, float(actor.hp) + 1.0, str(sim.player.agent_id), "pulse")
		killed += 1
		if killed >= 2:
			break
	check(int(sim.contract.progress) >= 2, "two Red Keel kills fill the burn")
	var before := int(sim.player.scrip)
	Contracts.turn_in(sim)
	check(int(sim.player.scrip) == before + 22, "a burn pays 22 scrip")


func _haul() -> void:
	var sim := make()
	_force(sim, "haul_ore")
	Contracts.accept(sim)
	var mat := str(sim.contract.material)
	check(not Contracts.ready(sim), "an empty hold cannot turn in a haul")
	sim.player.cargo[mat] = 3
	check(Contracts.ready(sim), "three units fill the haul")
	var before := int(sim.player.scrip)
	Contracts.turn_in(sim)
	check(int(sim.player.cargo.get(mat, 0)) == 0, "the haul leaves the hold")
	check(int(sim.player.scrip) == before + 16, "a haul pays 16 scrip")
	check(int(sim.quest_flags.get("contract_scrip", 0)) >= 16, "contract pay stays on the slate")
