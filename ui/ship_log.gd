extends Control

## Survey, mission and faction records share the same instrument frame.
## The buttons persist while the readings change so a refresh can't eat a tap.
signal close_requested

const PAGES := ["dossier", "quest", "heat"]
const TITLES := ["Scan dossier", "Quest log", "Faction heat"]
const ICE := Color("74e5ff")
const PALE := Color("eff8ff")
const DIM := Color("a1bdd5")
const AMBER := Color("ffc376")
const MINT := Color("85f1c4")
const RED := Color("ff8d80")
const RULE := Color("23455f")
const FILL := Color("0b2135")
const WIDTH := 576
var kind := ""
var tall := false
var unit := 1.
var index := 0
var count := 0
var close: Button
var prev: Button
var next: Button
var action: Button
var leave: Button
var pardons: Array[Button] = []
var portraits := {}
var planet := {}
var layers := {}
var known := 0
var seam := ""
var job := {}
var entry := {}
var earnings := 0
var factions := []
var cooldown := 0.


func _button(label: String, callback: Callable, primary := false) -> Button:
	var button := ThemeKit.primary(label) if primary else ThemeKit.button(label)
	button.clip_text = true
	button.pressed.connect(callback)
	add_child(button)
	return button


func _ready() -> void:
	close = _button("Close", close_requested.emit)
	prev = _button("Prev", step.bind(-1))
	next = _button("Next", step.bind(1))
	action = _button("", _act, true)
	leave = _button("Leave", _abandon)
	for i in 2:
		pardons.append(_button("", _pardon.bind(i)))


func open(page: String) -> void:
	kind = page
	index = 0
	var sim = Game.sim
	if page == "dossier" and sim.focus.get("kind") == "planet":
		for i in sim.planets.size():
			if sim.planets[i].id == sim.focus.id:
				index = i
	elif page == "quest":
		var entries := QuestLog.entries(sim.defs, sim)
		index = maxi(0, entries.find_custom(func(row): return row.state == "open"))
	refresh()


func step(direction: int) -> void:
	if count > 1:
		index = posmod(index + direction, count)
		refresh()


func arrange(portrait: bool) -> void:
	tall = portrait
	custom_minimum_size = Vector2(WIDTH, 810 if tall else 416)


func _place(button: Button, frame: Rect2) -> void:
	button.position = frame.position
	button.scale = Vector2.ONE / unit
	# The font sets the minimum height, so resize it first on rotation.
	button.add_theme_font_size_override("font_size", roundi((23 if tall else 18) * unit))
	button.size = (frame.size * unit).round()


func sharpen(k: float) -> void:
	unit = k
	var height := 60 if tall else 38
	_place(close, Rect2(473, 0, 103, height))
	# Page controls belong to the charters, independent of the Latch offer.
	var y_nav := (390 if tall else 215) if kind == "quest" else 0
	var x_nav := 348 if kind == "quest" else 221
	_place(prev, Rect2(x_nav, y_nav, 78, height))
	_place(next, Rect2(x_nav+147, y_nav, 81, height))
	if kind == "dossier":
		_place(action, Rect2(234, 245, 330, 64) if tall else Rect2(0, 373, 198, 43))
	elif kind == "quest":
		var y := 307 if tall else 160
		_place(action, Rect2(12, y, 416 if leave.visible else 552, height))
		_place(leave, Rect2(439, y, 125, height))
	for i in 2:
		_place(pardons[i], Rect2(300, 325 + 350*i, 260, 62) if tall else Rect2(333, 171 + 173*i, 229, 37))
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Game.sim == null:
		return
	cooldown -= delta
	if cooldown <= 0:
		refresh()


func refresh() -> void:
	cooldown = .2
	var sim = Game.sim
	var was_open := leave.visible
	leave.visible = kind == "quest" and sim.contract.get("state") == "open"
	action.visible = kind != "heat"
	for button in pardons:
		button.visible = kind == "heat"
	count = 0
	match kind:
		"dossier":
			_survey(sim)
		"quest":
			_missions(sim)
		"heat":
			_heat(sim)
	prev.visible = count > 1
	next.visible = count > 1
	if was_open != leave.visible:
		sharpen(unit)
	queue_redraw()


func _survey(sim) -> void:
	count = sim.planets.size()
	if count == 0:
		planet = {}
		action.hide()
		return
	index = clampi(index, 0, count - 1)
	planet = sim.planets[index]
	layers = sim.scans.get(planet.id, {}).get("layers", {})
	known = 0
	for key in CraftOrders.LAYERS:
		if layers.get(key, {}).get("known", false):
			known += 1
	var complete: bool = sim.dossier_complete(planet.id)
	var left := int(sim.deposits.get(planet.id, 0))
	seam = "%s   /   %d crates" % [planet.resource.name, left] if complete else "Seam not surveyed"
	var craft_id := "harvest_drone" if complete else "survey_probe"
	var craft = CraftOrders._first_docked(sim, craft_id)
	action.disabled = true
	for vessel in sim.craft:
		if vessel.def_id != craft_id or vessel.target != planet.id:
			continue
		if vessel.state == "outbound":
			action.text = "Drone en route" if complete else "Probe en route"
			return
		if vessel.state == "working":
			action.text = "Extracting" if complete else "Scanning"
			return
	if complete and left <= 0:
		action.text = "Seam depleted"
	elif craft == null:
		action.text = "No drone docked" if complete else "No probe docked"
	elif complete and sim.player.pos.distance_to(planet.pos) > CraftOrders.one_way_range(craft):
		action.text = "Drone out of range"
	else:
		action.text = "Send drone" if complete else "Send probe"
		action.disabled = false


func _missions(sim) -> void:
	var entries := QuestLog.entries(sim.defs, sim)
	count = entries.size()
	index = clampi(index, 0, maxi(0, count - 1))
	entry = entries[index] if count else {}
	earnings = QuestLog.purse(sim)
	job = Contracts.offer(sim)
	action.text = "Turn in contract" if leave.visible else "Accept contract"
	action.disabled = not PocketRules.in_pocket(sim) or (leave.visible and not Contracts.ready(sim))


func _heat(sim) -> void:
	factions = HeatWords.lines(sim, sim.defs)
	for i in factions.size():
		var row: Dictionary = factions[i]
		var button := pardons[i]
		button.tooltip_text = row.blurb + " A pardon clears heat but keeps the faction memory."
		button.disabled = row.cost == 0 or row.cost > sim.player.scrip or sim.zone_at(sim.player.pos) != "pocket"
		button.text = "Pardon   /   %d scrip" % row.cost if row.cost else "Slate clean"


func _act() -> void:
	if action.disabled or Game.paused:
		return
	var sim = Game.sim
	if kind == "quest":
		if leave.visible:
			Contracts.turn_in(sim)
		else:
			Contracts.accept(sim)
	elif kind == "dossier" and not planet.is_empty():
		var craft := "harvest_drone" if sim.dossier_complete(planet.id) else "survey_probe"
		var result := CraftOrders.send(sim, craft, planet.id)
		sim.say(result if result != "" else "%s dispatched to %s." % [craft.capitalize(), planet.name])
	refresh()


func _abandon() -> void:
	if not Game.paused and kind == "quest" and leave.visible:
		Contracts.abandon(Game.sim)
		refresh()


func _pardon(i: int) -> void:
	if not Game.paused and kind == "heat" and not pardons[i].disabled:
		Game.sim.say(HeatWords.pardon(Game.sim, factions[i].id))
		refresh()


func _text(x: float, y: float, label: String, px: int, ink: Color, w: float, align := HORIZONTAL_ALIGNMENT_LEFT, title := false) -> void:
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	draw_string(ThemeKit.DISPLAY if title else ThemeKit.CONSOLE, (Vector2(x, y)*unit).round(),
		label, align, w*unit, roundi(px*unit), ink)
	draw_set_transform(Vector2.ZERO)


func _paragraph(rect: Rect2, value: String, px: int, ink: Color) -> void:
	var font := ThemeKit.CONSOLE
	var width := floorf(rect.size.x * unit)
	var pixels := roundi(px * unit)
	while pixels > roundi(13 * unit) and font.get_multiline_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels).y > rect.size.y * unit:
		pixels -= 1
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	draw_multiline_string(font, (rect.position*unit).round() + Vector2(0, font.get_ascent(pixels)),
		value, HORIZONTAL_ALIGNMENT_LEFT, width, pixels, -1, ink)
	draw_set_transform(Vector2.ZERO)


func _meter(box: Rect2, portion: float, color: Color, segments: int) -> void:
	draw_rect(box, RULE)
	draw_rect(Rect2(box.position, Vector2(box.size.x * clampf(portion, 0, 1), box.size.y)), color)
	for i in range(1, segments):
		draw_rect(Rect2(box.position + Vector2(roundf(box.size.x*i/segments)-1, 0), Vector2(2, box.size.y)), Color("061324"))


func _art(texture: Texture2D, box: Rect2, tint: Color) -> void:
	Silhouette.light(self, box, Color(tint, .24))
	var extent := texture.get_size()
	extent *= minf(box.size.x/extent.x, box.size.y/extent.y)
	draw_texture_rect(texture, Rect2(box.get_center()-extent*.5, extent), false)


func _ship(id: String) -> Texture2D:
	if not portraits.has(id):
		portraits[id] = Silhouette.portrait(id)
	return portraits[id]


func _draw() -> void:
	if kind.is_empty() or Game.sim == null:
		return
	draw_rect(Rect2(-16, -14, 608, size.y+28), Color("05101efc"))
	var h := 39 if tall else 27
	_text(0, h, TITLES[PAGES.find(kind)], 24 if tall else 21, PALE, 220, HORIZONTAL_ALIGNMENT_LEFT, true)
	if count > 1:
		_text(prev.position.x+78, prev.position.y+h, "%d / %d" % [index+1, count], 21 if tall else 17, ICE, 69, HORIZONTAL_ALIGNMENT_CENTER)
	match kind:
		"dossier":
			_draw_survey()
		"quest":
			_draw_missions()
		"heat":
			_draw_heat()


func _draw_survey() -> void:
	if planet.is_empty():
		_text(0, 105, "No worlds in range", 20, DIM, 576)
		return
	var complete: bool = Game.sim.dossier_complete(planet.id)
	var color := MINT if complete else ICE
	var disc := Rect2(4, 56, 190, 190) if not tall else Rect2(5, 85, 218, 218)
	var center := disc.get_center()
	var radius := disc.size.x*.49
	var art_id := str(planet.id)
	if not ResourceLoader.exists("res://world/renders/" + art_id + ".webp"):
		art_id = str(planet.get("style", "cinder"))
	_art(SectorArt.texture(art_id), disc.grow(-10), color)
	draw_arc(center, radius, 0, TAU, 96, RULE, 1.5, true)
	for i in 48:
		var dir := Vector2.from_angle(TAU*i/48.)
		draw_line(center+dir*(radius-3), center+dir*(radius + (4 if i%6==0 else 0)), color if i%6==0 else RULE, 1.5, true)
	var x := 234 if tall else 0
	var y := 107 if tall else 270
	var w := 330 if tall else 198
	_text(x, y, planet.name, 29 if tall else 24, PALE, w, HORIZONTAL_ALIGNMENT_LEFT, true)
	var total := CraftOrders.LAYERS.size()
	_text(x, y+(36 if tall else 26), "%d m   /   %d of %d layers" % [Game.sim.player.pos.distance_to(planet.pos), known, total], 24 if tall else 17, color, w)
	_meter(Rect2(x, y+(49 if tall else 36), w, 7), float(known)/total, color, total)
	_text(x, y+(88 if tall else 68), seam, 23 if tall else 17, AMBER, w)
	var note := str(planet.legal).capitalize() if complete else "Probe survey required"
	_text(x, y+(116 if tall else 91), note, 22 if tall else 16, DIM, w)
	for i in CraftOrders.LAYERS.size():
		var key: String = CraftOrders.LAYERS[i]
		var line: Dictionary = layers.get(key, {})
		var visible_layer := bool(line.get("known", false))
		var at := Vector2(0, 335+i*68) if tall else Vector2(216, 52+i*52)
		var width := WIDTH-at.x
		draw_rect(Rect2(at, Vector2(width, 1)), RULE)
		var col := ICE if visible_layer else DIM
		draw_circle(at+Vector2(6, 13), 3.4, col, visible_layer, -1. if visible_layer else 1.2, true)
		_text(at.x+18, at.y+(20 if tall else 18), key.to_upper(), 20 if tall else 15, col, width-18)
		if visible_layer:
			_paragraph(Rect2(at+Vector2(0, 21 if tall else 19), Vector2(width, 46 if tall else 33)), line.text, 22 if tall else 16, PALE)
		else:
			_text(at.x, at.y+(50 if tall else 42), "Awaiting probe", 21 if tall else 16, DIM, width)


func _draw_missions() -> void:
	var sim = Game.sim
	var here := PocketRules.in_pocket(sim)
	var ready := Contracts.ready(sim)
	var active := leave.visible
	var need := maxi(1, int(job.get("need", 1)))
	var have := int(job.get("progress", 0))
	if job.kind == "haul_ore":
		have = int(sim.player.cargo.get(job.material, 0))
	var flag := "READY" if ready else ("ACTIVE" if active else "OFFER")
	var color := MINT if ready else (ICE if active else AMBER)
	var y := 80 if tall else 50
	var bottom := 379 if tall else 208
	draw_rect(Rect2(0, y, WIDTH, bottom-y), FILL)
	draw_rect(Rect2(0, y, WIDTH, 3), color)
	var icon := Rect2(12, y+16, 155, 146) if tall else Rect2(8, y+8, 105, 91)
	if job.kind == "burn_nest":
		_art(_ship("skiff"), icon, RED)
	else:
		_art(SectorArt.texture(job.get("material", "rock_2")), icon, color)
	var x := 179 if tall else 122
	_text(x, y+(37 if tall else 29), "LATCH CONTRACT   /   "+flag, 21 if tall else 17, color, WIDTH-x-110)
	_text(420, y+(37 if tall else 29), "%d SCRIP" % job.pay, 23 if tall else 18, AMBER, 143, HORIZONTAL_ALIGNMENT_RIGHT)
	_paragraph(Rect2(x, y+(53 if tall else 34), 564-x, 111 if tall else 46), job.text, 24 if tall else 18, PALE)
	var line := "Return to Hollow Latch" if not here else ("Ready to turn in" if ready else "Hollow Latch")
	var row := 275 if tall else 147
	_text(12, row, line, 21 if tall else 16, DIM, 231)
	_meter(Rect2(239, row-11, 243, 9), float(have)/need, color, mini(need, 24))
	_text(482, row, "%d / %d" % [have, need], 22 if tall else 17, PALE, 80, HORIZONTAL_ALIGNMENT_RIGHT)
	if entry.is_empty():
		return
	var top := 459 if tall else 254
	var complete: bool = entry.state == "done"
	var steps := int(entry.get("steps", 0))
	var stage := "FINISHED" if complete else ("STEP %d / %d" % [int(entry.get("step", 0))+1, steps] if steps else "")
	_text(201, 39 if tall else 27, "%d SCRIP EARNED" % earnings, 21 if tall else 17, AMBER, 243, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(0, top-(29 if tall else 13), "CHARTERS    /    "+stage, 22 if tall else 17, ICE, 326)
	_text(0, top+(42 if tall else 25), entry.title, 28 if tall else 21, PALE, 445, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(440, top+(41 if tall else 24), str(entry.state).to_upper(), 21 if tall else 17, MINT if complete else DIM, 136, HORIZONTAL_ALIGNMENT_RIGHT)
	_paragraph(Rect2(0, top+(57 if tall else 32), WIDTH, 98 if tall else 42), entry.summary, 23 if tall else 17, DIM)
	if complete:
		return
	if steps:
		_meter(Rect2(0, top+(165 if tall else 78), WIDTH, 6), float(entry.step)/steps, ICE, steps)
	var task := top+(188 if tall else 92)
	_text(0, task+(21 if tall else 16), "NEXT", 21 if tall else 16, ICE, 79)
	_paragraph(Rect2(88, task, 488, 68 if tall else 33), entry.objective, 23 if tall else 18, PALE)
	var reward := top+(268 if tall else 126)
	_text(0, reward+(21 if tall else 16), "REWARD", 20 if tall else 16, AMBER, 86)
	_paragraph(Rect2(88, reward, 488, 76 if tall else 36), entry.payoff, 22 if tall else 17, PALE)


func _draw_heat() -> void:
	var sim = Game.sim
	var here := sim.zone_at(sim.player.pos) == "pocket"
	_text(259, 37 if tall else 27, "%d SCRIP" % sim.player.scrip, 22 if tall else 18, AMBER, 186, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in factions.size():
		var row: Dictionary = factions[i]
		var y := 80+i*350 if tall else 50+i*173
		var tone := RED if row.word == "wanted" else (AMBER if row.word == "noted" else MINT)
		var box := Rect2(0, y, WIDTH, 326 if tall else 162)
		draw_rect(box, FILL)
		draw_rect(Rect2(0, y, 3, box.size.y), tone)
		var art := Rect2(13, y+9, 160, 98) if tall else Rect2(10, y+6, 115, 66)
		_art(_ship("cutter" if row.id == "vellum_compact" else "skiff"), art, tone)
		var x := 182 if tall else 136
		_text(x, y+32, row.name, 23 if tall else 20, PALE, 284, HORIZONTAL_ALIGNMENT_LEFT, true)
		_text(425, y+30, str(row.word).to_upper(), 21 if tall else 18, tone, 136, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(x, y+57, "%s   /   %s" % [str(row.kind).to_upper(), str(row.temper).capitalize()], 19 if tall else 16, DIM, 337)
		var line := y+(90 if tall else 81)
		var start := x if tall else 14
		_meter(Rect2(start, line-11, 443-start, 9), float(row.heat)/100., tone, 16)
		_text(445, line, "%.0f HEAT" % row.heat, 21 if tall else 17, tone, 116, HORIZONTAL_ALIGNMENT_RIGHT)
		if tall:
			_paragraph(Rect2(15, y+116, 545, 83), row.blurb, 22, DIM)
		var memories := PackedStringArray()
		for reason in row.memory:
			memories.append(str(reason).capitalize())
		var note := "No incidents recorded" if memories.is_empty() else "Record   /   " + ", ".join(memories)
		_paragraph(Rect2(15, y+(190 if tall else 90), 548, 52 if tall else 28), note, 22 if tall else 17, PALE)
		var pace := "No cooldown in this lane"
		if row.cool > .01:
			pace = "Cooling %.0f/s" % row.cool
			if row.until > 0:
				pace += "    /    %.0fs left" % ceil(row.until)
		_text(15, y+(284 if tall else 145), pace, 21 if tall else 17, ICE, 274)
	var hint := "Pardons clear heat. Factions remember your actions." if here else "Return to Hollow Latch to buy a pardon."
	_text(0, 801 if tall else 414, hint, 22 if tall else 17, DIM, WIDTH)
