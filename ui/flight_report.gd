extends Control

## A practice result is a snapshot. Keep the break-up animation out of the clock.
const FRAME := Vector2(496, 428)
const PALE := Color("e6f7ff")
const QUIET := Color("94b8d2")
const ICE := Color("76e5ff")
var title := Label.new()
var note := Label.new()
var retry := ThemeKit.primary("Rematch")
var switch_mode := ThemeKit.button("Gauntlet")
var leave := ThemeKit.button("Return to title")
var unit := 1.0
var won := false
var mode := ""
var combat := ""
var risks := []
var times := []
var awards := []
var marks := []
var goal := ""
var accent := ICE
var values := ["", "", ""]


func _ready() -> void:
	size = FRAME
	mouse_filter = Control.MOUSE_FILTER_STOP
	for label in [title, note]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", ThemeKit.DISPLAY if label == title else ThemeKit.CONSOLE)
		label.add_theme_color_override("font_color", PALE if label == title else QUIET)
		add_child(label)
	for button in [retry, switch_mode, leave]:
		add_child(button)


func fit(screen: Vector2, preferred: float) -> void:
	var k := minf(preferred, minf((screen.x - 32.) / FRAME.x, (screen.y - 32.) / FRAME.y))
	# Rasterize text at the display size so the phone viewport stays sharp.
	unit = maxf(.01, k)
	size = (FRAME * unit).round()
	position = ((screen - size) * .5).round()
	for label in [title, note]:
		label.add_theme_font_size_override("font_size", roundi((38 if label == title else 18) * unit))
		label.size = Vector2(size.x, roundf((58 if label == title else 28) * unit))
		label.position.y = roundf((94 if label == title else 150) * unit)
	for button in [retry, switch_mode, leave]:
		button.add_theme_font_size_override("font_size", roundi(20 * unit))
		button.size = ((Vector2(216, 52) if button != leave else Vector2(444, 48)) * unit).round()
		button.position = (Vector2(254 if button == switch_mode else 26, 348 if button == leave else 286) * unit).round()
	queue_redraw()


func present(sim, elapsed: float) -> void:
	var run: Dictionary = sim.gauntlet
	combat = ""
	risks = run.get("risks", []).duplicate()
	times = run.get("times",[]).duplicate()
	awards = run.get("marks",[]).duplicate()
	marks = sim.trial_marks()
	goal = str(sim.trial.get("aim","")).to_upper()
	var duel := run.is_empty()
	won = sim.player.alive if duel else run.state == "won"
	accent = Color("ffcd78") if won else Color("ff946e")
	mode = "QUICK DUEL" if duel else "GAUNTLET    /    WAVE %d" % int(run.wave)
	title.text = "VICTORY" if won else "HULL LOST"
	switch_mode.text = "Gauntlet" if duel else "Quick duel"
	if duel:
		var rival := str(sim.actors[0].name)
		if not sim.trial.is_empty():
			switch_mode.text = "Refit"
			mode = "PROVING RANGE    /    %d OF 5 MARKS" % marks.count(true)
		note.text = rival + " destroyed" if won else "Defeated by " + rival
	else:
		var home := 0
		for item in sim.craft:
			if item.state != "lost":
				home += 1
		note.text = "%d kills    /    %d of %d craft    /    Best chain ×%d" % [run.kills,home,sim.craft.size(),run.best]
		var earned := awards.count(true)
		mode += "    /    1 BONUS" if earned == 1 else "    /    %d BONUSES" % earned
		combat = "%d s total   ·   %d s prep" % [roundi(run.time), roundi(run.time - Gauntlet.combat_time(run))]
	var clock := roundi(elapsed if duel else Gauntlet.combat_time(run))
	var hull := ceilf(100. * sim.player.hp / sim.player.max_hp)
	values = ["%d:%02d" % [clock / 60, clock % 60], "%d%%" % hull, str(sim.salvo.flak_kills + sim.salvo.arc_kills + run.get("intercepts", 0))]
	show()
	queue_redraw()


func _line(text: String, pos: Vector2, width: float, font_size: int, ink: Color) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_string(ThemeKit.CONSOLE, (pos * unit).round(), text, HORIZONTAL_ALIGNMENT_CENTER, width * unit, roundi(font_size * unit), ink)
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * unit)


func _draw() -> void:
	var center := FRAME.x * .5
	draw_rect(Rect2(-position, get_viewport_rect().size), Color("01091672"))
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * unit)
	var plate := PackedVector2Array([Vector2(22,0),Vector2(496,0),Vector2(496,406),Vector2(474,428),Vector2(0,428),Vector2(0,22)])
	var top := Color("11293efc")
	var base := Color("030e1bfc")
	draw_polygon(plate, PackedColorArray([top,top,base,base,base,top]))
	plate.append(plate[0])
	draw_polyline(plate, Color(ICE,.52), 1.4, true)
	draw_line(plate[5], plate[0], accent, 3., true)
	draw_line(plate[2], plate[3], accent, 3., true)
	_line(mode, Vector2(0, 28), FRAME.x, 16, ICE)
	if not times.is_empty():
		for i in Gauntlet.WAVES.size():
			var x := 26.+89.*i
			var done := i<times.size()
			var ink := (Color("7ef1c7") if awards[i] else Color("ffbd77")) if done else QUIET
			draw_rect(Rect2(x,42,86,51),Color(ink,.1))
			var reward := "+2" if i < risks.size() and risks[i] else "+1"
			var tag := ("W%d   " % (i+1)) + (reward if awards[i] else "MISS") if done else "WAVE %d" % (i+1)
			_line(tag, Vector2(x,61),86,13,ink)
			_line("%.1f s" % times[i] if done else "—",Vector2(x,82),86,16,PALE if done else QUIET)
			if done:
				draw_rect(Rect2(x,90,86,3),ink)
	elif not marks.is_empty():
		var labels := ["PIERCE",goal,"DEFENSE","WIN","50% HULL"]
		for i in 5:
			var x := 26. + i*89.
			var color := Color("67f2ca") if marks[i] else QUIET
			draw_rect(Rect2(x,42,86,51),Color(color,.10))
			_line(labels[i],Vector2(x,62),86,14,color)
			_line("EARNED" if marks[i] else "MISSED",Vector2(x,83),86,15,color)
	else:
		_wings(center)
	_score()


func _wings(center: float) -> void:
	var p := Vector2(center, 68)
	draw_circle(p, 26, Color(accent,.08))
	draw_arc(p, 26, 0., TAU, 56, accent, 1.6, true)
	for side in [-1,1]:
		draw_line(p + Vector2(45*side, -3), p + Vector2(215*side, -3), Color(accent,.32))
		for i in 3:
			var at := p + Vector2((31 - i*2)*side, i*8-9)
			var wing := Vector2((43-i*10)*side,0)
			draw_colored_polygon(PackedVector2Array([at, at+wing, at+wing+Vector2(-6*side,5), at+Vector2(0,5)]), Color(accent, 1.-.21*i))
	var chevron := PackedVector2Array([Vector2(0,-17),Vector2(14,12),Vector2(0,5),Vector2(-14,12)])
	for i in chevron.size():
		chevron[i] = p + chevron[i] * (1 if won else -1)
	draw_colored_polygon(chevron, accent)


func _score() -> void:
	draw_rect(Rect2(26,191,444,76), Color("071624"))
	for i in 3:
		var x := 26. + i * 148.
		if i > 0:
			draw_line(Vector2(x,204),Vector2(x,254),Color("254259"))
		_line(["COMBAT" if combat != "" else "TIME","HULL","INTERCEPTS"][i],Vector2(x,216),148.,15,QUIET)
		_line(values[i],Vector2(x,251),148.,30,PALE if i != 2 else ICE)
	if combat != "":
		_line(combat,Vector2(0,281),FRAME.x,14,ICE)
	_line("Practice only    /    Campaign unchanged",Vector2(0,417),FRAME.x,14,QUIET)
