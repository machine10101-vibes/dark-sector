class_name Contracts
extends RefCounted

## One generated Latch contract at a time. The offer is seeded, so a log reloads the same board.


static func offer(sim) -> Dictionary:
	var active: Dictionary = sim.contract
	if str(active.get("state", "")) == "open":
		return active
	return _roll(sim, int(sim.quest_flags.get("contract_index", 0)))


static func accept(sim) -> String:
	if str(sim.contract.get("state", "")) == "open":
		return _say(sim, "A contract is already open. Finish it or leave it.")
	if not PocketRules.in_pocket(sim):
		return _say(sim, "The contract board is at Hollow Latch.")
	var posted := _roll(sim, int(sim.quest_flags.get("contract_index", 0)))
	posted.state = "open"
	posted.progress = 0
	posted.seen = []
	sim.contract = posted
	_mark(sim, posted)
	return _say(sim, "Contract taken. %s" % posted.text)


static func abandon(sim) -> String:
	if str(sim.contract.get("state", "")) != "open":
		return _say(sim, "No contract is open.")
	_clear_mark(sim)
	sim.contract = {}
	sim.quest_flags["contract_index"] = int(sim.quest_flags.get("contract_index", 0)) + 1
	return _say(sim, "Contract left on the board. The Latch posts the next one.")


static func turn_in(sim) -> String:
	var job: Dictionary = sim.contract
	if str(job.get("state", "")) != "open":
		return _say(sim, "No contract is open.")
	if not PocketRules.in_pocket(sim):
		return _say(sim, "Turn the contract in at Hollow Latch.")
	if not ready(sim):
		return _say(sim, "The contract is not finished. %s" % progress_line(sim))
	if str(job.kind) == "haul_ore":
		var mat := str(job.material)
		var need := int(job.need)
		sim.player.cargo[mat] = int(sim.player.cargo.get(mat, 0)) - need
		if int(sim.player.cargo[mat]) <= 0:
			sim.player.cargo.erase(mat)
	var pay := int(job.pay)
	sim.player.scrip = int(sim.player.get("scrip", 0)) + pay
	sim.quest_flags["contract_scrip"] = int(sim.quest_flags.get("contract_scrip", 0)) + pay
	sim.quest_flags["contract_index"] = int(sim.quest_flags.get("contract_index", 0)) + 1
	_clear_mark(sim)
	sim.contract = {}
	sim.sfx("dock")
	return _say(sim, "Contract paid. %d scrip. The Latch posts the next one." % pay)


static func ready(sim) -> bool:
	var job: Dictionary = sim.contract
	if str(job.get("state", "")) != "open":
		return false
	if str(job.kind) == "haul_ore":
		return int(sim.player.cargo.get(str(job.material), 0)) >= int(job.need)
	return int(job.get("progress", 0)) >= int(job.need)


static func progress_line(sim) -> String:
	var job: Dictionary = offer(sim)
	if str(job.get("kind", "")) == "":
		return "The board is quiet."
	var state := str(job.get("state", "posted")).capitalize()
	if str(job.kind) == "haul_ore":
		var have := int(sim.player.cargo.get(str(job.material), 0))
		return "%s  %d / %d %s in the hold." % [state, have, int(job.need), sim.resource_name(str(job.material))]
	return "%s  %d / %d." % [state, int(job.get("progress", 0)), int(job.need)]


static func helm_line(sim) -> String:
	if str(sim.contract.get("state", "")) != "open":
		return ""
	var job: Dictionary = sim.contract
	if str(job.get("kind", "")) == "haul_ore":
		var have := int(sim.player.cargo.get(str(job.material), 0))
		return "Contract %d/%d %s" % [have, int(job.need), sim.resource_name(str(job.material))]
	return "Contract %d/%d" % [int(job.get("progress", 0)), int(job.get("need", 0))]


static func note_scan(sim, node_id: String) -> void:
	var job: Dictionary = sim.contract
	if str(job.get("state", "")) != "open" or str(job.get("kind", "")) != "scan_belt":
		return
	var node := PlasmaHarvest.by_id(sim, node_id)
	if node.is_empty() or str(node.get("belt", "")) != str(job.get("belt", "")):
		return
	var seen: Array = job.get("seen", [])
	if seen.has(node_id):
		return
	seen.append(node_id)
	job.seen = seen
	job.progress = seen.size()
	sim.say("Contract: %s, %d of %d rocks read." % [job.place, int(job.progress), int(job.need)])


static func note_kill(sim, unit: Dictionary) -> void:
	var job: Dictionary = sim.contract
	if str(job.get("state", "")) != "open" or str(job.get("kind", "")) != "burn_nest":
		return
	if str(unit.get("team", "")) != "red_keel":
		return
	job.progress = int(job.get("progress", 0)) + 1
	sim.say("Contract: %d of %d Red Keel hulls down." % [int(job.progress), int(job.need)])


static func _roll(sim, index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(sim.seed_value) + index * 9176 + 17
	var kinds := ["scan_belt", "burn_nest", "haul_ore"]
	var kind: String = kinds[rng.randi() % kinds.size()]
	match kind:
		"scan_belt":
			return _scan(sim, rng, index)
		"burn_nest":
			return {
				"id": "contract_%d" % index,
				"kind": kind,
				"state": "posted",
				"need": 2,
				"progress": 0,
				"pay": 22,
				"place": "the Slat",
				"text": "Burn the nest. Kill 2 Red Keel hulls, then turn the contract in at Hollow Latch.",
			}
		_:
			return _haul(sim, rng, index)


static func _scan(sim, rng: RandomNumberGenerator, index: int) -> Dictionary:
	var marks: Array = _ore_marks(sim)
	if marks.is_empty():
		return _haul(sim, rng, index)
	var mark: Dictionary = marks[rng.randi() % marks.size()]
	var belt_id := _belt_id(sim, str(mark.name))
	var count := 0
	for node in sim.nodes:
		if str(node.get("belt", "")) == belt_id:
			count += 1
	var need := mini(3, maxi(1, count))
	return {
		"id": "contract_%d" % index,
		"kind": "scan_belt",
		"state": "posted",
		"need": need,
		"progress": 0,
		"seen": [],
		"pay": 18,
		"belt": belt_id,
		"place": str(mark.name),
		"mark": mark.pos,
		"text": "Scan %s. Left-click %d rocks there, then turn the contract in at Hollow Latch." % [mark.name, need],
	}


static func _haul(sim, rng: RandomNumberGenerator, index: int) -> Dictionary:
	var mats := ["iron", "aluminum", "copper", "gold"]
	var mat: String = mats[rng.randi() % mats.size()]
	var need := 3
	return {
		"id": "contract_%d" % index,
		"kind": "haul_ore",
		"state": "posted",
		"need": need,
		"progress": 0,
		"pay": 16,
		"material": mat,
		"place": "Hollow Latch",
		"text": "Haul %d %s to Hollow Latch and turn them in. The board pays 16 scrip." % [need, sim.resource_name(mat)],
	}


static func _ore_marks(sim) -> Array:
	var names := {}
	for belt in sim.defs.harvest.get("belts", []):
		names[str(belt.get("name", ""))] = true
	var marks: Array = []
	for mark in sim.belt_marks:
		if names.has(str(mark.get("name", ""))):
			marks.append(mark)
	return marks


static func _belt_id(sim, belt_name: String) -> String:
	for belt in sim.defs.harvest.get("belts", []):
		if str(belt.get("name", "")) == belt_name:
			return str(belt.get("id", ""))
	return ""


static func _mark(sim, job: Dictionary) -> void:
	if not sim.beacon.is_empty() and str(sim.beacon.get("source", "")) == "quest":
		return
	var at: Vector2 = sim.pocket_pos
	if str(job.kind) == "scan_belt" and job.has("mark"):
		at = job.mark
	elif str(job.kind) == "burn_nest":
		at = sim.nest_pos
	sim.beacon = {
		"pos": at,
		"name": "Contract",
		"line": str(job.text),
		"source": "contract",
	}


static func _clear_mark(sim) -> void:
	if str(sim.beacon.get("source", "")) == "contract":
		sim.beacon = {}


static func _say(sim, text: String) -> String:
	sim.say(text)
	return text
