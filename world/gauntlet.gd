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
const TASKS := ["Clear in 30 s","Chain 3 kills","No hull damage","Keep all craft","Clear in 75 s"]
const CHAIN_WINDOW := 5.
const EMP_RADIUS := 550.
const EMP_TIME := 2.0
const CHAFF_RADIUS := 350.
const SURGE_TIME := 12.
const SURGE_RATE := 1.35
const EXTRA := ["skiff", "Black Talon"]


static func begin(sim) -> void:
	sim.arena = true
	sim.actors = []
	sim.nodes.clear()
	sim.craft = []
	for row in WING:
		for i in int(row[1]):
			sim.craft.append(sim._make_craft(str(row[0]), i + 1))
	sim.gauntlet = {"wave": 0, "state": "lull", "clock": 3.0, "kills": 0, "time": 0.0, "best": 0,
		"chain":0, "chain_left":0., "wave_best":0, "pulse":1, "choice":"", "started":0.,
		"risk":false, "risks":[], "extended":false, "surge":0., "intercepts":0, "rebuilt":"",
		"damaged":false, "loss":false, "marks":[], "times":[]}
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
	run.surge = maxf(0., run.surge - dt)
	run.chain_left = maxf(0.,run.chain_left-dt)
	if run.chain_left<=0.:
		run.chain = 0
	if left(sim) > 0:
		if sim.focus.get("kind")=="actor":
			_relock(sim)
		return
	# The wave boundary is a ceasefire, including rounds still in flight.
	sim.salvo.seekers.clear()
	sim.salvo.active.clear()
	sim.projectiles.clear()
	run.chain = 0
	run.chain_left = 0.
	run.choice = ""
	run.surge = 0.
	run.extended = false
	var elapsed: float = run.time-run.started
	run.times.append(elapsed)
	var earned: bool = [elapsed<=30.,run.wave_best>=3,not run.damaged,not run.loss,elapsed<=75.][run.wave-1]
	run.marks.append(earned)
	run.risks.append(run.risk)
	if earned:
		run.pulse += 2 if run.risk else 1
	run.risk = false
	if int(run.wave) >= WAVES.size():
		run.state = "won"
		sim.say("The dark is quiet. Every wave is broken.")
		return
	run.state = "lull"
	run.clock = LULL
	_refit(sim)


static func combat_time(run: Dictionary) -> float:
	var total: float = run.time - run.started if run.state == "fight" else 0.
	for seconds in run.times:
		total += seconds
	return total


static func manifest(run: Dictionary) -> Array:
	var group: Array = WAVES[run.wave].hulls.duplicate()
	if run.risk:
		group.append(EXTRA)
	return group


static func _send(sim, run: Dictionary) -> void:
	var wave: Dictionary = WAVES[int(run.wave)]
	var hulls := manifest(run)
	run.wave = int(run.wave) + 1
	run.state = "fight"
	run.started = run.time
	run.damaged = false
	run.loss = false
	run.wave_best = 0
	run.surge = SURGE_TIME if run.choice == "overdrive" else 0.
	for item in sim.craft:
		if item.state == "lost":
			run.loss = true
		# A skipped break should not strand a replacement in its launch tube.
		if item.get("rebuilt", false):
			item.erase("rebuilt")
			if item.state == "docked" and item.sortie and sim.wing.order != "recall":
				item.rearm = 0.
				Wing.launch(sim, item)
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


static func _relock(sim) -> void:
	var best := INF
	var urgent := false
	var target := ""
	for actor in sim.actors:
		if not actor.alive or actor.team!="red_keel":
			continue
		if actor.id==sim.focus.get("id"):
			return
		var distance: float = actor.pos.distance_squared_to(sim.player.pos)
		var charging: bool = actor.ai.get("charge", 0.) > 0. and actor.get("ion", 0.) <= 0.
		if (charging and not urgent) or (charging == urgent and distance < best):
			urgent = charging
			target = actor.id
			best = distance
	if target!="":
		sim.lock_actor(target)


static func record_kill(sim) -> void:
	var run: Dictionary = sim.gauntlet
	if run.is_empty() or run.state!="fight":
		return
	run.kills += 1
	run.chain += 1
	run.chain_left = CHAIN_WINDOW
	run.best = maxi(run.best,run.chain)
	run.wave_best = maxi(run.wave_best,run.chain)
	# Reward sustained pressure without stacking a permanent damage bonus.
	if run.chain%3==0:
		sim.salvo.remaining.boost = 0.
		sim.salvo.warn("CHAIN ×%d   /   BOOST READY" % run.chain,1.4)


static func pulse_targets(sim) -> Array:
	var targets := []
	for actor in sim.actors:
		if actor.alive and actor.team == "red_keel" and actor.get("ion", 0.) <= 0.:
			if actor.pos.distance_to(sim.player.pos) <= EMP_RADIUS:
				targets.append(actor)
	return targets


static func chaff_targets(sim) -> Array:
	var targets := []
	for shot in sim.salvo.seekers:
		if Salvo._hostile_round(shot, sim.player.team) and shot.pos.distance_to(sim.player.pos) <= CHAFF_RADIUS:
			targets.append(shot)
	return targets


static func patched_hp(ship: Dictionary) -> float:
	return minf(ship.max_hp, ship.hp + ship.max_hp * .2)


static func order(sim, action: String) -> bool:
	var run: Dictionary = sim.gauntlet
	if run.is_empty() or over(sim):
		return false
	if action=="pulse" and run.state=="fight" and run.pulse>0:
		var targets := pulse_targets(sim)
		if targets.is_empty():
			sim.salvo.warn("EMP   /   NO ACTIVE TARGETS IN 550 M", 1.25)
			return false
		for actor in targets:
			actor.ion = EMP_TIME
			actor.ai.charge = 0.
		run.pulse -= 1
		sim.salvo.warn("EMP   /   %d DISABLED FOR 2 S" % targets.size(), 1.45)
		sim.sfx("aegis")
		return true
	if action == "chaff" and run.state == "fight" and run.pulse > 0:
		var shots := chaff_targets(sim)
		if shots.is_empty():
			return false
		for shot in shots:
			sim.salvo.shoot_down(sim, shot, sim.player.pos)
		run.pulse -= 1
		run.intercepts += shots.size()
		sim.salvo.warn("CHAFF   /   %d INTERCEPTED" % shots.size(), 1.45)
		return true
	if run.state!="lull" or run.clock<=0.:
		return false
	if action=="next":
		run.clock = 0.
		return true
	if action == "extend" and not run.extended:
		run.extended = true
		run.clock += 5.
		return true
	if action == "risk":
		run.risk = not run.risk
		return true
	if run.wave==0 or run.choice!="":
		return false
	match action:
		"patch":
			if sim.player.hp>=sim.player.max_hp:
				return false
			sim.player.hp = patched_hp(sim.player)
		"rescue":
			if _rebuild(sim) == "":
				return false
		"overdrive":
			pass # The timer starts on launch.
		"reserve":
			run.pulse += 1
		_:
			return false
	run.choice = action
	sim.sfx("install")
	return true


static func _rebuild(sim) -> String:
	for item in sim.craft:
		if item.state != "lost":
			continue
		item.state = "docked"
		item.ammo = 2
		item.hp = item.max_hp
		item.battery = item.max_battery
		item.rearm = .5
		item.service_time = .5
		item.sortie = sim.wing.order != "recall"
		item.rebuilt = true
		return item.name
	return ""


static func _refit(sim) -> void:
	var run: Dictionary = sim.gauntlet
	var ship: Dictionary = sim.player
	ship.erase("breach")
	ship.sheared = []
	sim._sync_hull(ship)
	ship.hp = minf(float(ship.max_hp), float(ship.hp) + float(ship.max_hp) * 0.35)
	ship.screen = ship.max_screen
	ship.fire_cd = 0.
	ship.shear_cd = 0.
	for kind in sim.salvo.remaining:
		sim.salvo.remaining[kind] = 0.0
	for item in sim.craft:
		if item.state != "lost":
			item.hp = minf(item.max_hp, item.hp+item.max_hp*.5)
			item.battery = item.max_battery
			item.ammo = 2
	run.rebuilt = _rebuild(sim)
	sim.salvo.warn("WAVE CLEARED  /  DECK CREW ABOARD", 2.2)
	sim.say("Hull patched, tubes full%s." % (". %s is rebuilt" % run.rebuilt if run.rebuilt != "" else ""))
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
