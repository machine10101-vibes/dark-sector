class_name SectorSim
extends RefCounted

const Atlas := preload("res://surface/atlas.gd")
const Penetration := preload("res://world/penetration.gd")
const ARMOR_FACES := Penetration.FACE
var trial := {}
const BREACH_MULTIPLIER := 1.2
const DISCHARGE_DAMAGE := 10.
const LATCH_RADIUS := 110.0
## How hard each weapon leans on a screen before the hull is touched.
const SCREEN_BITE := {
	"arc": 1.8, "broadside": 0.8, "starfall": 0.8, "seeker": 0.6, "torpedo": 0.6, "flak": 0.7,
}
const SCREEN_DELAY := 5.0

var defs: Dictionary = {}
var seed_value = 0
var time = 0.0
var planets: Array = []
var asteroids: Array = []
var stars: Array = []
var pocket_pos = Vector2.ZERO
var city_pos = Vector2.ZERO
var nest_pos = Vector2.ZERO
var player: Dictionary = {}
var berths: Array = []
var active_berth := ""
var actors: Array = []
var craft: Array = []
var projectiles: Array = []
var salvo := Salvo.new()
var impacts: Array = []
var blasts: Array = []
var wrecks: Array = []
var nodes: Array = []
var belt_marks: Array = []
var gather: Dictionary = {}
var discovery := {}
var sourcing := {}
var works: Dictionary = {}
var beacon: Dictionary = {}
var aim := Vector2.ZERO
var aim_id := ""
var focus: Dictionary = {}
var hover: Dictionary = {}
var ui_open := ""
var scans: Dictionary = {}
var deposits: Dictionary = {}
var jumper: Dictionary = {}
var heat: Dictionary = {}
var memory: Dictionary = {}
var heat_log: Array = []
var quest_flags: Dictionary = {}
var market: Dictionary = {}
var market_clock := 0.0
var claim: Dictionary = {}
var lines: Array = []
var banner = ""
var banner_t = 0.0
var pdo_alert = false
var hailed = false
var hail_open = false
var hail_refused = false
var hail_hold = 0.0
var sfx_queue: Array = []
var hold_npc = false
var chart_regions: Array = []
var contract: Dictionary = {}
var helm: Dictionary = HelmAssist.fresh()
var wing: Dictionary = Wing.fresh()
## Set for a disposable fight. The campaign's nest does not answer in one.
var arena := false
var gauntlet: Dictionary = {}
## Hulls launched mid-step. They join the board once the step is over.
var arrivals: Array = []


func _init(defs_in: Dictionary = {}) -> void:
	defs = defs_in


func new_game(class_id: String) -> void:
	jumper = {}
	seed_value = int(defs.system.seed)
	time = 0.0
	scans = {}
	wrecks = []
	gather = PlasmaHarvest.fresh_gather()
	discovery = {}
	sourcing = {}
	works = PlasmaHarvest.fresh_works()
	beacon = {}
	aim = Vector2.ZERO
	aim_id = ""
	focus = {}
	hover = {}
	ui_open = ""
	projectiles = []
	salvo = Salvo.new()
	impacts = []
	blasts = []
	heat_log = []
	lines = []
	banner = ""
	banner_t = 0.0
	pdo_alert = false
	hailed = false
	hail_open = false
	hail_refused = false
	hail_hold = 0.0
	sfx_queue = []
	hold_npc = false
	contract = {}
	helm = HelmAssist.fresh()
	wing = Wing.fresh()
	arena = false
	gauntlet = {}
	arrivals = []
	heat = {"vellum_compact": 0.0, "red_keel": 0.0}
	memory = {"vellum_compact": [], "red_keel": []}
	_build_static()
	var hull: Dictionary = defs.ships[class_id]
	var fresh = _blank_ship(class_id, hull.callsign, "agent:captain", "human", "captain")
	fresh.pos = pocket_pos + Vector2(40, 170)
	fresh.rot = (planet("cinder").pos - fresh.pos).angle()
	fresh.yard = hull.yard.duplicate()
	fresh.slots = hull.slots.duplicate()
	fresh.crew = hull.crew.duplicate(true)
	_ensure_fab_slots(fresh)
	player = fresh
	active_berth = class_id
	berths = [{"class_id": class_id, "ship": player.duplicate(true)}]
	craft = []
	var running = {}
	for entry in hull.starting_craft:
		var def_id = str(entry.id)
		var count = int(entry.count)
		for _i in count:
			running[def_id] = int(running.get(def_id, 0)) + 1
			craft.append(_make_craft(def_id, int(running[def_id])))
	actors = []
	_spawn_factions()
	quest_flags = {"origin_%s" % class_id: "dormant"}
	market = {}
	market_clock = 0.0
	claim = PocketRules.blank()
	say("You have the %s, callsign %s." % [hull.class_name, hull.callsign])
	say("Hollow Latch is under the keel. Cinder is the near rust world. Red Keel hunts the Slat. Vellum Compact owns the pale world — the green lane remembers guns.")
	if defs.has("harvest"):
		say("Plasma gatherer is live. Left-click anything to look. Right-click ore, torn plate, a world, a ship, or the Latch. Rocks clutter the dark around the keel.")
		say("Hollow Latch buys ore and synthetics. The bay can pour alloy, circuit lace, and hull resin, then lay a weapon, a belt, or a boat.")
		say("The Spindle is the city sunward of Cinder. Right-click it for the market and the forge: iron, steel, aluminum, platinum, and titanium.")
	ReachLedger.apply(self)


func tick(dt: float, cmd: Dictionary) -> void:
	var steps = mini(5, maxi(1, int(ceil(dt / 0.05))))
	var step = dt / float(steps)
	for i in steps:
		var frame = cmd if i == 0 else _held(cmd)
		_step(step, frame)
	QuestLog.advance(self)


func install(module_id: String) -> Dictionary:
	var result = Fit.try_install(defs, player, module_id)
	say(str(result.reason))
	if result.ok:
		_sync_hull(player)
		sfx("install")
	return result


func hail_fine() -> int:
	var heat_v := float(heat.get("vellum_compact", 0.0))
	if heat_v < 1.0:
		return 12
	return maxi(12, int(ceil(heat_v * 3.0)))


func open_hail(line: String) -> void:
	if hail_open or hail_refused:
		return
	if memory.get("vellum_compact", []).has("killed_patrol"):
		return
	if float(heat.get("vellum_compact", 0.0)) >= 40.0:
		return
	hail_open = true
	hailed = true
	banner = line
	banner_t = 0.0
	sfx("hail")


func answer_hail(choice: String) -> bool:
	if not hail_open:
		return false
	match choice:
		"submit":
			player.vel = Vector2.ZERO
			salvo.boost = 0.0
			hail_hold = 6.0
			heat["vellum_compact"] = maxf(0.0, float(heat.get("vellum_compact", 0.0)) - 8.0)
			if float(heat.get("vellum_compact", 0.0)) < 40.0 and not memory.get("vellum_compact", []).has("killed_patrol"):
				pdo_alert = false
			hail_open = false
			banner = "You heave to. The cutter holds fire."
			banner_t = 0.0
			say("Guns stay cold for six seconds. The slate drops 8 heat.")
			return true
		"pay":
			var fine := hail_fine()
			if int(player.get("scrip", 0)) < fine:
				say("The fine is %d scrip. The purse is short." % fine)
				return false
			player.scrip = int(player.get("scrip", 0)) - fine
			heat["vellum_compact"] = 0.0
			pdo_alert = false
			hail_open = false
			banner = "Fine paid. The lane slate is clear."
			banner_t = 0.0
			say("You pay %d scrip. Compact heat is gone. Memory stays." % fine)
			return true
		"refuse":
			hail_refused = true
			hail_open = false
			pdo_alert = true
			Ownership.add_heat(self, "vellum_compact", 12.0, "refused_hail", str(player.agent_id))
			banner = "Vellum Compact: \"Refusal noted. Cutters are free.\""
			banner_t = 0.0
			say("You refuse the hail. The cutters will fire.")
			return true
		_:
			return false


func reseat(only := "") -> bool:
	var sheared: Array = player.get("sheared", []).duplicate()
	if only != "":
		if not in_city() or not player.alive or not only in player.modules or not only in sheared:
			return false
		sheared = [only]
	if sheared.is_empty():
		say("Nothing on the keel is sheared.")
		return false
	var cost := 4 * sheared.size()
	if int(player.get("scrip", 0)) < cost:
		say("Reseating wants %d scrip. The purse is short." % cost)
		return false
	player.scrip = int(player.get("scrip", 0)) - cost
	var names: Array = []
	for module_id in sheared:
		names.append(str(defs.modules.get(module_id, {}).get("name", module_id)))
		player.sheared.erase(module_id)
	_sync_hull(player)
	say("Reseated %s for %d scrip. The parts are live again." % [", ".join(names), cost])
	sfx("install")
	return true


func _sync_hull(ship: Dictionary) -> void:
	var fitted := Fit.stats(defs, ship)
	ship.max_hp = int(fitted.hp_max)
	if float(ship.hp) > float(ship.max_hp):
		ship.hp = float(ship.max_hp)
	ship.max_screen = float(fitted.screen)
	ship.screen = minf(float(ship.get("screen", 0.0)), float(ship.max_screen))


func _keel_shear(unit: Dictionary, amount: float) -> void:
	if str(unit.get("agent_id", "")) != str(player.agent_id):
		return
	if float(unit.get("shear_cd", 0.0)) > 0.0:
		return
	if amount < 6.0:
		return
	var live := Fit.live_modules(unit)
	if live.is_empty():
		return
	var pick := str(live[0])
	var heaviest := -1.0
	for module_id in live:
		var mass := float(defs.modules.get(module_id, {}).get("effects", {}).get("mass", 0.0))
		if mass > heaviest:
			heaviest = mass
			pick = str(module_id)
	if not unit.has("sheared"):
		unit.sheared = []
	unit.sheared.append(pick)
	unit.shear_cd = 8.0
	_sync_hull(unit)
	var part := str(defs.modules.get(pick, {}).get("name", pick))
	say("Keel-shear. %s is dark. The part stays bolted." % part)
	banner = "Keel-shear: %s offline." % part
	banner_t = 0.0


func _cool_heat(dt: float) -> void:
	if not bool(player.get("alive", false)):
		return
	var zone := zone_at(player.pos)
	var rate := 3.0 if zone == "dark" else 2.0
	if zone != "green":
		heat["vellum_compact"] = maxf(0.0, float(heat.get("vellum_compact", 0.0)) - rate * dt)
	if zone != "amber":
		heat["red_keel"] = maxf(0.0, float(heat.get("red_keel", 0.0)) - rate * dt)


func zone_at(pos: Vector2) -> String:
	var vellum = planet("vellum")
	if vellum != null and pos.distance_to(vellum.pos) <= float(defs.system.zones.green.radius):
		return "green"
	if pos.distance_to(nest_pos) <= float(defs.system.zones.amber.radius):
		return "amber"
	if pos.distance_to(pocket_pos) <= float(defs.system.pocket.radius):
		return "pocket"
	return "dark"


func zone_label(zone: String) -> String:
	match zone:
		"green":
			return "Green lane — Vellum Compact. A shot here goes on the slate."
		"amber":
			return "Amber — Red Keel ground. Finish a hull and the wreck is rights."
		"pocket":
			if bool(claim.get("frozen", false)):
				return "Hollow Latch — homestead frozen. The keel is still yours."
			if bool(claim.get("core", false)):
				return "Hollow Latch — your stake. Keep the hen fed."
			return "Hollow Latch — calm pocket. A Claim Core could sit here."
		_:
			return "Unpatrolled dark."


func in_city() -> bool:
	var city: Dictionary = defs.system.get("city", {})
	if city.is_empty() or player.is_empty():
		return false
	return player.pos.distance_to(city_pos) <= float(city.get("radius", 640.0))


func planet(id: String):
	for body in planets:
		if str(body.id) == id:
			return body
	return null


func wreck_by_id(id: String):
	for wreck in wrecks:
		if str(wreck.id) == id:
			return wreck
	return null


func interact(pos: Vector2, verb: String) -> void:
	var hit := point_at(pos)
	if verb == "inspect":
		focus = hit
		if not hit.is_empty():
			say(_inspect_line(hit))
			if str(hit.get("kind", "")) == "node":
				Contracts.note_scan(self, str(hit.id))
		return
	if hit.is_empty():
		if bool(gather.get("active", false)):
			gather.active = false
			gather.target = ""
			sourcing = {}
			say("Plasma gatherer stowed.")
		return
	focus = hit
	match str(hit.kind):
		"node":
			PlasmaHarvest.engage(self, pos)
		"planet":
			_use_planet(hit)
		"wreck":
			_use_wreck(hit)
		"actor":
			lock_actor(str(hit.id))
			if str(hit.get("team", "")) == "pilot" or Wing.boats(self).is_empty():
				say(_inspect_line(hit))
			else:
				Wing.command(self, "attack", str(hit.id))
		"craft":
			CraftOrders.recall(self, str(hit.id))
		"keel":
			say(_inspect_line(hit))
			ui_open = "bay"
		"star":
			say("Ash Lamp. Capital ships stay off the crust.")
		"latch":
			say("Hollow Latch. The homestead and the chandlery sit under the keel.")
			ui_open = "claim"
		"city":
			say("The Spindle. Market on the deck, forge in the core. Bring metal.")
			ui_open = "city"
		_:
			say(_inspect_line(hit))


func point_at(pos: Vector2) -> Dictionary:
	var state := {"score": 1.0e9, "radius": 1.0e9, "hit": {}}
	var slop := 22.0
	for node in nodes:
		_offer(state, pos, {
			"kind": "node",
			"id": str(node.id),
			"name": str(node.name),
			"pos": node.pos,
			"radius": float(node.size),
		}, float(node.size) + slop)
	for body in planets:
		_offer(state, pos, {
			"kind": "planet",
			"id": str(body.id),
			"name": str(body.name),
			"pos": body.pos,
			"radius": float(body.radius),
		}, float(body.radius) + slop)
	var star_r := float(defs.system.star.radius)
	_offer(state, pos, {
		"kind": "star",
		"id": str(defs.system.star.id),
		"name": str(defs.system.star.name),
		"pos": Vector2.ZERO,
		"radius": star_r,
	}, star_r + slop)
	for wreck in wrecks:
		_offer(state, pos, {
			"kind": "wreck",
			"id": str(wreck.id),
			"name": str(wreck.name),
			"pos": wreck.pos,
			"radius": 18.0,
			"stripped": bool(wreck.stripped),
		}, 18.0 + slop)
	for actor in actors:
		if not bool(actor.alive):
			continue
		var reach := float(Fit.stats(defs, actor).hit_radius)
		var team := str(actor.team)
		var team_name := team
		if defs.factions.has(team):
			team_name = str(defs.factions[team].name)
		_offer(state, pos, {
			"kind": "actor",
			"id": str(actor.id),
			"name": str(actor.name),
			"pos": actor.pos,
			"radius": reach,
			"team": team,
			"team_name": team_name,
			"hp": ceili(actor.hp),
			"max_hp": int(Fit.stats(defs, actor).hp_max),
		}, reach + slop)
	for item in craft:
		if str(item.state) == "docked":
			continue
		var reach := float(item.radius)
		_offer(state, pos, {
			"kind": "craft",
			"id": str(item.uid),
			"name": str(item.name),
			"pos": item.pos,
			"radius": reach,
			"state": str(item.state),
		}, reach + slop)
	if not player.is_empty() and bool(player.get("alive", false)):
		var reach := float(Fit.stats(defs, player).hit_radius)
		_offer(state, pos, {
			"kind": "keel",
			"id": str(player.id),
			"name": str(player.name),
			"pos": player.pos,
			"radius": reach,
		}, reach + slop)
	# Ships and harvest targets pass in front of the three docking rings.
	var city: Dictionary = defs.system.get("city", {})
	if not city.is_empty():
		var city_r := float(city.get("radius", 640.0))
		_offer(state, pos, {
			"kind": "city",
			"id": str(city.get("id", "spindle")),
			"name": str(city.get("name", "The Spindle")),
			"pos": city_pos,
			"radius": city_r,
		}, city_r + slop)
	if state.hit.is_empty():
		_offer(state, pos, {
			"kind": "latch",
			"id": "hollow_latch",
			"name": "Hollow Latch",
			"pos": pocket_pos,
			"radius": LATCH_RADIUS,
		}, LATCH_RADIUS + slop)
	var hit: Dictionary = state.hit
	return hit


func _offer(state: Dictionary, pos: Vector2, cand: Dictionary, limit: float) -> void:
	var center: Vector2 = cand.pos
	var radius := float(cand.radius)
	var dist := pos.distance_to(center)
	if dist > limit:
		return
	var score := dist / maxf(radius, 1.0)
	var best_score := float(state.score)
	var best_radius := float(state.radius)
	if score > best_score + 0.0001:
		return
	if absf(score - best_score) <= 0.0001 and radius >= best_radius:
		return
	state.score = score
	state.radius = radius
	state.hit = cand.duplicate()


func _track_focus() -> void:
	if focus.is_empty():
		return
	var live := _live_mark(focus)
	if live.is_empty():
		focus = {}
		return
	focus = live


func _live_mark(mark: Dictionary) -> Dictionary:
	var id := str(mark.get("id", ""))
	var kind := str(mark.get("kind", ""))
	var next := mark.duplicate()
	match kind:
		"node":
			var node := PlasmaHarvest.by_id(self, id)
			if node.is_empty():
				return {}
			next.pos = node.pos
			next.radius = float(node.size)
			next.name = str(node.name)
		"planet":
			var body = planet(id)
			if body == null:
				return {}
			next.pos = body.pos
			next.radius = float(body.radius)
			next.name = str(body.name)
		"star":
			next.pos = Vector2.ZERO
			next.radius = float(defs.system.star.radius)
		"wreck":
			var wreck = wreck_by_id(id)
			if wreck == null:
				return {}
			next.pos = wreck.pos
			next.stripped = bool(wreck.stripped)
		"actor":
			var found := false
			for actor in actors:
				if str(actor.id) != id:
					continue
				if not bool(actor.alive):
					return {}
				next.pos = actor.pos
				var actor_stats := Fit.stats(defs, actor)
				next.hp = ceili(actor.hp)
				next.max_hp = int(actor.max_hp)
				next.screen = float(actor.get("screen", 0.0))
				next.max_screen = float(actor.get("max_screen", 0.0))
				next.ion = float(actor.get("ion", 0.0))
				next.primed = primed(actor)
				next.trauma = actor.get("trauma",{})
				next.exposed = exposed(actor, player.pos - actor.pos) and next.screen <= 0.
				next.breach = actor.get("breach", "") if actor.hp <= actor.max_hp * .7 else ""
				next.vel = actor.vel
				next.radius = float(actor_stats.hit_radius)
				found = true
				break
			if not found:
				return {}
		"craft":
			var found_craft := false
			for item in craft:
				if str(item.uid) != id:
					continue
				if str(item.state) == "docked":
					return {}
				next.pos = item.pos
				next.state = str(item.state)
				next.radius = float(item.radius)
				found_craft = true
				break
			if not found_craft:
				return {}
		"keel":
			if player.is_empty() or not bool(player.get("alive", false)):
				return {}
			next.pos = player.pos
			next.radius = float(Fit.stats(defs, player).hit_radius)
		"latch":
			next.pos = pocket_pos
			next.radius = LATCH_RADIUS
		"city":
			next.pos = city_pos
			next.radius = float(defs.system.get("city", {}).get("radius", 640.0))
		_:
			return {}
	return next


func _inspect_line(hit: Dictionary) -> String:
	match str(hit.kind):
		"node":
			var node := PlasmaHarvest.by_id(self, str(hit.id))
			if node.is_empty():
				return str(hit.name)
			var left := PlasmaHarvest.remaining(node)
			var grade := " Rich seam." if left >= 4 else ""
			return "%s. %s.%s Right-click to cut." % [node.name, PlasmaHarvest.load_line(self, node), grade]
		"planet":
			var sealed := "dossier sealed" if dossier_complete(str(hit.id)) else "dossier open"
			return "%s. %s. Open Dossier to land." % [hit.name, sealed]
		"wreck":
			var rights := "spent" if bool(hit.get("stripped", false)) else "open"
			return "%s. Wreck rights %s. Right-click to send a tender." % [hit.name, rights]
		"actor":
			var veil := int(hit.get("screen", 0))
			if veil > 0:
				return "%s. %s. Screen %d over hull %d. Arc strips a screen." % [hit.name, str(hit.get("team_name", hit.get("team", ""))), veil, int(hit.get("hp", 0))]
			return "%s. %s. Hull %d. Guns stay on Space." % [hit.name, str(hit.get("team_name", hit.get("team", ""))), int(hit.get("hp", 0))]
		"craft":
			return "%s is %s. Right-click to recall." % [hit.name, str(hit.get("state", "out"))]
		"keel":
			var purse := int(player.get("scrip", 0))
			var cap := int(Fit.stats(defs, player).cargo_cap)
			return "Your keel. Hold %d/%d. Purse %d scrip. Right-click to open Build." % [Fit.cargo_used(player), cap, purse]
		"star":
			return "Ash Lamp. Stay off the crust."
		"latch":
			return "Hollow Latch. Right-click for the homestead."
		"city":
			return "The Spindle. Right-click for the market and the forge."
	return str(hit.get("name", "Contact"))


func _use_planet(hit: Dictionary) -> void:
	ui_open = "dossier"
	var id := str(hit.id)
	if not dossier_complete(id):
		var msg := CraftOrders.send(self, "survey_probe", id)
		if msg == "":
			say("Probe away for %s." % hit.name)
		else:
			say(msg)
		return
	var dropped := CraftOrders.send(self, "harvest_drone", id)
	if dropped == "":
		say("Harvest drone dropped for %s." % hit.name)
	else:
		say(dropped)


func _use_wreck(hit: Dictionary) -> void:
	var msg := CraftOrders.send(self, "salvage_tender", str(hit.id))
	if msg == "":
		say("Tender out to strip %s." % hit.name)
	elif msg.begins_with("This keel has no"):
		say("Torn plate takes the beam. %s wants a salvage tender." % hit.name)
	else:
		say(msg)


func dossier_complete(planet_id: String) -> bool:
	if not scans.has(planet_id):
		return false
	return bool(scans[planet_id].complete)


func reveal_layer(planet_id: String, layer_name: String) -> bool:
	var dossier = _dossier(planet_id)
	if bool(dossier.layers[layer_name].known):
		return false
	dossier.layers[layer_name].known = true
	var done = true
	for key in dossier.layers.keys():
		if not bool(dossier.layers[key].known):
			done = false
			break
	var was_done := bool(dossier.complete)
	dossier.complete = done
	if done and not was_done:
		_pay_stipend(planet_id)
	return true


func _pay_stipend(planet_id: String) -> void:
	var key := "stipend_%s" % planet_id
	if bool(quest_flags.get(key, false)):
		return
	quest_flags[key] = true
	player.scrip = int(player.get("scrip", 0)) + 15
	var body = planet(planet_id)
	var name := planet_id if body == null else str(body.name)
	say("%s dossier sealed. The Latch posts 15 scrip." % name)


func try_extract(planet_id: String, limit := 2, item_id := "", consumed := false) -> String:
	var body = planet(planet_id)
	if body == null:
		return "missing"
	var res: Dictionary = body.resource
	var key := planet_id
	if item_id != "" and item_id != res.id:
		res = Atlas.find_resource(item_id)
		if res.is_empty() or res not in Atlas.WORLDS.get(planet_id,[])+Atlas.EXTRAS.get(planet_id,[]):
			return "missing"
		key = Atlas.stock_key(planet_id,item_id)
	if int(deposits.get(key, 0)) <= 0:
		return "empty"
	var stats = Fit.stats(defs, player)
	if not consumed and Fit.cargo_used(player) >= int(stats.cargo_cap):
		return "full"
	deposits[key] = int(deposits[key]) - 1
	if not consumed:
		_add_cargo(str(res.id), 1)
	var took := 1
	if not consumed and limit > 1 and int(deposits[key]) >= 4 and Fit.cargo_used(player) < int(stats.cargo_cap):
		deposits[key] = int(deposits[key]) - 1
		_add_cargo(str(res.id), 1)
		took = 2
	var crates: String = str(res.name) if took == 1 else "2 %s" % str(res.name)
	say("%s used in the jumper." % crates if consumed else "%s aboard from %s. %d left in the seam." % [crates, body.name, int(deposits[key])])
	sfx("extract")
	if bool(body.protected):
		Ownership.add_heat(self, "vellum_compact", 28.0, "harvested_protected", player.agent_id)
		pdo_alert = true
		banner = "Vellum Compact: \"You cut a protected crust.\""
		banner_t = 0.0
		say("The Compact has the extraction. Heat is on the slate.")
		sfx("hail")
	return "ok"


func try_salvage(wreck_id: String) -> String:
	var wreck = wreck_by_id(wreck_id)
	if wreck == null or bool(wreck.stripped):
		return "empty"
	var stats = Fit.stats(defs, player)
	if Fit.cargo_used(player) >= int(stats.cargo_cap):
		return "full"
	wreck.stripped = true
	_add_cargo("salvage_parts", 1)
	var extra = ""
	var moved = false
	for key in wreck.cargo.keys():
		if int(wreck.cargo[key]) <= 0:
			continue
		if Fit.cargo_used(player) >= int(stats.cargo_cap):
			break
		_add_cargo(str(key), 1)
		wreck.cargo[key] = int(wreck.cargo[key]) - 1
		extra = " and %s" % resource_name(str(key))
		moved = true
		break
	if not moved:
		extra = ""
	player.scrip = int(player.get("scrip", 0)) + 6
	say("Tender brought keel salvage%s off %s. The purse posts 6 scrip." % [extra, wreck.name])
	sfx("extract")
	return "ok"


func resource_name(id: String) -> String:
	var item := Atlas.find_resource(id)
	if not item.is_empty():
		return item.name
	if id == "salvage_parts":
		return "keel salvage"
	if id == "scrap":
		return "scrap"
	if defs.has("harvest"):
		var mats: Dictionary = defs.harvest.get("materials", {})
		if mats.has(id):
			return str(mats[id].name)
	if defs.has("claim"):
		var goods: Dictionary = defs.claim.get("goods", {})
		if goods.has(id):
			return str(goods[id])
	for body in planets:
		if str(body.resource.id) == id:
			return str(body.resource.name)
	return id


func nearest_hostile(pos: Vector2, radius: float):
	var best = null
	var best_dist = radius
	for actor in actors:
		if not bool(actor.alive):
			continue
		if str(actor.team) == "captain":
			continue
		if str(actor.team) == "vellum_compact" and not pdo_alert and float(heat.get("vellum_compact", 0.0)) < 40.0:
			continue
		var dist = pos.distance_to(actor.pos)
		if dist < best_dist:
			best_dist = dist
			best = actor
	return best


func cycle_target() -> void:
	if player.is_empty() or not bool(player.get("alive", false)):
		return
	var sensor := float(Fit.stats(defs, player).sensor)
	var ranked: Array = []
	for actor in actors:
		if not bool(actor.alive) or str(actor.team) == "captain":
			continue
		if player.pos.distance_to(actor.pos) <= sensor:
			ranked.append(actor)
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return player.pos.distance_to(a.pos) < player.pos.distance_to(b.pos)
	)
	if ranked.is_empty():
		say("No contact inside sensor range.")
		return
	var index := 0
	if str(focus.get("kind", "")) == "actor":
		for i in ranked.size():
			if str(ranked[i].id) == str(focus.get("id", "")):
				index = (i + 1) % ranked.size()
				break
	lock_actor(str(ranked[index].id))
	say("Contact %d of %d." % [index + 1, ranked.size()])


func lock_actor(id: String) -> void:
	for actor in actors:
		if str(actor.id) != id or not bool(actor.alive):
			continue
		var team := str(actor.team)
		var team_name := team
		if defs.factions.has(team):
			team_name = str(defs.factions[team].name)
		var stats := Fit.stats(defs, actor)
		focus = {
			"kind": "actor",
			"id": str(actor.id),
			"name": str(actor.name),
			"pos": actor.pos,
			"radius": float(stats.hit_radius),
			"team": team,
			"team_name": team_name,
			"hp": ceili(actor.hp),
			"max_hp": int(actor.max_hp),
			"screen": float(actor.get("screen", 0.0)),
			"max_screen": float(actor.get("max_screen", 0.0)),
			"vel": actor.vel,
			"ion": float(actor.get("ion", 0.0)),
		}
		say(_inspect_line(focus))
		return


func solution() -> Dictionary:
	if focus.is_empty() or player.is_empty():
		return {}
	var stats := Fit.stats(defs, player)
	var gun: Dictionary = stats.gun
	var there: Vector2 = focus.pos
	var dist: float = float(player.pos.distance_to(there))
	var bearing := 0.0
	if dist > 1.0:
		bearing = wrapf((there - player.pos).angle() - float(player.rot), -PI, PI)
	var relative: Vector2 = focus.get("vel", Vector2.ZERO) - player.vel
	var closing := -relative.dot(player.pos.direction_to(there))
	var lead := there
	if str(focus.get("kind", "")) == "actor":
		var aim_point := HelmAssist.lead_point(player, focus, gun)
		if aim_point.is_finite():
			lead = aim_point
	var lead_m := lead.distance_to(there)
	var reach := float(gun.range)
	var damage := float(gun.damage) * (BREACH_MULTIPLIER if focus.get("exposed", false) else 1.)
	var hp := int(focus.get("hp", 0))
	var max_hp := int(focus.get("max_hp", hp))
	return {
		"name": str(focus.get("name", "Contact")),
		"kind": str(focus.get("kind", "")),
		"line": _inspect_line(focus),
		"distance": dist,
		"bearing": bearing,
		"in_range": dist <= reach,
		"in_arc": absf(bearing) < 0.35 and dist <= reach,
		"damage": damage,
		"range": reach,
		"cooldown": float(player.get("fire_cd", 0.0)),
		"cool_max": float(gun.cooldown),
		"hp": hp,
		"max_hp": max_hp,
		"has_hull": str(focus.get("kind", "")) in ["actor", "keel"] or focus.has("hp"),
		"closing": closing,
		"lead": lead,
		"lead_m": lead_m,
		"shots": ceili(float(hp) / damage) if damage > 0.0 and hp > 0 else 0,
	}


# Thruster torque builds over time. Counter-thrust brakes an existing spin
# before a reversal. AI reduces its demand on approach to the intended bearing.
func _helm(ship: Dictionary, stats: Dictionary, demand: float, dt: float) -> float:
	var limit := maxf(0.05, stats.turn)
	var rate := float(ship.get("yaw_rate", 0.0))
	var rise := clampf(0.18 + stats.mass * 0.002, 0.23, 0.5)
	var wanted := clampf(demand, -1.0, 1.0) * limit
	# Integrate the part of a frame before the rate hits zero or its cap
	# separately, so 30 and 120 Hz pilots get the same change in heading.
	var torque := limit / rise
	var brake := torque / .61
	if wanted * rate < 0.0:
		var stop := minf(dt, absf(rate) / brake)
		var slowed := move_toward(rate, 0.0, brake * stop)
		ship.rot += (rate + slowed) * .5 * stop
		dt -= stop
		rate = slowed
	var accel := brake if absf(wanted) < absf(rate) else torque
	var ramp := minf(dt, absf(wanted - rate) / accel)
	var next := move_toward(rate, wanted, accel * dt)
	ship.rot += (rate + next) * .5 * ramp + next * (dt - ramp)
	return next


func _pose(ship: Dictionary, dt: float, yaw_rate: float, strafe: float, thrust_on: bool, retro_on: bool) -> void:
	ship.yaw_rate = yaw_rate
	var bank_target := clampf(-strafe * 0.18 - yaw_rate * 0.23, -0.34, 0.34)
	var blend := 1.0 - exp(-4.6 * dt)
	ship.bank = lerpf(float(ship.get("bank", 0.0)), bank_target, blend)
	var want := 1.0 if thrust_on else (0.38 if retro_on else 0.0)
	ship.spool = move_toward(float(ship.get("spool", 0.0)), want, dt * 2.8)
	ship.flash = maxf(0.0, float(ship.get("flash", 0.0)) - dt * 6.5)
	ship.recoil = maxf(0.0, float(ship.get("recoil", 0.0)) - dt * 5.0)


static func gun_style(unit: Dictionary) -> String:
	var modules: Array = Fit.live_modules(unit)
	if modules.has("shard_lance"):
		return "lance"
	if modules.has("coil_cannon") or modules.has("ember_relic"):
		return "coil"
	if modules.has("gun_sponson"):
		return "sponson"
	var kind := str(unit.get("def_id", unit.get("class_id", "")))
	if kind in ["fighter", "picket"]:
		return "fighter"
	if is_boss(unit):
		if str(unit.get("team", "")) == "red_keel":
			return "boss_raider"
		if str(unit.get("team", "")) == "vellum_compact":
			return "boss_patrol"
	if str(unit.get("team", "")) == "red_keel":
		return "raider"
	if str(unit.get("team", "")) == "vellum_compact":
		return "patrol"
	return "pulse"


static func is_boss(unit: Dictionary) -> bool:
	if bool(unit.get("boss", false)):
		return true
	var called := str(unit.get("name", "")).to_lower()
	if "boss" in called or "flagship" in called or "marauder" in called:
		return true
	var id := str(unit.get("agent_id", ""))
	var team := str(unit.get("team", ""))
	return id.ends_with(":0") and team in ["red_keel", "vellum_compact"]


func captain_can_fire() -> bool:
	if hail_hold > 0.0:
		say("Guns stay cold while you heave to.")
		return false
	if hail_open:
		answer_hail("refuse")
	return true


func try_fire(unit: Dictionary, gun: Dictionary, dir := Vector2.ZERO) -> bool:
	if str(unit.get("team", "")) == "captain" and not captain_can_fire():
		return false
	if float(unit.get("fire_cd", 0.0)) > 0.0:
		return false
	if gun.is_empty():
		return false
	unit.fire_cd = float(gun.cooldown)
	unit.flash = 1.0
	unit.recoil = 1.0
	if dir.is_zero_approx():
		dir = Vector2.from_angle(float(unit.rot))
	unit.fire_angle = dir.angle()
	var shot := {
		"age": 0.0,
		"pos": unit.pos + dir * (float(unit.get("muzzle", 28.0))),
		"vel": unit.vel + dir * float(gun.speed),
		"damage": float(gun.damage),
		"team": unit.team,
		"ttl": float(gun.get("ttl", 1.1)),
		"agent_id": unit.agent_id,
		"style": gun_style(unit),
	}
	# A new fire order must not steer rounds already in flight.
	if not trial.is_empty() and unit.team == "captain":
		shot.pin = actors[0].pin
	projectiles.append(shot)
	sfx("gun" if unit.team == "captain" else "enemy_gun", unit.pos)
	if str(unit.team) == "captain":
		Ownership.on_captain_shot(self, unit.pos)
		_report_world({
			"kind": "shot",
			"origin": Serde.vec_out(shot.pos),
			"target": Serde.vec_out(shot.pos + shot.vel),
			"vel": Serde.vec_out(shot.vel),
			"damage": shot.damage,
			"ttl": shot.ttl,
			"style": shot.style,
		})
	return true


static func armor_face(unit: Dictionary, incoming: Vector2, pin := "") -> String:
	if incoming.is_zero_approx():
		return ""
	var angle := wrapf(incoming.angle() - float(unit.rot), -PI, PI)
	if unit.has("plating"):
		return ARMOR_FACES[Penetration.entry_face(angle, pin if pin != "" else unit.get("pin","Core"))]
	return ARMOR_FACES[posmod(roundi(angle * 2 / PI), 4)]


static func exposed(unit: Dictionary, incoming: Vector2, pin := "") -> bool:
	return (unit.get("controller") == "npc" and unit.hp <= unit.max_hp * .7
		and not incoming.is_zero_approx() and armor_face(unit, incoming, pin) == unit.get("breach", ""))


static func primed(unit: Dictionary) -> bool:
	return float(unit.get("ion", 0.)) > 0. and unit.get("primed", false)


func damage_unit(unit: Dictionary, amount: float, attacker: String, style: String = "pulse", incoming := Vector2.ZERO, pin := "") -> void:
	if amount <= 0. or not is_finite(amount):
		return
	if unit.has("state"):
		if str(unit.state) == "docked" or str(unit.state) == "lost":
			return
		unit.hp = float(unit.hp) - amount
		_note_impact(unit, amount, style, "", incoming)
		if float(unit.hp) <= 0.0:
			unit.hp = 0.0
			unit.state = "lost"
			if gauntlet.get("state")=="fight" and unit.team=="captain":
				gauntlet.loss = true
			_note_blast(unit, 0.55, style)
			say("%s lost. Write it off the board." % unit.name)
			sfx("destroyed", unit.pos)
		return
	if not bool(unit.get("alive", false)):
		return
	if style != "scrape":
		amount = _soak(unit, amount, style, incoming)
		if amount <= 0.0:
			return
	# Bonuses are only for captain fire that got through the screen. Keep
	# the ion stun independent of the one-use charge on a multi-hit salvo.
	var face := armor_face(unit, incoming, pin)
	var report := ""
	var stopped := false
	var entry := Vector2.INF
	if attacker == player.agent_id and style != "scrape" and unit.get("controller") == "npc":
		# Armor mitigation is confined to trials. Quick Duel ships still
		# take their established hull damage, with vulnerable subsystems.
		if not incoming.is_zero_approx() and unit.get("team") == "red_keel" and unit.get("ai", {}).get("duel",false):
			var shot := Penetration.hit(unit, incoming.angle()-unit.rot, style, amount, pin)
			if unit.has("plating"):
				amount = shot.hull
				stopped = shot.result == "STOPPED"
				entry = shot.entry
			if shot.module > 0. or unit.has("plating"):
				report = shot.report
		if exposed(unit, incoming, pin):
			amount *= BREACH_MULTIPLIER
			report = face + " CRITICAL"
		if style in ["broadside", "seeker"] and primed(unit):
			unit.primed = false
			amount += DISCHARGE_DAMAGE
			report = "DISCHARGE"
			if salvo.notice.begins_with("IONISED"):
				salvo._notify("DISCHARGE   +10", .75)
			_note_blast(unit, .59, "discharge")
			sfx("intercept")
	if gauntlet.get("state")=="fight" and is_same(unit,player) and amount>0.:
		gauntlet.damaged = true
	unit.hp = float(unit.hp) - amount
	unit.hurt_cd = 0.4
	if unit.hp > 0 and unit.hp <= unit.max_hp * 0.7 and unit.hp + amount > unit.max_hp * 0.7:
		unit.breach = face if face != "" else "FRONT"
		if report == "":
			report = unit.breach + " BREACH"
	_note_impact(unit, amount, style, report, incoming, stopped, entry)
	if float(unit.hp) > 0.0:
		_keel_shear(unit, amount)
	if str(unit.get("controller", "")) == "pilot":
		unit.hp = maxf(1.0, float(unit.hp))
		unit.alive = true
		return
	if float(unit.hp) <= 0.0:
		_kill(unit, attacker, style)


## A screen stands off from the hull and takes the hit first. What it cannot
## hold goes through at face value, so a strong hit still tells.
func _soak(unit: Dictionary, amount: float, style: String, incoming: Vector2) -> float:
	if float(unit.get("max_screen", 0.0)) <= 0.0:
		return amount
	unit.screen_cd = SCREEN_DELAY
	var left := float(unit.get("screen", 0.0))
	if left <= 0.0:
		return amount
	var bite := float(SCREEN_BITE.get(style, 1.0))
	unit.screen_hit = 1.0
	unit.screen_dir = incoming.angle() if not incoming.is_zero_approx() else float(unit.rot)
	var held := minf(left, amount * bite)
	unit.screen = left - held
	_note_impact(unit, held, "screen", "SCREEN DOWN" if unit.screen <= 0. else "SCREEN", incoming)
	if float(unit.screen) > 0.0:
		return 0.0
	unit.screen_down = 1.0
	sfx("screen_down")
	if str(unit.get("team", "")) == "captain":
		say("Screen down. The hull takes the next one.")
	else:
		say("%s has lost its screen." % unit.name)
	return maxf(0.0, amount - held / bite)


func _tend_screen(unit: Dictionary, dt: float, rate: float) -> void:
	unit.screen_hit = maxf(0.0, float(unit.get("screen_hit", 0.0)) - dt * 2.2)
	unit.screen_down = maxf(0.0, float(unit.get("screen_down", 0.0)) - dt * 1.4)
	var full := float(unit.get("max_screen", 0.0))
	if full <= 0.0:
		return
	unit.screen_cd = maxf(0.0, float(unit.get("screen_cd", 0.0)) - dt)
	if float(unit.screen_cd) <= 0.0:
		unit.screen = minf(full, float(unit.get("screen", 0.0)) + full * 0.1 * rate * dt)


func _note_impact(unit: Dictionary, amount: float, style: String = "pulse", report := "", incoming := Vector2.ZERO, stopped := false, entry := Vector2.INF) -> void:
	if amount <= 0.0 or not unit.has("pos"):
		return
	var cap := float(unit.get("max_hp", amount))
	var heading := float(unit.get("rot", 0.))
	var bearing := incoming.angle() - heading if not incoming.is_zero_approx() else 0.
	# A trial uses the same point on the citadel as the range probe.
	# Other hits fall on an ellipse around the ship, on the incoming side.
	var dir := Vector2.from_angle(bearing)
	var radius := float(unit.get("radius", defs.get("ships",{}).get(unit.get("class_id",""),{}).get("radius",10.)))
	var extent := Vector2(radius, radius * .44)
	var normal := dir
	if entry.is_finite():
		normal = Vector2(signf(entry.x),0) if absf(entry.x) >= .4999 else Vector2(0,signf(entry.y))
	else:
		entry = dir / (dir / Vector2(.5,.22)).length()
		normal = (entry / Vector2(.25,.0484)).normalized()
	var contact := Vector2(entry.x * 2.,entry.y / .22) * extent
	if incoming.is_zero_approx():
		contact = Vector2.ZERO
	var impact: Vector2 = unit.pos + contact.rotated(heading)
	if style != "scrape":
		var cue := "ricochet" if stopped else ("screen_hit" if style == "screen" else "hit")
		sfx(cue, impact, clampf(amount / 18.,.15,1.))
	impacts.append({
		"unit": unit.get("id", ""),
		"report": report,
		"bearing": bearing,
		"contact": impact,
		"outgoing": (-dir).bounce(normal).rotated(heading),
		"stopped": stopped,
		"drift": unit.get("vel", Vector2.ZERO),
		"local": contact,
		"pos": unit.pos,
		"amount": amount,
		"age": 0.0,
		"team": str(unit.get("team", "")),
		"frac": clampf(amount / maxf(1.0, cap), 0.05, 1.0),
		"style": style,
		"boss": is_boss(unit),
	})
	if impacts.size() > 24:
		impacts.pop_front()


func _note_blast(unit: Dictionary, scale: float = 1.0, style: String = "pulse") -> void:
	var boss := is_boss(unit)
	blasts.append({
		"rot": float(unit.get("rot",0.)),
		"drift": unit.get("vel",Vector2.ZERO),
		"pos": unit.pos,
		"age": 0.0,
		"life": (3.1 if boss else 2.55) if scale == 1.0 else 1.2 * scale,
		"power": float(unit.get("max_hp", 40.0)) * scale,
		"altitude": float(unit.get("altitude", 0.0)),
		"boss": boss,
		"team": str(unit.get("team", "")),
		"style": style,
	})
	if blasts.size() > 24:
		blasts.pop_front()


func say(text: String) -> void:
	if not lines.is_empty() and str(lines[0].text) == text and float(lines[0].age) < 1.2:
		return
	lines.push_front({"text": text, "age": 0.0})
	if lines.size() > 6:
		lines.pop_back()


func sfx(name: String, pos := Vector2.INF, strength := 1.) -> void:
	if pos.is_finite():
		sfx_queue.append({"kind":name, "pos":pos, "strength":strength})
	else:
		sfx_queue.append(name)
	if sfx_queue.size() > 12:
		sfx_queue.pop_front()


func stash() -> void:
	if player.is_empty():
		return
	var class_id := str(player.class_id)
	var snap: Dictionary = player.duplicate(true)
	for row in berths:
		if str(row.class_id) == class_id:
			row.ship = snap
			active_berth = class_id
			return
	berths.append({"class_id": class_id, "ship": snap})
	active_berth = class_id


# The reservation belongs to the ship that paid for it. Stow its clock
# with the inactive berth and resume it only when that keel launches.
func _change_yard(next: Dictionary) -> void:
	if active_berth == next.class_id:
		return
	for berth in berths:
		if berth.class_id == active_berth:
			if works.get("active", false):
				berth.ship.bay_job = PlasmaHarvest.works_out(self)
			else:
				berth.ship.erase("bay_job")
	works = PlasmaHarvest.works_in(next.get("bay_job", {}))
	next.erase("bay_job")
	gather = PlasmaHarvest.fresh_gather()
	sourcing = {}


func adopt(class_id: String) -> bool:
	stash()
	for row in berths:
		if str(row.class_id) != class_id:
			continue
		_change_yard(row.ship)
		player = (row.ship as Dictionary).duplicate(true)
		if active_berth != class_id:
			salvo.shield = 0.0
			salvo.boost = 0.0
		active_berth = class_id
		_ensure_fab_slots(player)
		return true
	return false


func commission(class_id: String) -> bool:
	if not defs.ships.has(class_id):
		return false
	if adopt(class_id):
		return true
	stash()
	var hull: Dictionary = defs.ships[class_id]
	var fresh: Dictionary = _blank_ship(class_id, str(hull.callsign), "agent:captain", "human", "captain")
	fresh.pos = pocket_pos + Vector2(70, 150)
	fresh.rot = (planet("cinder").pos - fresh.pos).angle()
	fresh.yard = hull.yard.duplicate()
	fresh.slots = hull.slots.duplicate()
	fresh.crew = hull.crew.duplicate(true)
	_ensure_fab_slots(fresh)
	_change_yard(fresh)
	player = fresh
	salvo.shield = 0.0
	salvo.boost = 0.0
	active_berth = class_id
	berths.append({"class_id": class_id, "ship": fresh.duplicate(true)})
	say("The %s is on the hook." % hull.callsign)
	return true


func to_dict() -> Dictionary:
	stash()
	var actor_rows: Array = []
	for actor in actors:
		if str(actor.get("controller", "")) == "pilot":
			continue
		actor_rows.append(_ship_out(actor))
	var craft_rows: Array = []
	for item in craft:
		craft_rows.append(_craft_out(item))
	var shots: Array = []
	for shot in projectiles:
		var row = shot.duplicate(true)
		row.pos = Serde.vec_out(shot.pos)
		row.vel = Serde.vec_out(shot.vel)
		shots.append(row)
	var wreck_rows: Array = []
	for wreck in wrecks:
		var row = wreck.duplicate(true)
		row.pos = Serde.vec_out(wreck.pos)
		wreck_rows.append(row)
	return {
		"version": 1,
		"galaxy_seed": seed_value,
		"system_id": defs.system.id,
		"time": time,
		"player": _ship_out(player),
		"actors": actor_rows,
		"craft": craft_rows,
		"projectiles": shots,
		"salvo": salvo.to_dict(),
		"wrecks": wreck_rows,
		"scans": scans.duplicate(true),
		"deposits": deposits.duplicate(true),
		"jumper": jumper.duplicate(true),
		"heat": heat.duplicate(true),
		"memory": memory.duplicate(true),
		"heat_log": heat_log.duplicate(true),
		"quest_flags": quest_flags.merged({"foundry_log": true}),
		"market": market.duplicate(true),
		"market_clock": market_clock,
		"claim": claim.duplicate(true),
		"lines": lines.duplicate(true),
		"banner": banner,
		"pdo_alert": pdo_alert,
		"hailed": hailed,
		"hail_open": hail_open,
		"hail_refused": hail_refused,
		"hail_hold": hail_hold,
		"node_stock": PlasmaHarvest.stock_out(self),
		"runtime_nodes": PlasmaHarvest.runtime_out(self),
		"works": PlasmaHarvest.works_out(self),
		"beacon": _beacon_out(),
		"berths": _berths_out(),
		"active_berth": active_berth,
		"contract": _contract_out(),
		"helm": HelmAssist.out(helm),
		"wing": Wing.out(wing),
	}


func from_dict(data: Dictionary) -> void:
	seed_value = int(data.galaxy_seed)
	time = float(data.time)
	_build_static()
	player = _ship_in(data.player)
	actors = []
	for row in data.actors:
		actors.append(_ship_in(row))
	craft = []
	for row in data.craft:
		craft.append(_craft_in(row))
	projectiles = []
	salvo = Salvo.new()
	salvo.restore(data.get("salvo", {}))
	impacts = []
	blasts = []
	for row in data.get("projectiles", []):
		var shot = row.duplicate(true)
		shot.pos = Serde.vec_in(shot.pos)
		shot.vel = Serde.vec_in(shot.vel)
		projectiles.append(shot)
	wrecks = []
	for row in data.get("wrecks", []):
		var wreck = row.duplicate(true)
		wreck.pos = Serde.vec_in(wreck.pos)
		wrecks.append(wreck)
	scans = data.scans.duplicate(true)
	deposits = data.deposits.duplicate(true)
	jumper = data.get("jumper",{}).duplicate(true)
	for body in planets:
		Atlas.seed_stocks(body,deposits)
	for key in deposits.keys():
		deposits[key] = int(deposits[key])
	heat = data.heat.duplicate(true)
	for key in heat.keys():
		heat[key] = float(heat[key])
	memory = data.memory.duplicate(true)
	heat_log = data.get("heat_log", []).duplicate(true)
	quest_flags = data.quest_flags.duplicate(true)
	contract = _contract_in(data.get("contract", {}))
	helm = HelmAssist.restore(data.get("helm", {}))
	wing = Wing.restore(data.get("wing", {}))
	arena = false
	gauntlet = {}
	arrivals = []
	market = data.get("market", {}).duplicate(true)
	for key in market.keys():
		market[key] = int(market[key])
	market_clock = float(data.get("market_clock", 0.0))
	claim = PocketRules.normalize(data.claim.duplicate(true))
	lines = data.get("lines", []).duplicate(true)
	banner = str(data.get("banner", ""))
	banner_t = 0.0
	pdo_alert = bool(data.get("pdo_alert", false))
	hailed = bool(data.get("hailed", false))
	hail_open = bool(data.get("hail_open", false))
	hail_refused = bool(data.get("hail_refused", false))
	hail_hold = float(data.get("hail_hold", 0.0))
	sfx_queue = []
	hold_npc = false
	gather = PlasmaHarvest.fresh_gather()
	works = PlasmaHarvest.works_in(data.get("works", {}))
	discovery = {}
	sourcing = {}
	# Older campaigns may already have cleared a non-respawning flagship.
	if not quest_flags.has("foundry_log"):
		for wreck in wrecks:
			PlasmaHarvest.recover_print(self, wreck, false)
		quest_flags.foundry_log = true
	beacon = _beacon_in(data.get("beacon", {}))
	aim = Vector2.ZERO
	aim_id = ""
	focus = {}
	hover = {}
	ui_open = ""
	PlasmaHarvest.apply_stock(self, data.get("node_stock", {}))
	PlasmaHarvest.restore_runtime(self, data.get("runtime_nodes", []))
	_ensure_fab_slots(player)
	_sync_hull(player)
	ReachLedger.apply(self)
	_berths_in(data)


func _berths_out() -> Array:
	var rows: Array = []
	for row in berths:
		rows.append({"class_id": str(row.class_id), "ship": _ship_out(row.ship)})
	return rows


func _berths_in(data: Dictionary) -> void:
	berths = []
	for row in data.get("berths", []):
		if typeof(row) != TYPE_DICTIONARY or not row.has("ship"):
			continue
		berths.append({"class_id": str(row.class_id), "ship": _ship_in(row.ship)})
	if berths.is_empty():
		berths.append({"class_id": str(player.class_id), "ship": player.duplicate(true)})
	active_berth = str(data.get("active_berth", player.class_id))
	for row in berths:
		if str(row.class_id) == str(player.class_id):
			row.ship = player.duplicate(true)


func _step(dt: float, cmd: Dictionary) -> void:
	time += dt
	var rates: Dictionary = HelmAssist.POWER[str(helm.power)]
	if gauntlet.get("surge", 0.) > 0.:
		rates = rates.duplicate()
		rates.guns = HelmAssist.rate(self, "guns")
	salvo.cool(dt, rates)
	_step_player(dt, cmd)
	salvo.remaining.pivot = player.fire_cd
	for item in craft:
		CraftOrders.step(self, item, dt)
	if not hold_npc:
		for actor in actors:
			if str(actor.get("controller", "")) == "pilot":
				_step_pilot(actor, dt)
			else:
				_step_npc(actor, dt)
	if not arrivals.is_empty():
		actors.append_array(arrivals)
		arrivals.clear()
	Wing.settle(self)
	PocketRules.tick(self, dt)
	_step_projectiles(dt)
	salvo.step(self, dt)
	if player.alive:
		_bump_world(player)
	if not hold_npc:
		for actor in actors:
			if bool(actor.alive):
				_bump_world(actor)
	if cmd.has("aim"):
		aim = cmd.aim
	if cmd.has("world_click"):
		var click: Array = cmd.world_click
		if click.size() >= 2:
			var at: Vector2 = click[0]
			interact(at, str(click[1]))
	if cmd.has("gather_at"):
		PlasmaHarvest.engage(self, cmd.gather_at)
	Raiders.sweep(self)
	Gauntlet.step(self, dt)
	Gauntlet.answer(self, dt)
	hover = point_at(aim)
	_track_focus()
	PlasmaHarvest.step(self, dt)
	_cool_heat(dt)
	PlasmaHarvest.settle_market(self, dt)
	for line in lines:
		line.age = float(line.age) + dt
	age_effects(dt)
	banner_t += dt
	if banner_t > 9.0:
		banner = ""


func age_effects(dt: float) -> void:
	var fresh: Array = []
	for hit in impacts:
		hit.age = float(hit.age) + dt
		if float(hit.age) < 1.15:
			fresh.append(hit)
	impacts = fresh
	var live_blasts: Array = []
	for blast in blasts:
		var before := float(blast.age)
		blast.age = before + dt
		# Secondary magazine failure follows the second pressure flash.
		if blast.life >= 1. and before < .56 and blast.age >= .56 and blast.age < blast.life:
			sfx("magazine",blast.pos,clampf(blast.power / 150.,.3,1.))
		if float(blast.age) < float(blast.life):
			live_blasts.append(blast)
	blasts = live_blasts


func _step_player(dt: float, cmd: Dictionary) -> void:
	player.fire_cd = maxf(0.0, float(player.fire_cd) - dt * HelmAssist.rate(self, "guns"))
	player.hurt_cd = maxf(0.0, float(player.hurt_cd) - dt)
	_tend_screen(player, dt, HelmAssist.rate(self, "screens"))
	player.shear_cd = maxf(0.0, float(player.get("shear_cd", 0.0)) - dt)
	hail_hold = maxf(0.0, hail_hold - dt)
	if not bool(player.alive):
		player.thrusting = false
		player.pos += player.vel * dt
		return
	var stats = Fit.stats(defs, player)
	HelmAssist.take(self, cmd)
	cmd = HelmAssist.fly(self, cmd, stats, dt)
	if cmd.has("wing"):
		Wing.command(self, str(cmd.wing))
	var spool := float(helm.spool)
	stats.accel = float(stats.accel) * HelmAssist.rate(self, "drives") * (1.0 + 2.6 * spool)
	stats.strafe_accel = float(stats.strafe_accel) * HelmAssist.rate(self, "drives")
	stats.turn = float(stats.turn) * (1.0 - 0.45 * spool)
	var yaw_rate := _helm(player, stats, cmd.get("rot", 0.0), dt)
	var forward = Vector2.from_angle(player.rot)
	var thrust = float(cmd.get("thrust", 0.0))
	var retro = float(cmd.get("retro", 0.0))
	var strafe = float(cmd.get("strafe", 0.0))
	var vmax := salvo.maneuver(self, cmd, forward, dt, float(stats.vmax) * HelmAssist.vmax_scale(self))
	# Cruise burns whether or not a hand is on the throttle.
	if bool(helm.cruise) and helm.course.is_empty():
		thrust = maxf(thrust, 1.0)
	player.thrusting = thrust > 0.0 or salvo.boost > 0.0
	var burden := 0.82 if bool(stats.keel_warn) else 1.0
	if thrust > 0.0:
		player.vel += forward * float(stats.accel) * burden * clampf(thrust, 0, 1) * dt
	if retro > 0.0:
		player.vel -= forward * float(stats.accel) * 0.62 * burden * dt
		var along: Vector2 = forward * player.vel.dot(forward)
		var slide: Vector2 = player.vel - along
		player.vel = along + slide * maxf(0.0, 1.0 - 2.4 * dt)
	if absf(strafe) > 0.0:
		player.vel += forward.orthogonal() * float(stats.strafe_accel) * strafe * burden * dt
	if float(cmd.get("brake", 0.0)) > 0.0:
		HelmAssist.brake(player, stats, dt)
	_pose(player, dt, yaw_rate, strafe, player.thrusting, retro > 0.0 or bool(helm.braking))
	player.vel *= 1.0 - float(stats.damp) * dt
	if player.vel.length() > vmax:
		player.vel = player.vel.limit_length(vmax)
	player.pos += player.vel * dt
	if cmd.has("attack") and cmd.get("target") is Vector2:
		salvo.attack(self, cmd, stats.gun)
	if bool(cmd.get("fire", false)):
		try_fire(player, stats.gun)


func _step_pilot(actor: Dictionary, dt: float) -> void:
	actor.fire_cd = maxf(0.0, float(actor.fire_cd) - dt)
	actor.hurt_cd = maxf(0.0, float(actor.hurt_cd) - dt)
	actor.flash = maxf(0.0, float(actor.get("flash", 0.0)) - dt * 3.0)
	actor.recoil = maxf(0.0, float(actor.get("recoil", 0.0)) - dt * 4.0)
	var dest: Vector2 = actor.home
	actor.pos = actor.pos.lerp(dest, clampf(dt * 8.0, 0.0, 1.0))
	actor.rot = lerp_angle(float(actor.rot), float(actor.get("net_rot", actor.rot)), clampf(dt * 10.0, 0.0, 1.0))
	_pose(actor, dt, 0.0, 0.0, bool(actor.thrusting), false)


func sync_pilots(rows: Array) -> void:
	var keep := {}
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var pid := "pilot:%s" % str(row.get("account_id", row.get("callsign", "")))
		keep[pid] = true
		var actor = _pilot_by_id(pid)
		var class_id := str(row.get("class_id", "vesper"))
		if not defs.ships.has(class_id):
			class_id = "vesper"
		if actor == null:
			actor = _blank_ship(class_id, str(row.get("callsign", "Captain")), pid, "pilot", "pilot")
			actor.id = pid
			actor.pos = Vector2(float(row.get("x", 0.0)), float(row.get("y", 0.0)))
			actor.rot = float(row.get("rot", 0.0))
			actors.append(actor)
		actor.name = str(row.get("callsign", actor.name))
		actor.class_id = class_id
		actor.home = Vector2(float(row.get("x", 0.0)), float(row.get("y", 0.0)))
		actor.vel = Vector2(float(row.get("vx", 0.0)), float(row.get("vy", 0.0)))
		actor.net_rot = float(row.get("rot", 0.0))
		actor.thrusting = bool(row.get("thrusting", false))
		if row.has("hp"):
			actor.hp = maxf(1.0, float(row.hp))
			actor.max_hp = maxf(float(actor.max_hp), actor.hp)
		actor.alive = true
	var next: Array = []
	for actor in actors:
		if str(actor.get("controller", "")) == "pilot" and not keep.has(str(actor.id)):
			continue
		next.append(actor)
	actors = next


func _pilot_by_id(pid: String):
	for actor in actors:
		if str(actor.id) == pid:
			return actor
	return null


func _report_world(event: Dictionary) -> void:
	var tree := Engine.get_main_loop()
	if tree == null or not (tree is SceneTree):
		return
	var node = (tree as SceneTree).root.get_node_or_null("Online")
	if node != null and node.has_method("in_world") and node.in_world():
		node.report_world(event)


func play_world_event(row: Dictionary) -> void:
	var kind := str(row.get("kind", ""))
	var payload: Dictionary = row.get("payload", {})
	if typeof(payload) != TYPE_DICTIONARY:
		payload = row
	if kind == "shot":
		projectiles.append({
			"pos": Serde.vec_in(payload.get("origin", [])),
			"vel": Serde.vec_in(payload.get("vel", [])),
			"damage": float(payload.get("damage", 5.0)),
			"team": "pilot",
			"ttl": float(payload.get("ttl", 1.1)),
			"agent_id": str(row.get("account_id", "pilot")),
			"style": str(payload.get("style", "pulse")),
		})
		sfx("enemy_gun")
		return
	if kind == "salvo":
		salvo.play_remote(self, payload)
		return
	if kind == "aegis":
		_note_blast({"pos": Serde.vec_in(payload.get("origin", [])), "team": "pilot"}, 0.32, "aegis")
		sfx("aegis")


func _step_npc(actor: Dictionary, dt: float) -> void:
	var rate := .5 if Penetration.disabled(actor,"Core") else 1.
	actor.fire_cd = maxf(0.0, float(actor.fire_cd) - dt * rate)
	actor.hurt_cd = maxf(0.0, float(actor.hurt_cd) - dt)
	if not bool(actor.alive):
		return
	_tend_screen(actor, dt, 0.7)
	if float(actor.get("ion", 0.0)) > 0.0:
		actor.ion = maxf(0.0, float(actor.ion) - dt)
		Raiders.drift(self, actor, dt)
		return
	var dest: Vector2 = actor.pos
	var target = null
	var duel := str(actor.team) == "red_keel" and bool(actor.ai.get("duel", false))
	var hunt := bool(actor.ai.get("hunt", false))
	if str(actor.team) == "red_keel":
		var enraged = bool(actor.ai.get("enraged", false)) or memory.get("red_keel", []).has("killed_a_skiff")
		var leash = 1500.0 if enraged else 980.0
		var in_leash = player.pos.distance_to(actor.pos) < leash and player.pos.distance_to(actor.home) < leash + 520.0
		if player.alive and (duel or hunt or in_leash):
			target = player
		else:
			var ang = time * 0.22 + float(actor.ai.phase)
			dest = actor.home + Vector2.from_angle(ang) * 170.0
	elif str(actor.team) == "vellum_compact":
		var engage = pdo_alert or float(heat.get("vellum_compact", 0.0)) >= 40.0
		var blooded = memory.get("vellum_compact", []).has("killed_patrol")
		if engage and player.alive:
			var leash = 1700.0 if blooded else 1200.0
			var lane = planet("vellum")
			var near_lane = lane != null and player.pos.distance_to(lane.pos) < float(defs.system.zones.green.radius) + 280.0
			if near_lane or player.pos.distance_to(actor.pos) < leash:
				target = player
		if target == null:
			var ang = time * 0.16 + float(actor.ai.phase)
			dest = actor.home + Vector2.from_angle(ang) * float(actor.ai.radius)
		if player.alive and zone_at(player.pos) == "green" and actor.pos.distance_to(player.pos) < 780.0:
			open_hail("Vellum Compact cutter: \"You are in the green. Stow the guns, pay the fine, or we cut.\"")
	if target != null and Raiders.flies(actor):
		Raiders.step(self, actor, target, dt)
		return
	if target != null:
		dest = target.pos
		var dist = actor.pos.distance_to(target.pos)
		var stats = Fit.stats(defs, actor)
		var gun: Dictionary = stats.gun
		var aligned = absf(wrapf((target.pos - actor.pos).angle() - actor.rot, -PI, PI)) < 0.42
		var heat_v = float(heat.get("vellum_compact", 0.0))
		var holding = str(actor.team) == "vellum_compact" and heat_v < 40.0 and not hail_refused and not memory.get("vellum_compact", []).has("killed_patrol")
		if holding and dist < 780.0 and not hail_open:
			open_hail("Vellum Compact cutter: \"You are in the green. Stow the guns, pay the fine, or we cut.\"")
		if dist < float(gun.range) and aligned and not holding:
			try_fire(actor, gun)
		# Like the captain's launchers, missiles can fire across the beam
		# while the bow gun is turning away to open distance.
		if dist < Salvo.RANGE and not holding and not Penetration.disabled(actor,"Sensors"):
			salvo.incoming(self, actor)
		if duel:
			_fly_duel(actor, stats, dt)
			return
		if dist < float(gun.range) and dist > 160.0:
			var weave := sin(time * 1.35 + float(actor.ai.get("phase", 0.0)))
			dest = target.pos + (target.pos - actor.pos).orthogonal().normalized() * weave * 110.0
		elif dist < 190.0:
			dest = actor.pos - (target.pos - actor.pos).normalized() * 30.0
	_fly_ship(actor, dest, dt, target != null)


# Keep the commissioned objective separate from the current fire solution.
func retarget(system: String) -> void:
	if trial.is_empty() or not system in Penetration.CENTERS or not player.alive or not actors[0].alive:
		return
	actors[0].pin = system
	_track_focus()


func trial_solution(weapon: String, charge: float) -> Dictionary:
	var rival: Dictionary = actors[0]
	var index := Penetration.ROUNDS.find(weapon)
	var power := float(Penetration.STRIKE[index])
	if weapon == "pivot":
		power = Fit.stats(defs,player).gun.damage
	elif weapon == "arc":
		power = Penetration.arc_damage(charge)
	elif weapon == "flak":
		power = Salvo.flak_damage(player.pos.distance_to(rival.pos),rival.max_hp)
	var bearing: float = (player.pos - rival.pos).angle() - rival.rot
	return Penetration.solve(rival.class_id,bearing,weapon,maxf(0.,power),rival.plating,rival.pin)


# Blinding the launcher before it fires also counts as defense on victory.
func trial_marks() -> Array:
	if trial.is_empty():
		return []
	var rival: Dictionary = actors[0]
	var won: bool = player.alive and not rival.alive
	var preempted := won and not salvo.pair_launched and Penetration.disabled(rival,"Sensors")
	return [not rival.get("trauma",{}).is_empty(), Penetration.disabled(rival,trial.aim),
		salvo.flak_kills + salvo.arc_kills >= 2 or preempted, won, won and player.hp >= player.max_hp * .5]


func _fly_duel(ship: Dictionary, stats: Dictionary, dt: float) -> void:
	# Decouple the bow from the drive: weave through a broadside, then slow
	# at each reversal, giving the captain a window to place a volley.
	var offset: Vector2 = player.pos - ship.pos
	var dist := offset.length()
	var radial := offset.normalized()
	var drive := Penetration.speed(ship.get("plating","Stock"))
	if Penetration.disabled(ship,"Drive"):
		drive *= .5
	var weave := 42.0 * cos(time * 0.68)
	var close := clampf((dist - 210.0) * 0.96, -68.0, 160.0)
	var wanted: Vector2 = player.vel + radial * close + radial.orthogonal() * weave
	var speed_limit := float(stats.vmax) + 80.0 * smoothstep(260.0, 500.0, dist)
	ship.vel = ship.vel.move_toward(wanted.limit_length(speed_limit) * drive, float(stats.accel) * dt * drive)
	var lead: Vector2 = offset + (player.vel - ship.vel) * minf(dist / float(stats.gun.speed), 0.5)
	var angle := wrapf(lead.angle() - float(ship.rot), -PI, PI)
	var yaw := _helm(ship, stats, angle / (stats.turn * 0.24), dt)
	ship.thrusting = close > 15.0
	_pose(ship, dt, yaw, weave / 42.0, ship.thrusting, close < -15.0)
	ship.pos += ship.vel * dt


func _fly_ship(ship: Dictionary, dest: Vector2, dt: float, aggressive: bool) -> void:
	var stats = Fit.stats(defs, ship)
	var to = dest - ship.pos
	var dist = to.length()
	var diff := wrapf(to.angle() - ship.rot, -PI, PI)
	var demand: float = diff / (stats.turn * 0.27) if dist > 12.0 else 0.0
	var yaw_rate := _helm(ship, stats, demand, dt)
	if dist > 12.0:
		var want = absf(diff) < 0.55 and dist > (150.0 if aggressive else 50.0)
		ship.thrusting = want
		if want:
			ship.vel += Vector2.from_angle(ship.rot) * float(stats.accel) * dt
	else:
		ship.thrusting = false
	_pose(ship, dt, yaw_rate, 0.0, bool(ship.thrusting), false)
	ship.vel *= 1.0 - float(stats.damp) * dt
	if ship.vel.length() > float(stats.vmax):
		ship.vel = ship.vel.limit_length(float(stats.vmax))
	ship.pos += ship.vel * dt


func _step_projectiles(dt: float) -> void:
	var kept: Array = []
	for shot in projectiles:
		shot.age = float(shot.get("age", 0.0)) + dt
		shot.ttl = float(shot.ttl) - dt
		if float(shot.ttl) <= 0.0:
			continue
		shot.pos += shot.vel * dt
		var hit = _projectile_hit(shot, dt)
		if hit != null:
			if is_same(hit, player) and salvo.intercept(self, -shot.vel, false):
				continue
			damage_unit(hit, float(shot.damage), str(shot.agent_id), str(shot.get("style", "pulse")), -shot.vel, shot.get("pin",""))
			continue
		kept.append(shot)
	projectiles = kept


func _projectile_hit(shot: Dictionary, dt: float):
	var bodies: Array = []
	if player.alive:
		bodies.append(player)
	for actor in actors:
		if bool(actor.alive):
			bodies.append(actor)
	for item in craft:
		if item.state not in ["docked", "lost"]:
			bodies.append(item)
	# Sweep relative motion: a dart and a boosting ship can cross between frames.
	var first := INF
	var struck = null
	for unit in bodies:
		if unit.team == shot.team:
			continue
		var radius := float(unit.radius) + 4.0 if unit.has("state") else float(Fit.stats(defs, unit).hit_radius)
		var end: Vector2 = shot.pos - unit.pos
		var start: Vector2 = end - (shot.vel - unit.vel) * dt
		var t := 0.0 if start.length_squared() <= radius * radius else Geometry2D.segment_intersects_circle(start, end, Vector2.ZERO, radius)
		if t >= 0 and t < first:
			first = t
			struck = unit
	return struck


func _bump_world(ship: Dictionary) -> void:
	if not bool(ship.alive):
		return
	_bump_circle(ship, Vector2.ZERO, float(defs.system.star.radius), 16.0)
	for body in planets:
		_bump_circle(ship, body.pos, float(body.radius) * 0.94, 9.0)
	if not defs.system.get("city", {}).is_empty():
		_bump_circle(ship, city_pos, 160.0, 0.0)


func _bump_circle(ship: Dictionary, center: Vector2, radius: float, dmg: float) -> void:
	var delta = ship.pos - center
	var dist = delta.length()
	var limit = radius + float(Fit.stats(defs, ship).hit_radius) * 0.35
	if dist >= limit or dist < 0.01:
		return
	var normal = delta / dist
	ship.pos = center + normal * limit
	ship.vel = ship.vel.slide(normal) * 0.45 - normal * 30.0
	if dmg > 0.0 and float(ship.hurt_cd) <= 0.0:
		damage_unit(ship, dmg, "world", "scrape")
		if str(ship.agent_id) == str(player.agent_id) and bool(player.alive):
			say("The keel scrapes. Capital ships stay off the crust.")


func _kill(unit: Dictionary, attacker: String, style: String = "pulse") -> void:
	if primed(unit) and salvo.notice.begins_with("IONISED"):
		salvo.notice_time = 0.
		salvo.notice = ""
	unit.alive = false
	unit.hp = 0.0
	unit.thrusting = false
	var drone := str(unit.class_id) == "mite"
	_note_blast(unit, 0.7 if drone else 1.0, style)
	if not gauntlet.is_empty() and unit.team=="red_keel":
		Gauntlet.record_kill(self)
	if drone:
		sfx("destroyed", unit.pos)
		if attacker == str(player.agent_id):
			player.scrip = int(player.get("scrip", 0)) + 1
		return
	var wreck = {
		"id": "wreck_%d" % wrecks.size(),
		"agent_id": unit.agent_id,
		"controller": unit.controller,
		"team": unit.team,
		"class_id": unit.class_id,
		"rot": unit.get("rot", 0.0),
		"broken_at": time,
		"boss": is_boss(unit),
		"pos": unit.pos,
		"cargo": unit.cargo.duplicate(true) if unit.has("cargo") else {},
		"stripped": false,
		"name": unit.name,
	}
	wrecks.append(wreck)
	if attacker == str(player.agent_id):
		PlasmaHarvest.recover_print(self, unit)
	PlasmaHarvest.spawn_battle_debris(self, unit)
	sfx("destroyed", unit.pos)
	if str(unit.team) == "red_keel":
		Ownership.add_heat(self, "red_keel", 10.0, "killed_a_skiff", attacker)
		if attacker == str(player.agent_id):
			var bounty := int(defs.ships[unit.class_id].get("bounty", 4))
			player.scrip = int(player.get("scrip", 0)) + bounty
			say("The purse posts %d scrip for %s." % [bounty, unit.name])
			Contracts.note_kill(self, unit)
		for actor in actors:
			if str(actor.team) == "red_keel" and bool(actor.alive):
				actor.ai.enraged = true
		say("Red Keel will remember %s." % unit.name)
	elif str(unit.team) == "vellum_compact":
		Ownership.add_heat(self, "vellum_compact", 36.0, "killed_patrol", attacker)
		pdo_alert = true
		banner = "Vellum Compact: \"Patrol blood. The lane is closed to you.\""
		banner_t = 0.0
		say("A Compact cutter is gone. The slate does not forget.")
	elif str(unit.agent_id) == "agent:captain":
		salvo.shield = 0.0
		salvo.boost = 0.0
		banner = "Hull lost. The wreck keeps your name. Load the log, or leave the Reach."
		banner_t = 0.0
		say("The keel is broken. What is left is a wreck with your agent id on it.")


func _add_cargo(id: String, count: int) -> void:
	player.cargo[id] = int(player.cargo.get(id, 0)) + count


func _ensure_fab_slots(ship: Dictionary) -> void:
	if str(ship.get("controller", "")) != "human":
		return
	for slot in ["Weapon", "Drive", "Plate"]:
		if not ship.slots.has(slot):
			ship.slots.append(slot)


func _build_static() -> void:
	deposits = {}
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	planets = []
	chart_regions = []
	for source in defs.system.planets:
		var body: Dictionary = source.duplicate(true)
		body.pos = Vector2.from_angle(float(body.angle)) * float(body.distance)
		body.radius = float(body.radius)
		planets.append(body)
	for body in planets:
		deposits[body.id] = int(body.resource.amount)
		Atlas.seed_stocks(body,deposits)
	var anchor = planet(str(defs.system.pocket.anchor))
	pocket_pos = anchor.pos + Vector2.from_angle(float(defs.system.pocket.angle)) * float(defs.system.pocket.distance)
	nest_pos = Vector2.from_angle(float(defs.system.nest.angle)) * float(defs.system.nest.distance)
	var city: Dictionary = defs.system.get("city", {})
	city_pos = Vector2.from_angle(float(city.get("angle", 0.35))) * float(city.get("distance", 3600.0))
	asteroids = []
	var belt: Dictionary = defs.system.belt
	for _i in int(belt.count):
		var ang = rng.randf() * TAU
		var rad = float(belt.radius) + rng.randf_range(-float(belt.width), float(belt.width))
		var center = Vector2.from_angle(ang) * rad
		var size = rng.randf_range(36.0, 96.0)
		var rot = rng.randf() * TAU
		var verts = PackedVector2Array()
		var sides = rng.randi_range(5, 7)
		for s in sides:
			var a = rot + float(s) / float(sides) * TAU
			var rr = size * rng.randf_range(0.65, 1.15)
			verts.append(center + Vector2.from_angle(a) * rr)
		asteroids.append({"pos": center, "verts": verts, "size": size})
	stars = []
	PlasmaHarvest.seed(self)
	for _i in 780:
		var ang = rng.randf() * TAU
		var rad = rng.randf_range(400.0, 36000.0)
		stars.append({
			"pos": Vector2.from_angle(ang) * rad,
			"a": rng.randf_range(0.2, 0.85),
			"r": rng.randf_range(0.8, 1.8),
		})


func _spawn_factions() -> void:
	for i in int(defs.system.pdo.count):
		var actor = _blank_ship("cutter", "Vellum Cutter %d" % (i + 1), "agent:vellum_compact:%d" % i, "npc", "vellum_compact")
		var ang = float(i) * PI
		actor.home = planet("vellum").pos
		actor.pos = actor.home + Vector2.from_angle(ang) * float(defs.system.pdo.radius)
		actor.rot = ang + PI * 0.5
		actor.boss = i == 0
		actor.ai = {"phase": ang, "radius": float(defs.system.pdo.radius), "enraged": false}
		actor.cargo = {"scrap": 1}
		actors.append(actor)
	for i in int(defs.system.pirates.count):
		var actor = _blank_ship("skiff", "Red Keel %d" % (i + 1), "agent:red_keel:%d" % i, "npc", "red_keel")
		var ang = float(i) / float(defs.system.pirates.count) * TAU
		actor.home = nest_pos
		actor.pos = nest_pos + Vector2.from_angle(ang) * 150.0
		actor.rot = ang
		actor.boss = i == 0
		actor.ai = {"phase": ang, "radius": 180.0, "enraged": false}
		actor.cargo = {"scrap": 1}
		actors.append(actor)


func _blank_ship(class_id: String, ship_name: String, agent_id: String, controller: String, team: String) -> Dictionary:
	var stats = Fit.stats(defs, {"class_id": class_id, "modules": []})
	return {
		"id": agent_id,
		"class_id": class_id,
		"name": ship_name,
		"agent_id": agent_id,
		"controller": controller,
		"team": team,
		"pos": Vector2.ZERO,
		"vel": Vector2.ZERO,
		"rot": 0.0,
		"hp": int(stats.hp_max),
		"max_hp": int(stats.hp_max),
		"modules": [],
		"sheared": [],
		"shear_cd": 0.0,
		"cargo": {},
		"scrip": 0,
		"yard": [],
		"slots": [],
		"crew": [],
		"fire_cd": 0.0,
		"hurt_cd": 0.0,
		"alive": true,
		"thrusting": false,
		"bank": 0.0,
		"spool": 0.0,
		"flash": 0.0,
		"recoil": 0.0,
		"yaw_rate": 0.0,
		"home": Vector2.ZERO,
		"ai": {},
		"muzzle": 34.0,
		"screen": float(stats.screen),
		"max_screen": float(stats.screen),
		"screen_cd": 0.0,
	}


func _make_craft(def_id: String, index: int) -> Dictionary:
	var spec: Dictionary = defs.craft[def_id]
	var craft_name = str(spec.name)
	if index > 1:
		craft_name = "%s %s" % [spec.name, _roman(index)]
	return {
		"uid": "%s_%d" % [def_id, index],
		"def_id": def_id,
		"name": craft_name,
		"team": "captain",
		"agent_id": "agent:captain",
		"state": "docked",
		"pos": pocket_pos,
		"vel": Vector2.ZERO,
		"rot": 0.0,
		"hp": int(spec.hp),
		"max_hp": int(spec.hp),
		"battery": float(spec.battery),
		"max_battery": float(spec.battery),
		"drain": float(spec.drain),
		"speed": float(spec.speed),
		"radius": float(spec.radius),
		"work_step": float(spec.work) if float(spec.work) > 0.0 else 1.0,
		"work": 0.0,
		"layers_done": 0,
		"target": "",
		"did_job": false,
		"fire_cd": 0.0,
		"thrusting": false,
		"bank": 0.0,
		"spool": 0.0,
		"flash": 0.0,
		"recoil": 0.0,
		"yaw_rate": 0.0,
		"gun": spec.get("gun", {}).duplicate(true),
		"muzzle": 16.0,
		"rearm": 0.0,
		"sortie": false,
	}


func _dossier(planet_id: String) -> Dictionary:
	if scans.has(planet_id):
		return scans[planet_id]
	var body = planet(planet_id)
	var layers = {}
	for key in ["orbit", "atmosphere", "surface", "crust", "biosign", "ruins", "legal"]:
		layers[key] = {"known": false, "text": str(body.layers[key])}
	scans[planet_id] = {
		"planet_id": planet_id,
		"name": body.name,
		"layers": layers,
		"complete": false,
		"legal": body.legal,
		"resource_id": body.resource.id,
		"resource_name": body.resource.name,
	}
	return scans[planet_id]


func _held(cmd: Dictionary) -> Dictionary:
	var held := {
		"thrust": cmd.get("thrust", 0.0),
		"retro": cmd.get("retro", 0.0),
		"rot": cmd.get("rot", 0.0),
		"strafe": cmd.get("strafe", 0.0),
		"fire": cmd.get("fire", false),
		"brake": cmd.get("brake", 0.0),
	}
	if cmd.get("attack") == "pivot" and cmd.has("target"):
		held.attack = "pivot"
		held.target = cmd.target
	return held


func _ship_out(ship: Dictionary) -> Dictionary:
	var row = ship.duplicate(true)
	row.pos = Serde.vec_out(ship.pos)
	row.vel = Serde.vec_out(ship.vel)
	if ship.has("home"):
		row.home = Serde.vec_out(ship.home)
	return row


func _ship_in(row: Dictionary) -> Dictionary:
	var ship = row.duplicate(true)
	ship.pos = Serde.vec_in(ship.pos)
	ship.vel = Serde.vec_in(ship.vel)
	if ship.has("home"):
		ship.home = Serde.vec_in(ship.home)
	ship.hp = float(ship.hp)
	ship.max_hp = int(ship.max_hp)
	ship.rot = float(ship.rot)
	ship.fire_cd = float(ship.get("fire_cd", 0.0))
	ship.hurt_cd = float(ship.get("hurt_cd", 0.0))
	ship.alive = bool(ship.alive)
	ship.thrusting = false
	ship.bank = float(ship.get("bank", 0.0))
	ship.spool = 0.0
	ship.flash = 0.0
	ship.recoil = 0.0
	ship.yaw_rate = 0.0
	if not ship.has("muzzle"):
		ship.muzzle = 34.0
	for key in ship.cargo.keys():
		ship.cargo[key] = int(ship.cargo[key])
	ship.scrip = int(ship.get("scrip", 0))
	if not ship.has("sheared"):
		ship.sheared = []
	ship.shear_cd = float(ship.get("shear_cd", 0.0))
	return ship


func _craft_out(item: Dictionary) -> Dictionary:
	var row = item.duplicate(true)
	row.pos = Serde.vec_out(item.pos)
	row.vel = Serde.vec_out(item.vel)
	return row


func _craft_in(row: Dictionary) -> Dictionary:
	var item = row.duplicate(true)
	item.pos = Serde.vec_in(item.pos)
	item.vel = Serde.vec_in(item.vel)
	item.hp = float(item.hp)
	item.battery = float(item.battery)
	item.rot = float(item.rot)
	return item


func _contract_out() -> Dictionary:
	var row: Dictionary = contract.duplicate(true)
	if row.has("mark") and row.mark is Vector2:
		row.mark = Serde.vec_out(row.mark)
	return row


func _contract_in(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or raw.is_empty():
		return {}
	var row: Dictionary = raw.duplicate(true)
	if row.has("mark"):
		row.mark = Serde.vec_in(row.mark)
	row.progress = int(row.get("progress", 0))
	row.need = int(row.get("need", 0))
	row.pay = int(row.get("pay", 0))
	return row


func _beacon_out() -> Dictionary:
	if beacon.is_empty():
		return {}
	var row: Dictionary = beacon.duplicate(true)
	if row.has("pos"):
		row.pos = Serde.vec_out(row.pos)
	return row


func _beacon_in(raw) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or raw.is_empty():
		return {}
	var row: Dictionary = raw.duplicate(true)
	if row.has("pos"):
		row.pos = Serde.vec_in(row.pos)
	return row


func _roman(index: int) -> String:
	match index:
		2:
			return "II"
		3:
			return "III"
		4:
			return "IV"
		_:
			return str(index)
