class_name Salvo
extends RefCounted

## Pattern points are fixed in world space on launch. The sight, the trails and
## the simulation all use the same impact order and clock.
const RANGE := 900.0
const RADIUS := 66.0
const STAGGER := 0.055
const FADE := 0.55
const SPLASH := 40.0
const SHIELD_TIME := 2.2
const PERFECT_WINDOW := 0.35
const PERFECT_REFUND := 1.5
const SEEKER_RANGE := RANGE * 1.25
const BOOST_TIME := 0.65
const COOLDOWN := {
	"broadside": 5.0, "starfall": 6.5, "arc": 3.0, "aegis": 8.0, "boost": 4.5,
	"seeker": 8.0, "flak": 2.4,
}
const FLAK_RANGE := 390.0
const FLAK_ARC := 0.44
const LOCK_SLOP := 320.0
const ION_TIME := 2.2
const ION_CHARGE := 0.95
const ARC_SWEEP := 10.0

var active: Array = []
## Homing rounds in flight. Unlike a volley these are bodies: they can be led,
## outrun, or shot down.
var seekers: Array = []
# Cosmetic residue only. Never participates in lock, flak or persisted rounds.
const WAKE_LIFE := .52
var wakes: Array = []
var remaining: Dictionary = {"pivot": 0.0}
var shield := 0.0
var perfect_block := false
var block_flash := 0.0
var block_angle := 0.0
var boost := 0.0
# Per-fight total for the practice debrief.
var flak_kills := 0
var pair_launched := false
var arc_kills := 0
var notice := ""
var notice_time := 0.0
var _boost_dir := Vector2.ZERO
# Shared by the whole pack: simultaneous attackers cannot stack warnings.
var _enemy_cd := 1.8


func _init() -> void:
	for kind in COOLDOWN:
		remaining[kind] = 0.0


static func pattern(kind: String, origin: Vector2, target: Vector2) -> Array:
	var points: Array = []
	var axis := origin.direction_to(target)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	match kind:
		"broadside":
			for i in 6:
				points.append(target + axis.orthogonal() * (i - 2.5) * 38.0)
		"starfall":
			points.append(target)
			for i in 5:
				points.append(target + axis.rotated(i * TAU / 5.0) * RADIUS * 0.55)
	return points


# One world-space path for the missile nose, exhaust and mid-air detonation.
static func missile_curve(v: Dictionary, i: int) -> PackedVector3Array:
	var origin := Vector3(v.origin.x, 5., v.origin.y)
	var target := Vector3(v.target.x, 3., v.target.y)
	var hit := Vector3(v.points[i].x, 3., v.points[i].y)
	var direction: Vector2 = v.origin.direction_to(v.target)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	var starfall: bool = v.kind == "starfall"
	var side := Vector3(direction.y, 0., -direction.x)
	if starfall and side.z > 0:
		side = -side
	var reach := clampf(origin.distance_to(target), 100., 360.)
	var lane := float(i) / maxf(1, v.points.size() - 1) - .5
	var spread := (hit - target).dot(side)
	var bank := reach * (.24 if starfall else .48) + spread * .6
	var height := reach * (.42 if starfall else .25)
	if starfall:
		bank += reach * lane * .32
		height *= 1. - absf(lane) * .45
	var launch := origin + side * spread * .22 + Vector3(direction.x, 0., direction.y) * lane * 15.
	var climb := launch + side * bank + Vector3.UP * height
	var dive := hit + Vector3.UP * height * 1.15 + side * bank * (.35 if starfall else .12)
	return PackedVector3Array([launch, climb, dive, hit])


static func flight_time(kind: String, distance: float) -> float:
	match kind:
		"arc":
			return 0.18
		"starfall":
			return 0.95 + distance / 950.0
		_:
			return 0.65 + distance / 1100.0


func cool(dt: float, rates: Dictionary = {}) -> void:
	for i in range(wakes.size()-1,-1,-1):
		wakes[i].age += dt
		if wakes[i].age >= WAKE_LIFE:
			wakes.remove_at(i)
	for kind in COOLDOWN:
		var bus := "screens" if kind == "aegis" else ("drives" if kind == "boost" else "guns")
		remaining[kind] = maxf(0.0, float(remaining[kind]) - dt * float(rates.get(bus, 1.0)))
	_enemy_cd = maxf(0.0, _enemy_cd - dt)
	shield = maxf(0.0, shield - dt)
	block_flash = maxf(0.0, block_flash - dt * 2.5)
	boost = maxf(0.0, boost - dt)
	notice_time = maxf(0.0, notice_time - dt)
	if notice_time == 0.0:
		notice = ""


func maneuver(sim, cmd: Dictionary, forward: Vector2, dt: float, vmax: float) -> float:
	if cmd.get("aegis", false) and remaining.aegis <= 0.0:
		shield = SHIELD_TIME
		perfect_block = false
		remaining.aegis = COOLDOWN.aegis
		sim.sfx("aegis")
		_report({
			"kind": "aegis",
			"origin": Serde.vec_out(sim.player.pos),
			"target": Serde.vec_out(sim.player.pos + forward * 40.0),
		})
	if cmd.get("boost", false) and remaining.boost <= 0.0:
		var along := float(cmd.get("thrust", 0.0)) - float(cmd.get("retro", 0.0))
		var across := float(cmd.get("strafe", 0.0))
		_boost_dir = (forward * along + forward.orthogonal() * across).normalized()
		if _boost_dir.is_zero_approx():
			_boost_dir = forward
		boost = BOOST_TIME
		remaining.boost = COOLDOWN.boost
		sim.sfx("boost")
	if boost <= 0.0:
		return vmax
	# Impulse along the initial course, then ease the overspeed back down to
	# cruising speed. Keep the resulting velocity when the drive cuts out.
	var throttle := 0.4 + 0.6 * smoothstep(0.0, 0.22, BOOST_TIME - boost)
	sim.player.vel += _boost_dir * 1480.0 * throttle * minf(dt, boost)
	return vmax + 265.0 * smoothstep(0.0, 0.36, boost)


func attack(sim, cmd: Dictionary, gun: Dictionary) -> void:
	var kind := str(cmd.attack)
	var player: Dictionary = sim.player
	var target: Vector2 = cmd.target
	var offset: Vector2 = target - player.pos
	if kind == "pivot":
		if not offset.is_zero_approx():
			sim.try_fire(player, gun, offset.normalized())
		return
	if kind not in ["arc", "broadside", "starfall", "seeker", "flak"] or remaining[kind] > 0.0:
		return
	if kind == "seeker":
		_seek(sim, target)
		return
	if kind == "flak":
		if cmd.get("counter", false):
			offset = counter_direction(player)
		_flak(sim, offset)
		return
	if kind == "arc" and offset.is_zero_approx():
		return
	if offset.length() > RANGE:
		if notice != "INCOMING MISSILES":
			_notify("OUT OF RANGE", 0.75)
		return
	if not sim.captain_can_fire():
		return
	remaining[kind] = COOLDOWN[kind]
	player.fire_angle = offset.angle()
	player.flash = 0. if kind == "arc" else 1.
	player.recoil = 1.0
	Ownership.on_captain_shot(sim, player.pos)
	sim.sfx(kind)
	var volley := _launch(kind, player, target, false)
	if not sim.trial.is_empty():
		volley.pin = sim.actors[0].pin
	if kind == "arc":
		volley.charge = clampf(float(cmd.get("charge", 0.0)), 0.0, 1.0)
		_beam(sim, volley)
	_report({
		"kind": "salvo",
		"weapon": kind,
		"origin": Serde.vec_out(player.pos),
		"target": Serde.vec_out(target),
		"charge": float(cmd.get("charge", 0.0)),
	})


func _report(event: Dictionary) -> void:
	var tree := Engine.get_main_loop()
	if tree == null or not (tree is SceneTree):
		return
	var node = (tree as SceneTree).root.get_node_or_null("Online")
	if node != null and node.has_method("in_world") and node.in_world():
		node.report_world(event)


func play_remote(sim, payload: Dictionary) -> void:
	var weapon := str(payload.get("weapon", ""))
	if weapon not in ["arc", "broadside", "starfall", "seeker", "flak"]:
		return
	var origin := Serde.vec_in(payload.get("origin", []))
	var shooter := {
		"pos": origin,
		"agent_id": "pilot",
		"team": "pilot",
	}
	for actor in sim.actors:
		if str(actor.get("controller", "")) == "pilot" and actor.pos.distance_to(origin) < 80.0:
			actor.flash = 1.0
			actor.recoil = 1.0
			break
	var target := Serde.vec_in(payload.get("target", []))
	if weapon == "seeker":
		var prey = _quarry(sim, target, "pilot")
		if prey != null:
			for i in 4:
				launch_seeker(sim, shooter.merged({"rot": origin.direction_to(target).angle(), "vel": Vector2.ZERO}), str(prey.id), {"fan": (i - 1.5) * 0.55})
			sim.sfx(weapon)
		return
	if weapon == "flak":
		_burst_flak(sim, shooter, origin.direction_to(target))
		sim.sfx(weapon)
		return
	var volley := _launch(weapon, shooter, target, false)
	if weapon == "arc":
		volley.charge = clampf(float(payload.get("charge", 0.0)), 0.0, 1.0)
		_beam(sim, volley)
	sim.sfx(weapon)


func incoming(sim, actor: Dictionary) -> void:
	if _enemy_cd > 0.0:
		return
	_enemy_cd = 9.0
	if actor.has("plating"):
		pair_launched = true
		sim.sfx("torpedo", actor.pos)
		# Paired torpedoes fly separate curves. Blind the launcher or
		# time a flak cone after the pair converges.
		for side in [-1.,1.]:
			launch_seeker(sim,actor,"keel",{"kind":"torpedo","fan":side*.59,"speed":182.,"damage":10.})
		_notify("TWIN TORPEDOES   /   FLAK",1.05)
		sim.sfx("incoming")
		return
	var volley := _launch("starfall", actor, sim.player.pos, true)
	_notify("INCOMING MISSILES", volley.duration + 5 * STAGGER)
	sim.sfx("incoming")


func _launch(kind: String, shooter: Dictionary, target: Vector2, enemy: bool) -> Dictionary:
	var origin: Vector2 = shooter.pos
	var volley := {
		"kind": kind, "origin": origin, "target": target, "age": 0.0,
		"duration": flight_time(kind, origin.distance_to(target)),
		"points": pattern(kind, origin, target), "enemy": enemy,
		"agent_id": shooter.agent_id, "team": shooter.team,
	}
	active.append(volley)
	return volley


# Both the sight and discharge stop at the first hull. The preview only
# returns references, never consuming ammunition or damaging a contact.
func arc_path(sim, origin: Vector2, target: Vector2, team: String, charged: bool) -> Dictionary:
	var first := INF
	var hit: Dictionary = {}
	var swept := []
	if not origin.is_equal_approx(target):
		for actor in sim.actors + [sim.player]:
			if not actor.alive or actor.team == team:
				continue
			var radius := float(Fit.stats(sim.defs, actor).hit_radius) + 4.0
			var t := Geometry2D.segment_intersects_circle(origin, target, actor.pos, radius)
			if t >= 0.0 and t < first:
				hit = actor
				first = t
		if not hit.is_empty():
			target = origin.lerp(target, first)
		if charged and not origin.is_equal_approx(target):
			for item in seekers:
				if not _hostile_round(item, team):
					continue
				# Test the finite beam. A warhead just beyond the hit is occluded.
				var p := Geometry2D.get_closest_point_to_segment_uncapped(item.pos, origin, target)
				if (p - origin).dot(p - target) <= 0.0 and p.distance_squared_to(item.pos) <= ARC_SWEEP * ARC_SWEEP:
					swept.append(item)
	return {"hit": hit, "end": target, "swept": swept}


func _beam(sim, volley: Dictionary) -> void:
	var charged := float(volley.charge) >= ION_CHARGE
	var path := arc_path(sim, volley.origin, volley.target, volley.team, charged)
	var hit: Dictionary = path.hit
	volley.target = path.end
	for item in path.swept:
		item.dead = true
		sim._note_blast({"pos": item.pos, "team": item.team}, 0.3, "flak")
	if not path.swept.is_empty():
		if volley.team == "captain":
			arc_kills += path.swept.size()
		sim.sfx("intercept")
		if volley.team == "captain" and notice != "INCOMING MISSILES":
			_notify("ARC INTERCEPT   /   %d" % path.swept.size(), .9)
	if not hit.is_empty():
		volley.hit_id = hit.id
		volley.normal = (volley.target - hit.pos).angle() - float(hit.get("rot", 0.0))
		volley.radius = volley.target.distance_to(hit.pos)
		sim.damage_unit(hit, SectorSim.Penetration.arc_damage(volley.charge), volley.agent_id, "arc", volley.origin - hit.pos)
		# A full charge leaves the bus ringing: no drive, no guns.
		if charged and hit.get("controller") == "npc" and bool(hit.alive):
			hit.ion = ION_TIME
			hit.primed = true
			if notice != "INCOMING MISSILES":
				_notify("IONISED   /   BROADSIDE OR SEEKER", 1.1)
		sim._note_blast({"pos": volley.target, "team": hit.team}, 0.35, "arc")


func step(sim, dt: float) -> void:
	# Beams and close shots can finish ahead of earlier long shots.
	for index in range(active.size() - 1, -1, -1):
		var volley: Dictionary = active[index]
		var previous := float(volley.age)
		volley.age = previous + dt
		var last := float(volley.duration)
		for i in volley.points.size():
			last = float(volley.duration) + i * STAGGER
			if previous < last and volley.age >= last:
				_impact(sim, volley, volley.points[i])
		if volley.age >= last + FADE:
			active.remove_at(index)
	_step_seekers(sim, dt)


func warn(message: String, duration: float) -> void:
	_notify(message, duration)


## An enemy keel gun borrows the arc's light. Its damage is already settled.
func show_beam(from: Vector2, to: Vector2, shooter: Dictionary) -> void:
	active.append({
		"kind": "arc", "origin": from, "target": to, "age": 0.0, "duration": flight_time("arc", 0.0),
		"points": [], "enemy": true, "agent_id": shooter.agent_id, "team": shooter.team, "keelgun": true,
	})


func _quarry(sim, near: Vector2, team: String):
	var best = null
	var close := LOCK_SLOP
	for actor in sim.actors:
		if not bool(actor.alive) or str(actor.team) == team:
			continue
		var gap := near.distance_to(actor.pos)
		if gap < close:
			close = gap
			best = actor
	return best


# Use the same contact and launch range for preview and firing.
func seeker_target(sim, target: Vector2):
	# A contact under the sight beats the standing lock.
	var prey = _quarry(sim, target, "captain")
	if prey == null and str(sim.focus.get("kind", "")) == "actor":
		for actor in sim.actors:
			if str(actor.id) == str(sim.focus.id) and bool(actor.alive):
				prey = actor
	return prey if prey != null and sim.player.pos.distance_to(prey.pos) <= SEEKER_RANGE else null


func _seek(sim, target: Vector2) -> void:
	var prey = seeker_target(sim, target)
	if prey == null:
		if notice != "INCOMING MISSILES":
			_notify("NO LOCK", 0.75)
		return
	if not sim.captain_can_fire():
		return
	remaining.seeker = COOLDOWN.seeker
	sim.player.flash = 1.0
	sim.player.recoil = 1.0
	Ownership.on_captain_shot(sim, sim.player.pos)
	for i in 4:
		var round_ := launch_seeker(sim, sim.player, str(prey.id), {"fan": (i - 1.5) * 0.62})
		if prey.has("pin"):
			round_.pin = prey.pin
	sim.sfx("seeker")
	_report({
		"kind": "salvo", "weapon": "seeker",
		"origin": Serde.vec_out(sim.player.pos), "target": Serde.vec_out(prey.pos), "charge": 0.0,
	})


func launch_seeker(_sim, shooter: Dictionary, target_id: String, spec: Dictionary) -> Dictionary:
	var rot := float(shooter.get("rot", 0.0)) + float(spec.get("fan", 0.0))
	var round_ := {
		"kind": str(spec.get("kind", "seeker")),
		"pos": shooter.pos + Vector2.from_angle(rot) * 24.0,
		"vel": shooter.get("vel", Vector2.ZERO) + Vector2.from_angle(rot) * 130.0,
		"rot": rot, "age": 0.0, "ttl": float(spec.get("ttl", 3.6)),
		"speed": float(spec.get("speed", 430.0)), "turn": float(spec.get("turn", 3.3)),
		"damage": float(spec.get("damage", 9.0)),
		"target": target_id, "team": shooter.team, "agent_id": shooter.agent_id,
	}
	seekers.append(round_)
	return round_


# Relative closing speed is positive only while the gap is shrinking.
# A retreating round still makes sound but must not start a countdown.
func approach(ship: Dictionary) -> Dictionary:
	var closest := INF
	var track := {}
	var count := 0
	for item in seekers:
		if not _hostile_round(item,ship.team):
			continue
		count += 1
		var gap: Vector2 = item.pos - ship.pos
		var distance := gap.length()
		if distance >= closest:
			continue
		closest = distance
		var closing: float = (ship.vel-item.vel).dot(gap.normalized())
		track = {"gap":gap,"distance":distance,"closing":closing,
			"age":float(item.age),"kind":item.kind}
	if count > 0:
		track.count = count
	return track


func _release_wake(item: Dictionary) -> void:
	var path: Array = item.get("trail",[])
	if path.size() < 2:
		return
	if wakes.size() >= 16:
		wakes.pop_front()
	wakes.append({"path":path,"age":0.,"team":item.team,"kind":item.kind,"end":item.pos})


func _step_seekers(sim, dt: float) -> void:
	var kept: Array = []
	for item in seekers:
		if bool(item.get("dead", false)):
			_release_wake(item)
			continue
		item.age = float(item.age) + dt
		if float(item.age) >= float(item.ttl):
			_release_wake(item)
			sim._note_blast({"pos": item.pos, "team": item.team}, 0.3, "flak")
			continue
		var prey = _prey(sim, item)
		if prey != null:
			var gap: Vector2 = prey.pos - item.pos
			var lead: Vector2 = gap + (prey.vel - item.vel) * clampf(gap.length() / maxf(80.0, float(item.speed)), 0.0, 0.9) * 0.7
			var off := wrapf(lead.angle() - float(item.rot), -PI, PI)
			# Tubes eject across the beam; the motor lights a moment later.
			var bite := float(item.turn) * smoothstep(0.1, 0.45, float(item.age))
			item.rot = float(item.rot) + clampf(off, -bite * dt, bite * dt)
		var pace := lerpf(130.0, float(item.speed), smoothstep(0.08, 0.6, float(item.age)))
		item.vel = item.vel.lerp(Vector2.from_angle(float(item.rot)) * pace, 1.0 - exp(-7.0 * dt))
		var from: Vector2 = item.pos
		item.pos += item.vel * dt
		# The wake is part of the round, so a paused frame keeps it.
		var trail: Array = item.get_or_add("trail", [])
		# Sample in metres, with a cap on catch-up work for long frames.
		if item.age >= .08:
			var nozzle: Vector2 = item.pos - Vector2.from_angle(item.rot) * (7. if item.kind == "torpedo" else 4.69)
			if trail.is_empty():
				trail.append(nozzle)
			var span: Vector2 = nozzle - trail.back()
			var steps := mini(20, floori(span.length() / 8.))
			var step := span.normalized() * 8.
			for j in steps:
				trail.append(trail.back() + step)
				if trail.size() > 20:
					trail.pop_front()
		if prey != null and _touch(sim, item, from, prey):
			_release_wake(item)
			continue
		kept.append(item)
	seekers = kept


func _prey(sim, item: Dictionary):
	if str(item.target) == "keel":
		return sim.player if bool(sim.player.alive) else null
	for actor in sim.actors:
		if str(actor.id) == str(item.target) and bool(actor.alive):
			return actor
	var next = _quarry(sim, item.pos, str(item.team))
	if next != null:
		item.target = str(next.id)
	return next


func _touch(sim, item: Dictionary, from: Vector2, prey: Dictionary) -> bool:
	var radius := float(Fit.stats(sim.defs, prey).hit_radius) + 7.0
	var near := Geometry2D.get_closest_point_to_segment(prey.pos, from, item.pos)
	if near.distance_to(prey.pos) > radius:
		return false
	if is_same(prey, sim.player) and intercept(sim, item.pos - prey.pos, true):
		return true
	sim.damage_unit(prey, float(item.damage), str(item.agent_id), str(item.kind), -item.vel, item.get("pin",""))
	var point := near
	if not sim.impacts.is_empty():
		var impact: Dictionary = sim.impacts.back()
		if impact.unit == prey.id and impact.age == 0.:
			point = impact.contact
	sim._note_blast({"pos":point, "team":prey.team}, .55 if item.kind == "torpedo" else .4, item.kind)
	return true


func nearest_seeker(from: Vector2, reach: float, friend: String) -> Dictionary:
	var best := {}
	for item in seekers:
		if str(item.team) == friend or bool(item.get("dead", false)):
			continue
		var gap := from.distance_to(item.pos)
		if gap < reach:
			reach = gap
			best = item
	return best


func shoot_down(sim, item: Dictionary, from: Vector2) -> void:
	item.dead = true
	_tracer_line(sim, from, item.pos)
	sim._note_blast({"pos": item.pos, "team": item.team}, 0.3, "flak")
	sim.sfx("intercept")


## Knock one warhead out of a volley on its last half second.
func thin(sim, from: Vector2, reach: float) -> bool:
	for volley in active:
		if not bool(volley.enemy) or volley.points.is_empty():
			continue
		var left := float(volley.duration) - float(volley.age)
		if left > 0.55 or left < 0.0:
			continue
		var point: Vector2 = volley.points.back()
		if from.distance_to(point) > reach:
			continue
		volley.points.pop_back()
		var high: Vector2 = point + point.direction_to(volley.origin) * 70.0
		_tracer_line(sim, from, high)
		sim._note_blast({"pos": high, "team": "red_keel"}, 0.3, "flak")
		return true
	return false


func _tracer_line(sim, from: Vector2, to: Vector2) -> void:
	active.append({
		"kind": "tracer", "origin": from, "target": to, "age": 0.0, "duration": 0.12,
		"points": [], "enemy": false, "agent_id": sim.player.agent_id, "team": "captain",
	})


# Points resolve in launch order. At the exact instant of impact the
# corresponding warhead is already spent and cannot be intercepted.
static func pending(volley: Dictionary) -> int:
	var count: int = volley.points.size()
	for i in count:
		if volley.age < volley.duration + STAGGER * i:
			return count - i
	return 0


func next_volley() -> Dictionary:
	var first := INF
	var warning := {}
	for volley in active:
		if not volley.enemy or volley.points.is_empty():
			continue
		var count := pending(volley)
		if count == 0:
			continue
		var eta: float = volley.duration + (volley.points.size() - count) * STAGGER - volley.age
		if eta < first:
			first = eta
			warning = {"eta": eta, "count": count, "duration": volley.duration, "origin": volley.origin}
	return warning


static func _hostile_round(item: Dictionary, team: String) -> bool:
	if item.get("dead", false) or item.team == team:
		return false
	return not (team in ["captain", "pilot"] and item.team in ["captain", "pilot"])


# Incoming salvos are area attacks. Counter them on the launch bearing.
# Homing rounds are physical targets and must be inside the gun's reach.
func flak_targets(shooter: Dictionary, dir: Vector2) -> Dictionary:
	var result := {"rounds": [], "volleys": [], "count": 0}
	if dir.is_zero_approx():
		return result
	var from: Vector2 = shooter.pos
	for item in seekers:
		if _hostile_round(item, shooter.team) and _in_cone(from, dir, item.pos, 14.):
			result.rounds.append(item)
			result.count += 1
	if shooter.team == "captain":
		for volley in active:
			if not volley.enemy or volley.points.is_empty():
				continue
			var count := pending(volley)
			if count > 0 and dir.dot(from.direction_to(volley.origin)) > cos(FLAK_ARC):
				result.volleys.append(volley)
				result.count += count
	return result


# Second press only. Prefer the next incoming salvo, then the nearest
# hostile seeker. Never spend a cooldown on empty space.
func counter_direction(ship: Dictionary) -> Vector2:
	var warning := next_volley()
	var from: Vector2 = ship.pos
	if not warning.is_empty() and from != warning.origin:
		return from.direction_to(warning.origin)
	var best := Vector2.ZERO
	var reach := FLAK_RANGE + 14.
	var nearby: Array[Vector2] = []
	for item in seekers:
		if not _hostile_round(item, ship.team):
			continue
		var distance := from.distance_to(item.pos)
		if distance > .001 and distance <= FLAK_RANGE + 14.:
			nearby.append(item.pos)
			if distance <= reach:
				best = from.direction_to(item.pos)
				reach = distance
	# Protect against the closest round first. Sweep the cone across the
	# other round edges, retaining that first contact even across +/- PI.
	if nearby.size() < 2:
		return best
	var chosen := best
	var covered := 0
	for point in nearby:
		var dir := from.direction_to(point)
		var arc := FLAK_ARC + atan2(14.,maxf(1.,from.distance_to(point))) - .0001
		for offset in [0., -arc, arc]:
			var candidate := dir.rotated(offset)
			if not _in_cone(from,candidate,from + best*reach,14.):
				continue
			var count := 0
			for other in nearby:
				if _in_cone(from,candidate,other,14.):
					count += 1
			if count > covered or (count == covered and candidate.dot(best) > chosen.dot(best)):
				covered = count
				chosen = candidate
	return chosen


static func flak_damage(distance: float, max_hp: float) -> float:
	return (17. if max_hp < 30. else 5.) * clampf(1. - .45 * distance / FLAK_RANGE,0.,1.)


func _flak(sim, offset: Vector2) -> void:
	if offset.is_zero_approx() or not sim.captain_can_fire():
		return
	remaining.flak = COOLDOWN.flak
	sim.player.fire_angle = offset.angle()
	sim.player.flash = 1.0
	Ownership.on_captain_shot(sim, sim.player.pos)
	_burst_flak(sim, sim.player, offset.normalized())
	sim.sfx("flak")
	_report({
		"kind": "salvo", "weapon": "flak",
		"origin": Serde.vec_out(sim.player.pos), "target": Serde.vec_out(sim.player.pos + offset.normalized() * FLAK_RANGE), "charge": 0.0,
	})


## A cone of airbursts. It clears missiles and drones and only scuffs a hull.
func _burst_flak(sim, shooter: Dictionary, dir: Vector2) -> void:
	var from: Vector2 = shooter.pos
	active.append({
		"kind": "flak", "origin": from, "target": from + dir * FLAK_RANGE, "age": 0.0, "duration": 0.3,
		"points": [], "enemy": false, "agent_id": shooter.agent_id, "team": shooter.team,
	})
	var hits := flak_targets(shooter, dir)
	for item in hits.rounds:
		item.dead = true
		sim._note_blast({"pos": item.pos, "team": item.team}, .3, "flak")
	for volley in hits.volleys:
		for i in range(volley.points.size() - pending(volley), volley.points.size()):
			var curve := missile_curve(volley, i)
			var t := clampf((volley.age - i * STAGGER) / volley.duration, 0., 1.)
			var p := curve[0].bezier_interpolate(curve[1], curve[2], curve[3], t)
			sim._note_blast({"pos": Vector2(p.x, p.z), "team": volley.team, "altitude": p.y}, .22, "flak")
		volley.points.clear()
		volley.age = float(volley.duration) + FADE
	if hits.count > 0 and shooter.team == "captain":
		flak_kills += hits.count
		_notify("%d SHOT DOWN" % hits.count, 1.0)
	for unit in sim.actors:
		if not bool(unit.alive) or str(unit.team) == str(shooter.team):
			continue
		if not _in_cone(from, dir, unit.pos, float(Fit.stats(sim.defs, unit).hit_radius)):
			continue
		sim.damage_unit(unit, flak_damage(from.distance_to(unit.pos),unit.max_hp), str(shooter.agent_id), "flak", from - unit.pos)


static func _in_cone(from: Vector2, dir: Vector2, at: Vector2, radius: float) -> bool:
	var gap := at - from
	var dist := gap.length()
	if dist > FLAK_RANGE + radius:
		return false
	return absf(wrapf(gap.angle() - dir.angle(), -PI, PI)) < FLAK_ARC + atan2(radius, maxf(1.0, dist))


func _impact(sim, volley: Dictionary, point: Vector2) -> void:
	var damage := 17.0 if volley.kind == "broadside" else 11.0
	var targets: Array = sim.actors
	if volley.enemy:
		targets = [sim.player]
		damage = 3.5
	for unit in targets:
		if not unit.alive or unit.team == volley.team:
			continue
		var radius := float(Fit.stats(sim.defs, unit).hit_radius)
		var distance := maxf(0.0, point.distance_to(unit.pos) - radius)
		if distance >= SPLASH:
			continue
		if volley.enemy and intercept(sim, volley.origin - unit.pos, true):
			return
		sim.damage_unit(unit, damage * (1.0 - distance / SPLASH), volley.agent_id, volley.kind, volley.origin - unit.pos, volley.get("pin",""))
	sim._note_blast({"pos": point, "team": volley.team}, 0.55, volley.kind)
	sim.sfx("detonation", point, .65)


func intercept(sim, bearing: Vector2, missile: bool) -> bool:
	var forward := Vector2.from_angle(sim.player.rot)
	if shield <= 0.0 or forward.dot(bearing.normalized()) < 0.5:
		return false
	block_flash = 1.0
	block_angle = bearing.angle()
	# One reward per activation, including a whole broadside on one step.
	if not perfect_block and shield >= SHIELD_TIME - PERFECT_WINDOW:
		perfect_block = true
		remaining.aegis = maxf(0.0, remaining.aegis - PERFECT_REFUND)
		_notify("PERFECT BLOCK   /   AEGIS -%.1f s" % PERFECT_REFUND, 1.0)
	elif not notice.begins_with("PERFECT BLOCK"):
		if missile:
			_notify("MISSILE INTERCEPTED", 0.85)
		elif notice != "INCOMING MISSILES" and notice != "MISSILE INTERCEPTED":
			_notify("AEGIS BLOCK", 0.6)
	var point: Vector2 = sim.player.pos + bearing.normalized() * 46.0
	sim._note_blast({"pos": point, "team": "captain"}, 0.32, "aegis")
	sim.sfx("intercept")
	return true


func _notify(message: String, duration: float) -> void:
	notice = message
	notice_time = duration


func to_dict() -> Dictionary:
	var rows := active.duplicate(true)
	for row in rows:
		row.origin = Serde.vec_out(row.origin)
		row.target = Serde.vec_out(row.target)
		row.points = row.points.map(Serde.vec_out)
	var rounds := seekers.duplicate(true)
	for row in rounds:
		row.erase("trail")
		row.pos = Serde.vec_out(row.pos)
		row.vel = Serde.vec_out(row.vel)
	return {
		"seekers": rounds,
		"active": rows, "remaining": remaining.duplicate(), "shield": shield,
		"perfect_block": perfect_block,
		"boost": boost, "boost_dir": Serde.vec_out(_boost_dir), "enemy_cd": _enemy_cd,
		"notice": notice, "notice_time": notice_time,
	}


func restore(data: Dictionary) -> void:
	wakes.clear()
	remaining.merge(data.get("remaining", {}), true)
	shield = float(data.get("shield", 0.0))
	perfect_block = bool(data.get("perfect_block", false))
	block_flash = 0.0
	boost = float(data.get("boost", 0.0))
	_boost_dir = Serde.vec_in(data.get("boost_dir", []))
	_enemy_cd = float(data.get("enemy_cd", _enemy_cd))
	notice = str(data.get("notice", ""))
	notice_time = float(data.get("notice_time", 0.0))
	active = data.get("active", []).duplicate(true)
	for row in active:
		row.origin = Serde.vec_in(row.origin)
		row.target = Serde.vec_in(row.target)
		row.points = row.points.map(Serde.vec_in)
	seekers = data.get("seekers", []).duplicate(true)
	for row in seekers:
		row.pos = Serde.vec_in(row.pos)
		row.vel = Serde.vec_in(row.vel)
