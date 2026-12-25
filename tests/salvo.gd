extends SceneTree

var defs: Dictionary = {}
var fails := 0


func _init() -> void:
	for key in ["ships", "modules", "craft", "system", "factions", "quests", "claim", "harvest"]:
		defs[key] = Serde.load_json("res://data/%s.json" % key)
	_patterns()
	_impacts()
	_beam_and_guns()
	_arc_path()
	_rules()
	_defense()
	_perfect()
	_incoming()
	_duel()
	_sweep()
	_penetration()
	_feedback()
	print("SALVO PASS" if fails == 0 else "SALVO FAIL %d" % fails)
	quit(fails)


func check(cond: bool, message: String) -> void:
	if not cond:
		fails += 1
	print(("ok: " if cond else "FAIL: ") + message)


func make() -> SectorSim:
	var sim := SectorSim.new(defs)
	sim.new_game("vesper")
	sim.hold_npc = true
	sim.player.pos = sim.pocket_pos
	sim.player.rot = 0.0
	sim.actors = sim.actors.filter(func(a): return a.team == "red_keel")
	return sim


func advance(sim: SectorSim, seconds: float) -> void:
	while seconds > 0.00001:
		sim.tick(minf(seconds, 0.025), {})
		seconds -= 0.025


func _patterns() -> void:
	var origin := Vector2(20, -100)
	var target := Vector2(180, 120)
	var line := Salvo.pattern("broadside", origin, target)
	var ring := Salvo.pattern("starfall", origin, target)
	check(line.size() == 6 and ring.size() == 6, "both placements mark six impacts")
	var cross := origin.direction_to(target)
	var perpendicular := true
	var circle := true
	for i in 6:
		perpendicular = perpendicular and absf(cross.dot(line[i] - target)) < 0.01
		circle = circle and ring[i].distance_to(target) <= Salvo.RADIUS and ring.count(ring[i]) == 1
	check(perpendicular and line[0].distance_to(line[5]) > 160, "broadside spans the firing line")
	check(circle and ring.has(target), "starfall covers its center and circle")
	var sim := make()
	var far: Vector2 = sim.player.pos + Vector2.RIGHT * (Salvo.RANGE + 1.0)
	sim.tick(0.01, {"attack": "broadside", "target": far})
	check(sim.salvo.active.is_empty() and sim.salvo.remaining.broadside == 0, "no charge spent beyond range")
	var cmd := {"attack": "broadside", "target": sim.player.pos + Vector2(120, 50)}
	sim.tick(0.01, cmd)
	sim.tick(0.01, cmd)
	cmd.attack = "starfall"
	sim.tick(0.01, cmd)
	check(sim.salvo.active.size() == 2 and sim.salvo.remaining.starfall > sim.salvo.remaining.broadside,
		"independent cooldowns reject a second broadside but allow starfall")


func _impacts() -> void:
	var sim := make()
	var target: Vector2 = sim.player.pos + Vector2(300, 0)
	var points := Salvo.pattern("broadside", sim.player.pos, target)
	var direct: Dictionary = sim.actors[0]
	var near: Dictionary = sim.actors[1]
	var miss: Dictionary = sim.actors[2]
	direct.pos = points[0]
	near.pos = points[0] + Vector2(35, 0)
	miss.pos = points[0]
	sim.tick(0.01, {"attack": "broadside", "target": target})
	var volley: Dictionary = sim.salvo.active[0]
	sim.player.rot = PI
	sim.player.pos += Vector2(0, 200)
	miss.pos += Vector2(90, 0)
	advance(sim, volley.duration - volley.age - 0.02)
	check(sim.blasts.is_empty() and sim.impacts.is_empty(), "no damage before the first arrival")
	advance(sim, 0.04)
	check(sim.blasts.size() == 1 and sim.blasts[0].pos == points[0], "first impact stays on the original sight")
	check(direct.hp < near.hp and near.hp < miss.hp and miss.hp == miss.max_hp, "splash falls off and moving clear works")
	var copy := SectorSim.new(defs)
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	copy.hold_npc = true
	advance(sim, 5 * Salvo.STAGGER)
	advance(copy, 5 * Salvo.STAGGER)
	check(sim.blasts.size() == 6 and copy.blasts.size() == 5, "each payload lands once across a mid-volley save")
	check(absf(copy.actors[0].hp - direct.hp) < 0.01 and copy.salvo.remaining.broadside > 0.0, "load keeps damage and cooldown")
	advance(sim, 0.49)
	check(sim.salvo.active.size() == 1, "trails linger after the last impact")
	advance(sim, 0.1)
	check(sim.salvo.active.is_empty(), "spent trails expire")
	var legacy := sim.to_dict()
	legacy.erase("salvo")
	copy.from_dict(legacy)
	check(copy.salvo.active.is_empty() and copy.salvo.remaining.broadside == 0, "old logs clear stale combat state")


func _arc_path() -> void:
	var sim := make()
	var ship: Dictionary = sim.actors.front()
	var start: Vector2 = sim.player.pos
	var target := start + Vector2(410, 0)
	ship.pos = start + Vector2(250, 0)
	ship.hp = 150
	ship.max_hp = 150
	sim.actors = [ship]
	var rounds := []
	for offset in [Vector2(100, 4), Vector2(170, -8), Vector2(335, 0), Vector2(-5, 0), Vector2(60, 20), Vector2(60, 0), Vector2(70, 0)]:
		var missile := sim.salvo.launch_seeker(sim, ship, sim.player.id, {})
		missile.pos = start + offset
		rounds.append(missile)
	rounds[5].team = sim.player.team
	rounds[6].team = "pilot"
	var sight := sim.salvo.arc_path(sim, start, target, sim.player.team, true)
	check(sight.hit == ship and sight.end.x < ship.pos.x and sight.swept.size() == 2, "Arc sight stops at the first hull and finds two threats")
	check(not rounds[0].has("dead") and sim.salvo.active.is_empty(), "preview does not mutate the fight")
	var cmd := {"attack":"arc", "target":target, "charge":Salvo.ION_CHARGE - .01}
	sim.salvo.attack(sim, cmd, {})
	check(not rounds[0].has("dead"), "tap cannot cut down missiles")
	sim.salvo.cool(4.)
	cmd.charge = Salvo.ION_CHARGE
	sim.salvo.attack(sim, cmd, {})
	check(sim.salvo.active.back().target.is_equal_approx(sight.end), "Arc discharge and sight agree")
	for i in rounds.size():
		check(rounds[i].get("dead", false) == (i < 2), "Arc respects range, hulls and friendly missiles %d" % i)
	check(sim.salvo.arc_path(sim, start, target, sim.player.team, true).swept.is_empty(), "spent threats are not counted again")


func _beam_and_guns() -> void:
	var sim := make()
	var near: Dictionary = sim.actors[1]
	var far: Dictionary = sim.actors[0]
	near.pos = sim.player.pos + Vector2(0, 130)
	far.pos = sim.player.pos + Vector2(0, 310)
	sim.tick(0.01, {"attack": "arc", "target": far.pos, "charge": 0.0})
	var tap := float(near.max_hp - near.hp)
	check(tap > 0.0 and far.hp == far.max_hp, "beam stops at nearest hull, not first actor in list")
	check(sim.salvo.active[0].points.is_empty() and sim.salvo.active[0].duration < 0.3, "arc has a short beam and no missiles")
	advance(sim, Salvo.COOLDOWN.arc + 0.1)
	near.hp = near.max_hp
	sim.tick(0.01, {"attack": "arc", "target": near.pos, "charge": 1.0})
	check(near.max_hp - near.hp > 2 * tap and sim.player.rot == 0.0, "full charge hits harder without turning")
	sim.player.modules = ["coil_cannon"]
	var gun: Dictionary = Fit.stats(defs, sim.player).gun
	sim.tick(0.01, {"attack": "pivot", "target": near.pos})
	sim.tick(0.01, {"fire": true})
	check(sim.projectiles.size() == 1 and sim.projectiles[0].vel == Vector2.DOWN * gun.speed,
		"pivot points at the click and shares the Space cooldown")
	check(sim.projectiles[0].damage == gun.damage and sim.projectiles[0].style == "coil" and sim.player.rot == 0.0,
		"pivot keeps fitted damage, style and heading")
	advance(sim, gun.cooldown)
	sim.tick(0.01, {"fire": true})
	check(sim.projectiles.back().vel == Vector2.RIGHT * gun.speed, "Space still fires along the bow")


func _rules() -> void:
	var sim := make()
	sim.player.pos = sim.planet("vellum").pos + Vector2(1700, 0)
	var foe: Dictionary = sim.actors[0]
	foe.pos = sim.player.pos + Vector2(250, 0)
	foe.hp = 2
	sim.contract = {"state": "open", "kind": "burn_nest", "progress": 0, "need": 2}
	sim.tick(0.01, {"attack": "starfall", "target": foe.pos})
	check(sim.hail_open and sim.heat.vellum_compact == 8.0, "one lane offense per volley")
	sim.answer_hail("submit")
	sim.tick(0.01, {"attack": "arc", "target": foe.pos, "charge": 1.0})
	check(foe.alive and sim.salvo.remaining.arc == 0.0, "heaving to silences the beam")
	advance(sim, 2.0)
	check(not foe.alive and sim.wrecks.size() == 1 and sim.player.scrip == 4 and sim.contract.progress == 1,
		"salvo kill creates one wreck, bounty and contract credit")
	sim.new_game("vesper")
	check(sim.salvo.remaining.starfall == 0 and sim.salvo.active.is_empty(), "new games have fresh launchers")


func _defense() -> void:
	var sim := make()
	var foe: Dictionary = sim.actors[0]
	var gun: Dictionary = Fit.stats(defs, foe).gun
	foe.pos = sim.player.pos + Vector2(120, 0)
	foe.rot = PI
	sim.try_fire(foe, gun)
	sim.tick(0.01, {"aegis": true})
	advance(sim, 0.2)
	check(sim.player.hp == sim.player.max_hp and sim.salvo.notice_time > 0 and sim.sfx_queue.has("intercept"),
		"aegis intercepts a frontal bolt with feedback")
	foe.fire_cd = 0.0
	foe.pos = sim.player.pos - Vector2(120, 0)
	foe.rot = 0.0
	sim.try_fire(foe, gun)
	advance(sim, 0.2)
	check(sim.player.hp == sim.player.max_hp - gun.damage, "rear hits bypass the shield")
	sim.tick(0.01, {"boost": true, "strafe": 1.0})
	advance(sim, 0.3)
	check(sim.player.vel.dot(Vector2.RIGHT.orthogonal()) > Fit.VMAX, "strafe dash breaks cruise speed")
	advance(sim, 0.45)
	check(sim.salvo.boost == 0 and sim.player.vel.length() > Fit.VMAX * 0.9 and sim.player.vel.length() <= Fit.VMAX,
		"dash transitions into normal drift")
	sim.damage_unit(sim.player, 1000.0, "world")
	sim.tick(0.01, {"attack": "arc", "target": foe.pos, "aegis": true, "boost": true})
	check(sim.salvo.shield == 0 and sim.salvo.boost == 0 and sim.salvo.active.is_empty(), "wrecks cannot attack or defend")


func _perfect() -> void:
	var sim := make()
	sim.tick(.01, {"aegis": true})
	var guard := sim.salvo
	guard.cool(.25)
	var initial := float(guard.remaining.aegis)
	check(not guard.intercept(sim, Vector2.LEFT, true) and not guard.perfect_block, "no reward from the stern")
	check(guard.intercept(sim, Vector2.RIGHT, true) and guard.perfect_block, "timed frontal block")
	var reduced := initial - Salvo.PERFECT_REFUND
	check(is_equal_approx(guard.remaining.aegis, reduced), "refund once on a perfect block")
	guard.intercept(sim, Vector2.RIGHT, false)
	check(is_equal_approx(guard.remaining.aegis, reduced), "rapid fire cannot stack the refund")
	var loaded := Salvo.new()
	loaded.restore(guard.to_dict())
	loaded.intercept(sim, Vector2.RIGHT, true)
	check(is_equal_approx(loaded.remaining.aegis, reduced), "reload cannot repeat the refund")
	guard.cool(9.)
	sim.tick(.01, {"aegis": true})
	guard.cool(Salvo.PERFECT_WINDOW + .01)
	var late := float(guard.remaining.aegis)
	check(guard.intercept(sim, Vector2.RIGHT, true) and not guard.perfect_block and is_equal_approx(guard.remaining.aegis, late), "later blocks protect without refund")


func _incoming() -> void:
	var sim := make()
	sim.hold_npc = false
	sim.player.pos = sim.nest_pos
	for actor in sim.actors:
		actor.rot = actor.pos.direction_to(sim.player.pos).angle()
		actor.fire_cd = 10.0
	advance(sim, 2.0)
	check(sim.salvo.active.size() == 1 and sim.salvo.notice_time > 0 and sim.sfx_queue.has("incoming"),
		"an attacking pack gives one shared missile warning")
	if sim.salvo.active.is_empty():
		return
	var volley: Dictionary = sim.salvo.active[0]
	check(volley.enemy and volley.target == sim.player.pos and sim.player.hp == sim.player.max_hp, "warning precedes damage")
	sim.tick(0.01, {"attack": "starfall", "target": Vector2.ZERO})
	check(sim.salvo.notice == "INCOMING MISSILES", "a failed placement cannot hide the incoming warning")
	sim.hold_npc = true
	sim.player.rot = sim.player.pos.direction_to(volley.origin).angle()
	var dodge := SectorSim.new(defs)
	dodge.from_dict(sim.to_dict())
	dodge.hold_npc = true
	dodge.tick(0.01, {"boost": true})
	advance(dodge, 1.8)
	check(dodge.player.hp == dodge.player.max_hp and dodge.blasts.size() > 0, "incoming does not home after a dash")
	var exposed := SectorSim.new(defs)
	exposed.from_dict(sim.to_dict())
	exposed.hold_npc = true
	advance(exposed, 1.8)
	check(exposed.player.hp < exposed.player.max_hp, "stationary unprotected ships take missile damage")
	sim.tick(0.01, {"aegis": true})
	advance(sim, 1.8)
	check(sim.player.hp == sim.player.max_hp and sim.salvo.notice == "MISSILE INTERCEPTED", "aegis blocks the frontal volley")


func _duel() -> void:
	var sim := make()
	sim.hold_npc = false
	var rival: Dictionary = sim.actors[0]
	rival.ai.duel = true
	rival.ai.enraged = true
	rival.pos = sim.player.pos + Vector2(230, 0)
	rival.rot = PI
	advance(sim, 1.0)
	check(absf(rival.pos.y - sim.player.pos.y) > 30.0 and sim.player.hp < sim.player.max_hp,
		"duel skiff strafes and shoots far outside its home leash")
	sim.tick(0.01, {"boost": true, "retro": 1.0})
	advance(sim, 0.75)
	var separation: float = rival.pos.distance_to(sim.player.pos)
	advance(sim, 3.5)
	check(separation > 340.0 and rival.pos.distance_to(sim.player.pos) < 315.0, "duelist recovers range after a dash")


func _sweep() -> void:
	var sim := make()
	var skiff: Dictionary = sim.actors[0]
	skiff.pos = sim.player.pos + Vector2(55, 0)
	skiff.rot = 0.0
	sim.player.vel = Vector2(250, 0)
	sim.try_fire(sim.player, Fit.stats(defs, sim.player).gun)
	sim.tick(0.05, {})
	check(skiff.hp == skiff.max_hp - 5, "a fast round cannot tunnel through the skiff")
	sim.damage_unit(skiff, 10, "agent:captain", "pulse", Vector2.LEFT)
	check(skiff.get("breach") == "AFT", "an aft breach stays on the struck armor")


func _penetration() -> void:
	var sim := make()
	var target: Dictionary = sim.actors[0]
	target.max_hp = 200.
	target.hp = 161.
	target.rot = 0.
	target.pos = sim.player.pos + Vector2(140, 0)
	var captain: String = sim.player.agent_id
	sim.salvo.attack(sim, {"attack": "arc", "charge": 1., "target": target.pos}, {})
	check(SectorSim.primed(target) and target.get("breach") == "AFT", "charged Arc opens the struck plate and primes the reactor")
	target.screen = 6.
	target.max_screen = 6.
	var hp := float(target.hp)
	sim.damage_unit(target, 10., captain, "seeker", Vector2.LEFT)
	check(target.hp == hp and target.screen == 0. and SectorSim.primed(target), "exact screen break shields the combo")
	check(sim.impacts.back().report == "SCREEN DOWN", "screen loss is distinct from hull loss")
	sim.damage_unit(target, 10., captain, "broadside", Vector2.LEFT)
	check(is_equal_approx(hp - target.hp, 22.) and not SectorSim.primed(target) and target.ion > 0., "weak side adds 20 percent plus one discharge, stun remains")
	check(sim.impacts.back().report == "DISCHARGE" and sim.blasts.back().style == "discharge", "discharge feedback follows the bonus hit")
	var copy := SectorSim.new(defs)
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	target = copy.actors[0]
	hp = target.hp
	copy.damage_unit(target, 10., captain, "seeker", Vector2.LEFT)
	check(is_equal_approx(hp - target.hp, 12.), "no repeat discharge on the next missile after reload")
	target.rot = PI
	copy.damage_unit(target, 10., captain, "seeker", Vector2.LEFT)
	check(is_equal_approx(hp - target.hp, 22.), "turning the weak side away protects the hull")
	target.screen = 3.
	target.primed = true
	target.ion = 0.
	copy.damage_unit(target, 10., captain, "seeker", Vector2.RIGHT)
	check(is_equal_approx(hp - target.hp, 28.), "only overflow gains breach damage, expired ion cannot detonate")
	copy.damage_unit(target, -100., captain, "seeker", Vector2.RIGHT)
	check(is_equal_approx(hp - target.hp, 28.), "invalid damage cannot heal a breached hull")
	copy.age_effects(3.)
	check(copy.impacts.is_empty() and copy.blasts.is_empty(), "hit reports expire")


func _feedback() -> void:
	var sound := preload("res://audio/tones.gd")
	var right := sound.placement(Vector2(120,0),Vector3.RIGHT,1.)
	var reverse := sound.placement(Vector2(120,0),Vector3.LEFT,1.)
	var far := sound.placement(Vector2(850,0),Vector3.RIGHT,1.)
	check(right.x > 0. and reverse.x == -right.x and right.y == reverse.y and far.y < right.y,
		"camera reverses pan without changing distance attenuation")
	for kind in ["rocket","flak","ricochet"]:
		var sample: AudioStreamOggVorbis = load("res://audio/%s.ogg" % kind)
		check(sample != null and not sample.loop and sample.get_length() > .6,kind+" is a playable one-shot")
	var sim := make()
	var ship := sim._blank_ship("anvil","Test","agent:red_keel:0","npc","red_keel")
	ship.pos = sim.player.pos + Vector2(250,0)
	ship.rot = PI/2.
	ship.plating = "Bulwark"
	ship.pin = "Sensors"
	ship.ai = {"duel":true}
	ship.vel = Vector2(18,7)
	ship.screen = 0.
	sim.sfx_queue.clear()
	sim.damage_unit(ship,9.,sim.player.agent_id,"pulse",Vector2.DOWN)
	var mark: Dictionary = sim.impacts.back()
	check(mark.stopped and mark.contact.y > ship.pos.y and mark.outgoing.y > .99,
		"bow ricochet starts on the rotated facing and reflects outward")
	check(sim.sfx_queue.size() == 1 and sim.sfx_queue[0].kind == "ricochet","one armor sound per stopped shot")
	sim.damage_unit(ship,32.,sim.player.agent_id,"arc",Vector2.LEFT)
	mark = sim.impacts.back()
	check(not mark.stopped and mark.contact.x < ship.pos.x and sim.sfx_queue.back().kind == "hit",
		"penetration sounds distinct and strikes the incoming side")
	sim._note_blast(ship)
	check(sim.blasts.back().drift == ship.vel and sim.blasts.back().rot == ship.rot,"ejecta inherits ship motion")
	sim.age_effects(4.)
	check(sim.impacts.is_empty() and sim.blasts.is_empty(),"effects expire")
	var inbound := sim.salvo.launch_seeker(sim,ship,"keel",{"kind":"torpedo"})
	inbound.pos = sim.player.pos + Vector2(230,0)
	inbound.vel = Vector2(-175,0)
	inbound.rot = PI
	sim.player.vel = Vector2(10,0)
	var friendly := sim.salvo.launch_seeker(sim,sim.player,"",{})
	friendly.team = "pilot"
	var track := sim.salvo.approach(sim.player)
	check(track.count == 1 and track.distance == 230. and track.closing == 185.,
		"approach uses relative speed and ignores allied launches")
	friendly.dead = true
	sim.player.vel.x = -200.
	check(sim.salvo.approach(sim.player).closing == -25.,"opening gap reverses the warning")
	for i in 16:
		sim.salvo.step(sim,.016)
	inbound.dead = true
	sim.salvo.step(sim,.01)
	check(sim.salvo.approach(sim.player).is_empty() and sim.salvo.wakes.size() == 1,
		"interception stops tracking but leaves a fading trail")
	sim.salvo.cool(.55)
	check(sim.salvo.wakes.is_empty(),"exhaust fades after interception")
	sim._note_blast(ship)
	sim.sfx_queue.clear()
	sim.age_effects(.55)
	check(sim.sfx_queue.is_empty(),"secondary blast waits for the second flash")
	sim.age_effects(.02)
	sim.age_effects(.1)
	check(sim.sfx_queue.size() == 1 and sim.sfx_queue[0].kind == "magazine","single magazine cue")
