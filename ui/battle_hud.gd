extends Control

## The glass is transparent to fire orders everywhere except the live keys.
const Instruments := preload("res://ui/helm_cluster.gd")
const CYAN := Instruments.CYAN
const PALE := Instruments.PALE
const MUTED := Instruments.MUTED
const WARN := Instruments.AMBER
const SCALE := 44.0 / 1000.0
const SCREEN := Color("6fb4ff")
const ACTIONS := ["lock", "aegis", "boost"]
const SHORTCUTS := ["TAB", "F", "SHIFT"]
var director
var slots := {}
var radar := Vector2.ZERO
var unit := 1.0
var touch := false
var tall := false
var font: Font
var shade := ColorRect.new()


func _ready() -> void:
	font = get_theme_default_font()
	mouse_filter = Control.MOUSE_FILTER_STOP
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/battle_edge.gdshader")
	shade.material = mat
	shade.show_behind_parent = true
	add_child(shade)


func fit(screen: Vector2) -> void:
	size = screen
	touch = ScreenKit.wants_touch()
	tall = screen.y > screen.x
	unit = clampf(ScreenKit.view_per_window(), 1.0, 2.8) if touch else 1.0
	unit = minf(unit, screen.x / (490.0 if tall else 950.0))
	slots.clear()
	var w := size.x / unit
	var h := size.y / unit
	radar = Vector2(69, h - 72)
	var x := minf(w * 0.48 - 157.0, w - 680.0)
	var y := h - 77.0
	if tall:
		radar = Vector2(w - 185, h - 251)
		x = w * 0.5 - 157
		y = h - 177
	var guns: int = director.WEAPONS.size()
	var pitch := 80.0 if tall else clampf(68.0 + (w - 950.0) * 0.05, 68.0, 82.0)
	var rack := w * 0.5 - pitch * guns * 0.5 if tall else w - pitch * guns - 13.0
	var step := 106.0
	if not tall:
		step = clampf(92.0 + (w - 950.0) * 0.04, 92.0, 106.0)
		x = minf(w * 0.48 - 157.0, rack - step * 3.0 - 6.0)
	for i in 3:
		slots[ACTIONS[i]] = Rect2(x + i * step, y, step - 4.0, 62)
	for i in guns:
		slots[director.WEAPONS[i]] = Rect2(rack + i * pitch, h - 86, pitch - 2.0, 74)
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	for rect in slots.values():
		if rect.has_point(point / unit):
			return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION or event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif not (event is InputEventScreenTouch):
		return
	if event.pressed:
		for action in slots:
			if slots[action].has_point(event.position / unit):
				director.select(action)
				accept_event()
				break


func _process(_dt: float) -> void:
	if visible and Game.sim != null:
		var hull: float = float(Game.sim.player.hp) / Game.sim.player.max_hp
		shade.material.set_shader_parameter("hit", maxf(Game.sim.player.hurt_cd * 2.4, 0.4 if hull < .25 else 0.0))
		queue_redraw()


func _text(at: Vector2, text: String, ink: Color, pixels := 13, centered := false) -> void:
	draw_set_transform(Vector2.ZERO)
	pixels = roundi(pixels * unit)
	at *= unit
	if centered:
		at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x * 0.5
	draw_string_outline(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 2, Color("030c16cc"))
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)


func _draw() -> void:
	if Game.sim == null or director == null or slots.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	var viewport := size / unit
	var sim = Game.sim
	var hull: float = float(sim.player.hp) / sim.player.max_hp
	var mark: Dictionary = sim.focus
	if mark.get("kind") == "actor":
		var veil := float(mark.get("max_screen", 0.0))
		var target_box := Rect2(15, 13, 236, 92 if veil > 0.0 else 76)
		_glass(target_box, WARN)
		_icon("lock", Vector2(39, 36), WARN)
		_text(Vector2(63, 41), mark.name.to_upper(), PALE, 15)
		var dist: float = sim.player.pos.distance_to(mark.pos)
		var armor := float(mark.hp) / maxf(1, mark.max_hp)
		_text(Vector2(29, 64), "%d m" % dist, PALE, 14)
		_text(Vector2(125, 64), "HULL   %d%%" % ceil(100 * armor), WARN, 13)
		Instruments.meter(self, Rect2(29, 72, 208, 5), armor, WARN)
		if veil > 0.0:
			_text(Vector2(29, 91), "SCREEN", MUTED, 11)
			Instruments.meter(self, Rect2(84, 83, 153, 5), float(mark.get("screen", 0.0)) / veil, SCREEN)
	else:
		_text(Vector2(24, 32), "NO LOCK", MUTED)
	var message := ""
	if sim.salvo.notice_time > 0:
		message = sim.salvo.notice
	elif hull < 0.25:
		message = "Warning  /  hull critical"
	elif Game.duel and sim.gauntlet.is_empty() and sim.time < 1.8 and sim.salvo.active.is_empty():
		message = "Select a weapon, then tap to fire" if touch else "Select a weapon, then click to fire"
	if message != "":
		var notice := Vector2(viewport.x * 0.5, 150 if tall else 78)
		var alert: bool = sim.salvo.notice_time > 0 or hull < 0.25
		var ink := WARN if alert else CYAN
		var span := font.get_string_size(message.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5 + 18
		draw_rect(Rect2(notice - Vector2(span, 16), Vector2(span * 2, 32)), Color("061420d9"))
		for side in [-1, 1]:
			draw_rect(Rect2(notice + Vector2(side * span, -7), Vector2(2, 14)), ink)
		_text(notice + Vector2(0, 5), message.to_upper(), ink if alert else PALE, 14, true)
	if not sim.gauntlet.is_empty():
		_waves(sim, viewport)
	_glass(Rect2(radar - Vector2(58, 57), Vector2(230, 114)), CYAN)
	_radar(sim)
	var readout := radar + Vector2(61, -4)
	var velocity: float = sim.player.vel.length() * (-1.0 if sim.player.vel.dot(Vector2.from_angle(sim.player.rot)) < 0 else 1.0)
	_text(readout + Vector2(0, -26), sim.player.name.to_upper(), CYAN, 14)
	_text(readout, "%d" % velocity, PALE, 22)
	_text(readout + Vector2(68, 0), "m/s", MUTED)
	_text(readout + Vector2(0, 21), "HULL   %d%%" % ceil(100 * hull), WARN if hull < 0.5 else PALE)
	Instruments.meter(self, Rect2(readout + Vector2(0, 28), Vector2(96, 5)), hull, CYAN if hull >= 0.5 else Instruments.WARN)
	if float(sim.player.get("max_screen", 0.0)) > 0.0:
		Instruments.meter(self, Rect2(readout + Vector2(0, 35), Vector2(96, 3)), float(sim.player.screen) / float(sim.player.max_screen), SCREEN)
	var status := "SHIELD UP" if sim.salvo.shield > 0 else ("%s BREACH" % sim.player.get("breach", "HULL") if hull <= 0.70 else "")
	_text(readout + Vector2(0, 50), status, CYAN if sim.salvo.shield > 0 else WARN, 11)
	for i in ACTIONS.size():
		_key(ACTIONS[i], SHORTCUTS[i], false)
	for i in director.WEAPONS.size():
		_key(director.WEAPONS[i], str(i+1), true)
	var info := ""
	match director.weapon:
		"pivot": info = "HOLD TO FIRE"
		"arc": info = "HOLD TO CHARGE  /  RELEASE"
		"seeker": info = "4 SEEKERS  /  NEEDS A LOCK"
		"flak": info = "CLEARS MISSILES AND DRONES"
		_: info = "6 MISSILES  /  RELEASE TO PLACE"
	var ink: Color = director.COLORS[director.WEAPONS.find(director.weapon)]
	_text(slots.starfall.position + Vector2(slots.starfall.size.x, -10), info, ink, 13, true)


func _waves(sim, viewport: Vector2) -> void:
	var run: Dictionary = sim.gauntlet
	var total: int = Gauntlet.WAVES.size()
	var width := 292.0
	var at := Vector2(viewport.x * 0.5 - width * 0.5, 100 if tall else 13)
	_glass(Rect2(at, Vector2(width, 42)), CYAN)
	var lull := str(run.state) == "lull"
	var line := "NEXT WAVE  %d" % int(ceil(float(run.clock))) if lull else str(Gauntlet.WAVES[maxi(0, int(run.wave) - 1)].name).to_upper()
	_text(at + Vector2(12, 18), line, CYAN if lull else PALE, 13)
	var tail := "KILLS %d" % int(run.kills) if lull else "%d LEFT" % Gauntlet.left(sim)
	var span := font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_text(at + Vector2(width - 12 - span, 18), tail, MUTED if lull else WARN, 12)
	var step := (width - 20) / total
	for i in total:
		var box := Rect2(at + Vector2(12 + i * step, 28), Vector2(step - 4, 5))
		draw_rect(box, Color("183447"))
		if i < int(run.wave) - (0 if lull else 1):
			draw_rect(box, CYAN)
		elif i == int(run.wave) - 1:
			draw_rect(box, Color(WARN, 0.6 + 0.4 * sin(sim.time * 5.0)))


func _glass(rect: Rect2, ink: Color) -> void:
	draw_rect(rect, Color("061420df"))
	draw_rect(rect, Color(ink, 0.24), false, 1)
	Silhouette.corners(self, rect, Color(ink, 0.85), 9)


func _radar(sim) -> void:
	Instruments.scope(self, radar, 47, sim.player.rot, sim.time * 1.25 - PI * 0.5)
	for actor in sim.actors:
		if not actor.alive:
			continue
		var rel: Vector2 = actor.pos - sim.player.pos
		if rel.length() > 1500:
			continue
		var dot := radar + (rel * SCALE).limit_length(44)
		if str(actor.class_id) == "mite":
			draw_circle(dot, 1.8, WARN)
		else:
			Instruments.blip(self, dot, WARN, sim.focus.get("id") == actor.id)
	for item in sim.craft:
		if str(item.state) not in ["docked", "lost"]:
			draw_circle(radar + ((item.pos - sim.player.pos) * SCALE).limit_length(44), 1.8, Color("9ff0d4"))
	for item in sim.salvo.seekers:
		if str(item.team) != "captain":
			var at: Vector2 = radar + ((item.pos - sim.player.pos) * SCALE).limit_length(44)
			draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), Color("ff5c3e"))


func _key(action: String, key: String, gun: bool) -> void:
	var box: Rect2 = slots[action]
	var at := box.get_center()
	var sim = Game.sim
	var left: float = sim.salvo.remaining.get(action, 0.0)
	if action == "pivot":
		left = sim.player.fire_cd
	var selected: bool = director.weapon == action or (action == "aegis" and sim.salvo.shield > 0) or (action == "boost" and sim.salvo.boost > 0)
	var ink: Color = director.COLORS[director.WEAPONS.find(action)] if gun else CYAN
	if left > 0 and not selected:
		ink = MUTED
	elif not selected and gun:
		ink = PALE
	var hot := not touch and box.has_point(get_local_mouse_position() / unit)
	var face := box.grow(-1)
	draw_rect(face, Color("081827e8"))
	if selected or hot:
		draw_rect(face, Color(ink, 0.12 if selected else 0.06))
		Silhouette.light(self, face, Color(ink, 0.18))
		Silhouette.corners(self, face, ink, 8)
	draw_rect(face, Color(ink, 0.52 if selected or hot else 0.18), false, 1)
	var progress := clampf(1.0 - left / float(sim.salvo.COOLDOWN.get(action, 1.0)), 0, 1)
	var base := Rect2(box.position.x + 6, box.end.y - 6, box.size.x - 12, 3)
	draw_rect(base, Color(ink, 0.16))
	base.size.x *= progress
	draw_rect(base, Color(ink, 1.0 if selected or left > 0 else 0.48))
	var label := action.to_upper()
	if left > 0 and action != "pivot":
		label = "%.1f s" % left
	if gun:
		_icon(action, at - Vector2(0, 8), ink)
		_text(at + Vector2(0, 23), label, ink, 12, true)
		if not touch:
			_text(box.position + Vector2(8, 17), key, MUTED, 12)
	else:
		_icon(action, at - Vector2(27, 2), ink)
		_text(at + Vector2(14, 3 if touch else 10), label, ink, 13, true)
		if not touch:
			_text(at + Vector2(14, -9), key, MUTED, 11, true)


func _icon(action: String, at: Vector2, ink: Color) -> void:
	match action:
		"lock":
			draw_arc(at, 9, 0, TAU, 28, ink, 1.7, true)
			draw_circle(at, 2, ink)
			for i in 4:
				var axis := Vector2.from_angle(i * PI * 0.5)
				draw_line(at + axis * 6, at + axis * 13, ink, 1.7, true)
		"aegis":
			draw_polyline([at + Vector2(0, -12), at + Vector2(10, -8), at + Vector2(8, 5), at + Vector2(0, 12), at + Vector2(-8, 5), at + Vector2(-10, -8), at + Vector2(0, -12)], ink, 2, true)
			draw_line(at + Vector2(0, -7), at + Vector2(0, 7), ink, 1.5, true)
		"boost":
			for i in 2:
				var tip := at + Vector2(-1 + 9 * i, 0)
				draw_polyline([tip + Vector2(-7, -10), tip, tip + Vector2(-7, 10)], ink, 2.5, true)
		"pivot":
			for sign_x in [-1, 1]:
				var p: Vector2 = at + Vector2(3, 4) * sign_x
				draw_line(p - Vector2(11, -6), p + Vector2(11, -6), ink, 3, true)
		"broadside":
			for i in 3:
				var p := at + Vector2(0, (i-1)*8)
				draw_colored_polygon([p+Vector2(-8,5), p+Vector2(0,-2), p+Vector2(10,-5), p+Vector2(3,1)], ink)
		"starfall":
			for i in [-1, 0, 1]:
				draw_line(at+Vector2(i*12, -12), at+Vector2(0, 7), ink, 2, true)
			draw_arc(at+Vector2(0, 7), 6, 0, TAU, 24, ink, 1.6, true)
		"seeker":
			for i in 3:
				var tip := at + Vector2(9 - 4 * absi(i - 1), (i - 1) * 8)
				draw_line(tip - Vector2(15, 0), tip, ink, 2.2, true)
				draw_colored_polygon([tip + Vector2(5, 0), tip + Vector2(-1, 3.5), tip + Vector2(-1, -3.5)], ink)
		"flak":
			draw_arc(at + Vector2(-13, 0), 15, -0.75, 0.75, 14, ink, 1.6, true)
			draw_arc(at + Vector2(-13, 0), 24, -0.7, 0.7, 16, ink, 1.6, true)
			for i in [-1, 0, 1]:
				draw_circle(at + Vector2(-13, 0) + Vector2.from_angle(i * 0.42) * 19.5, 1.9, ink)
		"arc":
			draw_polyline([at+Vector2(-11,12), at+Vector2(1,-3), at+Vector2(-6,-2), at+Vector2(12,-12), at+Vector2(1,3), at+Vector2(7,2), at+Vector2(-11,12)], ink, 1.6, true)
