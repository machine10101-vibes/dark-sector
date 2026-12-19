extends Control

## The glass is transparent to fire orders everywhere except the live keys.
const CYAN := Color("86efff")
const PALE := Color("d6e5eb")
const MUTED := Color("8ca8bb")
const WARN := Color("ff996c")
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
	font = ThemeDB.fallback_font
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
	for i in 3:
		slots[ACTIONS[i]] = Rect2(x + i * 106.0, y, 102, 62)
	for i in 4:
		slots[director.WEAPONS[i]] = Rect2((w * 0.5 - 164 if tall else w - 349) + i * 82.0, h - 86, 80, 74)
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
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 3, Color("030c16cc"))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)


func _draw() -> void:
	if Game.sim == null or director == null:
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	var viewport := size / unit
	var sim = Game.sim
	var hull: float = float(sim.player.hp) / sim.player.max_hp
	var mark: Dictionary = sim.focus
	if mark.get("kind") == "actor":
		_text(Vector2(24, 32), mark.name.to_upper(), PALE, 15)
		var dist: float = sim.player.pos.distance_to(mark.pos)
		_text(Vector2(24, 52), "%d m    /    %d%% HULL" % [dist, ceil(100.0 * mark.hp / maxf(1, mark.max_hp))], WARN, 12)
	else:
		_text(Vector2(24, 32), "NO LOCK", MUTED)
	var message := ""
	if sim.salvo.notice_time > 0:
		message = sim.salvo.notice
	elif hull < 0.25:
		message = "Warning  /  hull critical"
	elif Game.duel and sim.time < 1.8 and sim.salvo.active.is_empty():
		message = "Select a weapon, then tap to fire" if touch else "Select a weapon, then click to fire"
	if message != "":
		_text(Vector2(viewport.x * 0.5, 126 if tall else 64), message.to_upper(), PALE, 14, true)
	_radar(sim)
	var readout := radar + Vector2(68, 3)
	var velocity: float = sim.player.vel.length() * (-1.0 if sim.player.vel.dot(Vector2.from_angle(sim.player.rot)) < 0 else 1.0)
	_text(readout + Vector2(0, -29), sim.player.name.to_upper(), CYAN)
	_text(readout, "%d" % velocity, PALE, 23)
	_text(readout + Vector2(66, 0), "m/s", MUTED)
	_text(readout + Vector2(0, 24), "HULL  %d%%" % ceil(100 * hull), WARN if hull < 0.5 else PALE)
	var status := "SHIELD UP" if sim.salvo.shield > 0 else ("%s BREACH" % sim.player.get("breach", "HULL") if hull <= 0.70 else "")
	_text(readout + Vector2(0, 43), status, CYAN if sim.salvo.shield > 0 else WARN, 11)
	for i in ACTIONS.size():
		_key(ACTIONS[i], SHORTCUTS[i], false)
	for i in director.WEAPONS.size():
		_key(director.WEAPONS[i], str(i+1), true)
	var info := ""
	match director.weapon:
		"pivot": info = "HOLD TO FIRE"
		"arc": info = "HOLD TO CHARGE  /  RELEASE"
		_: info = "6 MISSILES  /  RELEASE TO PLACE"
	var ink: Color = director.COLORS[director.WEAPONS.find(director.weapon)]
	_text(slots.pivot.position + Vector2(163, -9), info, ink, 12, true)


func _radar(sim) -> void:
	draw_circle(radar, 47, Color("29688261"))
	draw_arc(radar, 47, 0, TAU, 80, Color("56daf344"), 6, true)
	draw_arc(radar, 47, 0, TAU, 80, CYAN, 1.2, true)
	draw_arc(radar, 23, 0, TAU, 50, Color("a8e8ff38"), 1, true)
	for i in 36:
		var dir := Vector2.from_angle(i * TAU / 36)
		draw_line(radar + dir * 44, radar + dir * (55 if i % 9 == 0 else 47), Color(CYAN, 0.6), 1, true)
	var bow := Vector2.from_angle(sim.player.rot)
	var side := bow.orthogonal()
	draw_colored_polygon([radar + bow*8, radar - bow*5 + side*4, radar - bow*3, radar - bow*5 - side*4], PALE)
	for actor in sim.actors:
		if not actor.alive:
			continue
		var rel: Vector2 = actor.pos - sim.player.pos
		if rel.length() > 1500:
			continue
		var dot := radar + (rel * 0.062).limit_length(44)
		draw_circle(dot, 3, WARN)
		if sim.focus.get("id") == actor.id:
			draw_arc(dot, 6, 0, TAU, 18, WARN, 1, true)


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
	if selected or box.has_point(get_local_mouse_position() / unit):
		draw_rect(box, Color(ink, 0.085))
	var base := Vector2(box.position.x+4, box.end.y-2)
	draw_line(base, base + Vector2(box.size.x-8, 0), Color(ink, 0.24), 2)
	var progress := 1.0 - left / float(sim.salvo.COOLDOWN.get(action, 1.0))
	draw_line(base, base + Vector2((box.size.x-8)*progress, 0), Color(ink, 1.0 if selected or left > 0 else .4), 2)
	var label := action.to_upper()
	if left > 0 and action != "pivot":
		label = "%.1f s" % left
	if gun:
		_icon(action, at - Vector2(0, 8), ink)
		_text(at + Vector2(0, 24), label, ink, 11, true)
		if not touch:
			_text(box.position + Vector2(9, 17), key, MUTED, 11)
	else:
		_text(at + Vector2(0, 6), label, ink, 14, true)
		if not touch:
			_text(at - Vector2(0, 13), key, MUTED, 11, true)


func _icon(action: String, at: Vector2, ink: Color) -> void:
	match action:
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
		"arc":
			draw_polyline([at+Vector2(-11,12), at+Vector2(1,-3), at+Vector2(-6,-2), at+Vector2(12,-12), at+Vector2(1,3), at+Vector2(7,2), at+Vector2(-11,12)], ink, 1.6, true)
