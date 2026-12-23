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
const BOOST_TIME := 0.65
const COOLDOWN := {
	"broadside": 5.0, "starfall": 6.5, "arc": 3.0, "aegis": 8.0, "boost": 4.5,
}

var active: Array = []
var remaining: Dictionary = {"pivot": 0.0}
var shield := 0.0
var boost := 0.0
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


static func flight_time(kind: String, distance: float) -> float:
	match kind:
		"arc":
			return 0.18
		"starfall":
			return 0.95 + distance / 950.0
		_:
			return 0.65 + distance / 1100.0


func cool(dt: float) -> void:
	for kind in COOLDOWN:
		remaining[kind] = maxf(0.0, float(remaining[kind]) - dt)
	_enemy_cd = maxf(0.0, _enemy_cd - dt)
	shield = maxf(0.0, shield - dt)
	boost = maxf(0.0, boost - dt)
	notice_time = maxf(0.0, notice_time - dt)
	if notice_time == 0.0:
		notice = ""


func maneuver(sim, cmd: Dictionary, forward: Vector2, dt: float, vmax: float) -> float:
	if cmd.get("aegis", false) and remaining.aegis <= 0.0:
		shield = SHIELD_TIME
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
	if kind not in ["arc", "broadside", "starfall"] or remaining[kind] > 0.0:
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
	player.flash = 1.0
	player.recoil = 1.0
	Ownership.on_captain_shot(sim, player.pos)
	sim.sfx(kind)
	var volley := _launch(kind, player, target, false)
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
	if weapon not in ["arc", "broadside", "starfall"]:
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
	var volley := _launch(weapon, shooter, Serde.vec_in(payload.get("target", [])), false)
	if weapon == "arc":
		volley.charge = clampf(float(payload.get("charge", 0.0)), 0.0, 1.0)
		_beam(sim, volley)
	sim.sfx(weapon)


func incoming(sim, actor: Dictionary) -> void:
	if _enemy_cd > 0.0:
		return
	_enemy_cd = 9.0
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


func _beam(sim, volley: Dictionary) -> void:
	var first := INF
	var hit: Dictionary = {}
	var bodies: Array = sim.actors.duplicate()
	if sim.player.alive:
		bodies.append(sim.player)
	for actor in bodies:
		if not actor.alive or actor.team == volley.team:
			continue
		var radius := float(Fit.stats(sim.defs, actor).hit_radius) + 4.0
		var t := Geometry2D.segment_intersects_circle(volley.origin, volley.target, actor.pos, radius)
		if t >= 0.0 and t < first:
			hit = actor
			first = t
	if not hit.is_empty():
		volley.hit_id = hit.id
		volley.target = volley.origin.lerp(volley.target, first)
		volley.normal = (volley.target - hit.pos).angle() - float(hit.get("rot", 0.0))
		volley.radius = volley.target.distance_to(hit.pos)
		sim.damage_unit(hit, lerpf(8.0, 32.0, volley.charge), volley.agent_id, "arc", volley.origin - hit.pos)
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
		sim.damage_unit(unit, damage * (1.0 - distance / SPLASH), volley.agent_id, volley.kind, volley.origin - unit.pos)
	sim._note_blast({"pos": point, "team": volley.team}, 0.55, volley.kind)
	sim.sfx("hit")


func intercept(sim, bearing: Vector2, missile: bool) -> bool:
	var forward := Vector2.from_angle(sim.player.rot)
	if shield <= 0.0 or forward.dot(bearing.normalized()) < 0.5:
		return false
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
	return {
		"active": rows, "remaining": remaining.duplicate(), "shield": shield,
		"boost": boost, "boost_dir": Serde.vec_out(_boost_dir), "enemy_cd": _enemy_cd,
		"notice": notice, "notice_time": notice_time,
	}


func restore(data: Dictionary) -> void:
	remaining.merge(data.get("remaining", {}), true)
	shield = float(data.get("shield", 0.0))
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
