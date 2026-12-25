extends SceneTree

## Wing orders, helm computers, screens, seekers, flak, raiders and the gauntlet.

var failed := 0
var defs := {}


func _init() -> void:
	for key in ["ships", "modules", "craft", "system", "factions", "quests", "claim", "harvest"]:
		defs[key] = Serde.load_json("res://data/%s.json" % key)
	_neutral_helm()
	_helm_orders()
	_course()
	_screens()
	_seekers()
	_flak()
	_counter()
	_wing()
	_rearm()
	_picket_and_mender()
	_reaver()
	_gauntlet()
	_answer()
	_save()
	print("PASS fleet_combat" if failed == 0 else "FAIL fleet_combat %d" % failed)
	quit(failed)


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL  ", what)


func make(class_id := "kestrel") -> SectorSim:
	var sim := SectorSim.new(defs)
	sim.new_game(class_id)
	sim.arena = true
	sim.actors = []
	sim.nodes.clear()
	sim.craft = []
	sim.player.pos = Vector2(42000, -42000)
	sim.player.vel = Vector2.ZERO
	sim.player.rot = 0.0
	return sim


func foe(sim: SectorSim, class_id: String, offset: Vector2) -> Dictionary:
	var actor := Raiders.spawn(sim, class_id, "Mark", sim.player.pos + offset)
	sim.actors.append(actor)
	return actor


func run(sim: SectorSim, seconds: float, cmd := {}) -> void:
	for _i in int(seconds / 0.05):
		sim.tick(0.05, cmd)


func boat(sim: SectorSim, def_id: String, index := 1) -> Dictionary:
	var item: Dictionary = sim._make_craft(def_id, index)
	sim.craft.append(item)
	return item


func _neutral_helm() -> void:
	for bus in ["guns", "drives", "screens"]:
		var sim := make()
		check(HelmAssist.rate(sim, bus) == 1.0, "a balanced bus is neutral for %s" % bus)
	var sim := make()
	check(HelmAssist.vmax_scale(sim) == 1.0, "no cruise means the stock top speed")
	check(float(sim.player.max_screen) == 0.0, "a stock keel has no screen")
	sim.damage_unit(sim.player, 5.0, "x")
	check(float(sim.player.hp) == 107.0, "without a screen the hull takes the whole hit")


func _helm_orders() -> void:
	var sim := make()
	run(sim, 5.0, {"thrust": 1.0})
	var fast: float = sim.player.vel.length()
	run(sim, 2.0, {"brake": 1.0})
	check(is_equal_approx(fast, Fit.VMAX) and sim.player.vel.length() < 5.0, "the brake stops the keel (%.0f)" % sim.player.vel.length())
	sim.tick(0.05, {"cruise_toggle": true})
	check(bool(sim.helm.cruise), "cruise engages in clear dark")
	run(sim, 10.0, {})
	check(is_equal_approx(sim.player.vel.length(), Fit.VMAX * HelmAssist.CRUISE_SPEED) and sim.player.vel.length() > fast, "cruise outruns the stock top speed (%.0f)" % sim.player.vel.length())
	run(sim, 1.0, {"rot": 1.0})
	check(is_equal_approx(sim.player.yaw_rate, Fit.stats(defs, sim.player).turn * 0.55), "cruise limits the turn rate")
	foe(sim, "skiff", Vector2(500, 0))
	sim.tick(0.05, {})
	check(not bool(sim.helm.cruise), "contact drops the cruise drive")
	sim.tick(0.05, {"cruise_toggle": true})
	check(not bool(sim.helm.cruise), "cruise will not spool beside a hostile")
	sim = make()
	var mark := foe(sim, "skiff", Vector2(0, 600))
	sim.hold_npc = true
	sim.lock_actor(str(mark.id))
	sim.tick(0.05, {"track_toggle": true})
	run(sim, 3.0)
	check(absf(wrapf((mark.pos - sim.player.pos).angle() - float(sim.player.rot), -PI, PI)) < 0.05, "the bow tracks the lock")
	sim.tick(0.05, {"power": "guns"})
	sim.salvo.remaining.broadside = 5.0
	run(sim, 1.0)
	check(absf(float(sim.salvo.remaining.broadside) - 3.6) < 0.08, "guns first reloads faster")


func _course() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	sim.hold_npc = true
	var cinder = sim.planet("cinder")
	sim.focus = {"kind": "planet", "id": "cinder", "name": "Cinder", "pos": cinder.pos, "radius": cinder.radius}
	sim.tick(0.05, {"course_toggle": true})
	check(not sim.helm.course.is_empty(), "a course is laid for the focus")
	var guard := 0
	while not sim.helm.course.is_empty() and guard < 2400:
		sim.tick(0.05, {})
		guard += 1
	check(sim.player.pos.distance_to(cinder.pos) < float(cinder.radius) + 240.0, "the autopilot arrives (%d s, %.0f m)" % [guard / 20, sim.player.pos.distance_to(cinder.pos)])
	check(float(sim.player.hp) == float(sim.player.max_hp), "and does not scrape the crust")
	# Vellum is on the far side of the star system.
	var vellum = sim.planet("vellum")
	sim.player.pos = -vellum.pos.normalized() * 5200.0
	sim.player.vel = Vector2.ZERO
	sim.focus = {"kind": "planet", "id": "vellum", "name": "Vellum", "pos": vellum.pos, "radius": vellum.radius}
	sim.tick(0.05, {"course_toggle": true})
	guard = 0
	while not sim.helm.course.is_empty() and guard < 3600:
		sim.tick(0.05, {})
		guard += 1
	check(sim.player.pos.distance_to(vellum.pos) < float(vellum.radius) + 240.0, "a course past the star arrives too")
	check(float(sim.player.hp) == float(sim.player.max_hp), "and goes round the star")
	sim.focus = {"kind": "planet", "id": "cinder", "name": "Cinder", "pos": cinder.pos, "radius": cinder.radius}
	sim.tick(0.05, {"course_toggle": true})
	sim.tick(0.05, {"rot": 1.0})
	check(sim.helm.course.is_empty(), "a hand on the helm takes her back")


func _screens() -> void:
	var sim := make()
	var actor := foe(sim, "reaver", Vector2(300, 0))
	sim.hold_npc = true
	check(float(actor.screen) == 48.0, "a reaver flies with a screen")
	sim.damage_unit(actor, 20.0, "x", "pulse")
	check(float(actor.hp) == 150.0 and float(actor.screen) == 28.0, "the screen takes the hit")
	sim.damage_unit(actor, 20.0, "x", "arc")
	check(float(actor.screen) == 0.0 and float(actor.hp) > 134.0 and float(actor.hp) < 150.0, "arc strips it and the rest goes through")
	var arc := foe(sim, "reaver", Vector2(0, 300))
	sim.tick(0.05, {"attack": "arc", "target": arc.pos, "charge": 1.0})
	check(float(arc.get("ion", 0.0)) > 2.0, "a full arc ionises the bus")
	sim.hold_npc = false
	sim.actors = [arc]
	var shots: int = sim.projectiles.size()
	run(sim, 1.0)
	check(sim.projectiles.size() <= shots, "an ionised hull does not fire")
	sim = make()
	sim.player.yard = ["screen_projector"]
	check(bool(sim.install("screen_projector").ok), "the projector bolts to a corvette")
	run(sim, 20.0)
	check(float(sim.player.screen) == 34.0, "and the field comes up")
	sim.damage_unit(sim.player, 10.0, "x")
	check(float(sim.player.hp) == 112.0, "it covers the hull")


func _seekers() -> void:
	var sim := make()
	sim.hold_npc = true
	sim.tick(0.05, {"attack": "seeker", "target": sim.player.pos + Vector2(400, 0)})
	check(sim.salvo.seekers.is_empty() and float(sim.salvo.remaining.seeker) == 0.0, "no contact, no launch")
	var actor := foe(sim, "skiff", Vector2(420, 60))
	sim.lock_actor(str(actor.id))
	actor.pos = sim.player.pos + Vector2(Salvo.SEEKER_RANGE + 1., 0.)
	check(sim.salvo.seeker_target(sim, actor.pos) == null, "sight rejects an out-of-range seeker")
	actor.pos = sim.player.pos + Vector2(Salvo.SEEKER_RANGE - 1., 0.)
	check(sim.salvo.seeker_target(sim, sim.player.pos) == actor, "standing lock uses the full seeker range")
	actor.pos = sim.player.pos + Vector2(420, 60)
	sim.tick(0.05, {"attack": "seeker", "target": sim.player.pos - Vector2(400, 0)})
	check(sim.salvo.seekers.size() == 4, "four seekers leave on a lock")
	run(sim, 4.0)
	check(float(actor.hp) <= 38.0 - 27.0, "and they find the hull (%.0f)" % float(actor.hp))


func _flak() -> void:
	var sim := make()
	sim.hold_npc = true
	var brood := foe(sim, "brood", Vector2(700, 0))
	var mite := foe(sim, "mite", Vector2(200, 20))
	for i in 3:
		sim.salvo.launch_seeker(sim, {"pos": sim.player.pos + Vector2(260, i * 20), "team": "red_keel", "agent_id": "x", "rot": PI}, "keel", {})
	sim.tick(0.05, {"attack": "flak", "target": sim.player.pos + Vector2(300, 0)})
	run(sim, 0.2)
	check(sim.salvo.seekers.is_empty(), "flak sweeps the seekers")
	check(not bool(mite.alive) or float(mite.hp) < 3.0, "and guts a mite")
	check(float(brood.hp) == 420.0, "a barge out of the cone is untouched")
	sim.salvo.remaining.flak = 0.0
	sim.salvo._launch("starfall", brood, sim.player.pos, true)
	sim.tick(0.05, {"attack": "flak", "target": brood.pos})
	run(sim, 3.0)
	check(float(sim.player.hp) == 112.0, "a volley shot down does no harm")


func _counter() -> void:
	var sim := make()
	var attacker := foe(sim, "skiff", Vector2(240, 0))
	var defense := sim.salvo
	var counter := {"attack": "flak", "target": sim.player.pos, "counter": true}
	defense.attack(sim, counter, {})
	check(defense.remaining.flak == 0., "empty counter preserves cooldown")
	var volley := defense._launch("starfall", attacker, sim.player.pos, true)
	var curve := Salvo.missile_curve(volley, 2)
	check(Vector2(curve[3].x, curve[3].z) == volley.points[2], "flight path ends on the damage point")
	defense.step(sim, volley.duration + Salvo.STAGGER * 1.5)
	var warning := defense.next_volley()
	check(warning.count == 4 and is_equal_approx(warning.eta, Salvo.STAGGER * .5), "warning advances to the next live warhead")
	var hp := float(sim.player.hp)
	check(hp < sim.player.max_hp, "two rounds landed before the counter")
	check(defense.flak_targets(sim.player, Vector2.LEFT).count == 0, "no intercept off bearing")
	check(defense.flak_targets(sim.player, Vector2.RIGHT).count == 4, "preview only counts unspent rounds")
	defense.attack(sim, counter, {})
	check(defense.flak_kills == 4 and defense.next_volley().is_empty(), "counter clears only remaining rounds")
	check(sim.blasts.back().altitude > 3., "airburst occurs at the missile altitude")
	defense.step(sim, 1.)
	check(sim.player.hp == hp, "interception does not undo or repeat damage")
	defense.cool(4.)
	var ally := defense.launch_seeker(sim, sim.player, "keel", {})
	ally.team = "pilot"
	var far := defense.launch_seeker(sim, attacker, "keel", {})
	far.pos = sim.player.pos + Vector2.RIGHT * 500.
	var nearest := defense.launch_seeker(sim, attacker, "keel", {})
	nearest.pos = sim.player.pos + Vector2.DOWN * 180.
	check(defense.counter_direction(sim.player).is_equal_approx(Vector2.DOWN), "ignore allied and distant missiles")
	defense.attack(sim, counter, {})
	check(nearest.get("dead", false) and not ally.get("dead", false) and not far.get("dead", false), "seeker counter respects teams and range")
	check(defense.counter_direction(sim.player).is_zero_approx() and defense.flak_kills == 5, "spent missiles do not trigger another counter")


func _wing() -> void:
	var sim := make()
	check(Wing.command(sim, "attack") != "", "no wing, no order")
	var one := boat(sim, "fighter")
	var two := boat(sim, "fighter", 2)
	var actor := foe(sim, "skiff", Vector2(700, 0))
	check(CraftOrders.launch(sim, "fighter") == "", "one fighter launches")
	check(Wing.command(sim, "scramble") == "", "scramble sends the rest")
	check(str(one.state) == "escort" and str(two.state) == "escort", "both are out")
	check(Wing.command(sim, "attack", str(actor.id)) == "", "the wing takes a target")
	sim.interact(actor.pos, "use")
	check(str(sim.wing.order) == "attack" and str(sim.wing.target) == str(actor.id), "a right-click gives the same order")
	var worst := 0.0
	var last := float(one.rot)
	for _i in 500:
		sim.tick(0.025, {})
		if str(one.state) == "escort":
			worst = maxf(worst, absf(wrapf(float(one.rot) - last, -PI, PI)) / 0.025)
		last = float(one.rot)
	check(float(actor.hp) < 38.0, "fighters hurt the mark (%.0f)" % float(actor.hp))
	check(worst < 6.0, "a boat turns through an arc, it does not snap (%.1f rad/s)" % worst)
	actor.hp = 0.0
	actor.alive = false
	sim.tick(0.05, {})
	check(str(sim.wing.order) == "escort", "a dead mark returns the wing to the keel")
	run(sim, 6.0)
	for item in [one, two]:
		check(item.pos.distance_to(sim.player.pos) < 220.0 or str(item.state) == "docked", "%s keeps station" % item.name)
	Wing.command(sim, "hold")
	sim.player.pos += Vector2(900, 0)
	run(sim, 4.0)
	check(one.pos.distance_to(sim.wing.post) < 260.0 or str(one.state) != "escort", "hold keeps the post when the keel leaves")
	Wing.command(sim, "recall")
	run(sim, 14.0)
	check(str(one.state) == "docked" and str(two.state) == "docked", "recall brings everyone home")
	run(sim, 8.0)
	check(str(one.state) == "docked", "and they stay in the rack")


func _rearm() -> void:
	var sim := make()
	var actor := foe(sim, "brood", Vector2(520, 0))
	sim.hold_npc = true
	var tug := boat(sim, "maul")
	Wing.command(sim, "attack", str(actor.id))
	var sorties := 0
	var was := "docked"
	for _i in 1600:
		sim.tick(0.025, {})
		if str(tug.state) == "escort" and was == "docked":
			sorties += 1
		was = str(tug.state)
	check(float(actor.screen) + float(actor.hp) < 590.0 - 40.0, "torpedoes land (%.0f + %.0f)" % [float(actor.screen), float(actor.hp)])
	check(sorties >= 1, "the boat goes back out after reloading")
	check(CraftOrders.launch(sim, "maul") != "", "a boat already out is not launched twice")


func _picket_and_mender() -> void:
	var sim := make()
	sim.hold_npc = true
	boat(sim, "picket")
	var brood := foe(sim, "brood", Vector2(900, 0))
	brood.hp = 9000.0
	Wing.command(sim, "scramble")
	run(sim, 2.0)
	for i in 3:
		sim.salvo.launch_seeker(sim, brood, "keel", {"damage": 6.0, "speed": 300.0, "turn": 1.7, "ttl": 5.0, "fan": PI + (i - 1) * 0.5})
	run(sim, 5.0)
	check(float(sim.player.hp) >= 106.0, "a picket thins the seekers (%.0f)" % float(sim.player.hp))
	sim = make()
	boat(sim, "mender")
	sim.player.hp = 60.0
	Wing.command(sim, "scramble")
	run(sim, 12.0)
	check(float(sim.player.hp) > 72.0 and float(sim.player.hp) <= 112.0, "a mender welds the keel (%.0f)" % float(sim.player.hp))


func _reaver() -> void:
	var sim := make()
	foe(sim, "reaver", Vector2(420, 0))
	var charged := false
	for _i in 500:
		sim.tick(0.025, {})
		charged = charged or float(sim.actors[0].ai.charge) > 0.0
	check(charged, "the keel gun shows its charge")
	check(float(sim.player.hp) < 112.0, "sitting still is punished")


func _gauntlet() -> void:
	var sim := make()
	Gauntlet.begin(sim)
	check(Wing.flying(sim).size() == 5, "the gauntlet starts with a wing out")
	run(sim, 4.0)
	check(int(sim.gauntlet.wave) == 1 and Gauntlet.left(sim) == 2, "wave one arrives")
	var guard := 0
	while not Gauntlet.over(sim) and guard < 4000:
		sim.player.hp = sim.player.max_hp
		for actor in sim.actors.duplicate():
			if bool(actor.alive) and guard % 20 == 0:
				actor.screen = 0.0
				sim.damage_unit(actor, 60.0, str(sim.player.agent_id))
		sim.tick(0.05, {})
		guard += 1
	check(str(sim.gauntlet.state) == "won", "five waves end it")
	check(int(sim.gauntlet.kills) >= 20, "kills are counted (%d)" % int(sim.gauntlet.kills))


func _answer() -> void:
	var sim := SectorSim.new(defs)
	sim.new_game("kestrel")
	for actor in sim.actors:
		if str(actor.team) == "red_keel":
			sim.damage_unit(actor, 999.0, str(sim.player.agent_id))
	run(sim, Gauntlet.ANSWER_WAIT + 1.0)
	check(Gauntlet.left(sim) == 3 and str(sim.actors[-3].class_id) == "reaver", "Old Grudge answers for the skiffs")
	var purse := int(sim.player.scrip)
	sim.damage_unit(sim.actors[-3], 999.0, str(sim.player.agent_id))
	check(int(sim.player.scrip) == purse + 40, "a reaver pays its bounty")


func _save() -> void:
	var sim := make()
	boat(sim, "fighter")
	foe(sim, "skiff", Vector2(700, 0))
	Wing.command(sim, "hold")
	sim.tick(0.05, {"power": "screens", "track_toggle": true})
	sim.salvo.launch_seeker(sim, sim.player, "x", {})
	var data = JSON.parse_string(JSON.stringify(sim.to_dict()))
	var next := SectorSim.new(defs)
	next.from_dict(data)
	check(str(next.wing.order) == "hold" and next.wing.post.is_equal_approx(sim.wing.post), "wing orders are saved")
	check(str(next.helm.power) == "screens" and bool(next.helm.track), "the bus split is saved")
	check(next.salvo.seekers.size() == 1 and next.salvo.seekers[0].pos is Vector2, "seekers in flight are saved")
	run(next, 1.0)
	for key in ["helm", "wing"]:
		data.erase(key)
	data.salvo.erase("seekers")
	for row in data.craft:
		row.erase("rearm")
		row.erase("sortie")
	next = SectorSim.new(defs)
	next.from_dict(data)
	run(next, 1.0)
	check(str(next.wing.order) == "escort", "an older log still opens")
