class_name HeatWords
extends RefCounted


static func word(value: float) -> String:
	if value <= 0.5:
		return "clean"
	if value < 40.0:
		return "noted"
	return "wanted"


static func pardon_cost(heat: float) -> int:
	return int(ceil(heat)) * 3 if heat > .5 else 0


static func pardon(sim, faction_id: String) -> String:
	if sim.zone_at(sim.player.pos) != "pocket":
		return "A pardon is written inside Hollow Latch."
	var heat := float(sim.heat.get(faction_id, 0.0))
	if heat <= 0.5:
		return "That slate is already clean."
	var cost := pardon_cost(heat)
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
		var zone := str(sim.zone_at(sim.player.pos))
		var cool := _cool_rate(faction_id, zone)
		var until := heat / cool if cool > 0.01 and heat > 0.5 else 0.0
		out.append({
			"id": faction_id,
			"cost": pardon_cost(heat),
			"name": faction.name,
			"kind": faction.kind,
			"temper": faction.temper,
			"blurb": faction.blurb,
			"heat": heat,
			"word": word(heat),
			"memory": memory,
			"cool": cool,
			"until": until,
		})
	return out


static func _cool_rate(faction_id: String, zone: String) -> float:
	if faction_id == "vellum_compact" and zone == "green":
		return 0.0
	if faction_id == "red_keel" and zone == "amber":
		return 0.0
	return 3.0 if zone == "dark" else 2.0
