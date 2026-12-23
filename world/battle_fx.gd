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


func sync(sim, cam: Camera3D) -> void:
	_sim = sim
	_cam = cam
	queue_redraw()


func reset() -> void:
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
	for shot in _sim.projectiles:
		_tracer(shot)
	for volley in salvo.active:
		_volley(volley, salvo.STAGGER)
	# Use actual detonation positions: an interception bursts on the shield
	# instead of painting a false impact through it on the player's hull.
	for blast in _sim.blasts:
		if blast.life >= 1.0:
			_hull_break(Eye.world(blast.pos, 3.0), blast.age / blast.life, blast.power)
		elif blast.style in ["broadside", "starfall", "arc", "aegis"]:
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
		_beam(_project(Eye.world(source, 6)), _project(Eye.world(contact, 3)), t, duration, scale_px, v.enemy)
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


func _beam(a: Vector2, b: Vector2, age: float, duration: float, px: float, enemy: bool) -> void:
	if not a.is_finite() or not b.is_finite():
		return
	var tint := IRIS if enemy else ICE
	var pulse := 0.82 + 0.18 * sin(61.0 * age)
	var fade := (1.0 - smoothstep(.06, .54, age - duration)) * pulse
	var width := clampf(px, 0.85, 2.0)
	_streak(a, b, width * 10.0, Color(tint, fade * 0.17), 1.0)
	_streak(a, b, width * 3.5, Color(tint, fade * 0.55), 1.0)
	_streak(a, b, width * .68, Color(Color.WHITE, fade), 1.0)
	var offset := a.direction_to(b).orthogonal() * width
	for i in 21:
		var u := i * 0.05
		var wave := sin(i * 2.6 + age * 42.0) * sin(PI * u)
		_edge(a.lerp(b, u) + offset * wave * 2.1, offset, Color(IRIS, fade * 0.7), i > 0)
	for i in 24:
		var u := fposmod(age * 1.8 + i * .618, 1.0)
		var spark := a.lerp(b, u) + offset * sin(i * 7.17) * u * 6.0
		_glow(spark, width * (1.1 + sin(u * PI)), Color(tint, fade))
	_glow(a, width * 25.0, Color(tint, fade * 0.43))
	_glow(b, width * 17.0, Color(tint, fade * 0.8))


func _hull_break(world: Vector3, t: float, power: float) -> void:
	var at := _project(world)
	var px := _scale_at(world)
	if px < 0.12 or not _screen.has_point(at):
		return
	var radius := clampf(32.0 + power * 0.31, 42.0, 84.0)
	var spread := 1.0 - exp(-4.2 * t)
	var fade := 1.0 - smoothstep(.12, .82, t)
	var flash := exp(-t * 16.) + .58 * exp(-absf(t - .21) * 24.)
	_glow(at, radius * px * 2.35, Color("ffae49", flash * .48))
	_glow(at, radius * px * .42, Color(HEAT, fade * .21))
	var flare := Vector2.RIGHT * radius * px * .72
	_streak(at - flare, at, px * 1.15, Color(WHITE_HOT, flash))
	_streak(at + flare, at, px * 1.15, Color(WHITE_HOT, flash))
	for i in 58:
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
	var last := Vector2.INF
	for i in 21:
		var arm := Eye.world(Vector2.from_angle(TAU * i / 20.0)) * radius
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
	var thrust := 0.45 + 0.55 * spool
	var shapes := Silhouette.shapes_of(_sim.defs, ship.modules)
	for seat in Silhouette.exhaust_seats(hull, shapes):
		var nozzle := pos + Eye.world(Vector2(seat[0], seat[1]).rotated(ship.rot))
		var back := Eye.world(forward) * (12.0 + 20.0 * spool + 40.0 * minf(boost, 1.0))
		var plume := _project(nozzle)
		var tail := _project(nozzle - back)
		_streak(tail, plume, 4.5 * px, Color(tint, thrust * 0.36))
		_streak(tail, plume, 1.3 * px, Color(tint, thrust * 0.8))
		_glow(plume, 8.0 * px, Color(tint, thrust * 0.58))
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
				_edge(edge - normal * depth, normal * depth, Color(ICE, alpha * 0.13), join)
			elif layer == 1:
				_edge(edge, normal * px * 5.0, Color("249aff", alpha * 0.55), join)
			else:
				_edge(edge, normal * maxf(1.25, px), Color(ICE, alpha), join)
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
