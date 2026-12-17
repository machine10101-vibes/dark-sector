extends Node2D

## A single projected layer for all combatants. Particle positions are functions
## of simulation age, so pausing, orbiting and replaying a salvo don't reroll it.
const Eye := preload("res://world/flight_camera.gd")
const HOT := Color("fffbe0")
const FIRE := Color("ff6926")
const SMOKE := Color("454253")
var death_time := 0.0
@onready var view = get_parent()
@onready var cam: Eye = view.cam
var glow := GradientTexture2D.new()
var cloud: ImageTexture
var bounds: Rect2


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0, 0.24, 0.6, 1])
	glow.gradient.colors = PackedColorArray([Color.WHITE, Color("ffffffab"), Color("ffffff27"), Color("ffffff00")])
	# Bake one turbulent sprite, shared by exhaust, breaches and blast plumes.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.064
	noise.fractal_octaves = 5
	var image := Image.create_empty(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var d := Vector2(x - 48, y - 48).length() / 48
			var n := noise.get_noise_2d(x, y)
			var value := clampf(0.6 + n, 0.2, 1)
			var alpha := smoothstep(0.0, 0.66, (1 - d) * (1 + n * 1.8))
			image.set_pixel(x, y, Color(value, value, value, alpha))
	cloud = ImageTexture.create_from_image(image)


func _draw() -> void:
	var sim := Game.sim
	if sim == null or Game.mode != "sector" or view.stage == null:
		return
	bounds = get_viewport_rect().grow(180)
	for unit in sim.actors + [sim.player]:
		if unit.alive:
			_hull(unit, sim.time)
	for item in sim.craft:
		if item.state not in ["docked", "lost"]:
			_hull(item, sim.time)
	for shot in sim.projectiles:
		_projectile(shot)
	for hit in sim.impacts:
		_impact(hit, hit.age + death_time)


func _light(at: Vector2, radius: float, color: Color, aspect := 1.0) -> void:
	var extent := Vector2(radius, radius * aspect)
	draw_texture_rect(glow, Rect2(at - extent, extent * 2), false, color)


func _puff(at: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(cloud, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)


func _tint(style: String, friendly: bool) -> Color:
	if style == "energy":
		return Color("30deff") if friendly else Color("ff3c92")
	return Color("ffbf48") if friendly else Color("ff4732")


func _hull(unit: Dictionary, time: float) -> void:
	var flash := float(unit.get("flash", 0))
	var hp := float(unit.hp) / float(unit.max_hp)
	if flash <= 0.0 and hp > 0.5:
		return
	var center := Eye.world(unit.pos)
	if cam.is_position_behind(center) or not bounds.has_point(cam.unproject_position(center)):
		return
	var capital := unit.has("boss_rank")
	var radius := float(unit.get("radius", unit.get("muzzle", 28) * 0.7))
	var scale_px := clampf(view._pixels(center, radius), 4, 180)
	var forward := Vector2.from_angle(unit.rot)
	if flash > 0:
		var style: String = unit.get("attack_style", "energy")
		var color := _tint(style, unit.team == "captain")
		var muzzle := center + Eye.world(forward * float(unit.get("muzzle", 0)), 1.2)
		if capital:
			muzzle = center + Vector3.UP * radius * 0.24
		if not cam.is_position_behind(muzzle):
			var p := cam.unproject_position(muzzle)
			var angle := (p - cam.unproject_position(center)).angle()
			var pulse := 0.65 + 0.35 * cos((1 - flash) * TAU * 3) if style == "burst" else flash
			var size := clampf(scale_px * 0.7, 9, 55) * pulse * flash
			draw_set_transform(p, angle)
			_light(Vector2.ZERO, size * 2.6, Color(color, flash))
			_light(Vector2.ZERO, size * 1.6, HOT, 0.14)
			_light(Vector2.ZERO, size * 0.15, color, 6)
			if not capital:
				_light(Vector2.RIGHT * size, size * 1.5, color, 0.26)
			draw_set_transform(Vector2.ZERO)
	if hp > 0.5 or scale_px < 6:
		return
	# Stagger breaches across the hull as more plating is lost.
	var count := (3 if capital else 1) + (1 if hp < 0.25 else 0)
	for i in count:
		var offset := Vector2(-0.45 + i * 0.24, 0.26 if i % 2 else -0.26).rotated(unit.rot)
		var vent := center + Eye.world(offset * radius, radius * 0.18)
		if cam.is_position_behind(vent):
			continue
		var point := cam.unproject_position(vent)
		var drift := Eye.world(unit.vel * -0.12 - forward * radius * 0.9, radius * 0.8)
		if cam.is_position_behind(vent + drift):
			continue
		var trail := cam.unproject_position(vent + drift) - point
		var size := scale_px * (0.21 if capital else 0.38)
		for j in 9:
			var t := fposmod(time * 1.45 + j / 9.0 + i * 0.23, 1.0)
			var puff := point + trail * t + Vector2.from_angle(j * 9.3) * t * size
			_puff(puff, size * (0.72 + t * 1.35), Color(SMOKE, 0.85 * (1 - t)))
			if t < 0.45:
				_puff(puff, size * (0.82 - t), Color(FIRE, 1 - t * 2))
		_fire(point, size * (0.9 + 0.18 * sin(time * 38 + i)), 1.0)


func _projectile(shot: Dictionary) -> void:
	var center := Eye.world(shot.pos)
	if cam.is_position_behind(center):
		return
	var pos := cam.unproject_position(center)
	if not bounds.has_point(pos):
		return
	var style: String = shot.get("style", "burst")
	var tint := _tint(style, shot.team == "captain")
	var age := float(shot.get("age", 0))
	var motion := cam.unproject_position(center) - cam.unproject_position(center - Eye.world(shot.vel * 0.01))
	var travel := motion.length() * 100 * age
	var px := float(view._pixels(center, 1.0))
	var size := clampf(px * float(shot.get("size", 4)), 3, 42)
	# Keep the collision footprint legible even in overlapping capital volleys.
	if shot.team == "mothership":
		_light(pos, size * 2.2, Color(tint, 0.62))
		draw_arc(pos, size, 0, TAU, 24, Color(tint, 0.85), 1.3, true)
	if px < 0.23:
		draw_circle(pos, 2, tint)
		return
	var s := clampf(px * 0.65, 0.64, 2.5)
	draw_set_transform(pos, motion.angle(), Vector2.ONE * s)
	match style:
		"missile": _missile(tint, age, travel / s)
		"bomb": _bomb(tint, age, maxf(7, size / s))
		"energy": _bolt(tint, age, minf(64, travel / s))
		_: _burst(tint, travel / s)
	draw_set_transform(Vector2.ZERO)


func _missile(tint: Color, age: float, travel: float) -> void:
	for i in 18:
		var t := (i + fposmod(age * 45, 1.0)) / 18
		var x := 11 + 132 * t
		if x > travel:
			break
		var p := Vector2(-x, sin(x * 0.12 - age * 34) * t * 5)
		_puff(p, 5 + 16 * t, Color("dce2ed", 0.64 * (1 - t)))
	_light(Vector2(-18, 0), 26 + sin(age * 79) * 5, tint, 0.35)
	_light(Vector2(-14, 0), 13, HOT, 0.18)
	for side in [-1, 1]:
		draw_colored_polygon([Vector2(-3, 0), Vector2(-10, side * 6), Vector2(-9, 0)], tint)
	draw_line(Vector2(-9, 0), Vector2(6, 0), Color("242436"), 6, true)
	draw_line(Vector2(-8, -0.6), Vector2(6, -0.6), Color("9aaabc"), 3.8, true)
	draw_line(Vector2(-7, -1.6), Vector2(5, -1.6), HOT, 1.1, true)
	draw_colored_polygon([Vector2(5, -3), Vector2(12, 0), Vector2(5, 3)], tint)
	draw_line(Vector2(0, -2.5), Vector2(0, 2.5), tint, 2)


func _bomb(tint: Color, age: float, r: float) -> void:
	var pulse := 0.5 + 0.5 * cos(age * 29)
	_light(Vector2.ZERO, r * 2.7, Color(tint, 0.4 + pulse * 0.4))
	draw_circle(Vector2.ZERO, r, Color("171925"), true, -1, true)
	draw_circle(Vector2(-0.1, -0.1) * r, r * 0.81, Color("555969"), true, -1, true)
	_light(Vector2(-0.33, -0.42) * r, r * 0.68, Color("d1e2f7"))
	for i in 4:
		var a := age * 4 + i * PI * 0.5
		draw_arc(Vector2.ZERO, r * 0.86, a, a + 0.87, 8, tint, r * 0.28, true)
	var axis := Vector2.from_angle(age * 4) * r
	draw_line(-axis, axis, Color("282936"), r * 0.58)
	draw_line(-axis, axis, tint, r * 0.2)
	_light(Vector2.ZERO, r * (0.6 + pulse), tint)
	draw_circle(Vector2.ZERO, r * (0.14 + pulse * 0.16), HOT)


func _bolt(tint: Color, age: float, length: float) -> void:
	_light(Vector2.ZERO, 17, tint)
	_light(Vector2.LEFT * length * 0.4, length * 0.64, tint, 0.22)
	for side in [-1, 1]:
		var arc := PackedVector2Array()
		for i in 10:
			var t := i / 9.0
			arc.append(Vector2(-length * t, side * sin(t * PI) * (4 + sin(i * 8 + age * 67) * 3)))
		draw_polyline(arc, Color(tint, 0.82), 1.2, true)
	draw_line(Vector2.ZERO, Vector2.LEFT * length * 0.8, Color.WHITE, 2.1, true)
	_light(Vector2.ZERO, 7, Color.WHITE)


func _burst(tint: Color, travel: float) -> void:
	# Three tracer afterimages; only the leading point is a simulation shot.
	for i in 3:
		if travel < i * 28:
			break
		var tip := Vector2(-i * 28, sin(i * 4) * 2.5)
		var tail := tip + Vector2.LEFT * minf(18, travel - i * 28)
		_light(tip, 12, tint, 0.65)
		draw_line(tail, tip, Color(tint, 0.58), 4, true)
		draw_line(tail, tip, HOT, 1.5, true)


func _fire(p: Vector2, size: float, life: float) -> void:
	_light(p, size * 1.6, Color("ed3514", life))
	_puff(p, size * 1.1, Color("ff8521", life))
	_puff(p, size * 0.78, Color("ffd54b", life))
	_light(p, size * 0.57, Color(HOT, life))


func _impact(hit: Dictionary, age: float) -> void:
	var center := Eye.world(hit.center if hit.destroyed else hit.pos)
	if cam.is_position_behind(center):
		return
	var p := cam.unproject_position(center)
	if not bounds.has_point(p):
		return
	var blast: bool = hit.destroyed or hit.style in ["missile", "bomb"]
	var t := age / (SectorSim.IMPACT_LIFETIME if hit.destroyed else (0.78 if blast else 0.42))
	if t >= 1:
		return
	var size_m := float(hit.radius) * 1.65 if hit.destroyed else (29.0 if blast else 14.0)
	var size := clampf(view._pixels(center, size_m), 12, 240)
	var life := 1.0 - t
	var expansion := 1.0 - life * life * life
	var energy: bool = hit.style == "energy" and not hit.destroyed
	var color := _tint("energy", hit.source_team == "captain") if energy else FIRE
	if blast or energy:
		var r := size * expansion * (1.8 if hit.destroyed or hit.style == "bomb" else 1.25)
		draw_arc(p, r, 0, TAU, 72, Color(color, life * life * 0.65), 1 + size * 0.027 * life, true)
		draw_arc(p, r * 0.95, 0, TAU, 72, Color(HOT, life * life), 1.1, true)
	if blast:
		for i in (19 if hit.destroyed else 8):
			var axis := Vector2.from_angle(i * 2.4 + hit.seed)
			var at := p + axis * size * sqrt(expansion) * (0.55 + 0.4 * sin(i * 7))
			_puff(at, size * (0.38 + t * 0.52), Color(SMOKE, life * 0.72))
			var burn := clampf((t - (i % 5) * 0.068) * 1.6, 0, 1)
			if burn > 0 and burn < 1:
				_fire(at, size * (0.25 + 0.28 * sin(PI * burn)), 1 - burn)
	var normal := cam.unproject_position(center + Eye.world(Vector2.from_angle(hit.angle))) - p
	for i in (36 if hit.destroyed else 14):
		var spread := sin(hit.seed + i * 19.73)
		var axis := Vector2.from_angle(i * 2.4 if blast else normal.angle() + spread * 1.42)
		var dist := size * (1.5 + cos(hit.seed + i * 7.24))
		var at := p + axis * dist * (1.0 - life * life)
		var tail := at - axis * dist * minf(t * 1.8, 0.1 * life)
		draw_line(at, tail, Color(color, life), 2.6, true)
		draw_line(at, tail, Color(HOT, life), 1.0, true)
		if hit.destroyed and i % 3 == 0:
			var shard := axis.rotated(t * 12 + i) * size * 0.08 * life
			draw_line(at, at + shard, Color("292538", life), 4, true)
	_light(p, size * life, Color(color, life * life))
	_light(p, size * 0.56 * life * life, Color(Color.WHITE, life))
	_light(p, size * 2 * life * life, Color(HOT, life), 0.025)
