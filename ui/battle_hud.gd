extends Control

## The glass is transparent to fire orders everywhere except the live keys.
const Art := preload("res://ui/fire_instruments.gd")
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
var commands := {}
const HOTKEYS := {KEY_B:"pulse",KEY_N:"next",KEY_J:"patch",KEY_K:"reserve",
	KEY_H:"extend",KEY_I:"risk",KEY_M:"rescue",KEY_O:"overdrive"}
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
	commands.clear()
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


func order(action: String) -> void:
	if director.blocked or Game.paused or not Game.combat or Game.sim==null:
		return
	if Gauntlet.order(Game.sim,action):
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or Game.sim==null or Game.sim.gauntlet.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo and HOTKEYS.has(event.keycode):
		order("chaff" if event.keycode==KEY_K and Game.sim.gauntlet.state=="fight" else HOTKEYS[event.keycode])
		get_viewport().set_input_as_handled()


func _has_point(point: Vector2) -> bool:
	for rect in commands.values():
		if rect.has_point(point / unit):
			return true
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
		for key in commands:
			if commands[key].has_point(event.position/unit):
				order(key)
				accept_event()
				return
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
	commands.clear()
	if Game.sim == null or director == null or slots.is_empty():
		return
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * unit)
	var viewport := size / unit
	var sim = Game.sim
	var hull: float = float(sim.player.hp) / sim.player.max_hp
	var mark: Dictionary = sim.focus
	var waves: bool = not sim.gauntlet.is_empty()
	var rest: bool = waves and sim.gauntlet.state=="lull"
	if mark.get("kind") == "actor":
		var veil := float(mark.get("max_screen", 0.0))
		var breach := str(mark.get("breach", ""))
		var extra := 22 if breach != "" else 0
		var target_box := Rect2(14, 12, 234, 96 if waves else (92 if veil > 0.0 else 78) + extra)
		var ion := float(mark.get("ion", 0.0))
		_glass(target_box, CYAN if ion > 0 else WARN)
		var center := Vector2(43, 49)
		if ion > 0.:
			draw_circle(center, 23., Color("0b334e"))
			draw_arc(center, 23., -PI/2, TAU * ion / Salvo.ION_TIME - PI/2, 38, CYAN, 2., true)
			_text(center + Vector2(0, -1), "ION", CYAN, 11, true)
			_text(center + Vector2(0, 13), "%.1f" % ion, PALE, 12, true)
		elif waves:
			var rect := Rect2(center-Vector2(26,24),Vector2(54,48))
			Silhouette.corners(self,rect,WARN,6.)
			for actor in sim.actors:
				if actor.id==mark.id:
					Art.hull(self,Silhouette.hull_of(actor),rect.grow(-2))
					break
		elif not sim.trial.is_empty():
			var frame := Rect2(center-Vector2(24,19),Vector2(48,38))
			draw_rect(frame,Color("041120"))
			Silhouette.corners(self,frame,WARN,6.)
			Art.hull(self,sim.actors[0].class_id,frame)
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
		if waves:
			var solution: Dictionary = sim.solution()
			var state := "IN RANGE" if solution.in_range else "OUT OF RANGE"
			var moving := "%+d m/s" % roundi(solution.closing)
			if veil>0.:
				_gauge(Vector2(75,76),157,float(mark.screen)/veil,SCREEN)
			_text(Vector2(25,99),"GUN  "+state,CYAN if solution.in_range else WARN,11)
			if breach != "":
				moving = breach + (" +20%" if mark.get("exposed", false) else " HIT")
			_text(Vector2(196,99),moving,MUTED if breach=="" else WARN,11,true)
		elif veil > 0.0:
			_text(Vector2(26, 94), "SCREEN", SCREEN, 11)
			_gauge(Vector2(74, 85), 157, float(mark.get("screen", 0.0)) / veil, SCREEN)
		if breach != "" and not waves:
			var exposed := bool(mark.get("exposed", false))
			var note := breach + ("   /   +20% HULL" if exposed else "   /   BREACH")
			_text(Vector2(28, target_box.end.y - 10), note, WARN if exposed else MUTED, 13)
	elif rest:
		_service(sim)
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
	if rest:
		pass
	elif (waves or not sim.trial.is_empty()) and warning.is_empty() and _torpedo_alert(sim,viewport):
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
		if not tall:
			_glass(Rect2(mid-Vector2(107,16),Vector2(214,32)),CYAN)
			_text(mid+Vector2(-94,5),"TRIAL   %d / %d" % [marks.count(true),marks.size()],PALE,12)
			mid.x += 45.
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
		if waves and not tall:
			notice.y = 94.
			if touch:
				notice.x = minf(notice.x,(viewport.x-184.)*.5)
		var alert: bool = sim.salvo.notice_time > 0 or hull < 0.25
		var ink := WARN if alert and not message.begins_with("IONISED") else CYAN
		var span := font.get_string_size(message.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5 + 18
		if waves and touch and not tall:
			span = minf(span, notice.x-252.)
		_glass(Rect2(notice - Vector2(span, 16), Vector2(span * 2, 32)), ink)
		for side in [-1, 1]:
			draw_rect(Rect2(notice + Vector2(side * span, -7), Vector2(2, 14)), ink)
		_text(notice + Vector2(0, 5), message.to_upper(), ink if alert else PALE, 14, true)
	if waves:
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
	var status := "AEGIS  %.1f s" % sim.salvo.shield if sim.salvo.shield > 0 else ("%s BREACH" % sim.player.breach if sim.player.has("breach") else "")
	_text(readout + Vector2(0, 50), status, CYAN if sim.salvo.shield > 0 else WARN, 11)
	for i in ACTIONS.size():
		_key(ACTIONS[i], SHORTCUTS[i], false)
	var rack: Rect2 = slots[director.WEAPONS[0]]
	rack = rack.merge(slots[director.WEAPONS.back()])
	draw_rect(rack.grow(4.),Color("030a12bb"))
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
	if director.weapon=="arc" and director.charge>0. and sim.salvo.remaining.arc<=0.:
		var bar := Rect2(mid-85,slots.pivot.position.y-10,170,5)
		draw_rect(bar,Color("172638"))
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*director.charge,5)),CYAN if director.charge>=Salvo.ION_CHARGE else WARN)
		var start := bar.position+Vector2(bar.size.x*Salvo.ION_CHARGE,-3)
		draw_line(start,start+Vector2(0,12),PALE,2.)
		_text(Vector2(mid,bar.position.y-4),"ION READY   /   RELEASE" if director.charge>=Salvo.ION_CHARGE else "ARC    %d%%    /    ION 95%%" % roundi(director.charge*100.),ink,12,true)
	else:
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
	var hint := "BLOCKED" if blocked else str(shot.system).to_upper()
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
	var x: float = 270. if tall else pins.Sensors.position.x
	var y := 88. if tall else 181.
	_glass(Rect2(x,y-17,193 if tall else 284,41),color)
	_text(Vector2(x+12,y),"%s   /   %.0f mm" % [shot.face,shot.armor],MUTED,13)
	_text(Vector2(x+12,y+18),hint,color,14)
	if not tall:
		draw_line(Vector2(x+148,y-10),Vector2(x+148,y+16),Color(MUTED,.42))
		_text(Vector2(x+162,y),"AIM   [M]" if not touch else "TAP TO AIM",MUTED,12)
		_text(Vector2(x+162,y+18),str(rival.pin).to_upper(),PALE,14)


func _torpedo_alert(sim, viewport: Vector2) -> bool:
	var track: Dictionary = sim.salvo.approach(sim.player)
	if track.is_empty():
		return false
	var dir: Vector2 = sim.salvo.counter_direction(sim.player)
	var caught: int = sim.salvo.flak_targets(sim.player,dir).rounds.size()
	var cd: float = sim.salvo.remaining.flak / HelmAssist.rate(sim,"guns")
	var ready := cd <= 0. and caught > 0
	var color := Color("ffb35c") if ready else Color("ff825c")
	var c := Vector2(viewport.x*.5,255. if tall else (74. if touch else 81.))
	if touch and not tall:
		c.x = minf(c.x, maxf(390.,viewport.x - 580.))
	if not sim.gauntlet.is_empty():
		c.y = 286. if tall else 97.
		if touch and not tall:
			c.x = (viewport.x-184.)*.5
	var width := minf(280.,2.*(c.x-252.)) if touch and not tall else 332.
	var box := Rect2(Vector2.ZERO,Vector2(width,54))
	box.position = c-box.size*.5
	_glass(box,color)
	var hint := "OUTSIDE FLAK RANGE" if cd <= 0. else "FLAK   %.1f s" % cd
	if ready:
		var key := "TAP FLAK" if touch else "PRESS 6"
		hint = key + (" AGAIN" if director.weapon == "flak" else " TWICE") + "  /  %d IN CONE" % caught
	var x := box.position.x+12
	var edge := box.end.x-70
	var name := "TORPEDO" if track.kind == "torpedo" else "SEEKER"
	if track.count > 1:
		name = "TORPEDOES" if track.kind == "torpedo" else "SEEKERS"
	_text(Vector2(x,c.y-4),"%d %s   ·   %d m" % [track.count,name,roundi(track.distance)],color,15)
	_text(Vector2(x,c.y+15),hint,PALE,12)
	draw_line(Vector2(edge,c.y-18),Vector2(edge,c.y+18),Color(color,.5))
	var speed: float = track.closing
	_text(Vector2(edge+35,c.y-4),"%d m/s" % roundi(absf(speed)),PALE,13,true)
	var trend := "STEADY" if absf(speed)<.5 else ("CLOSING" if speed > 0. else "OPENING")
	_text(Vector2(edge+35,c.y+14),trend,color if speed > 0 else CYAN,11,true)
	return true


func _warning(warning: Dictionary, viewport: Vector2, solo: bool) -> void:
	# Keep the EMP button available during a volley.
	var y := 139. if tall else (39. if touch else 94.)
	if tall and not solo:
		y = 282.
	var p := Vector2(viewport.x * .5, y)
	var half := 143.
	if not solo and touch and not tall:
		p = Vector2((viewport.x-184.)*.5,97.)
		half = minf(half,p.x-252.)
	var count := int(warning.count)
	var eta := float(warning.eta)
	var hot := Color("ff734f") if eta > .25 else Color("ffc061")
	var box := Rect2(p - Vector2(half, 25), Vector2(half*2., 50))
	_glass(box, hot)
	var left := p + Vector2(-116,-2)
	draw_colored_polygon(PackedVector2Array([left + Vector2(0,-14),left + Vector2(14,11),left + Vector2(-14,11)]),hot)
	draw_line(left + Vector2(0,-6),left + Vector2(0,2),Color("051121"),3.)
	draw_circle(left + Vector2(0,6),1.6,Color("051121"))
	var label := "%d INCOMING" % count
	_text(p + Vector2(-96, -3), label, PALE, 16)
	_text(p + Vector2(93, 2), "%.2f s" % eta, hot, 20, true)
	var a := p + Vector2(-96, 9)
	draw_line(a, a + Vector2(136,0), Color(hot,.24),5.)
	draw_line(a, a + Vector2(136 * clampf(eta / warning.duration, 0., 1.),0), hot,5.)


func _service(sim) -> void:
	var run: Dictionary = sim.gauntlet
	var ready := 0
	for item in sim.craft:
		if item.state != "lost":
			ready += 1
	_glass(Rect2(14,12,234,96),CYAN)
	_text(Vector2(27,34),"DECK SERVICE" if run.wave>0 else "LAUNCH CHECK",CYAN,14)
	_text(Vector2(171,34),"EMP  ×%d" % run.pulse,PALE,12)
	var fraction: float = sim.player.hp / sim.player.max_hp
	_text(Vector2(27,56),"HULL  %d%%" % roundi(100.*fraction),PALE,13)
	_text(Vector2(146,56),"WING  %d / %d" % [ready,sim.craft.size()],WARN if ready < sim.craft.size() else PALE,12)
	_gauge(Vector2(27,66),207,fraction,CYAN)
	var status := "GUN READY" if sim.player.fire_cd<=0. else "LOADING"
	if run.rebuilt != "":
		status = "REBUILT   " + str(run.rebuilt).to_upper()
	_text(Vector2(27,92),status,CYAN,11)
	if ready < sim.craft.size():
		_text(Vector2(180,92),"%d LOST" % (sim.craft.size()-ready),WARN,11)


func _chip(action: String, rect: Rect2, caption: String, key: String, ink: Color, hint := "", enabled := true) -> void:
	if enabled:
		commands[action] = rect
	else:
		ink = MUTED
	_glass(rect,ink,enabled)
	var line := caption if touch or not enabled else key+"  "+caption
	_text(rect.get_center()+Vector2(0,5 if hint=="" else -3),line,ink,12,true)
	if hint != "":
		_text(rect.get_center()+Vector2(0,14),hint,PALE if enabled else MUTED,10,true)


func _options(sim, slot: Vector2, span: float) -> void:
	var run: Dictionary = sim.gauntlet
	var counts := {}
	for pair in Gauntlet.manifest(run):
		counts[pair[0]] = counts.get(pair[0],0) + 1
	_glass(Rect2(slot,Vector2(span,42)),CYAN)
	var step := span/counts.size()
	var left := slot.x
	for hull in counts:
		var center := Vector2(left+step*.5,slot.y+21)
		if step > 121.:
			Art.hull(self,hull,Rect2(center-Vector2(57,18),Vector2(44,36)))
			center.x += 20.
		_text(center+Vector2(0,5),"%s ×%d" % [str(hull).to_upper(),counts[hull]],PALE,11,true)
		left += step
	var cell := Vector2((span-5.)*.5,44.)
	var col := Vector2(cell.x+5.,0)
	slot.y += 47
	_chip("extend",Rect2(slot,cell),"EXTENDED" if run.extended else "TIME  +5 s","H",CYAN,"",not run.extended)
	_chip("risk",Rect2(slot+col,cell),"RISK ON" if run.risk else "ADD SKIFF","I",WARN,"CANCEL RISK" if run.risk else "2 EMP BONUS")
	if run.wave == 0:
		return
	slot.y += 49
	var previous := "W%d  /  MISSED" % run.wave
	var earned: bool = run.marks.back()
	if earned:
		previous = "W%d  /  +%d EMP" % [run.wave, 2 if not run.risks.is_empty() and run.risks.back() else 1]
	_glass(Rect2(slot,Vector2(span,26)),MUTED)
	_text(slot+Vector2(cell.x*.5,18),previous,CYAN if earned else WARN,11,true)
	_text(slot+Vector2(span-cell.x*.5,18),"PICK ONE" if run.choice == "" else "CONFIRMED",PALE,11,true)
	slot.y += 30
	if run.choice != "":
		var labels := {"patch":"HULL PATCHED","reserve":"EMP LOADED","rescue":"CRAFT REBUILT","overdrive":"OVERDRIVE READY"}
		_glass(Rect2(slot,Vector2(span,44)),CYAN)
		_text(slot+Vector2(span*.5,27),labels[run.choice],CYAN,14,true)
		return
	var ship: Dictionary = sim.player
	var projected := Gauntlet.patched_hp(ship)
	var gain: float = 100.*(projected-ship.hp)/ship.max_hp
	var patch := "+%d%% HULL" % roundi(gain) if gain >= .5 else "+<1% HULL"
	_chip("patch",Rect2(slot,cell),patch if gain>0 else "FULL HULL","J",Color("83ffcc"),"TO %d%%" % roundi(100.*projected/ship.max_hp) if gain>0 else "",gain>0)
	_chip("reserve",Rect2(slot+col,cell),"+1 EMP","K",CYAN,"TO %d CHARGES" % (run.pulse+1))
	slot.y += 49
	var lost := ""
	for item in sim.craft:
		if item.state == "lost":
			lost = str(item.name).to_upper()
			break
	_chip("rescue",Rect2(slot,cell),"REBUILD" if lost!="" else "WING FULL","M",WARN,lost,lost!="")
	_chip("overdrive",Rect2(slot+col,cell),"OVERDRIVE","O",CYAN,"GUNS +35%  12 s")


func _waves(sim, viewport: Vector2) -> void:
	var run: Dictionary = sim.gauntlet
	var rest: bool = run.state=="lull"
	var index := clampi(run.wave-(0 if rest else 1),0,Gauntlet.WAVES.size()-1)
	var small := touch and not tall
	var width := minf(452.,viewport.x-545.) if small else minf(452.,viewport.x-(32. if tall else 506.))
	var at := Vector2(252. if small else (viewport.x-width)*.5,113. if tall else 9.)
	var shots := Gauntlet.chaff_targets(sim).size() if not rest else 0
	var panel := width - (192. if shots > 0 else 111.)
	_glass(Rect2(at,Vector2(panel,55)),CYAN)
	var time: float = run.time-run.started
	var line := "%02d   %s" % [index+1,str(Gauntlet.WAVES[index].name).to_upper()]
	_text(at+Vector2(10,20),line,PALE,12 if panel<270. else 14)
	var right := "%.1f s" % maxf(0.,run.clock) if rest else "%d LEFT" % Gauntlet.left(sim)
	_text(at+Vector2(panel-35,20),right,WARN,12,true)
	var task: String = Gauntlet.TASKS[index]
	if not rest:
		if index in [0,4]:
			task = "CLEAR   %.1f s" % maxf(0.,(30. if index==0 else 75.)-time)
		elif index==1:
			task = "CHAIN   %d / 3" % mini(3,run.wave_best)
		elif (index==2 and run.damaged) or (index==3 and run.loss):
			task = "BONUS MISSED"
	_text(at+Vector2(10,42),task.to_upper(),MUTED,11)
	var tag := "+2 EMP" if run.risk else "+1 EMP"
	if not rest:
		tag = "%d FLYING" % Wing.flying(sim).size()
		if run.surge>0.:
			tag = "GUNS +35%%  %.1f s" % run.surge if panel>252. else "+35%%  %.1f s" % run.surge
	_text(at+Vector2(panel-57,42),tag,WARN if run.risk or run.surge>0 else CYAN,11,true)
	var action := Rect2(at+Vector2(panel+4,0),Vector2(width-panel-4,55))
	if rest:
		_chip("next",action,"START","N",CYAN)
		var slot := Vector2(at.x,265. if tall else at.y+61.)
		_options(sim,slot,minf(width,viewport.x-687.) if small else width)
		return
	if shots>0:
		action.size.x = 91.
		_chip("chaff",Rect2(action.position+Vector2(96,0),Vector2(92,55)),"CHAFF","K",WARN,"%d  /  1 EMP" % shots,run.pulse>0)
	var targets := Gauntlet.pulse_targets(sim).size()
	var hint := "%d IN RANGE" % targets if targets>0 else "NONE  550 m"
	_chip("pulse",action,"EMP ×%d" % run.pulse,"B",CYAN if targets else MUTED,hint,run.pulse>0)
	if run.chain > 0:
		var p := Vector2((viewport.x-184.)*.5 if small else viewport.x*.5,335. if tall else 147.)
		_glass(Rect2(p-Vector2(125,19),Vector2(250,38)),WARN)
		_text(p-Vector2(0,1),"×%d   /   %.1f s   /   %d TO BOOST" % [run.chain,run.chain_left,3-run.chain%3],WARN,12,true)
		_gauge(p+Vector2(-112,9),224,run.chain_left/Gauntlet.CHAIN_WINDOW,WARN)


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
	Art.plate(self,rect,ink,active)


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
	var track: Dictionary = sim.salvo.approach(sim.player)
	if not track.is_empty():
		var dir: Vector2 = track.gap.normalized()
		var rim := radar+dir*51.
		var side := dir.orthogonal()*6.
		var color := Color("ff9163") if track.closing > 0. else MUTED
		draw_arc(radar,48.,dir.angle()-.23,dir.angle()+.23,14,color,2.,true)
		draw_colored_polygon(PackedVector2Array([rim+side,rim-side,rim-dir*11.]),color)
	for item in sim.salvo.seekers:
		if Salvo._hostile_round(item,sim.player.team):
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
	Art.icon(self,action,at,ink)
