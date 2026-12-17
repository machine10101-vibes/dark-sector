extends SceneTree

var defs: Dictionary = {}
var fails := 0
const SEED_PASSWORD := "OMFGnub123"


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
	var prior := ReachLedger.root
	ReachLedger.root = "user://reach_chart_test/"
	ReachLedger.session = ""
	ReachLedger._base = {}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://reach_chart_test"))
	_clear()
	_account()
	_chart()
	_clear()
	ReachLedger.session = ""
	ReachLedger.root = prior
	ReachLedger._base = {}
	if fails == 0:
		print("REACH CHART PASS")
	else:
		print("REACH CHART FAIL %d" % fails)
	quit(fails)


func check(cond: bool, message: String) -> void:
	if cond:
		print("ok: %s" % message)
	else:
		fails += 1
		print("FAIL: %s" % message)


func _clear() -> void:
	var dir := DirAccess.open("user://reach_chart_test")
	if dir == null:
		return
	dir.remove("reach_ledger.json")
	dir.remove("reach_chart.json")


func _account() -> void:
	check(ReachLedger.sign_in("nope@example.com", SEED_PASSWORD) != "", "unknown email stays out")
	check(ReachLedger.session == "", "failed sign-in leaves no session")
	check(ReachLedger.sign_in(ReachLedger.SEED_EMAIL, "wrong-password") != "", "wrong password stays out")
	check(ReachLedger.sign_in("  " + ReachLedger.SEED_EMAIL.to_upper() + " ", SEED_PASSWORD) == "", "seed account signs in")
	check(ReachLedger.session == ReachLedger.SEED_EMAIL, "session keeps the guild email")
	check(ReachLedger.change_account("wrong-password", "pilot@example.com", "") != "", "current password is required")
	check(ReachLedger.change_account(SEED_PASSWORD, "not-an-email", "") != "", "email must be a full address")
	check(ReachLedger.change_account(SEED_PASSWORD, "pilot@example.com", "short") != "", "new password must be long enough")
	check(ReachLedger.change_account(SEED_PASSWORD, "pilot@example.com", "") == "", "email can change on its own")
	check(ReachLedger.session == "pilot@example.com", "session follows the new email")
	check(ReachLedger.sign_in(ReachLedger.SEED_EMAIL, SEED_PASSWORD) != "", "the seed email is no longer the lock")
	check(ReachLedger.sign_in("pilot@example.com", SEED_PASSWORD) == "", "the same password opens the new email")
	check(ReachLedger.change_account(SEED_PASSWORD, "pilot@example.com", "harbor-light") == "", "password can change")
	check(ReachLedger.sign_in("pilot@example.com", SEED_PASSWORD) != "", "the old password is retired")
	check(ReachLedger.sign_in("pilot@example.com", "harbor-light") == "", "the new password opens the chart")
	var stored: Dictionary = ReachLedger.account()
	check(stored.hash != SEED_PASSWORD and stored.hash != "harbor-light", "the ledger stores a hash, not the password")
	check(not FileAccess.get_file_as_string(ReachLedger._path("reach_ledger.json")).contains(SEED_PASSWORD), "the password is not written out")


func _chart() -> void:
	var bare := SectorSim.new(defs)
	bare.new_game("kestrel")
	check(bare.planets.size() == 3, "an empty chart leaves the three worlds")
	var snap: Dictionary = ReachLedger.base(defs)
	var deposit := str(snap.nodes[0].id)
	var patrol := str(snap.actors[0].id)
	var doc := ReachLedger.blank_chart()
	doc.environments.remove = ["cinder", "mire", "vellum"]
	check(ReachLedger.commit(defs, doc) != "", "the last world cannot be removed")
	check(ReachLedger.chart(defs).environments.remove.is_empty(), "a refused chart is not stored")
	doc = ReachLedger.blank_chart()
	doc.environments.remove = ["mire"]
	doc.environments.add = [
		{"id": "chart_world_aa", "kind": "world", "name": "Ember Shelf", "x": 2100, "y": -400, "radius": 80, "style": "cinder", "moon": true, "ring": false},
		{"id": "chart_region_bb", "kind": "region", "name": "Quiet Shelf", "x": -1800, "y": 900, "radius": 420},
	]
	doc.resources.remove = [deposit]
	doc.resources.add = [{
		"id": "chart_node_cc", "kind": "meteor", "name": "Guild gold", "x": 120, "y": 340,
		"material": "gold", "size": 30, "units": 4, "class_id": "skiff",
	}]
	doc.npcs.remove = [patrol]
	doc.npcs.add = [{
		"id": "chart_npc_dd", "name": "Chart cutter", "x": 480, "y": -220,
		"class_id": "cutter", "team": "drift",
	}]
	check(ReachLedger.commit(defs, doc) == "", "the chart accepts the edit")
	var sim := SectorSim.new(defs)
	sim.new_game("kestrel")
	check(sim.planet("mire") == null, "removed world is gone")
	check(sim.planet("cinder") != null and sim.planet("chart_world_aa") != null, "built-in and chart worlds both fly")
	var added: Dictionary = sim.planet("chart_world_aa")
	check(bool(added.moon) and str(added.style) == "cinder", "chart world keeps its moon and surface")
	check(sim.chart_regions.size() == 1 and str(sim.chart_regions[0].name) == "Quiet Shelf", "region is on the chart")
	check(_ids(sim.nodes).has("chart_node_cc") and not _ids(sim.nodes).has(deposit), "deposit add and remove apply")
	check(_ids(sim.actors).has("chart_npc_dd") and not _ids(sim.actors).has(patrol), "NPC add and remove apply")
	var before := sim.nodes.size()
	ReachLedger.apply(sim)
	check(sim.nodes.size() == before and sim.planets.size() == 3, "applying the chart twice does not duplicate marks")
	sim.tick(0.2, {})
	var dossier: Dictionary = sim._dossier("chart_world_aa")
	check(str(dossier.layers.legal.text).find("guild") >= 0, "a chart world has a dossier")
	var round: Dictionary = sim.to_dict()
	var loaded := SectorSim.new(defs)
	loaded.from_dict(round)
	check(loaded.planet("chart_world_aa") != null and not _ids(loaded.nodes).has(deposit), "a loaded log keeps the chart")
	var kept := ""
	for node in snap.nodes:
		if str(node.id) != deposit:
			kept = str(node.id)
			break
	var posted := ""
	for actor in snap.actors:
		if str(actor.id) != patrol:
			posted = str(actor.id)
			break
	doc = ReachLedger.chart(defs)
	for entry in doc.environments.add:
		if str(entry.id) == "chart_world_aa":
			entry.name = "Ember Crown"
			entry.radius = 140
	doc.environments.edits = {
		"cinder": {"name": "Rust Crown", "x": 2400, "y": 100, "radius": 110, "style": "mire", "moon": true, "ring": false},
		"mire": {"name": "Gone"},
		"nope": {"name": "Nope"},
	}
	doc.resources.edits = {kept: {"name": "Counted seam", "units": 6, "material": "copper"}, deposit: {"name": "Removed seam"}}
	doc.npcs.edits = {posted: {"name": "Posted skiff", "team": "red_keel", "x": 50, "y": 60, "class_id": "anvil"}}
	check(ReachLedger.commit(defs, doc) == "", "an edit of a live mark is stored")
	var stored: Dictionary = ReachLedger.chart(defs)
	check(not stored.environments.edits.has("mire") and not stored.environments.edits.has("nope"), "a removed or unknown world cannot be edited")
	check(not stored.resources.edits.has(deposit), "a removed deposit cannot be edited")
	check(not stored.npcs.edits[posted].has("class_id"), "a built-in hull keeps its class")
	var edited := SectorSim.new(defs)
	edited.new_game("kestrel")
	var crown: Dictionary = edited.planet("cinder")
	check(str(crown.name) == "Rust Crown" and int(crown.radius) == 110, "a built-in world takes a new name and size")
	check(crown.pos.distance_to(Vector2(2400, 100)) < 1.0 and str(crown.style) == "mire" and bool(crown.moon), "a built-in world moves and keeps its surface")
	var pocket: Dictionary = defs.system.pocket
	var expected: Vector2 = crown.pos + Vector2.from_angle(float(pocket.angle)) * float(pocket.distance)
	check(edited.pocket_pos.distance_to(expected) < 1.0, "the Latch follows its anchor world")
	var shelf: Dictionary = edited.planet("chart_world_aa")
	check(str(shelf.name) == "Ember Crown" and int(shelf.radius) == 140, "a chart world can be revised")
	var seam := {}
	for node in edited.nodes:
		if str(node.id) == kept:
			seam = node
	check(str(seam.name) == "Counted seam" and int(seam.loads.copper) == 6, "a deposit edit sets the cargo and the count")
	var skiff := {}
	for actor in edited.actors:
		if str(actor.id) == posted:
			skiff = actor
	check(str(skiff.name) == "Posted skiff" and str(skiff.team) == "red_keel", "an NPC edit sets the name and the faction")
	check(skiff.pos.distance_to(Vector2(50, 60)) < 1.0, "an NPC edit moves the ship")
	var pile: Array = []
	for i in 30:
		pile.append({"name": "Rock %d" % i, "id": "n%d" % i, "detail": "meteor", "edited": false, "chart": false, "removed": false})
	pile.append({"name": "Guild gold", "id": "chart_node_cc", "detail": "meteor", "edited": false, "chart": true, "removed": false})
	var short: Dictionary = ReachLedger.pick_list(pile, "", 8)
	check(int(short.total) == 31 and short.rows.size() == 8, "a long list keeps a short page")
	check(str(short.rows[0].id) == "chart_node_cc", "chart marks lead the page")
	var found: Dictionary = ReachLedger.pick_list(pile, "rock 29", 8)
	check(int(found.total) == 1 and str(found.rows[0].id) == "n29", "search finds a mark past the first page")
	var chart_only: Dictionary = ReachLedger.pick_list(pile, "", 8, "chart")
	check(int(chart_only.total) == 1 and str(chart_only.rows[0].id) == "chart_node_cc", "the chart filter keeps chart marks")
	var gone: Dictionary = ReachLedger.pick_list(pile, "", 8, "removed")
	check(int(gone.total) == 0, "the removed filter is empty when nothing is removed")


func _ids(rows: Array) -> Dictionary:
	var out := {}
	for row in rows:
		out[str(row.id)] = true
	return out
