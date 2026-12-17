class_name HeatWords
extends RefCounted


static func word(value: float) -> String:
	if value <= 0.5:
		return "clean"
	if value < 40.0:
		return "noted"
	return "wanted"


static func pardon(sim, faction_id: String) -> String:
	if sim.zone_at(sim.player.pos) != "pocket":
		return "A pardon is written inside Hollow Latch."
	var heat := float(sim.heat.get(faction_id, 0.0))
	if heat <= 0.5:
		return "That slate is already clean."
	var cost := int(ceil(heat)) * 3
	if int(sim.player.get("scrip", 0)) < cost:
		return "A pardon for %.0f heat wants %d scrip." % [heat, cost]
	sim.player.scrip = int(sim.player.scrip) - cost
	sim.heat[faction_id] = 0.0
	sim.sfx("install")
	return "The slate is clean. Memory stays. Purse paid %d." % cost


static func lines(sim, defs: Dictionary) -> Array:
	var out: Array = []
	for faction_id in ["vellum_compact", "red_keel"]:
		var faction: Dictionary = defs.factions[faction_id]
		var heat := float(sim.heat.get(faction_id, 0.0))
		var memory: Array = sim.memory.get(faction_id, [])
		out.append({
			"name": faction.name,
			"kind": faction.kind,
			"temper": faction.temper,
			"blurb": faction.blurb,
			"heat": heat,
			"word": word(heat),
			"memory": memory,
		})
	return out
