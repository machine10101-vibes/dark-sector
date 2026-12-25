extends Node2D

## All placement lives on the flight plane. In particular, never snap a salvo
## to a mesh's bounding sphere: it must be possible to lead a moving target.
const Eye := preload("res://world/flight_camera.gd")
const WEAPONS := ["pivot", "broadside", "starfall", "arc", "seeker", "flak"]
const GROUPS := {"pivot":"Main battery","broadside":"Broadside","starfall":"Starfall","arc":"Arc lance","seeker":"Seeker","flak":"Point defense"}
var group_time := 0.
const COLORS := [Color("81eaff"), Color("65f3f8"), Color("d2a4ff"), Color("ffb678"), Color("ff8fb0"), Color("ffe08a")]
const CHARGE_TIME := 1.15
var cam: Eye
var weapon := "pivot"
var aim := Vector2.INF
var pointer := -2
var charge := 0.0
var orders := {}
var blocked := false
var lead_visible := false
var command_bounds := Rect2()


func cancel() -> void:
	group_time = 0.
	orders.clear()
	pointer = -2
	charge = 0
	aim = Vector2.INF
	weapon = "pivot"


func select(action: String) -> void:
	if blocked or not Game.combat or Game.paused:
		return
	if action == "flak" and weapon == "flak" and pointer == -2:
		var sim = Game.sim
		if sim.salvo.remaining.flak <= 0. and sim.player.alive and not sim.hail_open and sim.hail_hold <= 0.:
			var dir: Vector2 = sim.salvo.counter_direction(sim.player)
			if not dir.is_zero_approx():
				orders.merge({"attack": "flak", "target": sim.player.pos + dir * Salvo.FLAK_RANGE, "counter": true}, true)
				weapon = "pivot"
		return
	if action in WEAPONS:
		pointer = -2
		charge = 0
		weapon = action
		group_time = 1.
		aim = Vector2.INF
	elif action == "lock":
		Game.sim.cycle_target()
	else:
		orders[action] = true


func handle(event: InputEvent) -> bool:
	if blocked or Game.paused or not Game.sim.player.alive:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M and not Game.sim.trial.is_empty():
			var keys := SectorSim.Penetration.CENTERS.keys()
			Game.sim.retarget(keys[(keys.find(Game.sim.actors[0].pin)+1)%keys.size()])
			return true
		if event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]:
			select(WEAPONS[event.keycode - KEY_1])
			aim = get_viewport().get_mouse_position()
			return true
		if event.keycode in [KEY_SHIFT, KEY_F, KEY_TAB]:
			select({KEY_SHIFT: "boost", KEY_F: "aegis", KEY_TAB: "lock"}[event.keycode])
			return true
		return false
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		return true
	if event is InputEventMouseMotion:
		if pointer == -1 or pointer == -2:
			aim = event.position
		return true
	if event is InputEventScreenDrag:
		if pointer == event.index:
			aim = event.position
		return true
	var id := -1
	if event is InputEventScreenTouch:
		id = event.index
	elif not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return false
	if event.pressed and pointer == -2:
		pointer = id
		aim = event.position
		charge = 0.0
	elif not event.pressed and pointer == id:
		aim = event.position
		if not (event is InputEventScreenTouch and event.canceled):
			_submit()
		pointer = -2
		charge = 0
		if id >= 0:
			aim = Vector2.INF
	return true


func _valid_point(sim, point: Vector2) -> bool:
	if weapon == "seeker":
		return sim.salvo.seeker_target(sim, point) != null
	if weapon in ["flak", "pivot", "arc"] and (point - sim.player.pos).is_zero_approx():
		return false
	if weapon in ["flak", "pivot"]:
		return true
	return sim.player.pos.distance_to(point) <= Salvo.RANGE


func _submit() -> void:
	orders.erase("counter")
	var point := cam.pick(aim, [])
	orders.merge({"attack": weapon, "target": point, "charge": charge}, true)
	if _valid_point(Game.sim, point) and Game.sim.salvo.remaining.get(weapon, 0.0) <= 0:
		weapon = "pivot"


func take_orders(delta: float) -> Dictionary:
	group_time = maxf(0.,group_time-delta)
	if not blocked and pointer != -2:
		if weapon == "pivot":
			_submit()
		elif weapon == "arc":
			charge = minf(1.0, charge + delta / CHARGE_TIME)
	var frame := orders
	orders = {}
	return frame


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel()


func _draw() -> void:
	lead_visible = false
	if not Game.combat or Game.sim == null or blocked:
		return
	var sim = Game.sim
	for strike in sim.salvo.active:
		if strike.kind in ["broadside", "starfall"] and strike.age < strike.duration + Salvo.STAGGER * (strike.points.size() - 1):
			var tint: Color = Color("ff805e") if strike.enemy else COLORS[WEAPONS.find(strike.kind)]
			if strike.enemy:
				_danger(strike)
			else:
				_footprint(strike.kind, strike.origin, strike.target, strike.points, tint, true)
	if Game.paused:
		return
	if weapon == "pivot" and sim.focus.get("kind") == "actor" and sim.player.alive:
		_lead_sight(sim)
	if not aim.is_finite():
		return
	var target := cam.pick(aim, [])
	var start: Vector2 = sim.player.pos
	var dist := start.distance_to(target)
	var valid := _valid_point(sim, target)
	var ink: Color = COLORS[WEAPONS.find(weapon)] if valid else Color("ff8662")
	if weapon in ["broadside", "starfall"]:
		_footprint(weapon, start, target, Salvo.pattern(weapon, start, target), ink, false)
	if weapon == "flak":
		_flak_sight(sim, start, start.direction_to(target), ink)
		return
	elif weapon == "seeker":
		_lock_ring(sim, target, ink)
	if weapon == "arc":
		_arc_sight(sim, start, target, valid)
		return
	if weapon == "pivot":
		var from := cam.unproject_position(Eye.world(start))
		draw_dashed_line(from, aim, Color(ink, .38), 1., 6.)
	for i in 4:
		var d := Vector2.from_angle(PI/2 * i)
		draw_line(aim + d * 4, aim + d * 12, ink, 1.5, true)
	if weapon != "pivot":
		var caption := "%.0f m   /   %.1f s" % [dist, Salvo.flight_time(weapon, dist)]
		if not valid:
			caption = "OUT OF RANGE"
		if weapon == "seeker":
			caption = "SEEKERS" if valid else "NO LOCK"
		var at := aim + Vector2(-110, 35)
		draw_string_outline(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 220, 14, 4, Color("051426"))
		draw_string(ThemeDB.fallback_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 220, 14, ink)


func _arc_sight(sim, start: Vector2, target: Vector2, valid: bool) -> void:
	var scale := clampf(get_viewport_rect().size.y / 780., 1., 2.4)
	var cooling: bool = sim.salvo.remaining.arc > 0.
	var armed := valid and not cooling and charge >= Salvo.ION_CHARGE
	var ink := Color("70f6ff") if armed else Color("ffc075")
	var caption := "FULL CHARGE" if armed else "CHARGE  %d%%" % int(charge * 100.)
	var contact := aim
	if not valid or cooling:
		caption = "RECHARGING" if cooling else "OUT OF RANGE"
		ink = Color("ff8568")
	else:
		var path: Dictionary = sim.salvo.arc_path(sim, start, target, sim.player.team, armed)
		if not path.hit.is_empty():
			contact = cam.unproject_position(Eye.world(path.end))
			if armed and path.hit.get("controller") == "npc":
				caption = "ION READY"
			var center := cam.unproject_position(Eye.world(path.hit.pos))
			var radius := maxf(24. * scale, center.distance_to(contact))
			for i in 4:
				var angle := PI * .5 * i
				draw_arc(center, radius, angle - .32, angle + .32, 12, Color(ink, .85), 2. * scale, true)
		if not path.swept.is_empty():
			caption += "   /   1 MISSILE" if path.swept.size() == 1 else "   /   %d MISSILES" % path.swept.size()
			for missile in path.swept:
				var m := cam.unproject_position(Eye.world(missile.pos, 5.))
				for i in 4:
					var angle := PI * .5 * i
					draw_arc(m, 14. * scale, angle, angle + 1., 8, ink, 2. * scale, true)
	var a := cam.unproject_position(Eye.world(start, 6.))
	var normal := a.direction_to(contact).orthogonal() * scale
	draw_line(a, contact, Color(ink, .12), 10. * scale, true)
	for side in [-1., 1.]:
		var delta: Vector2 = normal * side * (5. - 3. * charge)
		draw_line(a + delta, contact + delta, Color(ink, .6), scale, true)
	draw_dashed_line(a, contact, Color(ink, .94), scale, 7. * scale)
	if charge > 0. and valid and not cooling:
		for i in 10:
			var f := fposmod(sim.time * 1.7 + i * .1, 1.)
			var ray := Vector2.from_angle(i * 2.4 + sim.time * .8)
			var spark := a + ray * scale * (7. + (1. - f) * 30.)
			draw_line(spark, spark - ray * 7. * scale, Color(ink, f * charge), scale * 1.7, true)
		draw_circle(a, scale * (6. + 9. * charge), Color(ink, .23))
		draw_circle(a, 6. * scale * charge, Color.WHITE)
	draw_arc(aim, 21. * scale, 0., TAU, 48, Color("061526c2"), 5. * scale, true)
	if charge > 0.:
		draw_arc(aim, 21. * scale, -PI/2, TAU * charge - PI/2, 48, ink, 2.5 * scale, true)
	for i in 4:
		var ray := Vector2.from_angle(i * PI * .5)
		draw_line(aim + ray * 4. * scale, aim + ray * 11. * scale, ink, 1.5 * scale, true)
	_sight_label(caption, ink, maxf(scale, 1.5) if command_bounds.has_area() else scale)


func _sight_label(caption: String, ink: Color, scale: float) -> void:
	var font := ThemeKit.CONSOLE
	var pixels := roundi(16 * scale)
	var size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels) + Vector2(24, 6) * scale
	var viewport := get_viewport_rect().size
	var x := clampf(aim.x - size.x * .5, 4., viewport.x - size.x - 4.)
	var y := aim.y - size.y - 46. * scale
	var box := Rect2(Vector2(x, y).round(), size)
	if y < 70. * scale or box.intersects(command_bounds):
		box.position.y = roundf(aim.y + 46. * scale)
		if box.intersects(command_bounds):
			box.position.y = command_bounds.end.y + 4. * scale
	draw_rect(box, Color("031325ed"))
	draw_rect(box, Color(ink, .62), false, scale)
	draw_string(font, box.position + Vector2(0., font.get_ascent(pixels) + 3. * scale), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, pixels, ink)


# Show a pilot where to hold Pivot. Never move the actual firing point.
func _lead_sight(sim) -> void:
	var gun: Dictionary = sim.defs.ships[sim.player.class_id].gun
	var lead := HelmAssist.lead_point(sim.player, sim.focus, gun)
	if not lead.is_finite():
		return
	var mark := Eye.world(lead)
	var center := Eye.world(sim.focus.pos)
	if cam.is_position_behind(mark) or cam.is_position_behind(center):
		return
	var at := cam.unproject_position(mark)
	var target := cam.unproject_position(center)
	var gap := at.distance_to(target)
	var scale := clampf(get_viewport_rect().size.y / 800., 1., 2.6)
	if gap < 11. * scale or not get_viewport_rect().has_point(at):
		return
	lead_visible = true
	var aligned := aim.is_finite() and aim.distance_to(at) < 10. * scale
	var tint := Color("83ffcc") if aligned else Color("ffe092")
	var r := (7. if aligned else 9.) * scale
	var dir := at.direction_to(target)
	draw_dashed_line(at + dir * r, target, Color(tint, .58), scale, 4. * scale)
	for i in 4:
		var a := i * PI * .5
		var p := at + Vector2.from_angle(a) * r
		var q := at + Vector2.from_angle(a + PI * .5) * r
		draw_line(p, q, Color("051224"), 3.6 * scale, true)
		draw_line(p, q, tint, 1.5 * scale, true)
	draw_circle(at, scale * 1.7, tint)


func _lock_ring(sim, near: Vector2, ink: Color) -> void:
	var prey = sim.salvo.seeker_target(sim, near)
	if prey == null:
		return
	var center := Eye.world(prey.pos)
	if cam.is_position_behind(center):
		return
	var at := cam.unproject_position(center)
	var radius := at.distance_to(cam.unproject_position(center + cam.global_basis.x * float(sim.defs.ships[prey.class_id].radius) * 1.7)) + 8.0
	for i in 4:
		var turn: float = sim.time * 1.6 + i * PI * 0.5
		draw_arc(at, radius, turn, turn + 0.9, 14, ink, 2.0, true)
	draw_dashed_line(cam.unproject_position(Eye.world(sim.player.pos)), at, Color(ink, 0.4), 1.0, 7.0)


# All threat graphics are projected on the same plane as the actual damage.
func _danger(strike: Dictionary) -> void:
	var count := Salvo.pending(strike)
	if count == 0 or cam.is_position_behind(Eye.world(strike.target)):
		return
	var first: int = strike.points.size() - count
	var remaining: float = strike.duration + first * Salvo.STAGGER - strike.age
	var progress := clampf(1. - remaining / strike.duration, 0., 1.)
	var red := Color("ff654d")
	var radius := Salvo.SPLASH + Salvo.RADIUS * .55
	var edge := PackedVector2Array()
	var mid := cam.unproject_position(Eye.world(strike.target))
	for i in 65:
		var at := Eye.world(strike.target + Vector2.from_angle(TAU * i / 64.) * radius)
		if cam.is_position_behind(at):
			return
		edge.append(cam.unproject_position(at))
	draw_colored_polygon(edge.slice(0,64), Color(red, .035 + .075 * progress))
	draw_polyline(edge, Color(red,.24), 6., true)
	draw_polyline(edge, Color(red,.87), 1.5, true)
	var scale := clampf(get_viewport_rect().size.y / 775., 1., 2.25)
	for i in range(0,64,4):
		var ray := mid.direction_to(edge[i])
		draw_line(edge[i], edge[i] - ray * 6. * scale, red, scale, true)
		if i % 16 == 0:
			var tip := edge[i] + ray * (5. + 11. * (1. - progress)) * scale
			var wing := ray.orthogonal() * 7. * scale
			draw_colored_polygon(PackedVector2Array([tip,tip + ray * 9. * scale + wing,tip + ray * 9. * scale - wing]), red)
	for i in range(first, strike.points.size()):
		var mark := cam.unproject_position(Eye.world(strike.points[i]))
		var t: float = progress - (i - first) * Salvo.STAGGER / strike.duration
		var r := scale * (4. + (1. - t) * 7.)
		draw_circle(mark, r, Color("390e1a88"))
		draw_arc(mark, r, -PI/2, -PI/2 + TAU * maxf(.06,t), 24, Color("ffae77"), 1.6 * scale, true)
		draw_circle(mark, scale * 1.8, Color("ffcf94"))


func _flak_sight(sim, start: Vector2, dir: Vector2, ink: Color) -> void:
	if dir.is_zero_approx():
		return
	var hits: Dictionary = sim.salvo.flak_targets(sim.player, dir)
	var ready: bool = sim.salvo.remaining.flak <= 0.
	var armed: bool = ready and hits.count > 0
	var tint := Color("71ffd0") if armed else (ink if ready else Color("ff917a"))
	var scale := clampf(get_viewport_rect().size.y / 760., 1., 2.4)
	var muzzle := cam.unproject_position(Eye.world(start + dir * 26.))
	var last := PackedVector2Array()
	for layer in range(1, 5):
		var row := PackedVector2Array()
		for i in 33:
			var angle := lerpf(-Salvo.FLAK_ARC, Salvo.FLAK_ARC, i / 32.)
			var at := Eye.world(start + dir.rotated(angle) * Salvo.FLAK_RANGE * layer * .25)
			if cam.is_position_behind(at):
				return
			row.append(cam.unproject_position(at))
		draw_polyline(row, Color(tint, .76 if layer == 4 else .26), 1.3 * scale, true)
		last = row
	var area := PackedVector2Array([muzzle])
	area.append_array(last)
	draw_colored_polygon(area, Color(tint, .085))
	for i in [0, 32]:
		draw_line(muzzle, last[i], Color(tint,.82), scale * 1.6, true)
	draw_dashed_line(muzzle, last[16], Color(tint,.4), scale, 8. * scale)
	for round_ in hits.rounds:
		var point := cam.unproject_position(Eye.world(round_.pos,5.))
		draw_arc(point, 12. * scale, 0., TAU, 20, tint, 1.6 * scale, true)
	for i in 4:
		var phase := PI * .5 * i
		draw_arc(aim, 20. * scale, phase - .51, phase + .51, 14, tint, 2. * scale, true)
		draw_line(aim + Vector2.from_angle(phase) * scale * 9., aim + Vector2.from_angle(phase) * scale * 16., tint, 2. * scale)
	var caption := "FLAK   /   %d m" % int(Salvo.FLAK_RANGE)
	if armed:
		caption = "INTERCEPT   /   %d" % hits.count
	elif not ready:
		caption = "RECHARGING"
	_sight_label(caption, tint, maxf(scale, 1.45) if command_bounds.has_area() else scale)


func _footprint(kind: String, origin: Vector2, target: Vector2, points: Array, ink: Color, fixed: bool) -> void:
	var direction := origin.direction_to(target)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	# Positive angles in canvas space point clockwise. Offset each semicircle
	# outward so the two end missiles sit inside the broadside capsule.
	var across := direction.rotated(PI / 2)
	var wide := kind == "broadside"
	var radius := 20.0 if wide else Salvo.RADIUS
	var half_width: float = points.front().distance_to(points.back()) * 0.5 if wide else 0.0
	var outline := PackedVector2Array()
	for i in 64:
		var theta := TAU * i / 64.0
		var edge := target + Vector2.from_angle(theta + direction.angle()) * radius
		edge += across * (half_width if i < 32 else -half_width)
		outline.append(cam.unproject_position(Eye.world(edge)))
	draw_colored_polygon(outline, Color(ink, 0.08))
	outline.append(outline[0])
	draw_polyline(outline, Color(ink, 0.16), 5, true)
	for i in 64:
		if fixed or i % 2 == 0:
			draw_line(outline[i], outline[i+1], Color(ink, 0.86), 1.6, true)
	for p in points:
		var pos := cam.unproject_position(Eye.world(p))
		draw_arc(pos, 5.0, -2.7, 1.8, 16, Color(ink, 0.75), 1.3, true)
		draw_circle(pos, 1.6, ink)
