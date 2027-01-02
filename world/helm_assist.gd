class_name HelmAssist
extends RefCounted

## Flight computer for the mothership: brake, cruise drive, autopilot, bow
## tracking and the power bus. A neutral helm multiplies everything by one, so
## a captain who never touches these flies the hull the yard drew.
const POWER := {
	"balanced": {"guns": 1.0, "drives": 1.0, "screens": 1.0},
	"guns": {"guns": 1.4, "drives": 0.85, "screens": 0.7},
	"drives": {"guns": 0.8, "drives": 1.28, "screens": 0.7},
	"screens": {"guns": 0.8, "drives": 0.88, "screens": 1.7},
}
const CRUISE_SPEED := 3.2
const CRUISE_CLEAR := 1300.0
const SPOOL := 1.6
const STAND_OFF := 170.0


static func fresh() -> Dictionary:
	return {"power": "balanced", "cruise": false, "spool": 0.0, "track": false, "braking": false, "course": {}}


static func rate(sim, bus: String) -> float:
	var rate_now := float(POWER.get(str(sim.helm.get("power", "balanced")), POWER.balanced)[bus])
	if bus == "guns" and sim.gauntlet.get("surge", 0.) > 0.:
		rate_now *= Gauntlet.SURGE_RATE
	return rate_now


## Turn one-shot helm orders into state. Continuous keys stay in the command.
static func take(sim, cmd: Dictionary) -> void:
	var helm: Dictionary = sim.helm
	if cmd.has("power") and POWER.has(str(cmd.power)):
		var bias := str(cmd.power)
		if str(helm.power) != bias:
			helm.power = bias
			sim.say("Reactor bus: %s." % ("even split" if bias == "balanced" else "%s first" % bias))
			sim.sfx("ui")
	if bool(cmd.get("track_toggle", false)):
		helm.track = not bool(helm.track)
		sim.say("Bow tracks the lock." if helm.track else "Bow is free.")
		sim.sfx("ui")
	if bool(cmd.get("cruise_toggle", false)):
		if bool(helm.cruise):
			drop_cruise(sim, "Cruise drive down.")
		else:
			engage_cruise(sim)
	if bool(cmd.get("course_toggle", false)):
		if helm.course.is_empty():
			set_course(sim)
		else:
			clear_course(sim, "Course cleared. The helm is yours.")


static func threat(sim) -> bool:
	return sim.nearest_hostile(sim.player.pos, CRUISE_CLEAR) != null


static func engage_cruise(sim) -> bool:
	if threat(sim):
		sim.say("Cruise will not spool with a hostile inside %d m." % int(CRUISE_CLEAR))
		return false
	if float(sim.player.get("hurt_cd", 0.0)) > 0.0:
		return false
	sim.helm.cruise = true
	sim.say("Cruise drive spooling.")
	sim.sfx("cruise")
	return true


static func drop_cruise(sim, line: String) -> void:
	if not bool(sim.helm.cruise):
		return
	sim.helm.cruise = false
	sim.say(line)


static func set_course(sim) -> bool:
	var mark: Dictionary = sim.focus
	if mark.is_empty() and sim.beacon.has("pos"):
		mark = {"kind": "beacon", "id": "beacon", "name": str(sim.beacon.get("name", "the mark")), "pos": sim.beacon.pos, "radius": 0.0}
	if mark.is_empty() or str(mark.get("kind", "")) == "keel":
		sim.say("Pick something first. Left-click a contact, then set the course.")
		return false
	sim.helm.course = {
		"kind": str(mark.kind), "id": str(mark.id), "name": str(mark.name),
		"pos": mark.pos, "radius": float(mark.get("radius", 0.0)),
	}
	sim.say("Course laid for %s, %d m. Any helm key takes her back." % [mark.name, int(sim.player.pos.distance_to(mark.pos))])
	sim.sfx("ui")
	return true


static func clear_course(sim, line: String) -> void:
	if sim.helm.course.is_empty():
		return
	sim.helm.course = {}
	sim.say(line)


## Rewrites the frame's rotation, thrust and brake where a computer has the helm.
static func fly(sim, cmd: Dictionary, stats: Dictionary, dt: float) -> Dictionary:
	var helm: Dictionary = sim.helm
	var ship: Dictionary = sim.player
	var out := cmd
	var hands := absf(float(cmd.get("rot", 0.0))) > 0.05 or absf(float(cmd.get("strafe", 0.0))) > 0.05 \
			or float(cmd.get("thrust", 0.0)) > 0.0 or float(cmd.get("retro", 0.0)) > 0.0 or float(cmd.get("brake", 0.0)) > 0.0
	if not helm.course.is_empty():
		if hands:
			clear_course(sim, "You have the helm.")
		else:
			out = _pilot(sim, cmd, stats)
	elif bool(helm.track) and absf(float(cmd.get("rot", 0.0))) < 0.05 and str(sim.focus.get("kind", "")) == "actor":
		out = cmd.duplicate()
		var lead := lead_point(ship, sim.focus, stats.gun)
		out.rot = _bow(ship, lead if lead.is_finite() else sim.focus.pos, stats, dt)
	if bool(helm.cruise):
		if float(out.get("retro", 0.0)) > 0.0 or float(out.get("brake", 0.0)) > 0.0:
			drop_cruise(sim, "Cruise drive down.")
		elif bool(cmd.get("fire", false)) or cmd.has("attack") or float(ship.get("hurt_cd", 0.0)) > 0.0 or threat(sim):
			drop_cruise(sim, "Cruise dropped. Contact.")
	helm.spool = move_toward(float(helm.spool), 1.0 if bool(helm.cruise) else 0.0, dt / (SPOOL if bool(helm.cruise) else 0.7))
	helm.braking = float(out.get("brake", 0.0)) > 0.0
	return out


static func vmax_scale(sim) -> float:
	return rate(sim, "drives") * lerpf(1.0, CRUISE_SPEED, ease(float(sim.helm.spool), 1.6))


static func brake(ship: Dictionary, stats: Dictionary, dt: float) -> void:
	var speed: float = ship.vel.length()
	ship.vel = ship.vel.move_toward(Vector2.ZERO, (float(stats.accel) * 1.25 + speed * 0.9) * dt)


# A round starts at the muzzle and carries the firer's velocity. Solve
# |offset + relative_velocity * t| = muzzle + speed * t for the first
# forward crossing. INF means the round expires before reaching the mark.
static func intercept_time(offset: Vector2, relative: Vector2, muzzle: float, gun: Dictionary) -> float:
	var speed := float(gun.speed)
	var c := offset.length_squared() - muzzle * muzzle
	if c <= 0.0:
		return 0.0
	var a := speed * speed - relative.length_squared()
	var b := offset.dot(relative) - muzzle * speed
	var disc := b * b + a * c
	if disc < 0.0 or (a <= 0.0 and b >= 0.0):
		return INF
	# Rationalize the approaching branch to avoid subtracting near equals.
	var t := c / (sqrt(disc) - b) if b < 0.0 else (sqrt(disc) + b) / a
	return t if t <= float(gun.get("ttl", 1.1)) else INF


static func lead_point(ship: Dictionary, mark: Dictionary, gun: Dictionary) -> Vector2:
	var relative: Vector2 = mark.get("vel", Vector2.ZERO) - ship.vel
	var t := intercept_time(mark.pos - ship.pos, relative, ship.get("muzzle", 28.0), gun)
	return mark.pos + relative * t if is_finite(t) else Vector2.INF


static func _bow(ship: Dictionary, point: Vector2, stats: Dictionary, dt: float) -> float:
	var off := wrapf((point - ship.pos).angle() - float(ship.rot), -PI, PI)
	return clampf(off / maxf(0.0001, float(stats.turn) * maxf(dt, 0.016) * 3.0), -1.0, 1.0)


static func _pilot(sim, cmd: Dictionary, stats: Dictionary) -> Dictionary:
	var helm: Dictionary = sim.helm
	var ship: Dictionary = sim.player
	var course: Dictionary = helm.course
	if str(course.kind) != "beacon":
		var live: Dictionary = sim._live_mark(course)
		if live.is_empty():
			clear_course(sim, "The mark is gone. Course cleared.")
			return cmd
		course.pos = live.pos
	var out := cmd.duplicate()
	var stop := float(course.radius) + STAND_OFF
	var to: Vector2 = course.pos - ship.pos
	var left := to.length() - stop
	var speed: float = ship.vel.length()
	if left < 40.0:
		out.brake = 1.0
		if speed < 14.0:
			clear_course(sim, "On station at %s." % course.name)
			sim.sfx("scan_done")
		return out
	var way := _around(sim, course)
	var aim: Vector2 = way - ship.pos
	# Null the sideways drift by pointing a little against it.
	var wanted := aim.normalized() * maxf(speed, 120.0)
	var bow := aim.angle() + clampf(wrapf(wanted.angle() - (ship.vel + aim.normalized() * 60.0).angle(), -PI, PI), -0.35, 0.35)
	var off := wrapf(bow - float(ship.rot), -PI, PI)
	out.rot = clampf(off * 3.0, -1.0, 1.0)
	# The brake takes off nine tenths of the speed each second.
	var braking := speed * 1.05
	if left < braking:
		out.brake = 1.0
	elif absf(off) < 0.5:
		out.thrust = 1.0
	elif speed > 60.0 and absf(off) > 1.4:
		out.brake = 1.0
	if left > 2600.0 and not bool(helm.cruise) and absf(off) < 0.2 and not threat(sim) and float(ship.get("hurt_cd", 0.0)) <= 0.0:
		helm.cruise = true
		sim.sfx("cruise")
	elif bool(helm.cruise) and left < 1500.0:
		helm.cruise = false
	return out


## A tangent past any world or star that stands across the course.
static func _around(sim, course: Dictionary) -> Vector2:
	var from: Vector2 = sim.player.pos
	var goal: Vector2 = course.pos
	var bodies: Array = [{"pos": Vector2.ZERO, "radius": float(sim.defs.system.star.radius), "id": str(sim.defs.system.star.id)}]
	bodies.append_array(sim.planets)
	var best := goal
	var near := INF
	for body in bodies:
		if str(body.get("id", "")) == str(course.id):
			continue
		var clear: float = float(body.radius) * 1.12 + 190.0
		var there: Vector2 = body.pos
		if goal.distance_to(there) < clear:
			continue
		var close := Geometry2D.get_closest_point_to_segment(there, from, goal)
		var away: float = from.distance_to(there)
		if close.distance_to(there) >= clear or away >= near:
			continue
		near = away
		var side: Vector2 = close - there
		if side.length() < 1.0:
			side = (goal - from).orthogonal()
		best = there + side.normalized() * clear * 1.12
	return best


static func out(helm: Dictionary) -> Dictionary:
	return {"power": helm.power, "track": helm.track}


static func restore(raw) -> Dictionary:
	var helm := fresh()
	if typeof(raw) == TYPE_DICTIONARY:
		if POWER.has(str(raw.get("power", ""))):
			helm.power = str(raw.power)
		helm.track = bool(raw.get("track", false))
	return helm
