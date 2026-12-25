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
var pins := {}
var radar := Vector2.ZERO
var unit := 1.0
var touch := false
var tall := false
var font: Font
var shade := ColorRect.new()


func _ready() -> void:
	font = ThemeKit.CONSOLE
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
	pins.clear()
	if Game.sim != null and not Game.sim.trial.is_empty():
		var span := 154. if tall else 96.
		for i in 3:
			var key: String = SectorSim.Penetration.CENTERS.keys()[i]
			var start := 170. if touch and not tall else 14.
			pins[key] = Rect2(start+i*span,118,span-4,44)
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
	for rect in pins.values():
		if rect.has_point(point / unit):
			return true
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
		for key in pins:
			if pins[key].has_point(event.position / unit):
				if not director.blocked and not Game.paused:
					Game.sim.retarget(key)
				accept_event()
				return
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
	pixels = roundi((pixels + 2) * unit)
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
		var breach := str(mark.get("breach", ""))
		var extra := 22 if breach != "" else 0
		var target_box := Rect2(14, 12, 234, (92 if veil > 0.0 else 78) + extra)
		var ion := float(mark.get("ion", 0.0))
		_glass(target_box, CYAN if ion > 0 else WARN)
		var center := Vector2(43, 49)
		if ion > 0.:
			draw_circle(center, 23., Color("0b334e"))
			draw_arc(center, 23., -PI/2, TAU * ion / Salvo.ION_TIME - PI/2, 38, CYAN, 2., true)
			_text(center + Vector2(0, -1), "ION", CYAN, 11, true)
			_text(center + Vector2(0, 13), "%.1f" % ion, PALE, 12, true)
		else:
			draw_circle(center, 20, Color("271d21"))
			draw_arc(center, 20, -.68, 4.85, 36, Color(WARN, .6), 1.4, true)
			_icon("lock", center, WARN)
		var label: String = str(mark.name).to_upper()
		if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > 161:
			label = label.left(15) + "…"
		_text(Vector2(75, 37), label, PALE, 17)
		var dist: float = sim.player.pos.distance_to(mark.pos)
		var armor := float(mark.hp) / maxf(1, mark.max_hp)
		_text(Vector2(75, 58), "%d m" % dist, MUTED, 14)
		_text(Vector2(151, 58), "HULL  %d%%" % ceil(100 * armor), WARN, 13)
		_gauge(Vector2(74, 66), 157, armor, WARN)
		if veil > 0.0:
			_text(Vector2(26, 94), "SCREEN", SCREEN, 11)
			_gauge(Vector2(74, 85), 157, float(mark.get("screen", 0.0)) / veil, SCREEN)
		if breach != "":
			var exposed := bool(mark.get("exposed", false))
			var note := breach + ("   /   +20% HULL" if exposed else "   /   BREACH")
			_text(Vector2(28, target_box.end.y - 10), note, WARN if exposed else MUTED, 13)
	else:
		_text(Vector2(24, 32), "NO LOCK", MUTED)
	if not sim.trial.is_empty():
		_trial_panel(sim)
	elif mark.has("trauma") and not mark.trauma.is_empty():
		var y := 124. if mark.get("breach","") != "" else 102.
		var x := 14.
		for key in SectorSim.Penetration.LIMIT:
			if not mark.trauma.has(key):
				continue
			var fraction: float = 1. - float(mark.trauma[key]) / SectorSim.Penetration.LIMIT[key]
			var ink := WARN if fraction > 0. else Color("ff8268")
			if tall:
				var label := str(key).to_upper() + ("  %d%%" % ceili(fraction*100.) if fraction > 0. else "  OFFLINE")
				_glass(Rect2(x,105,147,22),ink)
				_text(Vector2(x+8,121),label,ink,13)
				x += 155.
				continue
			_glass(Rect2(14,y-10,234,26),ink)
			_text(Vector2(26,y+8),str(key).to_upper(),ink,14)
			if fraction > 0.:
				_gauge(Vector2(114,y),120,fraction,ink)
			else:
				_text(Vector2(161,y+8),"OFFLINE",ink,14)
			y += 30
	var warning: Dictionary = sim.salvo.next_volley()
	var message := ""
	if not sim.trial.is_empty() and _torpedo_alert(sim,viewport):
		pass
	elif not warning.is_empty():
		_warning(warning, viewport, sim.gauntlet.is_empty())
	elif sim.salvo.notice_time > 0 and sim.salvo.notice != "INCOMING MISSILES":
		message = sim.salvo.notice
	elif hull < 0.25:
		message = "Warning  /  hull critical"
	elif director.group_time > 0.:
		message = "Group %d   /   %s" % [director.WEAPONS.find(director.weapon)+1, director.GROUPS[director.weapon]]
	elif Game.duel and sim.gauntlet.is_empty() and sim.time < 1.8 and sim.salvo.active.is_empty():
		message = "Select a weapon, then tap to fire" if touch else "Select a weapon, then click to fire"
	if not sim.trial.is_empty():
		var marks: Array = sim.trial_marks()
		var mid := Vector2(viewport.x-82. if tall else viewport.x*.5,59 if tall else 29)
		if not tall and viewport.x < 1060:
			mid.x -= 60.
		for i in marks.size():
			var c := mid + Vector2((i-2)*20,0)
			var gem := PackedVector2Array([c+Vector2.UP*6,c+Vector2.RIGHT*6,c+Vector2.DOWN*6,c+Vector2.LEFT*6])
			draw_colored_polygon(gem, WARN if marks[i] else Color("102638"))
			gem.append(gem[0])
			draw_polyline(gem, WARN if marks[i] else MUTED,1.,true)
	if message != "":
		var notice := Vector2(viewport.x * 0.5, 144 if tall else 78)
		if tall and not sim.trial.is_empty():
			notice.y = 250.
		if tall and not sim.gauntlet.is_empty():
			notice.y = 280 if touch else 176
		var alert: bool = sim.salvo.notice_time > 0 or hull < 0.25
		var ink := WARN if alert and not message.begins_with("IONISED") else CYAN
		var span := font.get_string_size(message.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5 + 18
		_glass(Rect2(notice - Vector2(span, 16), Vector2(span * 2, 32)), ink)
		for side in [-1, 1]:
			draw_rect(Rect2(notice + Vector2(side * span, -7), Vector2(2, 14)), ink)
		_text(notice + Vector2(0, 5), message.to_upper(), ink if alert else PALE, 14, true)
	if not sim.gauntlet.is_empty() and (warning.is_empty() or tall or not touch):
		_waves(sim, viewport)
	_glass(Rect2(radar - Vector2(58, 57), Vector2(230, 114)), CYAN)
	_radar(sim)
	if not warning.is_empty():
		var bearing: float = sim.player.pos.angle_to_point(warning.origin)
		draw_arc(radar, 50., bearing - .26, bearing + .26, 16, Color("ff7959"), 4., true)
	var readout := radar + Vector2(61, -4)
	var velocity: float = sim.player.vel.length() * (-1.0 if sim.player.vel.dot(Vector2.from_angle(sim.player.rot)) < 0 else 1.0)
	_text(readout + Vector2(0, -26), str(sim.player.name).to_upper().left(12), CYAN, 15)
	_text(readout, "%d" % velocity, PALE, 22)
	_text(readout + Vector2(68, 0), "m/s", MUTED)
	_text(readout + Vector2(0, 21), "HULL   %d%%" % ceil(100 * hull), WARN if hull < 0.5 else PALE)
	_gauge(readout + Vector2(0, 27), 94, hull, CYAN if hull >= 0.5 else Instruments.WARN)
	if float(sim.player.get("max_screen", 0.0)) > 0.0:
		Instruments.meter(self, Rect2(readout + Vector2(0, 35), Vector2(96, 3)), float(sim.player.screen) / float(sim.player.max_screen), SCREEN)
	var status := "AEGIS  %.1f s" % sim.salvo.shield if sim.salvo.shield > 0 else ("%s BREACH" % sim.player.get("breach", "HULL") if hull <= 0.70 else "")
	_text(readout + Vector2(0, 50), status, CYAN if sim.salvo.shield > 0 else WARN, 11)
	for i in ACTIONS.size():
		_key(ACTIONS[i], SHORTCUTS[i], false)
	for i in director.WEAPONS.size():
		_key(director.WEAPONS[i], str(i+1), true)
	var info := ""
	match director.weapon:
		"pivot": info = "HOLD TO FIRE AT DIAMOND" if director.lead_visible else "HOLD TO FIRE"
		"arc":
			info = "HOLD TO CHARGE"
			if director.charge > 0. and sim.salvo.remaining.arc <= 0.:
				info = "RELEASE TO FIRE" if director.charge >= Salvo.ION_CHARGE else "CHARGING   %d%%" % int(director.charge * 100.)
		"seeker": info = "4 SEEKERS  /  NEEDS A LOCK"
		"flak":
			info = "AIM TO FIRE"
			if sim.salvo.remaining.flak <= 0. and not sim.salvo.counter_direction(sim.player).is_zero_approx():
				info = "TAP FLAK AGAIN TO COUNTER" if touch else "PRESS 6 AGAIN TO COUNTER"
		_: info = "6 MISSILES  /  RELEASE TO PLACE"
	var ink: Color = director.COLORS[director.WEAPONS.find(director.weapon)]
	var mid: float = (slots.pivot.position.x + slots.flak.end.x) * .5
	if not touch and not tall:
		mid = (slots.lock.position.x + 472. + slots.flak.end.x) * .5
	_text(Vector2(mid, slots.pivot.position.y - 11), info, ink, 13, true)


func _trial_panel(sim) -> void:
	var rival: Dictionary = sim.actors[0]
	for key in pins:
		var rect: Rect2 = pins[key]
		var selected: bool = key == rival.pin
		var fraction: float = 1. - float(rival.get("trauma",{}).get(key,0.)) / SectorSim.Penetration.LIMIT[key]
		var ink := Color("ff856b") if fraction <= 0. else (CYAN if selected else MUTED)
		_glass(rect,ink,selected)
		var at := rect.get_center() + Vector2(0,-2)
		if key == sim.trial.aim:
			# Draw the objective marker even where no symbol font is available.
			var c := Vector2(rect.position.x + 11., at.y - 5.)
			draw_colored_polygon(PackedVector2Array([c+Vector2.UP*5,c+Vector2.RIGHT*5,
				c+Vector2.DOWN*5,c+Vector2.LEFT*5]),WARN)
			at.x += 5.
		_text(at,str(key).to_upper(),ink,13,true)
		if fraction > 0.:
			_gauge(rect.position+Vector2(10,29),rect.size.x-20,fraction,ink)
		else:
			_text(rect.get_center() + Vector2(0,14),"OFFLINE",ink,10,true)
	if not rival.alive:
		return
	var held: bool = director.weapon == "arc" and director.pointer != -2
	var shot: Dictionary = sim.trial_solution(director.weapon,director.charge if held else 1.)
	var blocked: bool = shot.module == 0.
	var color := Color("ff856b") if blocked else (WARN if shot.system != rival.pin else CYAN)
	var hint := "STOP" if blocked else str(shot.system).to_upper()
	if not blocked and shot.system != rival.pin:
		hint += " FIRST"
	elif not blocked and SectorSim.Penetration.disabled(rival,shot.system):
		hint = "OFFLINE"
		color = WARN
	var distance: float = sim.player.pos.distance_to(rival.pos)
	var reach := Salvo.RANGE
	match director.weapon:
		"flak": reach = Salvo.FLAK_RANGE
		"seeker": reach = Salvo.SEEKER_RANGE
		"pivot":
			var gun: Dictionary = Fit.stats(sim.defs,sim.player).gun
			reach = float(gun.speed) * float(gun.get("ttl",1.1)) + float(sim.player.get("muzzle",28.))
	if distance > reach:
		hint = "OUT OF RANGE"
		color = WARN
	var x: float = 300. if tall else pins.Sensors.position.x
	var y := 88. if tall else 178.
	_text(Vector2(x,y),"%s   /   %.0f mm" % [shot.face,shot.armor],MUTED,13)
	_text(Vector2(x,y+18),hint,color,14)
	if not tall:
		_text(Vector2(x+158,178),"AIM   [M]" if not touch else "TAP TO AIM",MUTED,12)
		_text(Vector2(x+158,196),str(rival.pin).to_upper(),PALE,14)


func _torpedo_alert(sim, viewport: Vector2) -> bool:
	var count := 0
	var nearest := INF
	for item in sim.salvo.seekers:
		if item.team != "red_keel" or item.get("dead",false):
			continue
		count += 1
		nearest = minf(nearest,sim.player.pos.distance_to(item.pos))
	if count == 0:
		return false
	var dir: Vector2 = sim.salvo.counter_direction(sim.player)
	var caught: int = sim.salvo.flak_targets(sim.player,dir).rounds.size()
	var cd := float(sim.salvo.remaining.flak)
	var ready := cd <= 0. and caught > 0
	var color := Color("ffb35c") if ready else Color("ff825c")
	var c := Vector2(viewport.x*.5,255. if tall else (76. if touch else 81.))
	if touch and not tall:
		c.x = minf(c.x, maxf(390.,viewport.x - 580.))
	var offset := Vector2(140,25)
	_glass(Rect2(c-offset,2.*offset),color)
	var hint := "CLOSING" if cd <= 0. else "FLAK   %.1f s" % cd
	if ready:
		var key := "TAP FLAK" if touch else "PRESS 6"
		hint = key + (" AGAIN" if director.weapon == "flak" else " TWICE") + "   /   %d IN CONE" % caught
	_text(c-Vector2(0,3),"%d TORPEDO%s   ·   %d m" % [count,"ES" if count>1 else "",roundi(nearest)],color,15,true)
	_text(c+Vector2(0,15),hint,PALE,13,true)
	return true


func _warning(warning: Dictionary, viewport: Vector2, solo: bool) -> void:
	# Use the wave banner slot above the orders on a landscape phone.
	var y := 139. if tall else (39. if touch else 83.)
	if tall and not solo:
		y = 280. if touch else 182.
	var p := Vector2(viewport.x * .5, y)
	var count := int(warning.count)
	var eta := float(warning.eta)
	var hot := Color("ff734f") if eta > .25 else Color("ffc061")
	var box := Rect2(p - Vector2(143, 25), Vector2(286, 50))
	_glass(box, hot)
	var left := box.position + Vector2(23, 23)
	draw_colored_polygon(PackedVector2Array([left + Vector2(0,-14),left + Vector2(14,11),left + Vector2(-14,11)]),hot)
	draw_line(left + Vector2(0,-6),left + Vector2(0,2),Color("051121"),3.)
	draw_circle(left + Vector2(0,6),1.6,Color("051121"))
	var label := "%d INCOMING" % count
	_text(p + Vector2(-96, -3), label, PALE, 16)
	_text(p + Vector2(93, 2), "%.2f s" % eta, hot, 20, true)
	var a := p + Vector2(-96, 9)
	draw_line(a, a + Vector2(136,0), Color(hot,.24),5.)
	draw_line(a, a + Vector2(136 * clampf(eta / warning.duration, 0., 1.),0), hot,5.)


func _waves(sim, viewport: Vector2) -> void:
	var run: Dictionary = sim.gauntlet
	var total: int = Gauntlet.WAVES.size()
	var width := 292.0
	var at := Vector2(viewport.x * 0.5 - width * 0.5, 110 if tall else 13)
	_glass(Rect2(at, Vector2(width, 42)), CYAN)
	var lull := str(run.state) == "lull"
	var line := "NEXT WAVE  %d" % int(ceil(float(run.clock))) if lull else str(Gauntlet.WAVES[maxi(0, int(run.wave) - 1)].name).to_upper()
	_text(at + Vector2(12, 18), line, CYAN if lull else PALE, 13)
	var tail := "KILLS %d" % int(run.kills) if lull else "%d LEFT" % Gauntlet.left(sim)
	var span := font.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_text(at + Vector2(width - 12 - span, 18), tail, MUTED if lull else WARN, 12)
	var step := (width - 20) / total
	for i in total:
		var box := Rect2(at + Vector2(12 + i * step, 28), Vector2(step - 4, 5))
		draw_rect(box, Color("183447"))
		if i < int(run.wave) - (0 if lull else 1):
			draw_rect(box, CYAN)
		elif i == int(run.wave) - 1:
			draw_rect(box, Color(WARN, 0.6 + 0.4 * sin(sim.time * 5.0)))


func _gauge(at: Vector2, width: float, level: float, ink: Color) -> void:
	var step := width / 10.
	for i in 10:
		var p := at + Vector2(i * step, 0)
		var fill := clampf(level * 10. - i, 0., 1.)
		draw_line(p, p + Vector2(step - 2., 0), Color(ink, .18), 6.)
		if fill > .0:
			draw_line(p, p + Vector2((step - 2.) * fill, 0), ink, 6.)
		draw_line(p + Vector2(0, -2), p + Vector2(step - 2., -2), Color(PALE, .23), 1.)


# A cut corner keeps neighboring controls distinct at small sizes.
func _glass(rect: Rect2, ink: Color, active := false) -> void:
	var a := rect.position
	var b := rect.end
	var cut := minf(11., rect.size.y * .22)
	var frame := PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y),
		b - Vector2(0, cut), b - Vector2(cut, 0), Vector2(a.x, b.y), a + Vector2(0, cut)])
	var top := Color("102339f5").lerp(ink, .33 if active else .045)
	var low := Color("030c19f7")
	draw_polygon(frame, PackedColorArray([top, top, low, low, low, top]))
	frame.append(frame[0])
	draw_polyline(frame, Color(ink, .95 if active else .42), 1.3, true)
	draw_line(frame[5], frame[0], ink, 2., true)
	draw_line(frame[0], frame[0] + Vector2(rect.size.x * .24, 0), ink, 1.6, true)
	draw_line(frame[2], frame[3], Color(ink, .72), 1.6, true)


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
	var active: float = sim.salvo.shield if action == "aegis" else (sim.salvo.boost if action == "boost" else 0.)
	var selected: bool = director.weapon == action or active > 0.
	var ink: Color = director.COLORS[director.WEAPONS.find(action)] if gun else CYAN
	if action == "boost":
		ink = Color("94f4c4")
	if action == "aegis" and active >= Salvo.SHIELD_TIME - Salvo.PERFECT_WINDOW:
		ink = WARN
	if action == "flak" and left <= 0. and not sim.salvo.counter_direction(sim.player).is_zero_approx():
		ink = Color("7effd3")
		selected = true
	var combo: bool = action in ["broadside", "seeker"] and left <= 0. and sim.focus.get("primed", false)
	if combo:
		ink = Color("74faff")
	var hot := not touch and box.has_point(get_local_mouse_position() / unit)
	var cooling := left > 0. and active <= 0. and action != "pivot"
	var face := box.grow(-1.)
	_glass(face, MUTED if cooling else ink, selected or hot or combo)
	if selected or combo:
		Silhouette.light(self, face, Color(ink, .36 if selected else .22))
	if combo:
		_text(box.position + Vector2(box.size.x - 18, 16), "+10", ink, 11, true)
	var duration: float = sim.defs.ships[sim.player.class_id].gun.cooldown if action == "pivot" else sim.salvo.COOLDOWN.get(action, 1.)
	var progress := clampf(1. - left / maxf(.001, duration), 0., 1.)
	if active > 0.:
		progress = active / (Salvo.SHIELD_TIME if action == "aegis" else Salvo.BOOST_TIME)
	var label := action.to_upper()
	if action == "arc" and selected and not cooling and director.charge > 0.:
		progress = director.charge
		if progress >= Salvo.ION_CHARGE:
			ink = CYAN
			label = "READY"
	if cooling or active > 0.:
		var bus := "screens" if action == "aegis" else ("drives" if action == "boost" else "guns")
		var seconds := active if active > 0. else left / HelmAssist.rate(sim, bus)
		label = "%.1f s" % (ceilf(seconds * 10.) / 10.)
	if gun:
		var hub := at - Vector2(0, 8)
		draw_circle(hub, 19., Color("031226b8"))
		draw_arc(hub, 19., 0, TAU, 32, Color(ink, .22), 2., true)
		if selected:
			for i in 4:
				var angle := i * PI * .5
				draw_arc(hub, 23., angle - .27, angle + .27, 8, ink, 2., true)
		elif cooling:
			draw_circle(hub, 18., Color("020e1bb0"))
		if progress > 0.:
			draw_arc(hub, 19., -PI/2, TAU * progress - PI/2, 36, Color(ink, 1. if selected or cooling else .65), 2. if selected or cooling else 1., true)
		_icon(action, hub, MUTED if cooling else ink)
		_text(at + Vector2(0, 26), label, ink if selected or cooling else PALE, 12, true)
		if not touch:
			_text(box.position + Vector2(8, 18), key, MUTED, 11)
		if selected:
			draw_line(at + Vector2(-15, 35), at + Vector2(15, 35), ink, 2., true)
	else:
		_icon(action, at - Vector2(27, 2), ink)
		_text(at + Vector2(14, 3 if touch else 10), label, ink if selected else PALE, 13, true)
		if not touch:
			_text(at + Vector2(14, -9), key, MUTED, 11, true)
		var start := box.position + Vector2(8, box.size.y - 7)
		draw_line(start, start + Vector2((box.size.x - 22) * progress, 0), Color(ink, .9 if selected else .53), 2., true)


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
