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
	_vesper()
	_anvil()
	_kestrel()
	_pathfinder_keeps_the_mark()
	if failures.is_empty():
		print("ORIGIN QUESTS PASS")
		quit(0)
	else:
		for line in failures:
			push_error(line)
		quit(1)


func _vesper() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	var before := _radius(sim)
	check(str(sim.quest_flags.origin_vesper) == "dormant", "Needle errand starts dormant")
	check(bool(sim.install("sensor_mast").ok), "mast bolts")
	sim.tick(0.05, {})
	check(str(sim.quest_flags.origin_vesper) == "open", "mast opens the errand")
	check(int(sim.quest_flags.origin_vesper_step) == 1, "errand waits on the dossiers")
	for planet_id in ["cinder", "mire", "vellum"]:
		for layer in ["orbit", "atmosphere", "surface", "crust", "biosign", "ruins", "legal"]:
			sim.reveal_layer(planet_id, layer)
	sim.tick(0.05, {})
	check(str(sim.quest_flags.origin_vesper) == "done", "three dossiers pay the errand")
	check(str(sim.beacon.source) == "quest", "errand plants a mark")
	check(str(sim.beacon.name) == "Errand mark", "the mark keeps its name")
	check(_radius(sim) > before * 1.4, "Compact patrol swings wider")
	var saved := SectorSim.new(defs)
	saved.from_dict(sim.to_dict())
	check(str(saved.beacon.source) == "quest", "the mark survives a save")
	check(str(saved.quest_flags.origin_vesper) == "done", "a paid errand survives a save")
	check(is_equal_approx(_radius(saved), _radius(sim)), "the wider patrol survives a save")


func _anvil() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("anvil")
	check(bool(sim.install("cargo_blister").ok), "blister bolts")
	sim.tick(0.05, {})
	check(str(sim.quest_flags.origin_anvil) == "open", "blister opens the hold")
	sim.claim.core = true
	sim.tick(0.05, {})
	check(str(sim.quest_flags.origin_anvil) == "done", "a core charters the hold")
	check(str(sim.beacon.name) == "Charter buoy", "the stake gets a buoy")
	var posted := 0
	for actor in sim.actors:
		if str(actor.team) == "vellum_compact" and actor.home.distance_to(sim.pocket_pos) < 1.0:
			posted += 1
			check(is_equal_approx(float(actor.ai.radius), 260.0), "the posted cutter circles the pocket")
	check(posted == 1, "one cutter leaves the pale lane")


func _kestrel() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("kestrel")
	var before := _radius(sim)
	sim.quest_flags["hollow_latch_surveyed"] = true
	sim.tick(0.05, {})
	check(str(sim.quest_flags.origin_kestrel) == "open", "the walk opens the charter")
	sim.player.pos = Vector2(float(sim.defs.system.belt.radius), 0)
	sim.tick(0.05, {})
	check(bool(sim.quest_flags.crossed_the_slat), "crossing the Slat is remembered")
	sim.tick(0.05, {})
	check(str(sim.quest_flags.origin_kestrel) == "done", "coming back closes the charter")
	check(_radius(sim) < before * 0.7, "the Compact pulls the cordon in")


func _pathfinder_keeps_the_mark() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("anvil")
	sim.beacon = {"pos": sim.pocket_pos, "name": "Charter buoy", "line": "stake", "source": "quest"}
	var node = sim.nodes[0]
	var craft := {
		"def_id": "pathfinder",
		"state": "outbound",
		"target": str(node.id),
		"pos": node.pos,
		"speed": 1.0,
		"name": "Mark",
	}
	CraftOrders._step_pathfinder(sim, craft, 0.2)
	check(str(sim.beacon.name) == "Charter buoy", "a pathfinder leaves a charter mark alone")
	check(str(craft.state) == "returning", "the pathfinder still comes home")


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
