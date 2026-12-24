extends Node2D

## Projected light and vapour. FlightStage owns the solid bolts, blast cards
## and debris; this layer adds their fine trails and the salvo trajectories.
const Eye := preload("res://world/flight_camera.gd")
const ICE := Color("71caff")
const IRIS := Color("c999ff")
const HEAT := Color("ff6824")
const WHITE_HOT := Color("fff1b5")
const STEPS := 32

var _sim
var _cam: Camera3D
var _fleet: Dictionary = {}
var _clock: float
var _screen: Rect2
var _points := PackedVector2Array()
var _uv := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _ready() -> void:
	# One canvas batch for everything, including soft-edged ribbons. UV runs
	# from -1 to +1 across a ribbon, and along both axes for a puff of light.
	var shader := Shader.new()
	shader.code = """
		shader_type canvas_item;
		render_mode unshaded, blend_add;
		void fragment() {
			float falloff = max(0.0, 1.0 - dot(UV, UV));
			COLOR.a *= falloff * falloff;
		}
	"""
	var light := ShaderMaterial.new()
	light.shader = shader
	material = light


func sync(sim, cam: Camera3D, fleet: Dictionary) -> void:
	_fleet = fleet
	_sim = sim
	_cam = cam
	queue_redraw()


func reset() -> void:
	_fleet = {}
	_sim = null
	_cam = null
	queue_redraw()


func _draw() -> void:
	_points.clear()
	_uv.clear()
	_colors.clear()
	_indices.clear()
	if _sim == null or not is_instance_valid(_cam):
		return
	_clock = _sim.time
	_screen = get_viewport_rect().grow(100.0)
	var salvo = _sim.salvo
	_ship(_sim.player, float(salvo.boost), float(salvo.shield))
	for actor in _sim.actors:
		_ship(actor, 0.0, 0.0)
	for item in _sim.craft:
		if str(item.state) not in ["docked", "lost"]:
			_boat(item)
	_dust()
	for shot in _sim.projectiles:
		_tracer(shot)
	for item in salvo.seekers:
		_seeker(item)
	for volley in salvo.active:
		_volley(volley, salvo.STAGGER)
	# Use actual detonation positions: an interception bursts on the shield
	# instead of painting a false impact through it on the player's hull.
	for blast in _sim.blasts:
		if blast.life >= 1.0:
			_hull_break(Eye.world(blast.pos, 3.0), blast.age / blast.life, blast.power)
		elif blast.style in ["broadside", "starfall", "arc", "aegis", "flak", "seeker", "torpedo"]:
			_burst(Eye.world(blast.pos, 3.0), blast.age, blast.style == "aegis")
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points, _colors, _uv)


func _project(world: Vector3) -> Vector2:
	if _cam.is_position_behind(world):
		return Vector2.INF
	return _cam.unproject_position(world)


func _scale_at(world: Vector3) -> float:
	var at := _project(world)
	if not at.is_finite():
		return 0.0
	var pixels := at.distance_to(_cam.unproject_position(world + _cam.global_basis.x * 10.0))
	return minf(3.5, pixels * 0.1)


func _edge(p: Vector2, offset: Vector2, color: Color, join: bool, v := 0.0) -> void:
	var n := _points.size()
	_points.append(p - offset)
	_points.append(p + offset)
	_uv.append(Vector2(-1, v))
	_uv.append(Vector2(1, v))
	_colors.append(color)
	_colors.append(color)
	if join:
		_indices.append(n - 2)
		_indices.append(n - 1)
		_indices.append(n)
		_indices.append(n)
		_indices.append(n - 1)
		_indices.append(n + 1)


func _glow(at: Vector2, radius: float, color: Color) -> void:
	if radius < 0.5 or color.a < 0.005 or not _screen.has_point(at):
		return
	_edge(at - Vector2(0, radius), Vector2(radius, 0), color, false, -1.0)
	_edge(at + Vector2(0, radius), Vector2(radius, 0), color, true, 1.0)


func _streak(a: Vector2, b: Vector2, radius: float, color: Color, tail := 0.0) -> void:
	if not a.is_finite() or not b.is_finite() or a == b:
		return
	var offset := a.direction_to(b).orthogonal() * radius
	_edge(a, offset, Color(color, color.a * tail), false)
	_edge(b, offset, color, true)


func _volley(v: Dictionary, stagger: float) -> void:
	var origin := Eye.world(v.origin, 5.0)
	var target := Eye.world(v.target, 3.0)
	var scale_px := maxf(_scale_at(origin), _scale_at(target))
	if scale_px < 0.1:
		return
	var t: float = v.age
	var duration := maxf(0.01, v.duration)
	var start := _project(origin)
	var end := _project(target)
	match str(v.kind):
		"flak":
			_flak(v, scale_px)
			return
		"tracer":
			var along := clampf(t / duration, 0.0, 1.0)
			var gone := 1.0 - smoothstep(0.0, 0.1, t - duration)
			if start.is_finite() and end.is_finite():
				_streak(start.lerp(end, maxf(0.0, along - 0.5)), start.lerp(end, along), 1.6 * scale_px, Color(1.0, 0.87, 0.55, gone * 0.9), 0.2)
			return
	if bool(v.get("keelgun", false)):
		_keel_shot(start, end, t, duration, scale_px)
		return
	if v.enemy and t < duration and start.is_finite() and end.is_finite():
		var pulse := 0.5 + 0.5 * sin(t * 19.0)
		_streak(start, end, 1.1, Color(1, 0.17, 0.09, 0.36 + 0.19 * pulse), 0.65)
		_glow(start.lerp(end, t / duration), 6.0, Color(HEAT, 0.55))
	if v.kind == "arc":
		# Damage resolves once at launch. Only the luminous afterimage
		# tracks the firing deck and struck plate as the ships drift apart.
		var source: Vector2 = v.origin
		var contact: Vector2 = v.target
		for hull in [_sim.player] + _sim.actors:
			if hull.agent_id == v.agent_id:
				source = hull.pos
			if hull.id == v.get("hit_id", ""):
				contact = hull.pos + Vector2.from_angle(v.get("normal", 0.0) + hull.get("rot", 0.0)) * float(v.get("radius", 0.0))
		source = source.move_toward(contact, minf(28, source.distance_to(contact) * .4))
		_beam(_project(Eye.world(source, 6)), _project(Eye.world(contact, 3)), t, duration, scale_px, v.get("charge", 0.))
		return

	var starfall: bool = v.kind == "starfall"
	var tint := Color("ff9d4b") if v.enemy else (Color("94c4ff") if starfall else WHITE_HOT)
	var direction: Vector2 = v.origin.direction_to(v.target)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	var side := Eye.world(direction.orthogonal())
	if starfall and side.z > 0:
		side = -side
	var reach := clampf(origin.distance_to(target), 100.0, 360.0)
	for i in range(v.points.size()):
		var age := t - i * stagger
		if age < 0.0:
			continue
		var hit := Eye.world(v.points[i], 3.0)
		var lane := float(i) / maxf(1, v.points.size() - 1) - 0.5
		# Open broadside tubes out to one side, with enough loft to hook
		# back down. Starfall climbs steeply and fans above the target.
		var spread := (hit - target).dot(side)
		var bank := reach * (0.24 if starfall else 0.48) + spread * 0.6
		var height := reach * (0.42 if starfall else 0.25)
		if starfall:
			bank += reach * lane * 0.32
			height *= 1.0 - absf(lane) * 0.45
		var launch := origin + side * (spread * 0.22) + Eye.world(direction) * lane * 15.0
		var climb := launch + side * bank + Vector3.UP * height
		var dive := hit + Vector3.UP * height * 1.15
		dive += side * bank * (0.35 if starfall else 0.12)
		_trail(launch, climb, dive, hit, age, duration, tint, scale_px, i)


func _trail(a: Vector3, b: Vector3, c: Vector3, d: Vector3, age: float,
		duration: float, tint: Color, px: float, lane: int) -> void:
	# Rebuild from simulation age, never wall time: pausing and orbiting
	# preserves the entire plume, even on a frame that skips a launch.
	var progress := minf(1.0, age / duration)
	var width := clampf(px, 0.8, 2.4)
	var fade := 1.0 - smoothstep(0.04, 0.58, age - duration)
	if fade < 0.01:
		return
	var first := _points.size()
	var last := Vector2.INF
	var tip := Vector2.INF
	var axis := Vector2.ZERO
	for i in range(ceili(progress * STEPS) + 1):
		var u := minf(progress, float(i) / STEPS)
		var old := age - duration * u
		var smoke := smoothstep(0.0, 0.56, old)
		var p := a.bezier_interpolate(b, c, d, u)
		var swirl := sin(39.0 * u + lane * 7.0 + old * 2.7)
		p.y += smoke * (old * 4.0 + swirl * 2.4)
		tip = _project(p)
		if not tip.is_finite():
			last = Vector2.INF
			continue
		if last.is_finite():
			axis = last.direction_to(tip)
		else:
			axis = Vector2.UP
		var radius := width * (1.65 + smoke * (1.3 + 0.45 * swirl))
		var color := tint.lerp(Color("a1b7cd"), smoke * 0.86)
		color.a = lerpf(0.88, 0.26 + 0.06 * swirl, smoke) * fade * (0.4 + 0.6 * smoothstep(0, 0.15, u))
		_edge(tip, axis.orthogonal() * radius, color, last.is_finite())
		last = tip
	# Reuse the projected edges for billows in the cooling wake. Draw these
	# after the ribbon so their quads don't interrupt its triangle strip.
	for j in range(first, _points.size(), 4):
		var puff := (_points[j] + _points[j + 1]) * 0.5
		var diameter := _points[j].distance_to(_points[j + 1])
		_glow(puff, diameter * 1.4, Color("abc3d5", fade * 0.06))
	if age < duration and tip.is_finite():
		_streak(tip - axis * width * 22.0, tip, width * 4.5, Color(tint, 0.25))
		_streak(tip - axis * width * 10.0, tip, width * 1.1, Color.WHITE)
		_glow(tip, width * 9.0, Color(tint, 0.46))
		_glow(tip, width * 2.5, Color.WHITE)


# Deterministic, tapered discharge ribbons. All vertices use the existing
# additive batch and simulation clock, so a paused bolt stays still.
func _filament(a: Vector2, b: Vector2, bend: float, width: float, phase: float, tint: Color) -> void:
	var side := a.direction_to(b).orthogonal()
	for i in 25:
		var u := float(i) / 24.
		var jitter := .26 * sin(i * 3.74 + phase * 3.1) + .44 * cos(i * 1.45 + phase)
		var arc := sin(PI * u) * (1. + jitter) * bend
		_edge(a.lerp(b, u) + side * arc, side * width * (1.3 - .75 * u), tint, i > 0)


func _beam(a: Vector2, b: Vector2, age: float, duration: float, px: float, charge: float) -> void:
	if not a.is_finite() or not b.is_finite() or a == b:
		return
	var full := charge >= Salvo.ION_CHARGE
	var tint := Color("69ebff") if full else Color("ffb261")
	var pulse := .88 + .12 * sin(61. * age)
	var fade := (1. - smoothstep(.0, .45, age - duration)) * pulse
	var width := clampf(px, .85, 2.) * (.65 + charge * .45)
	var axis := a.direction_to(b)
	var side := axis.orthogonal()
	_streak(a, b, width * 14., Color(tint, fade * .14), 1.)
	_streak(a, b, width * 4., Color(tint, fade * .54), 1.)
	_streak(a, b, width, Color(Color.WHITE, fade), 1.)
	if full:
		var size := minf(a.distance_to(b) * .03, width * 8.)
		for sign_ in [-1., 1.]:
			for i in 4:
				var u := i * .25
				var start := a.lerp(b, u)
				var tip := a.lerp(b, u + .25)
				_filament(start, tip, size * sign_ * (.7 + .3 * sin(i * 2.7 + age * 32.)), width, age * 28. + i * sign_, Color(IRIS if sign_ > 0. else tint, .85 * fade))
	for i in 14:
		var u := fposmod(age * 2.8 + i * .618, 1.)
		var spark := a.lerp(b, u) + side * sin(i * 7.17) * width * 6.
		_streak(spark - axis * width * 7., spark, width * .95, Color(tint, fade))
	for end in [a, b]:
		_glow(end, width * 29., Color(tint, fade * .6))
		_glow(end, width * 8., Color(Color.WHITE, fade))
		_streak(end - side * width * 22., end, width, Color(tint, fade))
		_streak(end + side * width * 22., end, width, Color(tint, fade))


func _keel_shot(a: Vector2, b: Vector2, age: float, duration: float, px: float) -> void:
	if not a.is_finite() or not b.is_finite():
		return
	var fade := 1.0 - smoothstep(0.0, 0.34, age - duration)
	var width := clampf(px, 0.9, 2.2) * (1.0 + 0.8 * (1.0 - fade))
	_streak(a, b, width * 17.0, Color(HEAT, fade * 0.28), 1.0)
	_streak(a, b, width * 6.0, Color("ff8a3c", fade * 0.75), 1.0)
	_streak(a, b, width * 2.0, Color(WHITE_HOT, fade), 1.0)
	_glow(a, width * 30.0, Color(HEAT, fade * 0.7))
	_glow(b, width * 26.0, Color(HEAT, fade * 0.9))
	_glow(b, width * 9.0, Color(WHITE_HOT, fade))


## A box of shell bursts that walks out through the cone.
func _flak(v: Dictionary, px: float) -> void:
	var from: Vector2 = v.origin
	var dir := from.direction_to(v.target)
	var reach := from.distance_to(v.target)
	var t: float = v.age
	var muzzle := _project(Eye.world(from + dir * 24.0, 4.0))
	for i in 26:
		var u := 0.24 + 0.74 * fposmod(i * 0.618 + 0.13, 1.0)
		var turn := (fposmod(sin(i * 12.9898 + 1.7) * 437.585, 1.0) - 0.5) * 1.9 * Salvo.FLAK_ARC
		var fuse := u * 0.17
		var spot := from + dir.rotated(turn) * reach * u
		var at := _project(Eye.world(spot, 3.0 + 5.0 * sin(i * 5.1)))
		if not at.is_finite():
			continue
		if t < fuse:
			if muzzle.is_finite():
				var head := muzzle.lerp(at, t / fuse)
				_streak(head.lerp(muzzle, 0.22), head, 1.3 * px, Color(WHITE_HOT, 0.8))
			continue
		var age := (t - fuse) / 0.36
		if age >= 1.0:
			continue
		var fade := (1.0 - age) * (1.0 - age)
		_glow(at, (6.0 + 15.0 * sqrt(age)) * px, Color("ff9a4a", fade * 0.6))
		_glow(at, 6.0 * px * (1.0 - age), Color(WHITE_HOT, fade))
		_glow(at, 13.0 * px * sqrt(age), Color("8d97a6", (1.0 - age) * 0.16))
		for j in 4:
			var ray := Vector2.from_angle(i + j * 1.7)
			var tip := at + ray * px * (4.0 + 17.0 * sqrt(age))
			_streak(tip - ray * 6.0 * px * fade, tip, 0.9 * px, Color(WHITE_HOT, fade))


func _seeker(item: Dictionary) -> void:
	if item.get("dead", false):
		return
	var here := Eye.world(item.pos, 5.0)
	var at := _project(here)
	var px := _scale_at(here)
	if px < 0.08 or not at.is_finite():
		return
	var ours := str(item.team) == "captain"
	var big := str(item.kind) == "torpedo"
	var tint := (Color("8fffd9") if big else ICE) if ours else Color("ff7a4a")
	var width := px * (2.6 if big else 1.7)
	var trail: Array = item.get("trail", [])
	var last := Vector2.INF
	var points := trail + [item.pos]
	for i in points.size():
		var p := _project(Eye.world(points[i], 5.0))
		if not p.is_finite():
			last = Vector2.INF
			continue
		var u := float(i) / maxf(1.0, points.size() - 1)
		var axis := last.direction_to(p) if last.is_finite() else Vector2.RIGHT
		_edge(p, axis.orthogonal() * width * (2.4 - 1.2 * u), Color(tint.lerp(Color("9fb0c0"), 1.0 - u), 0.55 * u * u), last.is_finite())
		last = p
	var back := _project(here - Eye.world(Vector2.from_angle(item.rot)) * (15.0 if big else 10.0))
	_streak(back, at, width * 1.3, Color.WHITE, 0.3)
	_glow(back, width * 5.0, Color(tint, 0.9))
	_glow(at, width * 1.7, Color.WHITE)


## Boats keep the light of their drives at any zoom, so the wing stays findable.
func _boat(item: Dictionary) -> void:
	var pos := Eye.world(item.pos)
	var px := _scale_at(pos)
	if px < 0.1 or not _screen.has_point(_project(pos)):
		return
	var pace := clampf(Vector2(item.get("vel", Vector2.ZERO)).length() / 170.0, 0.12, 1.0)
	for seat in Silhouette.exhaust_seats(str(item.def_id), []):
		var nozzle := pos + Eye.world(Vector2(seat[0], seat[1]).rotated(item.rot))
		var bell := _project(nozzle)
		var tail := _project(nozzle - Eye.world(Vector2.from_angle(item.rot)) * (5.0 + 24.0 * pace))
		_streak(tail, bell, 2.4 * px, Color(ICE, 0.42))
		_streak(tail, bell, 0.8 * px, Color(Color.WHITE, 0.55 * pace))
		_glow(bell, 4.6 * px, Color(ICE, 0.35 + 0.35 * pace))


## Motes hang in the flight space and wrap around the keel. At rest they are
## nothing; under way they draw out, and at cruise they become the whole view.
func _dust() -> void:
	var ship: Dictionary = _sim.player
	var pace: float = ship.vel.length()
	if pace < 40.0 or not bool(ship.alive):
		return
	var cruise := bool(_sim.helm.cruise)
	var ink := smoothstep(40.0, 420.0, pace) * (0.62 if cruise else 0.34)
	var stretch: Vector2 = ship.vel * (0.085 if cruise else 0.05)
	var room := 620.0
	for i in 90:
		var seed_at := Vector2(fposmod(i * 0.7548777, 1.0), fposmod(i * 0.5698403, 1.0)) * room * 2.0
		var off := Vector2(
			fposmod(seed_at.x - ship.pos.x, room * 2.0) - room,
			fposmod(seed_at.y - ship.pos.y, room * 2.0) - room)
		if off.length() > room:
			continue
		var tall := (fposmod(i * 0.327, 1.0) - 0.6) * 190.0
		var head: Vector2 = ship.pos + off
		var a := _project(Eye.world(head - stretch * 0.5, tall))
		var b := _project(Eye.world(head + stretch * 0.5, tall))
		if not a.is_finite() or not b.is_finite() or not (_screen.has_point(a) or _screen.has_point(b)):
			continue
		var fade := ink * (1.0 - smoothstep(0.55, 1.0, off.length() / room))
		_streak(b, a, 1.5, Color(0.72, 0.88, 1.0, fade), 0.1)


func _hull_break(world: Vector3, t: float, power: float) -> void:
	var at := _project(world)
	var px := _scale_at(world)
	if px < 0.12 or not _screen.has_point(at):
		return
	var radius := clampf(32.0 + power * 0.31, 42.0, 84.0)
	var spread := 1.0 - exp(-4.2 * t)
	var fade := 1.0 - smoothstep(.12, .82, t)
	_burst(world, t * 0.85, false)
	var flash := exp(-t * 16.) + .58 * exp(-absf(t - .21) * 24.)
	_glow(at, radius * px * 2.35, Color("ffae49", flash * .48))
	_glow(at, radius * px * .42, Color(HEAT, fade * .21))
	var flare := Vector2.RIGHT * radius * px * .72
	_streak(at - flare, at, px * 1.15, Color(WHITE_HOT, flash))
	_streak(at + flare, at, px * 1.15, Color(WHITE_HOT, flash))
	for i in 42:
		var dir := Vector2.from_angle(i * 2.4 + world.x)
		var speed := fposmod(i * .397, 1.0)
		var distance := radius * (0.28 + 1.06 * speed)
		var tip := _project(world + Eye.world(dir * distance * spread, sin(i * 7.3) * distance * t * 0.4))
		if not tip.is_finite():
			continue
		var ray := at.direction_to(tip)
		var tint := WHITE_HOT.lerp(HEAT, minf(1.0, t * 2.0))
		var intensity := fade * (.38 + .62 * speed)
		_streak(tip - ray * (1.0 + 7.0 * speed * fade) * px, tip, 1.12, Color(tint, intensity))
		_glow(tip, 1.6 * px, Color(tint, intensity * .5))
		if i % 4 == 0:
			var fire := sin(PI * clampf((t - i * 0.009) * 1.65, 0.0, 1.0))
			var center := at.lerp(tip, 0.54)
			_glow(center, px * 19.0 * fire, Color(HEAT, fire * 0.9))
			_glow(center, px * 7.0 * fire, Color(WHITE_HOT, fire))


func _burst(world: Vector3, age: float, intercepted: bool) -> void:
	if age < 0.0 or age >= 0.5:
		return
	var at := _project(world)
	var px := _scale_at(world)
	if px < 0.12 or not _screen.has_point(at):
		return
	var tint := ICE if intercepted else HEAT
	var spark_tint := Color.WHITE if intercepted else WHITE_HOT
	var fade := 1.0 - age * 2.0
	var radius := 4.0 + 21.0 * (1.0 - fade * fade)
	var heat := fade * fade
	_glow(at, 24.0 * px, Color(tint, heat * 0.45))
	_glow(at, 9.0 * px * heat, Color(spark_tint, heat))
	var last := Vector2.INF
	for i in 33:
		var arm := Eye.world(Vector2.from_angle(TAU * i / 32.0)) * radius
		var point := _project(world + arm)
		if point.is_finite():
			_edge(point, at.direction_to(point) * maxf(1.2, px), Color(tint, heat * 0.9), last.is_finite())
		last = point
	var phase := world.x + world.z
	for i in 7:
		var ray := Vector2.from_angle(i * 2.4 + phase)
		var spark := at + ray * radius * px * (1.0 + 0.52 * sin(i * 17.0 + phase))
		_streak(spark - ray * 8.0 * px * fade, spark, 1.25, Color(spark_tint, fade))


func _tracer(shot: Dictionary) -> void:
	var head := Eye.world(shot.pos, 2.4)
	var px := _scale_at(head)
	if px < 0.12 or not _screen.has_point(_project(head)):
		return
	var vel: Vector2 = shot.vel
	var dir := vel.normalized()
	var style := str(shot.get("style", "pulse"))
	var tint := Color("ffca68") if shot.team == "captain" else Color("ff9d42")
	if style in ["coil", "lance", "patrol", "boss_patrol"]:
		tint = IRIS if style == "lance" else ICE
	var run := vel.length() * float(shot.get("age", .12))
	var length := minf(run, clampf(vel.length() * .092, 23., 88.))
	var count := 1 if style in ["coil", "lance"] else (3 if style == "boss_raider" else 2)
	var width := clampf(px * .49, .85, 1.7)
	for i in count:
		var lane := (i - (count - 1) * .5) * 3.4
		var lag := minf(run, i * 5.6)
		var line := head + Eye.world(dir.orthogonal() * lane - dir * lag)
		var front := _project(line)
		var tail := _project(line - Eye.world(dir) * minf(run - lag, length * (1.0 - i * .16)))
		_streak(tail, front, width * 5., Color(tint, .17))
		_streak(tail, front, width * 1.65, Color(tint, .85))
		_streak(tail.lerp(front, .58), front, width * .82, Color("fff6d9", .98))
		_glow(front, width * 4.5, Color(tint, .52))


func _ship(ship: Dictionary, boost: float, shield: float) -> void:
	if not ship.alive:
		return
	var pos := Eye.world(ship.pos)
	var px := _scale_at(pos)
	if px < 0.18 or not _screen.has_point(_project(pos)):
		return
	var forward := Vector2.from_angle(ship.rot)
	var hull := Silhouette.hull_of(ship)
	var bow := Silhouette.bounds(hull).end.x
	var ion := float(ship.get("ion", 0.))
	if ion > 0.:
		var off := forward.orthogonal()
		var intensity := smoothstep(0., .4, ion)
		for i in 5:
			var phase := _clock * 12. + i * 2.8
			var p := _project(pos + Eye.world(forward * bow * cos(phase) * .86 + off * bow * sin(phase) * .3, 4.))
			var q := _project(pos + Eye.world(forward * bow * cos(phase + 1.6) * .86 + off * bow * sin(phase + 1.6) * .3, 4.))
			if p.is_finite() and q.is_finite():
				_filament(p, q, px * 5., px * .94, phase, Color(ICE, intensity * .96))
				_glow(p, px * 5., Color(IRIS, intensity * .82))
	var spool := maxf(ship.get("spool", 0.0), smoothstep(0.0, 0.18, boost))
	var tint := Color("ffa568") if ship.team == "red_keel" else ICE
	var flash := float(ship.get("flash", 0))
	if flash > 0.0:
		var axis := Vector2.from_angle(ship.get("fire_angle", ship.rot))
		var gun := pos + Eye.world(axis * float(ship.get("muzzle", 28)), 5)
		var at := _project(gun)
		_glow(at, px * 24.0, Color("ff9d3d", flash * .45))
		_glow(at, px * 7.2, Color(WHITE_HOT, flash * .95))
		_streak(_project(gun + Eye.world(axis * 19)), at, px * 2.7, Color(WHITE_HOT, flash))
	var yaw := float(ship.get("yaw_rate", 0.0))
	if absf(yaw) > .04:
		# Opposing lateral jets supply a couple about the centre of mass.
		for side in [-1., 1.]:
			var jet := forward.orthogonal() * signf(yaw) * float(side)
			var seat := pos + Eye.world(forward * bow * .51 * float(side) + jet * 8.)
			var heat := minf(1., absf(yaw)) * (.78 + .13 * sin(36. * _clock))
			_streak(_project(seat + Eye.world(jet * 10.)), _project(seat), px * 1.6, Color(ICE, heat))
			_glow(_project(seat), px * 4., Color(ICE, heat))
	var thrust := 0.15 + 0.85 * spool
	var run := 0.0
	if is_same(ship, _sim.player) and bool(_sim.helm.cruise):
		run = 90.0 + 12.0 * sin(_clock * 23.0)
	var charge := 0.0
	if ship.has("ai"):
		charge = float(ship.ai.get("charge", 0.0))
	if charge > 0.0 and str(ship.class_id) == "reaver":
		var eye := _project(pos + Eye.world(forward * bow, 1.0))
		if eye.is_finite():
			var beat := 0.85 + 0.15 * sin(_clock * 50.0)
			_glow(eye, (8.0 + 34.0 * charge) * px, Color(HEAT, charge * 0.8 * beat))
			_glow(eye, (2.0 + 9.0 * charge) * px, Color(WHITE_HOT, charge))
			for i in 9:
				var u := fposmod(_clock * 2.6 + i / 9.0, 1.0)
				var ray := Vector2.from_angle(i * 2.4)
				var out := eye + ray * (1.0 - u) * 44.0 * px
				_streak(out + ray * 7.0 * px, out, 0.9 * px, Color(HEAT, u * charge))
	# Follow the actual nozzle through bank, pitch and recoil. Rebuilding
	# from the planar heading detached the light ribbon during turns.
	if _fleet.has(ship.id):
		var jets: Node3D = _fleet[ship.id].jets
		var axis := jets.global_basis.x.normalized()
		for seat in jets.get_children():
			var nozzle: Vector3 = seat.global_position
			var bell := clampf(float(seat.get_meta("bell_radius")) / 2.4, 0.4, 1.5)
			var back := axis * (8.0 + 31.0 * spool + 46.0 * minf(boost, 1.0) + run) * bell
			var plume := _project(nozzle)
			var tail := _project(nozzle - back)
			if not plume.is_finite() or not tail.is_finite():
				continue
			_streak(tail, plume, 6.4 * bell * px, Color(tint, thrust * 0.26))
			_streak(tail, plume, 2.4 * bell * px, Color(tint, thrust * 0.52))
			_streak(tail.lerp(plume, 0.52), plume, 1.2 * bell * px, Color(tint.lerp(Color.WHITE, 0.75), thrust * .78))
			_glow(plume, 10.0 * bell * px, Color(tint, thrust * .38))
			if spool > .35 and px > .65:
				for i in 3:
					var tip := plume.lerp(tail, .23 + i * .17)
					_glow(tip, bell * px * (2.4 - i * .38), Color(tint, thrust * (.66 - i * .15)))
	if shield > 0.0:
		_shield(pos, ship.rot, bow + 9.0, px, shield)
	var damage := 1.0 - smoothstep(0.14, 0.77, float(ship.hp) / maxf(1, ship.max_hp))
	if damage > 0.0:
		var section := forward * bow * 0.68
		match ship.get("breach", "FRONT"):
			"AFT": section = -section
			"PORT": section = -forward.orthogonal() * bow * .23
			"STARBOARD": section = forward.orthogonal() * bow * .23
		_fire(pos + Eye.world(section, 5.0), ship.vel, damage, px)


func _shield(pos: Vector3, heading: float, radius: float, px: float, left: float) -> void:
	var pulse := (0.9 + 0.1 * sin(_clock * 8.0)) * smoothstep(0.0, 0.19, left)
	var center := _project(pos)
	var halo := ICE
	var salvo: Salvo = _sim.salvo
	if salvo.perfect_block:
		halo = ICE.lerp(WHITE_HOT, salvo.block_flash)
	elif left >= Salvo.SHIELD_TIME - Salvo.PERFECT_WINDOW:
		halo = WHITE_HOT
	# Two moving crests and fixed end caps show the actual block sector.
	for side in [-1., 1.]:
		var end_ray := Vector2.from_angle(heading + side * PI / 3.)
		var limit := _project(pos + Eye.world(end_ray * radius, 2.))
		if not limit.is_finite():
			continue
		_streak(_project(pos + Eye.world(end_ray * (radius - 7.), 2.)), limit, 1.6 * px, Color(halo, pulse))
		_glow(limit, 4. * px, Color(halo, pulse * .74))
		var sweep := fposmod((Salvo.SHIELD_TIME - left) * 1.7, 1.)
		var ray := Vector2.from_angle(heading + side * sweep * PI / 3.)
		var crest := _project(pos + Eye.world(ray * radius, 2.))
		if crest.is_finite():
			_glow(crest, 5.2 * px, Color(halo, pulse * (1. - sweep)))
	for layer in 3:
		var join := false
		for i in 33:
			var u := (i - 16.0) / 16.0
			var alpha := pulse * (1.0 - u * u)
			var ray := Vector2.from_angle(heading + u * PI / 3.0)
			var edge := _project(pos + Eye.world(ray * radius, 2.0))
			if not edge.is_finite():
				join = false
				continue
			var normal := center.direction_to(edge)
			if layer == 0:
				var depth := px * 12.0 * (1.0 - u * u)
				_edge(edge - normal * depth, normal * depth, Color(halo, alpha * 0.13), join)
			elif layer == 1:
				_edge(edge, normal * px * 5.0, Color("249aff", alpha * 0.55), join)
			else:
				_edge(edge, normal * maxf(1.25, px), Color(halo, alpha), join)
			join = true


func _fire(world: Vector3, velocity: Vector2, damage: float, px: float) -> void:
	var at := _project(world)
	if not at.is_finite():
		return
	var drift := Eye.world(-velocity.limit_length(120.0) * 0.42, 59.0)
	var intensity := (0.85 + 0.15 * sin(_clock * 26.0)) * damage
	_glow(at, 20.0 * px, Color(HEAT, intensity * 0.57))
	for i in 12:
		var u := fposmod(_clock * 1.45 + i / 12.0, 1.0)
		var wobble := Vector2.from_angle(i * 2.4 + u) * (2.5 + 9.0 * u)
		var point := _project(world + drift * u + Eye.world(wobble))
		if not point.is_finite():
			continue
		var fade := (1.0 - u) * intensity
		_glow(point, (4.0 + u * 12.0) * px, Color("948b92", fade * 0.22))
		if u < 0.6:
			_streak(point, at, (1.0 - u) * px * 4.5, Color(HEAT, fade * 0.72))
			_glow(point, 4.0 * px * fade, Color(HEAT, fade))
		else:
			_glow(point, 1.25 * px, Color(WHITE_HOT, fade))
	_glow(at, 5.0 * px, Color(WHITE_HOT, intensity))
