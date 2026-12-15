extends Node2D

var cam: Camera2D
var font: Font
var snapped := false
var glow: Node2D
var pending_click: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	font = ThemeDB.fallback_font
	cam = Camera2D.new()
	cam.enabled = true
	add_child(cam)
	glow = GlowLayer.new()
	glow.name = "PlasmaGlow"
	add_child(glow)
	snap()


func snap() -> void:
	snapped = false
	if Game.sim != null and cam != null:
		cam.position = Game.sim.player.pos
		cam.zoom = Vector2.ONE * Game.zoom
		snapped = true


func _process(delta: float) -> void:
	if Game.mode != "sector" or Game.sim == null or cam == null:
		return
	if not Game.paused and Game.sim.player != null:
		Game.sim.tick(delta, _cmd())
	var target: Vector2 = Game.sim.player.pos
	if not snapped:
		cam.position = target
		snapped = true
	else:
		cam.position = cam.position.lerp(target, clampf(delta * 5.0, 0.0, 1.0))
	cam.zoom = Vector2.ONE * Game.zoom
	queue_redraw()
	if glow != null:
		glow.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if Game.mode != "sector":
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(-1.0)
		elif event.button_index == MOUSE_BUTTON_LEFT and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
			pending_click = [get_global_mouse_position(), "inspect"]
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not Game.paused and Game.sim != null and bool(Game.sim.player.alive):
			pending_click = [get_global_mouse_position(), "use"]
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_EQUAL or event.keycode == KEY_KP_ADD:
			_zoom(1.0)
		elif event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
			_zoom(-1.0)


func _zoom(direction: float) -> void:
	var z := Game.zoom
	if direction > 0.0:
		z *= 1.12
	else:
		z /= 1.12
	Game.zoom = clampf(z, 0.05, Game.MAX_ZOOM)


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
		"aim": get_global_mouse_position(),
	}
	if pending_click.size() >= 2:
		cmd["world_click"] = pending_click
		pending_click = []
	return cmd


func _draw() -> void:
	if Game.sim == null or cam == null:
		return
	var sim = Game.sim
	var z: float = maxf(Game.zoom, 0.05)
	var half: Vector2 = get_viewport_rect().size * 0.5 / z
	var center: Vector2 = cam.position
	var view := Rect2(center - half, half * 2.0)
	SectorArt.sky(self, view, center)
	if z < 0.45:
		_draw_grid(view, z)
	for star in sim.stars:
		var pos: Vector2 = star.pos
		if view.grow(20).has_point(pos):
			draw_circle(pos, float(star.r) / maxf(1, z), Color(0.85, 0.91, 1, float(star.a)))
	_draw_zones(sim)
	var sun_radius := float(sim.defs.system.star.radius)
	if view.grow(sun_radius * 1.66).has_point(Vector2.ZERO):
		SectorArt.sprite(self, "ash_lamp", Vector2.ZERO, sun_radius * 3.32, sim.time * 0.012)
	for body in sim.planets:
		if view.grow(body.radius * 2.0).has_point(body.pos):
			_draw_planet(sim, body)
	if view.grow(sim.defs.system.pocket.radius + 12).has_point(sim.pocket_pos):
		_draw_pocket(sim)
	for node in sim.nodes:
		BodyRender.draw_node(self, sim, node, view, z)
	for wreck in sim.wrecks:
		_draw_wreck(wreck)
	for shot in sim.projectiles:
		var tail: Vector2 = shot.pos - shot.vel.normalized() * 14.0
		var col := Color("e7b15a") if str(shot.team) == "captain" else Color("d27a6a")
		if str(shot.team) == "vellum_compact":
			col = Color("c9d7c4")
		draw_line(tail, shot.pos, col, 2.0, true)
	for item in sim.craft:
		if str(item.state) == "docked":
			continue
		_draw_craft(sim, item)
	for actor in sim.actors:
		if bool(actor.alive):
			_draw_ship(sim, actor)
	if bool(sim.player.alive):
		_draw_ship(sim, sim.player)
		_draw_velocity(sim.player)
		BodyRender.draw_matter(self, sim)
	_draw_scale(center, half, z)
	_draw_names(sim, z)
	_draw_harvest_labels(sim, z)
	_draw_beacon(sim)
	_draw_pointer(sim.hover, Color("cbb892"), 1.1, sim.focus)
	_draw_pointer(sim.focus, Color("f0c27a"), 1.8, {})


func _draw_grid(view: Rect2, zoom: float) -> void:
	var step := 500.0
	if zoom < 0.18:
		step = 2000.0
	elif zoom < 0.45:
		step = 1000.0
	var col := Color(0.16, 0.18, 0.22, 0.55)
	var x0 := floorf(view.position.x / step) * step
	var y0 := floorf(view.position.y / step) * step
	var x := x0
	while x < view.end.x:
		draw_line(Vector2(x, view.position.y), Vector2(x, view.end.y), col, 1.0)
		x += step
	var y := y0
	while y < view.end.y:
		draw_line(Vector2(view.position.x, y), Vector2(view.end.x, y), col, 1.0)
		y += step


func _draw_zones(sim) -> void:
	var vellum = sim.planet("vellum")
	var green_r := float(sim.defs.system.zones.green.radius)
	draw_circle(vellum.pos, green_r, Color(0.43, 0.66, 0.48, 0.07))
	draw_arc(vellum.pos, green_r, 0.0, TAU, 96, Color("8aa896"), 1.6, true)
	var amber_r := float(sim.defs.system.zones.amber.radius)
	draw_circle(sim.nest_pos, amber_r, Color(0.77, 0.57, 0.23, 0.06))
	draw_arc(sim.nest_pos, amber_r, 0.0, TAU, 80, Color("c4923a"), 1.6, true)


func _draw_pointer(mark: Dictionary, color: Color, width: float, other: Dictionary) -> void:
	if mark.is_empty() or not mark.has("pos"):
		return
	if not other.is_empty() and str(other.get("kind", "")) == str(mark.get("kind", "")) and str(other.get("id", "")) == str(mark.get("id", "")):
		return
	var pos: Vector2 = mark.pos
	var radius := float(mark.get("radius", 18.0)) + 12.0
	if mark.kind == "keel":
		var ship: Dictionary = Game.sim.player
		var area := Silhouette.bounds(ship.class_id, Silhouette.shapes_of(Game.defs, ship.modules))
		radius = maxf(radius, maxf(area.position.length(), area.end.length()) + 4)
	draw_arc(pos, radius, 0.0, TAU, 96, color, width / maxf(1.0, Game.zoom), true)


func _draw_planet(sim, body: Dictionary) -> void:
	var pos: Vector2 = body.pos
	var radius := float(body.radius)
	if body.ring:
		SectorArt.ring(self, pos, radius, false)
	SectorArt.sprite(self, body.id, pos, radius * 2.28)
	if body.ring:
		SectorArt.ring(self, pos, radius, true)
	if body.moon:
		var moon: Vector2 = pos + Vector2.from_angle(sim.time * 0.35 + 0.6) * (radius + 42.0)
		SectorArt.sprite(self, "moon", moon, 32.0)
	if body.junk:
		for k in 6:
			var ang := k * 1.05 + float(body.angle) + float(sim.time) * float(body.spin) * 0.32
			var junk := pos + Vector2.from_angle(ang) * (radius + 26.0 + k * 4.0)
			SectorArt.sprite(self, BodyRender.DEBRIS[k % 3], junk, 8.0 + k, ang * 2.0)


func _draw_pocket(sim) -> void:
	var radius := float(sim.defs.system.pocket.radius)
	var center: Vector2 = sim.pocket_pos
	draw_arc(center, radius, 0.0, TAU, 180, Color("a9d3c490"), 1.2, true)
	for i in 8:
		var direction := Vector2.from_angle(i * TAU / 8.0)
		var p := center + direction * radius
		draw_line(p - direction * 6, p + direction * 6, Color("cbb892"), 2.0, true)
	# The traffic tower is the station pivot, not the centre of its crop.
	var size := Vector2(270, 201)
	var start := center - size * Vector2(0.388, 0.43)
	draw_texture_rect(SectorArt.texture("latch"), Rect2(start, size), false)
	var pulse := smoothstep(0.64, 1, sin(sim.time * 4.0))
	for tip in [Vector2(0.388, 0.154), Vector2(0.375, 0.181), Vector2(0.409, 0.247)]:
		var point: Vector2 = start + size * tip
		draw_circle(point, 3.5, Color(1, 0.23, 0.09, pulse * 0.18))
		draw_circle(point, 1, Color(1, 0.32, 0.14, pulse))
	var claim: Dictionary = sim.claim
	if not claim.get("owned", false) and not claim.get("core", false):
		return
	var frozen := bool(claim.get("frozen", false))
	var tint := Color("726974") if frozen else Color.WHITE
	var habitat := start + size * Vector2(0.222, 0.72)
	if claim.get("core", false):
		SectorArt.sprite(self, "claim_core", start + size * Vector2(0.69, 0.52), 35, 0, tint)
	if claim.get("dome", false):
		SectorArt.sprite(self, "dome", habitat, 44, 0, tint)
	var crop: Dictionary = claim.get("crop", {})
	if crop.get("id", "") != "":
		for i in 3:
			SectorArt.sprite(self, "ember_kale", habitat + Vector2(9 * (i - 1), 5),
				13 if crop.get("ready", false) else 7, i, tint)
	var animal: Dictionary = claim.get("animal", {})
	if animal.get("id", "") != "":
		SectorArt.sprite(self, "ash_hen", habitat + Vector2(2, -6), 15, 0,
			tint if animal.get("alive", false) else Color("524848"))
	if claim.get("defense", {}).get("online", false):
		SectorArt.sprite(self, "sentinel", start + size * Vector2(0.205, 0.237), 39, 0, tint)
	if frozen:
		_text(center + Vector2(-46, 128), "frozen stake", 14, Color("ce9784"))


func _draw_ship(sim, ship: Dictionary) -> void:
	var shapes: Array = Silhouette.shapes_of(sim.defs, ship.modules)
	var hull := Silhouette.hull_of(ship)
	var hp_ratio := clampf(float(ship.hp) / maxf(float(ship.max_hp), 1.0), 0.0, 1.0)
	Silhouette.draw(
		self,
		ship.pos,
		ship.rot,
		hull,
		shapes,
		1.0,
		hp_ratio,
		bool(ship.thrusting)
	)
	var zoom := maxf(1.0, Game.zoom)
	var bar := float(Fit.stats(sim.defs, ship).hit_radius) / zoom
	var area := Transform2D(ship.rot, Vector2.ZERO) * Silhouette.bounds(hull, shapes)
	var origin: Vector2 = ship.pos + Vector2(-bar, area.position.y - 12.0 / zoom)
	draw_rect(Rect2(origin, Vector2(bar * 2.0, 3.0 / zoom)), Color(0, 0, 0, 0.55))
	var fill := Color("d7e6c8") if hp_ratio > 0.35 else Color("c4512c")
	draw_rect(Rect2(origin, Vector2(bar * 2.0 * hp_ratio, 3.0 / zoom)), fill)


func _draw_craft(sim, item: Dictionary) -> void:
	var pos: Vector2 = item.pos
	Silhouette.draw(self, pos, float(item.rot), str(item.def_id))
	if str(item.state) == "lost":
		draw_line(pos + Vector2(-6, -6), pos + Vector2(6, 6), Color("c4512c"), 1.4, true)
	if str(item.def_id) in ["survey_probe", "pathfinder"] and str(item.state) == "working":
		var frac := clampf(float(item.layers_done) / 7.0, 0.0, 1.0)
		draw_arc(pos, 16.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 16, Color("d7e6c8"), 1.5, true)


func _draw_wreck(wreck: Dictionary) -> void:
	var pos: Vector2 = wreck.pos
	var tint := Color("544e4a") if wreck.stripped else Color("b8977e")
	Silhouette.draw(self, pos, float(str(wreck.id).hash() % 360) * PI / 180.0,
		Silhouette.hull_of(wreck), [], 0.7, 0.0, false, tint)


func _draw_velocity(ship: Dictionary) -> void:
	if ship.vel.length() < 8.0:
		return
	draw_line(ship.pos, ship.pos + ship.vel * 0.35, Color(0.90, 0.86, 0.75, 0.35), 1.0, true)
	var forward := Vector2.from_angle(ship.rot)
	draw_line(ship.pos + forward * 24.0, ship.pos + forward * 42.0, Color("e6d7bf"), 1.4, true)


func _draw_scale(center: Vector2, half: Vector2, zoom: float) -> void:
	if zoom > 1.55:
		return
	var raw := 140.0 / zoom
	var mag := pow(10.0, floor(log(maxf(raw, 1.0)) / log(10.0)))
	var length := mag
	if raw / mag > 5.0:
		length = mag * 5.0
	elif raw / mag > 2.0:
		length = mag * 2.0
	var origin := center + half - Vector2(length + 36.0 / zoom, 58.0 / zoom)
	draw_set_transform(origin, 0.0, Vector2.ONE / zoom)
	var end := Vector2(length * zoom, 0)
	draw_line(Vector2.ZERO, end, Color("cbb892"), 1.6, true)
	draw_line(Vector2.ZERO, Vector2.UP * 6, Color("cbb892"), 1.4, true)
	draw_line(end, end + Vector2.UP * 6, Color("cbb892"), 1.4, true)
	draw_string(font, Vector2(0, -11), "%d m" % int(length), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("cbb892"))
	draw_set_transform(Vector2.ZERO)


func _draw_names(sim, zoom: float) -> void:
	if zoom < 0.4:
		_map_name(Vector2.ZERO, sim.defs.system.star.radius, sim.defs.system.star.name, Color("f0c27a"), zoom)
		for body in sim.planets:
			_map_name(body.pos, body.radius, body.name, Color("e6d7bf"), zoom)
		_map_name(sim.pocket_pos, 115, "Hollow Latch", Color("c5d2b4"), zoom, true)
		_map_name(sim.nest_pos, 120, "The Slat — amber", Color("c4923a"), zoom, true)
	else:
		_text(sim.defs.system.star.radius * Vector2(0, -1) + Vector2(-40, -28), str(sim.defs.system.star.name), 16, Color("f0c27a"))
		for body in sim.planets:
			_text(body.pos + Vector2(body.radius * 0.2, -body.radius - 18.0), str(body.name), 16, Color("e6d7bf"))
		_text(sim.pocket_pos + Vector2(-70, -float(sim.defs.system.pocket.radius) - 16.0), "Hollow Latch", 15, Color("c5d2b4"))
	if zoom <= 1.55:
		var player_name := str(sim.defs.ships[sim.player.class_id].callsign)
		_text(sim.player.pos + Vector2(18, 18), player_name, 14, Color("e6d7bf"))
	if zoom > 0.22:
		for actor in sim.actors:
			if not bool(actor.alive):
				continue
			_text(actor.pos + Vector2(16, 16), str(actor.name), 12, Color("cbb892"))
		for item in sim.craft:
			if str(item.state) == "docked":
				continue
			_text(item.pos + Vector2(12, 12), "%s  %s" % [item.name, item.state], 12, Color("d7e6c8"))
		for wreck in sim.wrecks:
			var tag := "wreck rights" if not bool(wreck.stripped) else "stripped"
			_text(wreck.pos + Vector2(12, 14), "%s  %s" % [wreck.name, tag], 12, Color("a08070"))


func _map_name(pos: Vector2, radius: float, text: String, color: Color, zoom: float, below := false) -> void:
	if (get_canvas_transform() * pos).y - radius * zoom < 164:
		below = true
	var y := radius * zoom + 17 if below else -radius * zoom - 7
	draw_set_transform(pos, 0.0, Vector2.ONE / zoom)
	draw_string_outline(font, Vector2(-90, y), text, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, 3, Color("070913ce"))
	draw_string(font, Vector2(-90, y), text, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, color)
	draw_set_transform(Vector2.ZERO)


func _draw_harvest_labels(sim, zoom: float) -> void:
	if not sim.defs.has("harvest"):
		return
	for mark in sim.belt_marks:
		var mat: Dictionary = sim.defs.harvest.materials.get(mark.material, {})
		var col := Color(str(mat.get("vein", "cbb892")))
		_text(mark.pos + Vector2(-46, -18), str(mark.name), 15, col)
	if zoom < 0.18:
		return
	for node in sim.nodes:
		var aimed := str(node.id) == str(sim.aim_id)
		var locked := bool(sim.gather.get("active", false)) and str(sim.gather.get("target", "")) == str(node.id)
		var derelict := str(node.kind) == "derelict"
		if not aimed and not locked and not (derelict and zoom > 0.28):
			continue
		var line := PlasmaHarvest.load_line(sim, node)
		_text(node.pos + Vector2(8, float(node.size) + 16.0), "%s  %s" % [node.name, line], 13, Color("e6d7bf"))


func _draw_beacon(sim) -> void:
	var mark: Dictionary = sim.beacon
	if mark.is_empty() or not mark.has("pos"):
		return
	var pos: Vector2 = mark.pos
	var diamond := PackedVector2Array([
		pos + Vector2(0, -16),
		pos + Vector2(12, 0),
		pos + Vector2(0, 16),
		pos + Vector2(-12, 0),
	])
	draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color("f0c27a"), 1.6, true)
	_text(pos + Vector2(16, -8), str(mark.get("name", "Mark")), 14, Color("f0c27a"))
	if str(mark.get("line", "")) != "":
		_text(pos + Vector2(16, 10), str(mark.line), 12, Color("e0b080"))


func _text(pos: Vector2, text: String, size: int, color: Color) -> void:
	if font == null:
		return
	draw_set_transform(pos, 0.0, Vector2.ONE / maxf(Game.zoom, 1.0))
	draw_string_outline(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color("070913ce"))
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	draw_set_transform(Vector2.ZERO)


class GlowLayer extends Node2D:
	func _ready() -> void:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat

	func _draw() -> void:
		if Game.sim == null:
			return
		BodyRender.draw_beam(self, Game.sim)
