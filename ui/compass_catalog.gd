extends RefCounted

## A read-only snapshot of the active Reach. Nothing here runs an inspection,
## reveals a probe layer, takes a contract or changes the ship's target.
const Stage := preload("res://world/flight_stage.gd")
const Sortie := preload("res://surface/sortie.gd")
const TABS := ["Worlds", "Places", "Fleet", "Salvage"]
const CYAN := Color("78e5ff")
const GOLD := Color("ffbf70")
const JADE := Color("76ffcd")
const RED := Color("ff8d74")
const ICE := Color("aabff6")
const TYPES := {"cinder": "Volcanic world", "mire": "Wetland world", "vellum": "Ice world", "moon": "Airless world"}

# Public chart descriptions are separate from probe discoveries.
const DESCRIPTIONS := {
	"cinder": "A rust-red world veined with incandescent fissures. The starward plains give way to dark ridges around Kiln Nine.",
	"mire": "Clouds break over green shelves and dark water. A single airless moon moves just above the cloud tops.",
	"vellum": "Bands of ice and storm cloud lie under a tilted ring system. Compact patrols guard the approaches to Pale Relay.",
}


var entries: Array[Dictionary] = []
var groups := [[], [], [], []]
var extent := 1.
var ship: Dictionary
var sim: SectorSim


func _init(sector: SectorSim) -> void:
	sim = sector
	var system: Dictionary = sim.defs.system
	for planet in sim.planets:
		var style := str(planet.get("style", planet.id))
		var tint: Color = {"mire": JADE, "vellum": ICE, "cinder": GOLD}.get(style, CYAN)
		_add(0, "planet", planet, planet.pos, planet.radius, tint)
		if planet.moon:
			var angle: float = sim.time * .35 + .6 if planet.id == "mire" else 0.
			var offset: Vector2 = Vector2.from_angle(angle) * planet.radius * 1.35
			var satellite := {"name": "%s moon" % planet.name, "parent": planet.name, "orbit": offset.length()}
			_add(0, "moon", satellite, planet.pos + offset, maxf(48., planet.radius * .16), ICE, planet.radius * .08)
	_add(0, "star", system.star, Vector2.ZERO, system.star.radius, GOLD)
	ship = _add(2, "flagship", sim.player, sim.player.pos, _hull_radius(sim.player), JADE)
	ship.title = "You  /  " + str(sim.player.name)
	if system.has("city"):
		_add(1, "city", system.city, sim.city_pos, system.city.radius, CYAN, -48.)
	_add(1, "station", system.pocket, sim.pocket_pos, SectorSim.LATCH_RADIUS, CYAN, Stage.LATCH_Y)
	_add(1, "stronghold", system.nest, sim.nest_pos, system.zones.amber.radius, RED)
	if sim.beacon.has("pos"):
		_add(1, "beacon", sim.beacon, sim.beacon.pos, 60., GOLD)
	if sim.helm.course.has("pos"):
		_add(1, "course", sim.helm.course, sim.helm.course.pos, 60., JADE)
	for region in sim.chart_regions:
		_add(1, "region", region, region.pos, region.radius, CYAN)
	for belt in sim.belt_marks:
		_add(1, "field", belt, belt.pos, 900., ICE)
	for i in sim.asteroids.size():
		var rock: Dictionary = sim.asteroids[i]
		var item := _add(3, "asteroid", rock, rock.pos, rock.size, ICE)
		item.title = "%s  /  %02d" % [system.belt.name, i + 1]
	for actor in sim.actors:
		if actor.alive:
			var hostile: bool = actor.team == "red_keel" or SectorSim.is_boss(actor)
			_add(2, "ship", actor, actor.pos, _hull_radius(actor), RED if hostile else ICE)
	for craft in sim.craft:
		if craft.state not in ["docked", "lost"]:
			_add(2, "craft", craft, craft.pos, craft.radius, JADE)
	for wreck in sim.wrecks:
		_add(3, "wreck", wreck, wreck.pos, _hull_radius(wreck), GOLD)
	for node in sim.nodes:
		var tint := SectorArt.ore_light(node.material, ICE) if PlasmaHarvest.remaining(node) > 0 else Color("77849a")
		_add(3, "node", node, node.pos, node.size, tint, Stage.field_center(node).y)
	for group in [groups[2], groups[3]]:
		group.sort_custom(func(a, b): return a.distance < b.distance)


func _hull_radius(unit: Dictionary) -> float:
	return maxf(16., float(sim.defs.ships.get(unit.class_id, {}).get("radius", 32.)) * 2.)


func _add(tab: int, kind: String, source: Dictionary, pos: Vector2, radius: float, tint: Color, height := 0.) -> Dictionary:
	var point := Vector3(pos.x, height, pos.y)
	var entry := {
		"number": entries.size(), "tab": tab, "kind": kind, "title": str(source.get("name", kind.capitalize())),
		"point": point, "radius": radius, "tint": tint, "source": source,
		"distance": pos.distance_to(sim.player.pos),
	}
	entries.append(entry)
	groups[tab].append(entry)
	extent = maxf(extent, point.length() + radius * (2.1 if source.get("ring", false) else 1.))
	return entry


func category(entry: Dictionary) -> String:
	var data: Dictionary = entry.source
	match entry.kind:
		"planet":
			return TYPES.get(data.get("style", data.id), "Planet")
		"node":
			return str(data.kind).capitalize()
		"ship", "flagship", "wreck":
			return sim.defs.ships.get(data.class_id, {}).get("class_name", "Hull")
		"moon":
			return "Natural satellite"
		"star":
			return "System star"
	return str(entry.kind).capitalize()


func facts(entry: Dictionary) -> Array:
	var data: Dictionary = entry.source
	var pos := Vector2(entry.point.x, entry.point.z)
	var rows := [["Position", "X  %d     Z  %d    /    %d m from ship" % [roundi(pos.x), roundi(pos.y), roundi(entry.distance)]]]
	match entry.kind:
		"planet":
			var features := PackedStringArray()
			for key in ["moon", "ring", "junk"]:
				if data.get(key, false):
					features.append({"moon": "Moon", "ring": "Rings", "junk": "Orbital debris"}[key])
			if data.has("radius_km") and data.id in Sortie.SITES:
				rows.push_front(["World profile", DESCRIPTIONS.get(data.id, data.name)])
				var life: Dictionary = Sortie.Fauna.SPECIES[data.id]
				rows.append(["Native life","%s   /   %s" % [life.grazer,life.hunter]])
				rows.append(["Threat",life.attack+"   ·   Dodge the red marker"])
				for item in Sortie.Atlas.EXTRAS[data.id]+Sortie.Atlas.WORLDS[data.id]:
					var key := Sortie.Atlas.stock_key(data.id,item.id)
					var left := int(sim.deposits.get(key,0))
					var note := "   /   %d remaining" % left if left else "   /   depleted"
					var source: String = item.get("label","Green marker" if item.has("color") else life.hunter)
					rows.append([source,item.name+note])
				rows.append(["Planet radius   /   landing site", "%d km    /    %s" % [data.radius_km, Sortie.SITES[data.id]]])
			else:
				rows.append(["Chart radius", "%d m" % entry.radius])
			rows.append(["Distance from " + str(sim.defs.system.star.name), "%d m on the flight chart" % pos.length()])
			if not features.is_empty():
				rows.append(["Satellites & debris", "  ·  ".join(features)])
			rows.append(["Jurisdiction", "Vellum Compact  /  PDO protected" if data.legal == "pdo_protected" else str(data.legal).capitalize()])
			var layers: Dictionary = sim.scans.get(data.id, {}).get("layers", {})
			var reports := []
			for key in data.layers:
				if layers.get(key, {}).get("known", false):
					reports.append([str(key).capitalize(), data.layers[key]])
			if layers.get("crust", {}).get("known", false):
				rows.append(["Deposit", "%s   /   %d remaining" % [data.resource.name, sim.deposits.get(data.id, 0)]])
			var count := "%d of %d layers verified." % [reports.size(), data.layers.size()]
			if reports.size() < data.layers.size():
				count += " Send a survey probe to reveal more."
			rows.append(["Survey log", count])
			rows.append_array(reports)
		"star", "moon":
			rows.append(["Radius", "%d m" % entry.radius])
			if entry.kind == "moon":
				rows.append(["Primary", data.parent])
				rows.append(["Orbital distance", "%d m" % data.orbit])
			else:
				rows.append(["System", sim.defs.system.name])
				rows.append(["Orbiting planets", ", ".join(sim.planets.map(func(body): return body.name))])
		"asteroid":
			rows.append(["Belt", sim.defs.system.belt.name])
			rows.append(["Radius", "%d m" % entry.radius])
			rows.append(["Resources", "No extractable seams"])
		"ship", "flagship":
			rows.append(["Hull integrity", "%d / %d" % [ceilf(data.hp), data.max_hp]])
			rows.append(["Affiliation", sim.defs.factions.get(data.team, {}).get("name", str(data.team).capitalize())])
			rows.append(["Velocity", "%d m/s" % data.vel.length()])
		"craft":
			rows.append(["Assignment", str(data.state).capitalize()])
		"wreck":
			rows.append(["Salvage", "Stripped" if data.stripped else "Wreck rights available"])
		"node":
			rows.append(["Radius", "%d m" % entry.radius])
			for key in data.loads:
				rows.append([sim.resource_name(key), "%d remaining" % data.loads[key]])
		"field":
			rows.append(["Primary material", sim.resource_name(data.material)])
		"city":
			rows.append(["Services", "Market, forge and contract board"])
		"station":
			rows.append(["Claim", "Frozen" if sim.claim.get("frozen", false) else ("Established" if sim.claim.get("core", false) else "Open")])
		"beacon", "course":
			rows.append(["Navigation", data.get("line", "Current helm course")])
		"region", "stronghold":
			rows.append(["Radius", "%d m" % entry.radius])
	rows.append(["Local space", sim.zone_label(sim.zone_at(pos))])
	return rows


# Use the same kinds and IDs as SectorSim.point_at. Transient effects and
# unmineable scenery have no matching helm destination.
func destination(entry: Dictionary) -> Dictionary:
	var kind: String = entry.kind
	var data: Dictionary = entry.source
	if kind not in ["planet", "city", "station", "node", "wreck", "beacon"]:
		return {}
	var mark := {
		"kind": "latch" if kind == "station" else kind,
		"id": str(data.get("id", "beacon")), "name": entry.title,
		"pos": Vector2(entry.point.x, entry.point.z), "radius": entry.radius,
	}
	if kind == "beacon":
		mark.radius = 0.
		return mark
	return sim._live_mark(mark)


func survey_count(entry: Dictionary) -> int:
	var known := 0
	var layers: Dictionary = sim.scans.get(entry.source.id, {}).get("layers", {})
	for key in entry.source.layers:
		if layers.get(key, {}).get("known", false):
			known += 1
	return known
