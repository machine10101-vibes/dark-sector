extends Node2D

## Only the instruments are drawn on canvas. All flight geometry lives in Stage.
const Eye := preload("res://world/flight_camera.gd")
const Stage := preload("res://world/flight_stage.gd")
var cam := Eye.new()
var stage: Stage
var pending_click: Array = []
var font: Font
var labels: Array[Rect2] = []


func _ready() -> void:
	font = ThemeDB.fallback_font
	add_child(cam)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if stage != null:
		stage.visible = is_visible_in_tree()


func snap() -> void:
	if stage != null:
		remove_child(stage)
		stage.queue_free()
	pending_click.clear()
	stage = Stage.new()
	add_child(stage)
	stage.build(Game.sim)
	cam.reset(Game.sim.player)
	cam.follow(Game.sim.player, Game.zoom, 0.0)
	stage.sync(Game.sim, cam)
	queue_redraw()


func _process(delta: float) -> void:
	if Game.mode != "sector" or Game.sim == null or stage == null:
		return
	if not Game.paused:
		Game.sim.tick(delta, _cmd())
	cam.follow(Game.sim.player, Game.zoom, delta)
	stage.sync(Game.sim, cam)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if Game.mode != "sector":
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		cam.orbit(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(-1.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
			pending_click = [cam.pick(event.position, stage.targets), "inspect"]
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
			pending_click = [cam.pick(event.position, stage.targets), "use"]
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_QUOTELEFT or event.physical_keycode == KEY_QUOTELEFT:
			if Game.view != "free":
				cam.cycle()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_EQUAL or event.keycode == KEY_KP_ADD:
			_zoom(1.0)
		elif event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
			_zoom(-1.0)


func _zoom(direction: float) -> void:
	var z := Game.zoom
	# Zooming out takes a longer step so the Reach is a few notches away, not a long scroll.
	if direction > 0.0:
		z *= 1.16
	else:
		z /= 1.42
	Game.zoom = clampf(z, Game.MIN_ZOOM, Game.MAX_ZOOM)


func _cmd() -> Dictionary:
	if not Game.sim.player.alive:
		return {}
	var rot := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		rot -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		rot += 1.0
	var strafe := 0.0
	if Input.is_key_pressed(KEY_Q):
		strafe -= 1.0
	if Input.is_key_pressed(KEY_E):
		strafe += 1.0
	var cmd := {
		"thrust": 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0,
		"retro": 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0,
		"rot": rot,
		"strafe": strafe,
		"fire": Input.is_key_pressed(KEY_SPACE),
		"aim": cam.pick(get_viewport().get_mouse_position(), stage.targets),
	}
	if pending_click.size() >= 2:
		cmd["world_click"] = pending_click
		pending_click = []
	return cmd


func _draw() -> void:
	if Game.sim == null or stage == null or Game.mode != "sector":
		return
	var sim = Game.sim
	labels.clear()
	var keel := Eye.world(sim.player.pos)
	labels.append(Rect2(cam.unproject_position(keel), Vector2.ZERO).grow(_pixels(keel, 38)))
	if Game.zoom < 0.45 or cam.mode == "tactical":
		_ring(sim.pocket_pos, sim.defs.system.pocket.radius, Color("a9d3c479"))
		_ring(sim.planet("vellum").pos, sim.defs.system.zones.green.radius, Color("8aa89692"))
		_ring(sim.nest_pos, sim.defs.system.zones.amber.radius, Color("c4923a92"))
	for shot in sim.projectiles:
		var speed := float(shot.vel.length())
		if shot.team == "mothership":
			var at := Eye.world(shot.pos)
			if not cam.is_position_behind(at):
				var pixel := cam.unproject_position(at)
				var r := clampf(_pixels(at, shot.size), 3, 42)
				draw_circle(pixel, r + 2, Color("ff354a88"))
				draw_circle(pixel, r, Color("ff934e"))
				draw_circle(pixel, r * 0.55, Color("fff3bd"))
		var span := 10.0
		if speed > 1.0:
			span = clampf(speed * 0.02, 10.0, 28.0)
		var dir: Vector2 = shot.vel / speed if speed > 1.0 else Vector2.RIGHT
		var tail: Vector2 = shot.pos - dir * span
		var col := Color("e7b15a") if shot.team == "captain" else Color("ff8770")
		_line(Eye.world(tail), Eye.world(shot.pos), Color(col, 0.35), 3.2)
		_line(Eye.world(shot.pos - dir * 4.0), Eye.world(shot.pos), col, 2.2)
	if sim.player.alive:
		_health(sim.player)
		_gun_lane(sim)
	_impacts(sim)
	if not sim.focus.is_empty():
		_brackets(sim.focus)
		if sim.player.vel.length() > 8:
			_line(Eye.world(sim.player.pos), Eye.world(sim.player.pos + sim.player.vel * 0.35), Color("f7eed659"), 1.0)
		_gather(sim)
	var encounter := {}
	for actor in sim.actors:
		if actor.alive and actor.has("boss_rank"):
			var range_m: float = actor.pos.distance_to(sim.player.pos)
			if range_m < 1500 or (encounter.is_empty() and actor.id == sim.focus.get("id")):
				encounter = actor
			_boss_contact(actor, range_m)
			continue
		if actor.alive and cam.global_position.distance_to(Eye.world(actor.pos)) < 2200:
			_health(actor)
			_label(Eye.world(actor.pos), actor.name, 28, Color("ffb68e") if actor.team == "red_keel" else Color("c5dbff"))
	for item in sim.craft:
		if item.state != "docked":
			_label(Eye.world(item.pos), "%s  %s" % [item.name, item.state], 14, Color("b7e7d5"))
			if item.def_id in ["survey_probe", "pathfinder"] and item.state == "working":
				_progress(Eye.world(item.pos), 18, float(item.layers_done) / 7.0)
	for wreck in sim.wrecks:
		if wreck.has("boss_rank"):
			if not wreck.stripped:
				_label(Eye.world(wreck.pos), "%02d • %s  /  Loot" % [wreck.boss_rank, wreck.name], wreck.radius, Color("79ffcb"))
				if wreck.id == sim.focus.get("id") and encounter.is_empty():
					encounter = wreck
			continue
		_label(Eye.world(wreck.pos), wreck.name + ("  stripped" if wreck.stripped else "  wreck rights"), 22, Color("d29b83"))
	var base := Eye.world(sim.pocket_pos, Stage.LATCH_Y)
	var frozen: bool = sim.claim.get("frozen", false)
	_label(base, "Hollow Latch" + ("  /  frozen stake" if frozen else ""), 105, Color("d7e6c8"))
	if sim.defs.system.has("city"):
		_label(Eye.world(sim.city_pos, -48.0), str(sim.defs.system.city.name), float(sim.defs.system.city.radius), Color("e7b15a"))
		if Game.zoom < 0.45 or cam.mode == "tactical":
			_ring(sim.city_pos, float(sim.defs.system.city.radius), Color("e7b15a66"))
	for body in sim.planets:
		_label(Eye.world(body.pos), body.name, body.radius, Color("d5e3fb"))
	for region in sim.chart_regions:
		_ring(region.pos, float(region.radius), Color("d7e6c855"))
		_label(Eye.world(region.pos), str(region.name), float(region.radius), Color("d7e6c8"))
	_label(Vector3.ZERO, sim.defs.system.star.name, sim.defs.system.star.radius, Color("ffca7e"))
	if Game.zoom < 0.45 or cam.mode == "tactical":
		_label(Eye.world(sim.nest_pos), "The Slat — amber", 120, Color("edbc68"))
		for mark in sim.belt_marks:
			_label(Eye.world(mark.pos), mark.name, 20, Color("cbb892"))
	if sim.beacon.has("pos"):
		var point := Eye.world(sim.beacon.pos)
		_progress(point, 12, 1)
		_label(point, sim.beacon.name + " " + sim.beacon.get("line", ""), 18, Color("f0c27a"))
	if sim.hover.get("id", "") != sim.focus.get("id", ""):
		_pointer(sim.hover, Color("cbb892"))
	_pointer(sim.focus, Color("ffca7e"))
	_scale_bar(sim.player.pos)
	if not encounter.is_empty():
		_boss_status(sim, encounter)


func _boss_contact(boss: Dictionary, distance: float) -> void:
	var center := Eye.world(boss.pos)
	if boss.ai.charge > 0:
		for velocity in SectorSim.Motherships.salvo(boss):
			var start := center + Eye.world(velocity.normalized() * boss.radius)
			var end := center + Eye.world(velocity * 2.5)
			_line(start, end, Color("ff705685"), 1.6)
	if cam.is_position_behind(center):
		return
	var pos := cam.unproject_position(center)
	if distance > 3600 or Game.zoom < 0.08:
		if get_viewport_rect().has_point(pos):
			draw_circle(pos, 9, Color("210f19"))
			draw_arc(pos, 10, 0, TAU, 16, Color("ff8265"), 1.5, true)
			draw_string(font, pos + Vector2(-10, 4), str(int(boss.boss_rank)), HORIZONTAL_ALIGNMENT_CENTER, 20, 11, Color("ffd6ad"))
	else:
		_label(center, "%02d • %s" % [boss.boss_rank, boss.name], boss.radius, Color("ff977c"))


func _boss_status(sim, target: Dictionary) -> void:
	var rank := int(target.boss_rank)
	var spec: Dictionary = sim.defs.system.bosses[rank - 1]
	var offset: Vector2 = target.pos - sim.player.pos
	var degrees := rad_to_deg(wrapf(offset.angle() - sim.player.rot, -PI, PI))
	var steer := "Ahead" if absf(degrees) < 3 else "%s  %.0f°" % ["A" if degrees < 0 else "D", absf(degrees)]
	var pos := Vector2(get_viewport_rect().size.x * 0.5 - 146, 12)
	var color := Color(spec.color)
	var detail := "%d m    •    %s" % [offset.length(), steer]
	var fraction := 1.0
	if target.has("stripped"):
		color = Color("79ffcb")
		detail += "    •    Right-click within %d m" % SectorSim.Motherships.LOOT_RANGE
	else:
		fraction = float(target.hp) / float(target.max_hp)
		if target.ai.charge > 0:
			detail = "%s   /   %.1f s   •   Dodge" % [spec.special, target.ai.charge]
			color = Color("ff795e")
		elif fraction <= 0.5:
			detail += "    •    Enraged"
	draw_rect(Rect2(pos, Vector2(372, 66)), Color("080c17eb"))
	draw_rect(Rect2(pos, Vector2(3, 66)), color)
	_text(pos + Vector2(14, 21), "%02d  /  %s" % [rank, spec.name], color)
	if target.has("hp"):
		_text(pos + Vector2(256, 21), "%d / %d" % [ceilf(target.hp), target.max_hp], Color("f6e4d2"))
	draw_rect(Rect2(pos + Vector2(14, 30), Vector2(344, 5)), Color("3c3742"))
	draw_rect(Rect2(pos + Vector2(14, 30), Vector2(344 * fraction, 5)), color)
	_text(pos + Vector2(14, 55), detail, Color("f6e4d2"))


func _pixels(center: Vector3, radius: float) -> float:
	var edge := center + cam.global_basis.x * radius
	return cam.unproject_position(center).distance_to(cam.unproject_position(edge))


func _line(a: Vector3, b: Vector3, color: Color, width: float) -> void:
	if not cam.is_position_behind(a) and not cam.is_position_behind(b):
		draw_line(cam.unproject_position(a), cam.unproject_position(b), color, width, true)


func _ring(center: Vector2, radius: float, color: Color) -> void:
	var previous := Eye.world(center + Vector2.RIGHT * radius)
	for i in range(1, 129):
		var point := Eye.world(center + Vector2.from_angle(i * TAU / 128) * radius)
		_line(previous, point, color, 1.1)
		previous = point


func _health(ship: Dictionary) -> void:
	var center := Eye.world(ship.pos)
	if cam.is_position_behind(center):
		return
	var frac := clampf(float(ship.hp) / maxf(1, ship.max_hp), 0, 1)
	var pos := cam.unproject_position(center) - Vector2(22, _pixels(center, 29) + 10)
	draw_rect(Rect2(pos, Vector2(44, 3)), Color("12141d"))
	draw_rect(Rect2(pos, Vector2(44 * frac, 3)), Color("bfe6cf") if frac > 0.35 else Color("ff6954"))


func _label(point: Vector3, text: String, radius: float, color: Color) -> void:
	if cam.is_position_behind(point):
		return
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	var center := cam.unproject_position(point)
	var dy := _pixels(point, radius) + 9
	var pos := center + Vector2(-size.x * 0.5, dy)
	if pos.y + size.y > get_viewport_rect().size.y - 44:
		pos.y = center.y - dy - size.y
	for at in [pos, center - Vector2(dy + size.x, 0), center + Vector2(dy, 0)]:
		var box := Rect2(at, size)
		if not get_viewport_rect().encloses(box) or (at.y < 150 and at.x < 646):
			continue
		if labels.any(func(prior): return box.intersects(prior)):
			continue
		labels.append(box.grow(4))
		_text(at + Vector2(0, 14), text, color)
		return


func _text(pos: Vector2, text: String, color: Color) -> void:
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color("070913e5"))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)


func _gun_lane(sim) -> void:
	var stats := Fit.stats(sim.defs, sim.player)
	var reach := float(stats.gun.range)
	if Game.zoom > 0.16:
		_ring(sim.player.pos, reach, Color(0.91, 0.75, 0.42, 0.28))
	var nose: Vector2 = sim.player.pos + Vector2.from_angle(sim.player.rot) * 36.0
	_line(Eye.world(sim.player.pos), Eye.world(nose), Color("e7b15a88"), 1.4)
	var solved: Dictionary = sim.solution()
	if float(solved.get("lead_m", 0.0)) > 12.0 and sim.focus.has("pos"):
		var lead: Vector2 = solved.lead
		var mark := Eye.world(lead)
		if not cam.is_position_behind(mark):
			var at := cam.unproject_position(mark)
			draw_line(at + Vector2(-7, 0), at + Vector2(7, 0), Color("ffe2a4cc"), 1.4, true)
			draw_line(at + Vector2(0, -7), at + Vector2(0, 7), Color("ffe2a4cc"), 1.4, true)
			_line(Eye.world(sim.focus.pos), mark, Color("ffe2a444"), 1.0)


func _brackets(mark: Dictionary) -> void:
	if not mark.has("pos"):
		return
	var center := Eye.world(mark.pos)
	if cam.is_position_behind(center):
		return
	var radius := _pixels(center, float(mark.get("radius", 18.0))) + 12.0
	var pos := cam.unproject_position(center)
	var color := Color("ff8770") if str(mark.get("team", "")) == "red_keel" else Color("ffca7e")
	var arm := 11.0
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var origin: Vector2 = pos + corner * radius
		draw_line(origin, origin - Vector2(corner.x, 0) * arm, color, 1.6, true)
		draw_line(origin, origin - Vector2(0, corner.y) * arm, color, 1.6, true)


func _impacts(sim) -> void:
	for hit in sim.impacts:
		var center := Eye.world(hit.pos)
		if cam.is_position_behind(center):
			continue
		var pos := cam.unproject_position(center) + Vector2(8, -16.0 - float(hit.age) * 36.0)
		var fade := 1.0 - float(hit.age) / 1.15
		_text(pos, "-%d" % int(ceil(float(hit.amount))), Color(1.0, 0.45, 0.35, fade))


func _pointer(mark: Dictionary, color: Color) -> void:
	if not mark.has("pos"):
		return
	var center := Eye.world(mark.pos)
	if mark.kind == "latch":
		center.y = Stage.LATCH_Y
	var node := {}
	if mark.kind == "node":
		node = PlasmaHarvest.by_id(Game.sim, mark.id)
		if not node.is_empty():
			center = Stage.field_center(node)
	if cam.is_position_behind(center):
		return
	var radius := _pixels(center, mark.radius) + 7
	draw_arc(cam.unproject_position(center), radius, 0, TAU, 96, color, 1.4, true)
	if not node.is_empty():
		_label(center, node.name + "  " + PlasmaHarvest.load_line(Game.sim, node), mark.radius, color)


func _progress(center: Vector3, radius: float, fraction: float) -> void:
	if not cam.is_position_behind(center):
		draw_arc(cam.unproject_position(center), radius, -PI/2, -PI/2 + TAU * fraction, 64, Color("b2edff"), 2, true)


func _gather(sim) -> void:
	if float(sim.gather.get("extend", 0)) < 0.02:
		return
	var pose := BodyRender.aim_pose(sim)
	var muzzle := Eye.world(pose.muzzle, 6)
	_line(Eye.world(pose.housing, 6), muzzle, Color("a3afba"), 5)
	if not pose.active or pose.node.is_empty():
		return
	var center := Stage.field_center(pose.node)
	if stage.fields.has(pose.node.id):
		center = stage.fields[pose.node.id].position
	var impact := center + (muzzle - center).normalized() * float(pose.node.size) * 0.86
	_line(muzzle, impact, Color("35bbff66"), 10)
	_line(muzzle, impact, Color("d9f6ff"), 2.5)
	for i in 6:
		var angle := i * 2.4 + float(sim.time) * 6
		_line(impact, impact + Eye.world(Vector2.from_angle(angle) * 9, 7), Color("ffcb82"), 1.5)
	_progress(center, _pixels(center, pose.node.size) + 12, sim.gather.progress)


func _scale_bar(pos: Vector2) -> void:
	var scale_px := _pixels(Eye.world(pos), 1.0)
	var raw := 140.0 / maxf(scale_px, 0.001)
	var unit := pow(10.0, floor(log(raw) / log(10.0)))
	var metres := unit * (5 if raw >= 5 * unit else 2 if raw >= 2 * unit else 1)
	var end := get_viewport_rect().size - Vector2(36, 58)
	var start := end - Vector2(metres * scale_px, 0)
	draw_polyline(PackedVector2Array([start + Vector2.UP * 6, start, end, end + Vector2.UP * 6]), Color("cbb892"), 1.5)
	_text(start - Vector2(0, 10), "%d m" % int(metres), Color("cbb892"))
