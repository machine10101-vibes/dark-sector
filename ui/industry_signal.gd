extends Control

# One context-sensitive instrument, clear of the weapon rack and helm.
signal open_bay
signal open_city
const FRAME := Vector2(408, 96)
const ICE := Color("6ee5fc")
const GOLD := Color("ffbe62")
const FAINT := Color("9abbd4")
var unit := 1.
var mode := ""
var deposit := {}
var ore := ""


func refresh(sim, screen: Vector2) -> void:
	mode = ""
	var active := bool(sim.gather.active)
	var target := str(sim.gather.target) if active else str(sim.focus.get("id", ""))
	if sim.discovery.get("until", 0.) > sim.time and (not Game.combat or sim.salvo.next_volley().is_empty()):
		mode = "print"
	elif not Game.combat and sim.works.active and not active:
		mode = "job"
	elif not Game.combat and (active or sim.focus.get("kind") == "node"):
		if deposit.get("id") != target or deposit.get("pos") != sim.focus.get("pos"):
			deposit = PlasmaHarvest.by_id(sim, target)
		if not deposit.is_empty() and PlasmaHarvest.remaining(deposit) > 0:
			ore = PlasmaHarvest.yield_for(sim, deposit)
			mode = "cut" if active else "scan"
	if mode == "" and not Game.combat and sim.in_city():
		mode = "city"
	visible = mode != ""
	if not visible:
		return
	var tall := screen.y > screen.x
	var phone := ScreenKit.wants_touch()
	unit = minf((screen.x - 56.) / FRAME.x, 2.8) if phone and tall else 1.
	size = FRAME * unit
	position = Vector2((screen.x - size.x) * .5, 550. if tall and phone else (124. if Game.combat else 13.)).round()
	if phone and not tall and not Game.combat:
		unit = .86
		size = FRAME * unit
		position = Vector2(446, 6)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if Game.paused or not visible:
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
	elif not event is InputEventScreenTouch:
		return
	if not event.pressed:
		return
	accept_event()
	var sim = Game.sim
	match mode:
		"city": open_city.emit()
		"job":
			if sim.works.get("kind") == "forge":
				open_city.emit()
			else:
				open_bay.emit()
		"print": open_bay.emit()
		"cut":
			sim.gather.active = false
			sim.sourcing = {}
		"scan":
			if sim.player.pos.distance_to(deposit.pos) <= sim.defs.harvest.range:
				PlasmaHarvest.engage(sim, deposit.pos)
			else:
				HelmAssist.take(sim, {"course_toggle": true})


func _label(at: Vector2, value: String, pixels: int, ink: Color, width := 305, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_set_transform(Vector2.ZERO)
	draw_string(ThemeKit.CONSOLE, (at * unit).round(), value, align, roundi(width * unit), roundi(pixels * unit), ink)
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * unit)


func _draw() -> void:
	var sim = Game.sim
	if not visible or sim == null or mode == "":
		return
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE * unit)
	var frame := Rect2(Vector2.ZERO, FRAME)
	var rare := mode == "print"
	var ink := GOLD if rare else ICE
	if mode in ["cut","scan"]:
		ink = SectorArt.ore_light(ore, ICE)
	draw_rect(frame, Color("061321f5"))
	draw_rect(frame, Color(ink,.47),false,1.2)
	Silhouette.corners(self, frame, ink, 12)
	var p := Vector2(48,48)
	Silhouette.light(self,Rect2(0,0,96,96),Color(ink,.23))
	draw_arc(p,34,0,TAU,64,Color(ink,.28),1.5,true)
	if rare:
		var key := str(sim.discovery.key)
		for i in 3:
			var r := 27. - i * 7.
			var diamond := PackedVector2Array()
			for j in 5:
				diamond.append(p + Vector2.from_angle(j * PI * .5) * r)
			draw_polyline(diamond,Color(ink,1.-i*.24),2.,true)
		draw_circle(p,6,ink)
		_label(Vector2(98,24),"RARE BLUEPRINT   /   " + str(PlasmaHarvest.SOURCES[key]).to_upper(),15,ink)
		var part: String = sim.defs.modules[key + "_relic"].name
		var boat: String = PlasmaHarvest._craft_recipe(sim,key + "_wing").name
		_label(Vector2(98,53),part + "   +   " + boat,21,Color.WHITE)
		_label(Vector2(98,79),"Saved to shipyard     •     View plans  >",16,FAINT)
		return
	if mode == "city":
		draw_texture_rect(SectorArt.texture("titanium"), Rect2(16, 16, 64, 64), false)
		_label(Vector2(98, 25), "THE SPINDLE    /    DOCKED", 16, ink)
		_label(Vector2(98, 54), "Market and forge", 24, Color.WHITE)
		_label(Vector2(98, 79), "%d scrip    /    %d in hold" % [sim.player.scrip, Fit.cargo_used(sim.player)], 17, FAINT)
		_label(Vector2(303, 54), "OPEN  >", 17, GOLD, 86, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var fraction := 0.
	var heading := ""
	var name_line := ""
	var note := ""
	var right := ""
	if mode == "job":
		var job: Dictionary = sim.works
		fraction = clampf(job.progress / job.seconds,0.,1.)
		heading = "SHIPYARD   /   " + str(job.kind).to_upper()
		name_line = str(job.id).capitalize()
		if job.kind == "module":
			name_line = sim.defs.modules[job.id].name
		if job.kind == "craft":
			name_line = PlasmaHarvest._craft_recipe(sim,job.id).get("name",name_line)
		note = "Waiting for cargo space" if job.waiting else "%.1f s remaining" % (job.seconds - job.progress)
		right = "BUILD  >"
		if job.kind == "forge":
			var recipe := PlasmaHarvest._forge_recipe(sim, job.id)
			heading = "THE SPINDLE   /   FORGE"
			name_line = sim.resource_name(recipe.get("out", job.id))
			right = "FORGE  >"
		_label(Vector2(14,54), "%d%%" % int(100*fraction),18,ink,68,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var dist: float = sim.player.pos.distance_to(deposit.pos)
		fraction = float(sim.gather.progress) if mode == "cut" else 0.
		var full := Fit.cargo_used(sim.player) >= int(Fit.stats(sim.defs,sim.player).cargo_cap)
		var near := dist <= float(sim.defs.harvest.range)
		heading = "PLASMA CUTTER" if mode == "cut" else "DEPOSIT SCAN"
		name_line = sim.resource_name(ore) + "    ×%d" % int(deposit.loads.get(ore,0))
		note = "%d m    /    %d in hold" % [dist,sim.player.cargo.get(ore,0)]
		right = "STOP" if mode == "cut" else ("GATHER" if near else ("COURSE" if sim.helm.course.is_empty() else "CANCEL"))
		if full:
			right = "HOLD FULL"
		if sim.sourcing.get("id") == deposit.id:
			var need: Dictionary = PlasmaHarvest.plan(sim,sim.sourcing.recipe).need
			note = "%d m    /    %d more needed" % [dist, need.get(ore,0)]
		var art := ore if ResourceLoader.exists("res://world/renders/" + ore + ".webp") else "wreck_plate"
		draw_texture_rect(SectorArt.texture(art),Rect2(19,19,58,58),false, Color.WHITE.lerp(ink, .33))
		for i in 8:
			var ray := Vector2.from_angle(i * PI / 4.)
			draw_line(p + ray * 36., p + ray * 40., Color(ink,.78), 1.5,true)
		if mode == "cut":
			heading += "   /   %d%%" % floori(fraction * 100.)
	_label(Vector2(98,24),heading,15,ink)
	_label(Vector2(98,51),name_line,23,Color.WHITE)
	_label(Vector2(98,82),note,16,FAINT)
	_label(Vector2(278,24),right,15,GOLD,113,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(98,59,292,4),Color("213e51"))
	draw_rect(Rect2(98,59,292*fraction,4),ink)
	draw_arc(p,34,-PI/2,TAU*fraction-PI/2,64,ink,3.,true)
