extends Node2D

## Only the instruments are drawn on canvas. All flight geometry lives in Stage.
const Eye := preload("res://world/flight_camera.gd")
const Stage := preload("res://world/flight_stage.gd")
var cam := Eye.new()
var director := preload("res://world/fire_control.gd").new()
var effects := preload("res://world/battle_fx.gd").new()
var mapping := false
var outfitting := false
var helm_zoom := 0.9
var return_zoom := .9
var combat_zoom := 0.9
var stage: Stage
var pending_click: Array = []
var press_at := Vector2.INF
var press_dragged := false
var font: Font
var labels: Array[Rect2] = []


func _ready() -> void:
	font = ThemeDB.fallback_font
	add_child(cam)
	director.cam = cam
	add_child(director)
	add_child(effects)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if stage != null:
		stage.visible = is_visible_in_tree()


func snap() -> void:
	if stage != null:
		remove_child(stage)
		stage.queue_free()
	pending_click.clear()
	director.cancel()
	effects.reset()
	helm_zoom = Game.zoom
	return_zoom = Game.zoom if Game.zoom >= .04 else .9
	combat_zoom = 0.9
	press_at = Vector2.INF
	stage = Stage.new()
	add_child(stage)
	stage.build(Game.sim)
	cam.reset(Game.sim.player)
	cam.follow(Game.sim.player, Game.zoom, 0.0)
	stage.sync(Game.sim, cam)
	queue_redraw()


func set_combat(enabled: bool) -> void:
	if Game.combat == enabled or Game.duel:
		return
	director.cancel()
	pending_click.clear()
	press_at = Vector2.INF
	Game.combat = enabled
	if enabled:
		helm_zoom = Game.zoom
		Game.zoom = combat_zoom
	else:
		combat_zoom = Game.zoom
		Game.zoom = helm_zoom
	cam.follow(Game.sim.player, Game.zoom, 0)


func set_mapping(active: bool) -> void:
	mapping = active
	press_at = Vector2.INF
	pending_click.clear()
	effects.visible = not active
	director.visible = not active
	if not active:
		cam.make_current()
	queue_redraw()


func set_outfitting(active: bool) -> void:
	outfitting = active
	set_mapping(active)
	stage.visible = not active and is_visible_in_tree()


func _process(delta: float) -> void:
	if mapping:
		# Unlike the compass, the shipyard keeps fabrication and the world clock running.
		if outfitting and Game.mode == "sector" and Game.sim != null and not Game.paused:
			Game.sim.tick(delta, {"brake": 1.} if Game.sim.in_city() else {})
		return
	if Game.mode != "sector" or Game.sim == null or stage == null:
		return
	var finished := Game.fight_over()
	if finished and not Game.paused:
		# Hold the last framing and result, but let the hull flare and cool.
		Game.sim.time += delta
		Game.sim.salvo.cool(delta)
		for hull in [Game.sim.player] + Game.sim.actors:
			hull.hurt_cd = maxf(0, hull.hurt_cd - delta)
			hull.flash = maxf(0, hull.flash - delta * 6.5)
			hull.recoil = maxf(0, hull.recoil - delta * 5.)
			hull.spool = maxf(0, hull.spool - delta * 2.)
			hull.yaw_rate = 0.
		Game.sim.projectiles.clear()
		Game.sim.salvo.seekers.clear()
		# Keep the killing Arc visible without resolving any more damage.
		var beams: Array = Game.sim.salvo.active.filter(func(v): return v.kind == "arc" and v.age < v.duration + Salvo.FADE)
		for beam in beams:
			beam.age += delta
		Game.sim.salvo.active = beams
		Game.sim.age_effects(delta)
	elif not Game.paused:
		var cmd := _cmd()
		if Game.combat:
			cmd.merge(director.take_orders(delta))
		Game.sim.tick(delta, cmd)
	if not finished:
		cam.follow(Game.sim.player, Game.zoom, delta)
	stage.battery_active = Game.combat and director.weapon in ["arc","pivot","flak"]
	stage.battery_charge = director.charge
	stage.battery_aim = INF
	if Game.combat and director.aim.is_finite() and not director.blocked:
		var point := cam.pick(director.aim,[])
		if point.length() < cam.far:
			stage.battery_aim = Game.sim.player.pos.angle_to_point(point)
	elif Game.sim.focus.get("kind") == "actor":
		stage.battery_aim = Game.sim.player.pos.angle_to_point(Game.sim.focus.pos)
	stage.sync(Game.sim, cam)
	director.visible = not cam.deck
	director.queue_redraw()
	effects.sync(Game.sim, cam, stage.fleet, stage.fields)
	queue_redraw()


func _input(event: InputEvent) -> void:
	# A held cannon or charge can cross the HUD. Always release its pointer.
	if Game.combat and director.pointer != -2:
		var mouse_up: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and director.pointer == -1
		var finger_up: bool = event is InputEventScreenTouch and event.index == director.pointer
		if (mouse_up or finger_up) and not event.pressed:
			director.handle(event)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if mapping or Game.mode != "sector":
		return
	if cam.deck and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		cam.orbit(event.relative)
		get_viewport().set_input_as_handled()
		return
	if Game.combat:
		if director.handle(event):
			get_viewport().set_input_as_handled()
			return
		if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		cam.orbit(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and press_at != Vector2.INF and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var slack := 14.0 * ScreenKit.view_per_window()
		if not press_dragged and event.position.distance_to(press_at) > slack:
			press_dragged = true
		if press_dragged:
			cam.orbit(event.relative)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not cam.overview() and not press_dragged and press_at != Vector2.INF and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
			pending_click = [cam.pick(event.position, stage.targets), "inspect"]
			get_viewport().set_input_as_handled()
		press_at = Vector2.INF
		press_dragged = false
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(-1.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
			press_at = event.position
			press_dragged = false
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not cam.overview() and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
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


func queue_verb(verb: String) -> void:
	if stage == null or Game.sim == null or Game.paused or not bool(Game.sim.player.alive):
		return
	var at := cam.pick(get_viewport().get_mouse_position(), stage.targets)
	if not Game.sim.focus.is_empty() and Game.sim.focus.has("pos"):
		at = Game.sim.focus.pos
	pending_click = [at, verb]


func toggle_galaxy() -> void:
	if Game.combat or cam.deck:
		return
	if Game.zoom < .01:
		Game.zoom = return_zoom
	else:
		return_zoom = Game.zoom if Game.zoom >= .04 else .9
		Game.zoom = Game.MIN_ZOOM
	pending_click.clear()
	press_at = Vector2.INF


func _zoom(direction: float) -> void:
	if cam.deck:
		cam.deck_zoom = clampf(cam.deck_zoom * pow(1.15,direction),.6,1.6)
		return
	var z := Game.zoom
	# Zooming out takes a longer step so the Reach is a few notches away, not a long scroll.
	if direction > 0.0:
		z *= 1.46 if z < .05 else 1.16
	else:
		z /= 1.42
	Game.zoom = clampf(z, 0.28, 1.45) if Game.combat else clampf(z, Game.MIN_ZOOM, Game.MAX_ZOOM)


func _cmd() -> Dictionary:
	var given := Game.orders
	Game.orders = {}
	if not Game.sim.player.alive or (Game.combat and director.blocked):
		return {}
	var rot := float(Game.helm.get("rot", 0.0))
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		rot -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		rot += 1.0
	var strafe := float(Game.helm.get("strafe", 0.0))
	if Input.is_key_pressed(KEY_Q):
		strafe -= 1.0
	if Input.is_key_pressed(KEY_E):
		strafe += 1.0
	var thrust := 1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else float(Game.helm.get("thrust", 0.0))
	var retro := 1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else float(Game.helm.get("retro", 0.0))
	var cmd := {
		"thrust": thrust,
		"retro": retro,
		"rot": clampf(rot, -1.0, 1.0),
		"strafe": clampf(strafe, -1.0, 1.0),
		"fire": Input.is_key_pressed(KEY_SPACE) or bool(Game.helm.get("fire", false)),
		"brake": 1.0 if Input.is_key_pressed(KEY_X) else float(Game.helm.get("brake", 0.0)),
		"aim": cam.pick(get_viewport().get_mouse_position(), stage.targets),
	}
	cmd.merge(given)
	if pending_click.size() >= 2:
		cmd["world_click"] = pending_click
		pending_click = []
	return cmd


func _draw() -> void:
	if mapping or Game.sim == null or stage == null or Game.mode != "sector" or cam.deck:
		return
	var sim = Game.sim
	if cam.overview():
		if cam.zoom_now >= .01:
			return
		# At this scale, the whole system fits under a single sight.
		var center := cam.unproject_position(Vector3.ZERO)
		var amber := Color("ffbc7b")
		draw_arc(center,20.,0.,TAU,64,Color(amber,.46),1.,true)
		for i in 4:
			var angle := i*PI*.5
			draw_arc(center,23.,angle-.21,angle+.21,12,amber,1.8,true)
		_text(center+Vector2(31,5),"ASHEN REACH",amber)
		return
	if Game.combat:
		_tells(sim)
		for actor in sim.actors:
			if actor.alive:
				_battle_hull(actor, Color("ff7050"))
		if sim.player.alive:
			_battle_hull(sim.player, Color("8aeeff"))
		_wing_marks(sim)
		_offscreen(sim)
		_draw_pilots()
		return
	labels.clear()
	var keel := Eye.world(sim.player.pos)
	labels.append(Rect2(cam.unproject_position(keel), Vector2.ZERO).grow(_pixels(keel, 38)))
	_draw_pilots()
	if Game.zoom < 0.45 or cam.mode == "tactical":
		_ring(sim.pocket_pos, sim.defs.system.pocket.radius, Color("a9d3c479"))
		_ring(sim.planet("vellum").pos, sim.defs.system.zones.green.radius, Color("8aa89692"))
		_ring(sim.nest_pos, sim.defs.system.zones.amber.radius, Color("c4923a92"))
	for shot in sim.projectiles:
		var speed := float(shot.vel.length())
		var look := _shot_look(str(shot.get("style", "pulse")))
		var span: float = look.span
		if speed > 1.0:
			span = clampf(speed * 0.018, span * 0.7, span)
		var dir: Vector2 = shot.vel / speed if speed > 1.0 else Vector2.RIGHT
		var tail: Vector2 = shot.pos - dir * span
		var col: Color = look.color
		_line(Eye.world(tail), Eye.world(shot.pos), Color(col, 0.22), look.width + 2.2)
		_line(Eye.world(shot.pos - dir * look.head), Eye.world(shot.pos), col, look.width)
		var head := Eye.world(shot.pos, 2.4)
		if not cam.is_position_behind(head):
			var at := cam.unproject_position(head)
			draw_circle(at, 2.2 + look.width, Color(col, 0.9))
			if str(shot.get("style", "")) in ["coil", "boss_raider", "boss_patrol"]:
				draw_arc(at, 6.0 + look.width, 0, TAU, 20, Color(col, 0.75), 1.3, true)
		if look.twin:
			var side: Vector2 = dir.orthogonal() * 3.4
			_line(Eye.world(tail + side), Eye.world(shot.pos + side), Color(col, 0.55), look.width * 0.8)
			_line(Eye.world(tail - side), Eye.world(shot.pos - side), Color(col, 0.55), look.width * 0.8)
	_tells(sim)
	_wing_marks(sim)
	_course(sim)
	for blast in sim.blasts:
		_blast_ring(blast)
	if sim.player.alive:
		_health(sim.player)
		_gun_lane(sim)
	_impacts(sim)
	if not sim.focus.is_empty():
		if not sim.gather.active or sim.focus.get("id") != sim.gather.target:
			_brackets(sim.focus)
		if sim.player.vel.length() > 8:
			_line(Eye.world(sim.player.pos), Eye.world(sim.player.pos + sim.player.vel * 0.35), Color("f7eed659"), 1.0)
	_gather(sim)
	for actor in sim.actors:
		if actor.alive and cam.global_position.distance_to(Eye.world(actor.pos)) < 2200:
			_health(actor)
			_label(Eye.world(actor.pos), actor.name, 28, Color("ffb68e") if actor.team == "red_keel" else Color("c5dbff"))
	for item in sim.craft:
		if item.state != "docked":
			_label(Eye.world(item.pos), "%s  %s" % [item.name, item.state], 14, Color("b7e7d5"))
			if item.def_id in ["survey_probe", "pathfinder"] and item.state == "working":
				_progress(Eye.world(item.pos), 18, float(item.layers_done) / 7.0)
	for wreck in sim.wrecks:
		_label(Eye.world(wreck.pos), wreck.name + ("  stripped" if wreck.stripped else "  wreck rights"), 22, Color("d29b83"))
	var base := Eye.world(sim.pocket_pos, Stage.LATCH_Y)
	var frozen: bool = sim.claim.get("frozen", false)
	_label(base, "Hollow Latch" + ("  /  frozen stake" if frozen else ""), 105, Color("d7e6c8"))
	if sim.defs.system.has("city"):
		_label(Eye.world(sim.city_pos, -48.0), str(sim.defs.system.city.name), float(sim.defs.system.city.radius), Color("5ad7f0"))
		if Game.zoom < 0.45 or cam.mode == "tactical":
			_ring(sim.city_pos, float(sim.defs.system.city.radius), Color("3ec8e066"))
	for body in sim.planets:
		_label(Eye.world(body.pos), body.name, body.radius, Color("d5e3fb"))
	for region in sim.chart_regions:
		_ring(region.pos, float(region.radius), Color("d7e6c855"))
		_label(Eye.world(region.pos), str(region.name), float(region.radius), Color("d7e6c8"))
	_label(Vector3.ZERO, sim.defs.system.star.name, sim.defs.system.star.radius, Color("ffca7e"))
	if Game.zoom < 0.45 or cam.mode == "tactical":
		_label(Eye.world(sim.nest_pos), "The Slat — amber", 120, Color("edbc68"))
		for mark in sim.belt_marks:
			_label(Eye.world(mark.pos), mark.name, 20, Color("8ec4d4"))
	if sim.beacon.has("pos"):
		var point := Eye.world(sim.beacon.pos)
		_progress(point, 12, 1)
		_label(point, sim.beacon.name + " " + sim.beacon.get("line", ""), 18, Color("f0c27a"))
	if sim.hover.get("id", "") != sim.focus.get("id", ""):
		_pointer(sim.hover, Color("8ec4d4"))
	_pointer(sim.focus, Color("ffca7e"))
	_scale_bar(sim.player.pos)


func _battle_hull(ship: Dictionary, ink: Color) -> void:
	var center := Eye.world(ship.pos)
	if cam.is_position_behind(center):
		return
	var radius := maxf(34.0, Silhouette.bounds(Silhouette.hull_of(ship)).size.x * 0.75)
	var at := cam.unproject_position(center)
	var pixels := _pixels(center, radius)
	if pixels < 12 or not get_viewport_rect().grow(pixels).has_point(at):
		return
	var player: bool = ship == Game.sim.player
	var lit := Color("65eaff") if player else Color("ff5338")
	var frac := clampf(float(ship.hp) / maxf(ship.max_hp, 1.0), 0, 1)
	# Every segment lies on the flight plane. Keep the missing plate dark
	# and leave room at the top for the heading and skill indicator.
	var scale_ui := clampf(pixels / 75., .77, 1.3)
	var track := _plane_arc(center, radius, 0., TAU, 64)
	draw_polyline(track, Color(lit, .37 if player else .21), 1., true)
	var sweep := PI * 1.39
	var total := 20 if pixels > 54 else 12
	var step := sweep / total
	var start := (PI - sweep) * .5
	var band := radius * .86
	draw_polyline(_plane_arc(center, band, start, sweep, 48), Color("071722bd"), 3.7 * scale_ui, true)
	var heat := float(ship.get("hurt_cd", 0.)) * 2.5
	for i in total:
		var fill := clampf(frac * total - i, 0., 1.)
		if fill <= 0.:
			break
		var piece := _plane_arc(center, band, start + i * step, step * .91 * fill, 4)
		draw_polyline(piece, Color(lit,.18), 7. * scale_ui, true)
		draw_polyline(piece, lit.lerp(Color.WHITE, .27 + .43 * heat), 2.2 * scale_ui, true)
	if player:
		var nose := Eye.world(Vector2.from_angle(ship.rot) * radius)
		_line(center + nose * .92, center + nose * 1.11, lit, 2.)
		for i in 4:
			var tick := Eye.world(Vector2.from_angle(i * PI * .5) * radius)
			_line(center + tick * .94, center + tick * 1.045, Color(ink,.83), 1.)
	var veil := float(ship.get("screen", 0.)) / maxf(1., ship.get("max_screen", 0.))
	if veil > 0.:
		draw_polyline(_plane_arc(center, radius * .93, start, sweep * veil, 42), Color("62aeff"), 2., true)
	if frac <= .70 and ship.has("breach"):
		var open := SectorSim.ARMOR_FACES.find(ship.breach)
		if open >= 0:
			var angle: float = ship.rot + open * PI * .5
			var weak := _plane_arc(center, radius * 1.025, angle - .43, .86, 12)
			draw_polyline(weak, Color("ff902e50"), 8., true)
			draw_polyline(weak, Color("ffb541"), 2.4, true)
	if player or ship.id == Game.sim.focus.get("id"):
		_damage_report(ship, cam.unproject_position(center + Vector3.BACK * radius), scale_ui)


func _plane_arc(center: Vector3, radius: float, start: float, span: float, samples: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in samples + 1:
		var ray := Vector2.from_angle(start + span * i / samples)
		points.append(cam.unproject_position(center + Eye.world(ray * radius)))
	return points


# Aggregate the salvo on the affected ship. A late splash should not hide a
# discharge or a breach, and screen damage never counts towards hull loss.
func _damage_report(ship: Dictionary, at: Vector2, scale_ui: float) -> void:
	var hull := 0.
	var screen := 0.
	var report := ""
	var bearing := 0.
	var age := 1.15
	# Only combine hits close enough to be part of the same volley.
	for i in range(Game.sim.impacts.size() - 1, -1, -1):
		var hit: Dictionary = Game.sim.impacts[i]
		if hit.get("unit") != ship.id:
			continue
		if hull + screen == 0.:
			age = hit.age
			bearing = hit.bearing
		elif hit.age - age > .36:
			break
		if hit.style == "screen":
			screen += hit.amount
		else:
			hull += hit.amount
		if hit.report == "DISCHARGE" or (hit.report != "" and report in ["", "SCREEN"]):
			report = hit.report
	var color := Color("ffcf73") if hull > 0. else Color("80e2ff")
	if hull > 0.:
		if report in ["", "SCREEN"]:
			report = "HULL"
		elif report == "SCREEN DOWN":
			report = "SCREEN DOWN   /   HULL"
		report += "   −%d" % ceili(hull)
	elif screen > 0.:
		report += "   −%d" % ceili(screen)
	else:
		return
	color.a = 1. - smoothstep(.82, 1.15, age)
	if age < .53:
		var radius := maxf(34., Silhouette.bounds(Silhouette.hull_of(ship)).size.x * .75)
		var sector := _plane_arc(Eye.world(ship.pos), radius, ship.rot + bearing - .35, .7, 12)
		draw_polyline(sector, Color(color, .9 * (1. - age / .53)), 3., true)
	var font_size := roundi(14. * maxf(.92, scale_ui) * clampf(ScreenKit.view_per_window(), 1., 1.55))
	var width := ThemeKit.CONSOLE.get_string_size(report, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := (at + Vector2(-width * .5, font_size + 6. - age * 4.)).round()
	if pos.y > get_viewport_rect().size.y - 88.:
		pos = (cam.unproject_position(Eye.world(ship.pos)) + Vector2(-width * .5, -30.)).round()
	draw_string_outline(ThemeKit.CONSOLE, pos, report, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(Color("031120"), color.a))
	draw_string(ThemeKit.CONSOLE, pos, report, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Warnings drawn on the flight plane, where the captain is already looking.
func _tells(sim) -> void:
	for actor in sim.actors:
		if not bool(actor.alive) or not Raiders.flies(actor):
			continue
		var charge := float(actor.ai.get("charge", 0.0))
		if charge <= 0.0:
			continue
		var at := Eye.world(actor.pos)
		if str(actor.class_id) == "reaver":
			var bow := Vector2.from_angle(float(actor.rot))
			var side := bow.orthogonal() * lerpf(30.0, 7.0, charge)
			var from: Vector2 = actor.pos + bow * 48.0
			var to: Vector2 = from + bow * Raiders.LANCE_REACH
			var blink := 0.75 + 0.25 * sin(sim.time * 34.0)
			for hand in [-1.0, 1.0]:
				_line(Eye.world(from + side * hand), Eye.world(to + side * hand), Color(1.0, 0.36, 0.2, (0.25 + 0.6 * charge) * blink), 1.4)
			_line(Eye.world(from), Eye.world(to), Color(1.0, 0.5, 0.3, 0.1 + 0.3 * charge), 1.0 + 3.0 * charge)
		_progress(at, _pixels(at, 34.0), charge)


func _wing_marks(sim) -> void:
	for item in sim.craft:
		if str(item.state) in ["docked", "lost"]:
			continue
		var center := Eye.world(item.pos)
		if cam.is_position_behind(center):
			continue
		var at := cam.unproject_position(center)
		var radius := maxf(9.0, _pixels(center, 15.0))
		var hull := float(item.hp) / maxf(1.0, float(item.max_hp))
		var ink := Color("9ff0d4") if hull > 0.4 else Color("ff8770")
		if Game.combat:
			draw_arc(at, radius, 0.9, 0.9 + 1.3 * hull, 14, Color(ink, 0.9), 1.5, true)
		if str(item.get("beam", "")) != "":
			_weld(sim, item)
	if str(sim.wing.order) == "hold" and not Wing.flying(sim).is_empty():
		_ring(sim.wing.post, 130.0, Color("9ff0d466"))
	if str(sim.wing.order) != "attack":
		return
	for actor in sim.actors:
		if str(actor.id) != str(sim.wing.target) or not bool(actor.alive):
			continue
		var center := Eye.world(actor.pos)
		if cam.is_position_behind(center):
			return
		var at := cam.unproject_position(center)
		var radius := _pixels(center, float(Game.defs.ships[actor.class_id].radius) * 1.9) + 6.0 + 2.0 * sin(sim.time * 5.0)
		for i in 3:
			var out := Vector2.from_angle(-PI * 0.5 + TAU * i / 3.0)
			var side := out.orthogonal() * 6.0
			draw_polyline([at + out * (radius + 9.0) + side, at + out * radius, at + out * (radius + 9.0) - side], Color("9ff0d4"), 2.0, true)


func _weld(sim, item: Dictionary) -> void:
	var there: Vector2 = sim.player.pos
	if str(item.beam) != "keel":
		for other in sim.craft:
			if str(other.uid) == str(item.beam):
				there = other.pos
	var flicker := 0.6 + 0.4 * sin(sim.time * 41.0)
	_line(Eye.world(item.pos, 3.0), Eye.world(there, 4.0), Color(0.62, 1.0, 0.85, 0.28 * flicker), 5.0)
	_line(Eye.world(item.pos, 3.0), Eye.world(there, 4.0), Color(0.86, 1.0, 0.95, 0.85 * flicker), 1.3)


func _course(sim) -> void:
	var course: Dictionary = sim.helm.course
	if course.is_empty():
		return
	var from := Eye.world(sim.player.pos)
	var to := Eye.world(course.pos)
	if cam.is_position_behind(from):
		return
	# Clip to the near half of the leg when the mark is behind the eye.
	for i in 6:
		if not cam.is_position_behind(to):
			break
		to = from.lerp(to, 0.5)
	if cam.is_position_behind(to):
		return
	draw_dashed_line(cam.unproject_position(from), cam.unproject_position(to), Color("9ff0d4aa"), 1.5, 12.0)
	var gap: float = sim.player.pos.distance_to(course.pos)
	var pace := maxf(1.0, sim.player.vel.length())
	_label(from, "Course  %s   %d m   %d s" % [course.name, int(gap), int(gap / pace)], 58, Color("9ff0d4"))


## Arrowheads on the glass for hostiles outside the frame.
func _offscreen(sim) -> void:
	var frame := get_viewport_rect().grow_individual(-262, -110, -34, -150)
	if frame.size.x < 120.0 or frame.size.y < 120.0:
		frame = get_viewport_rect().grow(-70)
	var middle := frame.get_center()
	for actor in sim.actors:
		if not bool(actor.alive) or not Wing.hostile(sim, actor) or sim.player.pos.distance_to(actor.pos) > 2400.0:
			continue
		var center := Eye.world(actor.pos)
		var behind := cam.is_position_behind(center)
		var at := cam.unproject_position(center)
		if not behind and get_viewport_rect().grow(-20).has_point(at):
			continue
		var dir := middle.direction_to(at) * (-1.0 if behind else 1.0)
		if dir.is_zero_approx():
			continue
		var reach := minf(frame.size.x * 0.5 / maxf(0.001, absf(dir.x)), frame.size.y * 0.5 / maxf(0.001, absf(dir.y)))
		var tip := middle + dir * reach
		var side := dir.orthogonal() * 7.0
		var big := Raiders.flies(actor) and str(actor.class_id) != "mite"
		draw_colored_polygon([tip, tip - dir * 15.0 + side, tip - dir * 15.0 - side], Color("ff5c3e") if big else Color("ff9d74"))
		_text(tip - dir * 34.0 + Vector2(-12, 5), "%d" % int(sim.player.pos.distance_to(actor.pos)), Color("ffc3a6"))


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
			_ring(sim.player.pos, reach, Color(0.24, 0.78, 0.9, 0.32))
	var nose: Vector2 = sim.player.pos + Vector2.from_angle(sim.player.rot) * 36.0
	_line(Eye.world(sim.player.pos), Eye.world(nose), Color("5ad7f088"), 1.4)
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


func _shot_look(style: String) -> Dictionary:
	match style:
		"coil":
			return {"color": Color("7ee7ff"), "span": 26.0, "width": 2.6, "head": 7.0, "twin": false}
		"lance":
			return {"color": Color("d7c6ff"), "span": 42.0, "width": 1.7, "head": 16.0, "twin": false}
		"sponson":
			return {"color": Color("ffb15a"), "span": 16.0, "width": 2.4, "head": 5.0, "twin": true}
		"fighter":
			return {"color": Color("f4f7ff"), "span": 12.0, "width": 1.6, "head": 3.5, "twin": false}
		"raider":
			return {"color": Color("ff5a3c"), "span": 16.0, "width": 2.8, "head": 4.5, "twin": false}
		"boss_raider":
			return {"color": Color("ff2a18"), "span": 24.0, "width": 3.6, "head": 8.0, "twin": false}
		"patrol":
			return {"color": Color("b7f0c8"), "span": 18.0, "width": 2.0, "head": 5.0, "twin": false}
		"boss_patrol":
			return {"color": Color("7dffb0"), "span": 26.0, "width": 2.6, "head": 8.0, "twin": false}
		"stake":
			return {"color": Color("ffd27a"), "span": 16.0, "width": 2.3, "head": 5.0, "twin": false}
		"scrape":
			return {"color": Color("c47a55"), "span": 6.0, "width": 3.0, "head": 2.0, "twin": false}
		_:
			return {"color": Color("ffe2a4"), "span": 14.0, "width": 2.1, "head": 4.0, "twin": false}


func _blast_ring(blast: Dictionary) -> void:
	var center := Eye.world(blast.pos, 4.0)
	if cam.is_position_behind(center):
		return
	var life := maxf(0.2, float(blast.life))
	var k := clampf(float(blast.age) / life, 0.0, 1.0)
	var reach := (28.0 + float(blast.power) * 0.42) * (0.25 + k * 0.85)
	if bool(blast.get("boss", false)):
		reach *= 1.25
	var fade := 1.0 - k
	var color: Color = _shot_look(str(blast.get("style", "pulse"))).color
	var px := _pixels(center, reach)
	var at := cam.unproject_position(center)
	draw_circle(at, maxf(3.0, px * (0.1 + k * 0.08)), Color(color, fade * 0.14))


func _impacts(sim) -> void:
	for hit in sim.impacts:
		var center := Eye.world(hit.pos)
		if cam.is_position_behind(center):
			continue
		var frac := float(hit.get("frac", 0.2))
		var age := float(hit.age)
		var at := cam.unproject_position(center)
		var pos := at + Vector2(10, -22.0 - age * (24.0 + frac * 30.0))
		var fade := 1.0 - age / 1.15
		var ink := Color(1.0, 0.82, 0.62, fade) if frac < 0.12 else Color(1.0, 0.42, 0.28, fade)
		_text(pos, "-%d" % int(ceil(float(hit.amount))), ink)
		var style := str(hit.get("style", "pulse"))
		var look := _shot_look(style)
		var spark := (4.0 + frac * 26.0) * (0.35 + age * 1.5)
		draw_circle(at, maxf(2.0, spark * (0.12 + frac * 0.2)), Color(look.color, fade * (0.12 + frac * 0.28)))
		if style == "lance":
			draw_line(at - Vector2(spark * 0.8, 0), at + Vector2(spark * 0.25, -spark * 0.08), Color(look.color, fade * 0.85), 1.5, true)
		elif style == "coil":
			draw_arc(at, spark * 0.42, 0, TAU, 28, Color(look.color, fade * 0.7), 1.2, true)
		elif style == "sponson":
			draw_circle(at + Vector2(-spark * 0.22, 0), maxf(2.0, spark * 0.1), Color(look.color, fade * 0.4))
			draw_circle(at + Vector2(spark * 0.22, 0), maxf(2.0, spark * 0.1), Color(look.color, fade * 0.4))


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
	if not node.is_empty() and Game.sim.gather.active and mark.id == Game.sim.gather.target:
		return
	var radius := _pixels(center, mark.radius) + 7
	draw_arc(cam.unproject_position(center), radius, 0, TAU, 96, color, 1.4, true)
	if not node.is_empty() and not Game.sim.gather.active:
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
	if cam.is_position_behind(impact) or cam.is_position_behind(muzzle):
		return
	var from := cam.unproject_position(muzzle)
	var tip := cam.unproject_position(impact)
	var delta := tip - from
	var side := delta.normalized().orthogonal()
	var age := float(sim.gather.age)
	var charge := float(sim.gather.progress)
	var heat := Color("ff9b42")
	var plasma := Color("3edbff")
	var mineral := PlasmaHarvest.yield_for(sim, pose.node)
	var edge := SectorArt.ore_light(mineral, Color(PlasmaHarvest.material_of(sim, mineral).vein))
	var burst := 1. + float(sim.gather.flash)
	var r := (22. + 10. * charge) * burst
	draw_line(from,tip,Color(plasma,.10),17.,true)
	draw_line(from,tip,Color(plasma,.45),6.,true)
	draw_line(from,tip,Color.WHITE,2.2,true)
	for strand in [-1,1]:
		var ribbon := PackedVector2Array()
		for i in 27:
			var u := i / 26.
			ribbon.append(from + delta*u + side*strand*6.*sin(u*PI)*sin(u*16.-age*13.))
		draw_polyline(ribbon, Color(plasma,.85),1.5,true)
	for i in 8:
		var t := fposmod(age*.91 + i*.125, 1.)
		var point := tip.lerp(from,t) + side * 13. * sin(t*PI) * sin(i*7. + age*4.)
		# Faceted fragments travel down the intake stream.
		var axis := Vector2.from_angle(age * 4. + i) * (2.1 + 1.5 * sin(t * PI))
		var wing := axis.orthogonal() * .8
		Silhouette.light(self, Rect2(point - Vector2.ONE * 10., Vector2.ONE * 20.), Color(edge,.6))
		draw_colored_polygon(PackedVector2Array([point + axis, point + wing, point - axis, point - wing]), edge)
		draw_line(point + axis, point + wing, Color.WHITE, 1.3, true)
	Silhouette.light(self,Rect2(tip-Vector2.ONE*r,Vector2.ONE*r*2.),Color(heat,.96))
	for i in 24:
		var t := fposmod(age * (1.7 + i%4*.24) + i*.37, 1.)
		var drift := Vector2.from_angle(i*2.4+floor(age*2.)) * t * r * (1. + i%3*.45)
		var point := tip + drift + Vector2.DOWN*18.*t*t
		draw_line(point - drift*.24,point,Color(heat.lerp(edge, t),1.-t),2.6-t,true)
	draw_circle(tip,5.*burst,Color("fffbd3"))
	if not cam.is_position_behind(center):
		var at := cam.unproject_position(center)
		var radius := _pixels(center, pose.node.size) + 12.
		draw_arc(at, radius, -PI/2, -PI/2 + TAU * charge, 86, Color(edge,.23), 8., true)
		draw_arc(at, radius, -PI/2, -PI/2 + TAU * charge, 86, edge, 2.5, true)
		for i in 32:
			var radial := Vector2.from_angle(i * TAU / 32. - PI/2)
			draw_line(at+radial*(radius+4.),at+radial*(radius+(11. if i%4==0 else 7.)),Color(plasma,.9 if i/32. < charge else .32),1.8,true)


func _draw_pilots() -> void:
	if not Online.in_world():
		return
	for row in Online.pilots:
		var pilot: Dictionary = row
		var at := Vector2(float(pilot.get("x", 0.0)), float(pilot.get("y", 0.0)))
		var world := Eye.world(at, 8.0)
		if cam.is_position_behind(world):
			continue
		var screen := cam.unproject_position(world)
		draw_circle(screen, 7.0, Color("9af0ff"))
		draw_arc(screen, 14.0, 0.0, TAU, 24, Color("5ad7f0"), 1.5)
		_text(screen + Vector2(16, -8), str(pilot.get("callsign", "Captain")), Color("d7f6ff"))


func _scale_bar(pos: Vector2) -> void:
	var scale_px := _pixels(Eye.world(pos), 1.0)
	var raw := 140.0 / maxf(scale_px, 0.001)
	var unit := pow(10.0, floor(log(raw) / log(10.0)))
	var metres := unit * (5 if raw >= 5 * unit else 2 if raw >= 2 * unit else 1)
	var end := get_viewport_rect().size - Vector2(36, 58)
	var start := end - Vector2(metres * scale_px, 0)
	draw_polyline(PackedVector2Array([start + Vector2.UP * 6, start, end, end + Vector2.UP * 6]), Color("8ec4d4"), 1.5)
	_text(start - Vector2(0, 10), "%d m" % int(metres), Color("8ec4d4"))
