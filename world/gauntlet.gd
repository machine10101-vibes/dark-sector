class_name Gauntlet
extends RefCounted

## Five Red Keel waves in open dark. A disposable run, like the duel: it reads
## the campaign's hulls and never writes its log.
const LULL := 7.0
const WING := [["fighter", 2], ["picket", 1], ["maul", 1], ["mender", 1]]
const WAVES := [
	{"name": "Skirmish line", "hint": "Two skiffs. Broadsides land well on a weave.", "hulls": [["skiff", "Slat Runner"], ["skiff", "Tin Oath"]]},
	{"name": "The swarm", "hint": "Mites die to flak, and pickets shoot them for free.", "hulls": [["mite", "Mite"], ["mite", "Mite"], ["mite", "Mite"], ["mite", "Mite"], ["mite", "Mite"], ["skiff", "Goad"]]},
	{"name": "Old Grudge", "hint": "A reaver. When the keel gun glows, leave its bow.", "hulls": [["reaver", "Old Grudge"], ["mite", "Mite"], ["mite", "Mite"]]},
	{"name": "Breaking crew", "hint": "Arc strips a screen. Missiles break the hull under it.", "hulls": [["reaver", "Cold Tithe"], ["skiff", "Slat Runner"], ["skiff", "Tin Oath"], ["mite", "Mite"], ["mite", "Mite"]]},
	{"name": "Mother Rust", "hint": "The brood barge. Kill it, not the drones.", "hulls": [["brood", "Mother Rust"], ["mite", "Mite"], ["mite", "Mite"], ["skiff", "Goad"]]},
]
const ANSWER_WAIT := 24.0


static func begin(sim) -> void:
	sim.arena = true
	sim.actors = []
	sim.nodes.clear()
	sim.craft = []
	for row in WING:
		for i in int(row[1]):
			sim.craft.append(sim._make_craft(str(row[0]), i + 1))
	sim.gauntlet = {"wave": 0, "state": "lull", "clock": 3.0, "kills": 0, "time": 0.0, "best": 0}
	sim.lines = []
	sim.say("Five waves. The deck crew mends and rearms you between them.")
	Wing.command(sim, "scramble")


static func over(sim) -> bool:
	return not bool(sim.player.alive) or str(sim.gauntlet.get("state", "")) == "won"


static func left(sim) -> int:
	var count := 0
	for actor in sim.actors:
		if bool(actor.alive) and str(actor.team) == "red_keel":
			count += 1
	return count


static func step(sim, dt: float) -> void:
	var run: Dictionary = sim.gauntlet
	if run.is_empty() or str(run.state) == "won" or not bool(sim.player.alive):
		return
	run.time = float(run.time) + dt
	if str(run.state) == "lull":
		run.clock = float(run.clock) - dt
		if float(run.clock) <= 0.0:
			_send(sim, run)
		return
	if left(sim) > 0:
		return
	if int(run.wave) >= WAVES.size():
		run.state = "won"
		sim.salvo.seekers.clear()
		sim.salvo.active.clear()
		sim.projectiles.clear()
		sim.say("The dark is quiet. Every wave is broken.")
		return
	run.state = "lull"
	run.clock = LULL
	_refit(sim)


static func _send(sim, run: Dictionary) -> void:
	var wave: Dictionary = WAVES[int(run.wave)]
	run.wave = int(run.wave) + 1
	run.state = "fight"
	var hulls: Array = wave.hulls
	var bearing: float = float(sim.player.rot) + (0.5 if int(run.wave) % 2 == 0 else -0.35)
	for i in hulls.size():
		var spread := (float(i) - (hulls.size() - 1) * 0.5) * 0.24
		var reach := 900.0 if str(hulls[i][0]) == "brood" else 680.0 + 45.0 * float(i % 3)
		var at: Vector2 = sim.player.pos + Vector2.from_angle(bearing + spread) * reach
		var called := str(hulls[i][1])
		var actor := Raiders.spawn(sim, str(hulls[i][0]), called, at, str(hulls[i][0]) in ["reaver", "brood"])
		actor.ai.hunt = true
		sim.actors.append(actor)
	sim.banner = "Wave %d of %d.  %s" % [int(run.wave), WAVES.size(), wave.name]
	sim.banner_t = 0.0
	sim.salvo.warn("WAVE %d  /  %s" % [int(run.wave), str(wave.name).to_upper()], 2.4)
	sim.say(str(wave.hint))
	sim.sfx("incoming")
	sim.lock_actor(str(sim.actors[0].id))


static func _refit(sim) -> void:
	var ship: Dictionary = sim.player
	ship.hp = minf(float(ship.max_hp), float(ship.hp) + float(ship.max_hp) * 0.35)
	ship.erase("breach")
	ship.sheared = []
	sim._sync_hull(ship)
	for kind in sim.salvo.remaining:
		sim.salvo.remaining[kind] = 0.0
	var rebuilt := ""
	for item in sim.craft:
		if str(item.state) == "lost" and rebuilt == "":
			item.state = "docked"
			item.hp = item.max_hp
			item.battery = item.max_battery
			item.rearm = 0.5
			item.sortie = true
			rebuilt = str(item.name)
		elif str(item.state) != "lost":
			item.battery = item.max_battery
			item.ammo = 2
	sim.salvo.warn("WAVE CLEARED  /  DECK CREW ABOARD", 2.2)
	sim.say("Hull patched, tubes full%s." % (". %s is rebuilt" % rebuilt if rebuilt != "" else ""))
	sim.sfx("install")


## In the campaign the nest does not stay empty. First a reaver answers for the
## skiffs, then the brood that built them, then fresh skiffs drift in.
static func answer(sim, dt: float) -> void:
	if sim.arena or sim.hold_npc or not bool(sim.player.get("alive", false)):
		return
	if left(sim) > 0:
		sim.quest_flags.erase("answer_clock")
		return
	var stage := int(sim.quest_flags.get("answer_stage", 0))
	var clock := float(sim.quest_flags.get("answer_clock", 0.0)) + dt
	sim.quest_flags["answer_clock"] = clock
	if clock < (ANSWER_WAIT if stage < 2 else 240.0):
		return
	sim.quest_flags.erase("answer_clock")
	sim.quest_flags["answer_stage"] = stage + 1
	var hulls: Array = [["skiff", "Red Keel 4"], ["skiff", "Red Keel 5"], ["skiff", "Red Keel 6"]]
	var line := "Skiffs are drifting back to the Slat."
	if stage == 0:
		hulls = [["reaver", "Old Grudge"], ["mite", "Mite"], ["mite", "Mite"]]
		line = "Red Keel: \"You burned our skiffs. Old Grudge is on the Slat, and it is looking for you.\""
	elif stage == 1:
		hulls = [["brood", "Mother Rust"], ["mite", "Mite"], ["mite", "Mite"], ["mite", "Mite"]]
		line = "Red Keel: \"Mother Rust has come down herself. Bring a wing, or do not come.\""
	for i in hulls.size():
		var at: Vector2 = sim.nest_pos + Vector2.from_angle(float(i) * TAU / hulls.size()) * 190.0
		var actor := Raiders.spawn(sim, str(hulls[i][0]), str(hulls[i][1]), at, str(hulls[i][0]) in ["reaver", "brood"])
		actor.home = sim.nest_pos
		if str(hulls[i][0]) == "reaver":
			actor.cargo = {"alloy_billet": 2, "titanium": 1}
		elif str(hulls[i][0]) == "brood":
			actor.cargo = {"titanium": 3, "circuit_lace": 2, "hull_resin": 1}
		else:
			actor.cargo = {"scrap": 1}
		sim.actors.append(actor)
	sim.banner = line
	sim.banner_t = 0.0
	sim.say(line.replace("Red Keel: ", "Open channel. "))
	sim.sfx("hail")
