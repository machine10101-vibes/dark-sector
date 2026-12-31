class_name Raiders
extends RefCounted

## Flight and fire for the Red Keel's heavier hulls. Each has one tell the
## captain can answer: the reaver's keel gun charges along a fixed bow, the
## brood opens its cells before it launches, and mites only shoot nose-on.
const CLASSES := ["reaver", "mite", "brood"]
const LANCE_CHARGE := 1.7
const LANCE_REACH := 820.0
const LANCE_DAMAGE := 22.0
const CELL_TIME := 1.4


static func flies(actor: Dictionary) -> bool:
	return str(actor.class_id) in CLASSES


static func step(sim, actor: Dictionary, target: Dictionary, dt: float) -> void:
	match str(actor.class_id):
		"mite":
			_mite(sim, actor, target, dt)
		"reaver":
			_reaver(sim, actor, target, dt)
		"brood":
			_brood(sim, actor, target, dt)


static func spawn(sim, class_id: String, called: String, pos: Vector2, boss := false) -> Dictionary:
	var serial := int(sim.quest_flags.get("raider_serial", 0)) + 1
	sim.quest_flags["raider_serial"] = serial
	var actor: Dictionary = sim._blank_ship(class_id, called, "agent:red_keel:r%d" % serial, "npc", "red_keel")
	actor.pos = pos
	actor.home = pos
	actor.boss = boss
	actor.rot = (sim.player.pos - pos).angle()
	actor.fire_cd = 1.2
	actor.ai = {
		"phase": float(serial) * 1.9, "radius": 180.0, "enraged": true, "brief": true,
		"hand": 1.0 if serial % 2 == 0 else -1.0, "special": 3.5, "charge": 0.0,
	}
	return actor


## A raider that has lost its mark, or whose bus is ionised, just drifts.
static func drift(sim, actor: Dictionary, dt: float) -> void:
	actor.thrusting = false
	actor.ai.charge = 0.0
	sim._pose(actor, dt, 0.35, 0.0, false, false)
	actor.rot += 0.35 * dt
	actor.vel *= 1.0 - 0.35 * dt
	actor.pos += actor.vel * dt


static func _turn(sim, actor: Dictionary, heading: float, stats: Dictionary, dt: float) -> float:
	var off := wrapf(heading - float(actor.rot), -PI, PI)
	return sim._helm(actor, stats, off / (stats.turn * 0.24), dt)


static func _mite(sim, actor: Dictionary, target: Dictionary, dt: float) -> void:
	var stats := Fit.stats(sim.defs, actor)
	var gun: Dictionary = stats.gun
	# A mite snaps at whatever is closest, which gives the wing a job.
	var prey := target
	var close: float = actor.pos.distance_to(target.pos)
	for item in sim.craft:
		if str(item.state) in ["docked", "lost"]:
			continue
		var gap: float = actor.pos.distance_to(item.pos)
		if gap < close * 0.7:
			close = gap
			prey = item
	var offset: Vector2 = prey.pos - actor.pos
	var ai: Dictionary = actor.ai
	ai.leg_t = maxf(0.0, float(ai.get("leg_t", 0.0)) - dt)
	var speed := 270.0 + clampf(prey.vel.length() * 0.5, 0.0, 130.0)
	var heading := offset.angle()
	if float(ai.leg_t) > 0.0:
		heading = float(ai.leg_rot)
	else:
		var lead: Vector2 = offset + (prey.vel - actor.vel) * minf(offset.length() / float(gun.speed), 0.5)
		heading = lead.angle() + sin(sim.time * 2.6 + float(ai.phase)) * 0.16
		if offset.length() < float(gun.range) and absf(wrapf(lead.angle() - float(actor.rot), -PI, PI)) < 0.26:
			sim.try_fire(actor, gun)
		if offset.length() < 82.0:
			ai.leg_t = 0.9 + 0.12 * float(int(ai.phase) % 4)
			ai.hand = -float(ai.get("hand", 1.0))
			ai.leg_rot = offset.angle() + float(ai.hand) * 0.85
	var yaw := _turn(sim, actor, heading, stats, dt)
	actor.vel = actor.vel.move_toward(Vector2.from_angle(actor.rot) * speed, float(stats.accel) * dt)
	actor.thrusting = true
	sim._pose(actor, dt, yaw, 0.0, true, false)
	actor.pos += actor.vel * dt


static func _reaver(sim, actor: Dictionary, target: Dictionary, dt: float) -> void:
	var stats := Fit.stats(sim.defs, actor)
	var gun: Dictionary = stats.gun
	var ai: Dictionary = actor.ai
	var offset: Vector2 = target.pos - actor.pos
	var dist := offset.length()
	var facing := absf(wrapf(offset.angle() - float(actor.rot), -PI, PI))
	ai.special = maxf(0.0, float(ai.get("special", 3.0)) - dt)
	var charging := float(ai.get("charge", 0.0)) > 0.0
	if charging:
		ai.charge = float(ai.charge) + dt / LANCE_CHARGE
		if float(ai.charge) >= 1.0:
			ai.charge = 0.0
			ai.special = 7.5
			_lance(sim, actor)
	elif float(ai.special) <= 0.0 and dist < LANCE_REACH * 0.85 and facing < 0.2:
		ai.charge = 0.001
		sim.salvo.warn("KEEL GUN CHARGING  /  BREAK OFF", LANCE_CHARGE)
		sim.sfx("lance_charge")
	elif dist < float(gun.range) and facing < 0.3:
		sim.try_fire(actor, gun)
	# The bow is nearly locked while the gun charges. That is the opening.
	var lead: Vector2 = offset + (target.vel - actor.vel) * minf(dist / float(gun.speed), 0.5)
	if charging:
		stats.turn = 0.16
		actor.yaw_rate = clampf(actor.yaw_rate, -0.16, 0.16)
	var yaw := _turn(sim, actor, lead.angle(), stats, dt)
	var radial := offset.normalized()
	var close := clampf((dist - 390.0) * 1.1, -110.0, 210.0)
	var wanted: Vector2 = target.vel * 0.7 + radial * close + radial.orthogonal() * float(ai.hand) * 85.0
	if charging:
		wanted = target.vel * 0.3
	actor.vel = actor.vel.move_toward(wanted.limit_length(300.0), float(stats.accel) * dt)
	actor.thrusting = close > 10.0 and not charging
	sim._pose(actor, dt, yaw, float(ai.hand) * 0.6, actor.thrusting, close < -10.0)
	actor.pos += actor.vel * dt


static func _lance(sim, actor: Dictionary) -> void:
	var bow := Vector2.from_angle(float(actor.rot))
	var from: Vector2 = actor.pos + bow * 46.0
	var to: Vector2 = from + bow * LANCE_REACH
	var prey := {}
	var first := INF
	var bodies: Array = sim.craft.filter(func(item): return str(item.state) not in ["docked", "lost"])
	if bool(sim.player.alive):
		bodies.append(sim.player)
	for unit in bodies:
		var radius := float(unit.radius) + 5.0 if unit.has("state") else float(Fit.stats(sim.defs, unit).hit_radius) + 5.0
		var t := Geometry2D.segment_intersects_circle(from, to, unit.pos, radius)
		if t >= 0.0 and t < first:
			first = t
			prey = unit
	if not prey.is_empty():
		to = from.lerp(to, first)
	sim.salvo.show_beam(from, to, actor)
	actor.flash = 1.0
	actor.recoil = 1.0
	sim.sfx("lance_fire")
	if prey.is_empty():
		return
	if is_same(prey, sim.player) and sim.salvo.intercept(sim, actor.pos - prey.pos, false):
		return
	sim.damage_unit(prey, LANCE_DAMAGE, str(actor.agent_id), "keelgun", actor.pos - prey.pos)
	sim._note_blast({"pos": to, "team": "captain"}, 0.4, "arc")


static func _brood(sim, actor: Dictionary, target: Dictionary, dt: float) -> void:
	var stats := Fit.stats(sim.defs, actor)
	var gun: Dictionary = stats.gun
	var ai: Dictionary = actor.ai
	var offset: Vector2 = target.pos - actor.pos
	var dist := offset.length()
	ai.special = maxf(0.0, float(ai.get("special", 3.0)) - dt)
	ai.tubes = maxf(0.0, float(ai.get("tubes", 6.0)) - dt)
	if float(ai.get("charge", 0.0)) > 0.0:
		ai.charge = float(ai.charge) + dt / CELL_TIME
		if float(ai.charge) >= 1.0:
			ai.charge = 0.0
			ai.special = 15.0
			# Count this tick's pending arrivals as well as live mites.
			var seats := clampi(6-_mites(sim),0,3)
			for i in seats:
				var side := 1.0 if i % 2 == 0 else -1.0
				var beam: Vector2 = Vector2.from_angle(float(actor.rot)).orthogonal() * side
				var mite := spawn(sim, "mite", "Mite", actor.pos + beam * 36.0 + Vector2.from_angle(float(actor.rot)) * (float(i) - 1.0) * 22.0)
				mite.vel = actor.vel + beam * 150.0
				mite.rot = beam.angle()
				if bool(ai.get("hunt", false)):
					mite.ai.hunt = true
				sim.arrivals.append(mite)
			if seats>0:
				sim.sfx("launch")
	elif float(ai.special) <= 0.0 and dist < 1300.0 and _mites(sim) < 6:
		ai.charge = 0.001
		sim.salvo.warn("LAUNCH CELLS OPENING", CELL_TIME)
	if float(ai.tubes) <= 0.0 and dist < 1000.0:
		ai.tubes = 10.0
		for i in 3:
			sim.salvo.launch_seeker(sim, actor, "keel", {"damage": 6.0, "speed": 300.0, "turn": 1.7, "ttl": 5.0, "fan": (float(i) - 1.0) * 0.8})
		sim.salvo.warn("SEEKERS INBOUND  /  FLAK OR AEGIS", 1.8)
		sim.sfx("incoming")
	if dist < float(gun.range):
		var lead: Vector2 = offset + (target.vel - actor.vel) * minf(dist / float(gun.speed), 0.6)
		sim.try_fire(actor, gun, lead.normalized())
	# A barge fights beam-on, keeping its long flank to the captain.
	var yaw := _turn(sim, actor, offset.angle() + 1.15 * float(ai.hand), stats, dt)
	var radial := offset.normalized()
	var wanted: Vector2 = target.vel * 0.5 + radial * clampf((dist - 540.0) * 0.6, -60.0, 170.0) + radial.orthogonal() * float(ai.hand) * -36.0
	actor.vel = actor.vel.move_toward(wanted.limit_length(230.0), float(stats.accel) * dt)
	actor.thrusting = true
	sim._pose(actor, dt, yaw, 0.0, true, false)
	actor.pos += actor.vel * dt


static func _mites(sim) -> int:
	var count := 0
	for actor in sim.actors+sim.arrivals:
		if str(actor.class_id) == "mite" and bool(actor.alive):
			count += 1
	return count


## Drones leave no wreck to strip, so their husks can leave the actor list.
static func sweep(sim) -> void:
	var kept: Array = []
	for actor in sim.actors:
		if bool(actor.alive) or not bool(actor.ai.get("brief", false)):
			kept.append(actor)
	if kept.size() != sim.actors.size():
		sim.actors = kept
