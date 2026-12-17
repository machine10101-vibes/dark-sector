extends SceneTree

## A lock, a gun solution, and a damage number come from the same hull path.


func _initialize() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _run() -> void:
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
	var foe: Dictionary = {}
	for actor in sim.actors:
		if str(actor.team) == "red_keel":
			foe = actor
			break
	if foe.is_empty():
		_fail("No Red Keel to lock")
		return
	foe.pos = sim.player.pos + Vector2(240, 0)
	sim.player.rot = 0.0
	sim.cycle_target()
	if str(sim.focus.get("id", "")) != str(foe.id):
		_fail("Tab lock missed the nearest hostile")
		return
	var solved: Dictionary = sim.solution()
	if not bool(solved.in_range) or not bool(solved.in_arc):
		_fail("A nose-on target inside gun range is not a solution")
		return
	if int(solved.damage) < 1 or int(solved.max_hp) < 1:
		_fail("The solution is missing damage or hull")
		return
	var before := float(foe.hp)
	sim.damage_unit(foe, float(solved.damage), str(sim.player.agent_id))
	if float(foe.hp) != before - float(solved.damage):
		_fail("Damage did not come off the hull")
		return
	if sim.impacts.is_empty() or not is_equal_approx(float(sim.impacts[0].amount), float(solved.damage)):
		_fail("The hit did not raise a damage number")
		return
	print("TARGETING PASS")
	quit(0)
