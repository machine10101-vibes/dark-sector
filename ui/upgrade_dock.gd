extends Control

## The foundry owns every quote and build. A preview never edits the live loadout.
const World := preload("res://ui/dock_world.gd")
const GOLD := Color("ffc166")
const WHITE := Color("f2f5fa")
const MUTED := Color("a9b8c7")
const ICE := Color("8cdffd")
const MINT := Color("70ebcc")
const LINE := Color("62768684")
const GROUPS := ["Weapons", "Defense", "Engines", "Cargo", "Systems", "Hangar", "Paint"]
const PAINT := "Paint"
const LIVERY := SectorSim.Penetration.LIVERY
const WIDTH := 310.
var world := World.new()
var yard
var unit := 1.
var left := Vector2.ZERO
var right := Vector2.ZERO
var tall := false
var current := ""
var category := ""
var groups := {}
var headers := {}
var choices := {}
var confirm: Button
var restore: Button
var exit: Button
var fleet: Button
var refine: Button
var outfit: Button
var reset_camera: Button
var quote := {}
var compare := {}
var recipes := {}
var shapes := []
var paint := ""
var original := false
var drag := false
var last_state := []
var last_tick := -1
var starter := []
var last_hp := 0.
var fingers := {}
var remembered := {}
var displaced := ""
var order := {}
var pinned := {}
var pin_name := ""
var next_ready: Button
var pin: Button
var buy: Button
var repair: Button
var inspect: Button
var stats_view: Button
var recall: Button
var hardpoints: Array[Button] = []
var pin_id := ""
var handling := false


func open(foundry, stage) -> void:
	yard = foundry
	theme = ThemeKit.build()
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(world)
	world.build(stage)
	for group in GROUPS:
		groups[group] = []
		headers[group] = _button(group, _expand.bind(group))
	var ship: Dictionary = Game.sim.player
	starter = ship.yard.duplicate()
	for id in Game.defs.ships[ship.class_id].yard:
		if id in ship.modules and not id in starter:
			starter.append(id)
	for id in starter:
		_add(id)
	for recipe in Game.defs.harvest.recipes:
		recipes[recipe.module] = recipe
		_add(recipe.module)
	for color in [""] + LIVERY.keys():
		groups[PAINT].append(color)
		choices[color] = _button("Factory" if color == "" else color, _preview_color.bind(color))
	next_ready = _button("",_next_ready)
	pin = _button("",_pin)
	buy = _button("",_buy)
	repair = _button("",_repair)
	inspect = _button("",_inspect)
	stats_view = _button("",_toggle_stats)
	recall = _button("",_recall)
	for i in ship.slots.size():
		hardpoints.append(_button("",_mount_at.bind(i)))
	confirm = _button("", _apply)
	restore = _button("Restore", _restore)
	exit = _button("Exit", yard.close_requested.emit)
	fleet = _button("Fleet", yard._page.bind("craft"))
	refine = _button("Refine", yard._page.bind("refine"))
	outfit = _button("Outfit", yard.outfit_requested.emit)
	reset_camera = _button("Reset view", _reset)
	get_viewport().size_changed.connect(_layout)


func _add(id: String) -> void:
	var item: Dictionary = Game.defs.modules[id]
	var group: String = {"Weapon":"Weapons", "S":"Weapons", "Drive":"Engines", "Plate":"Defense",
		"Hangar":"Hangar"}.get(item.slot, "Systems")
	if id in ["hold_net","cargo_blister","survey_pod"]:
		group = "Cargo"
	elif id == "bond_plate":
		group = "Defense"
	groups[group].append(id)
	choices[id] = _button(item.name, _choose.bind(id))


func _button(label: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.flat = false
	b.clip_text = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	add_child(b)
	return b


func _place(b: Button, p: Vector2, w: float, h: float, selected := false, align_left := false, accent := WHITE) -> void:
	b.position = p.round()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if align_left else HORIZONTAL_ALIGNMENT_CENTER
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("edae4d") if selected else Color("080e16d9")
	normal.border_color = GOLD if selected else LINE
	normal.set_border_width_all(1)
	normal.content_margin_left = 13 if align_left else 3
	normal.content_margin_right = 3
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box := normal.duplicate() as StyleBoxFlat
		if state in ["hover","pressed","focus"]:
			box.border_color = GOLD
			if not selected:
				box.bg_color = Color("253541")
		b.add_theme_stylebox_override(state, box)
	for prop in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(prop, Color("17120b") if selected else accent)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_font_size_override("font_size", 19 if h >= 40 else 18)
	b.size = Vector2(w,h)


func _layout() -> void:
	if category.is_empty():
		return
	var view := get_viewport().get_visible_rect().size
	tall = view.aspect() < 1.23
	unit = minf(view.x/686.,view.y/1190.) if tall else minf(view.y/720.,view.x/1180.)
	# Remain a full-screen input surface, including outside the scaled instrument rails.
	scale = Vector2.ONE*unit
	size = view/unit
	var margin := maxf(20., (size.x-650.)*.5) if tall else maxf(24., size.x*.036)
	var y := size.y-746. if tall else (size.y-670.)*.5
	left = Vector2(margin,y).round()
	right = Vector2(size.x-margin-WIDTH,y).round()
	var line := 43.
	for group in GROUPS:
		var active: bool = category == group
		var b: Button = headers[group]
		b.text = ("−    " if active else "+    ") + group
		_place(b, left+Vector2(0,line), WIDTH, 39, active, true)
		line += 42
		var step := 28 if groups[group].size() > 5 else 34
		for id in groups[group]:
			var choice: Button = choices[id]
			choice.visible = active
			if active:
				var selected: bool = not original and (id == paint if group == PAINT else id == current)
				if group != PAINT:
					var item: Dictionary = Game.defs.modules[id]
					choice.text = item.name
				var tint: Color = LIVERY.get(id, WHITE)
				_place(choice, left+Vector2(10,line), WIDTH-10., step-2, false, true, GOLD if selected else tint)
				if selected:
					var box := choice.get_theme_stylebox("normal") as StyleBoxFlat
					box.bg_color = Color("423425f2")
					box.border_color = GOLD
					box.border_width_left = 4
				line += step
		if active:
			line += 3
	_place(restore, left+Vector2(0,624), 91, 46)
	_place(confirm, left+Vector2(96,624), 214, 46, false, false, MINT)
	_place(fleet,right+Vector2(0,624),98,46)
	_place(refine,right+Vector2(104,624),98,46)
	_place(outfit,right+Vector2(208,624),102,46)
	_place(exit,Vector2(size.x*.5-81,size.y-65),162,46)
	_place(reset_camera,Vector2(size.x*.5-62, 69),124,36)
	reset_camera.visible = not is_equal_approx(world.zoom, 1.) or not is_equal_approx(world.yaw, .78) or not is_equal_approx(world.elevation, .54)
	world.frame()
	_controls()
	queue_redraw()


func _available(id: String) -> bool:
	var sim = Game.sim
	if not Fit.can_fit(sim.defs,sim.player,id):
		return false
	if id in starter:
		return id in sim.player.yard
	return PlasmaHarvest.unlocked(sim,recipes[id]) and PlasmaHarvest.plan(sim,recipes[id]).need.is_empty()


func _next_ready() -> void:
	if Game.sim.works.active:
		return
	var ids := starter + recipes.keys()
	for i in ids.size():
		var id: String = ids[(ids.find(current)+1+i)%ids.size()]
		if _available(id):
			_choose(id)
			return


func _pin() -> void:
	if pinned.is_empty():
		pin_id = current
		pinned = compare
		pin_name = Game.defs.modules[current].name
	else:
		pinned = {}
		pin_name = ""
	last_state.clear()
	refresh()


func _recall() -> void:
	if not pinned.is_empty() and pin_id in choices:
		_choose(pin_id)


func _toggle_stats() -> void:
	handling = not handling
	_controls()
	queue_redraw()


func _mount_at(index: int) -> void:
	var id: String = hardpoints[index].get_meta("target","")
	if not id.is_empty():
		_choose(id)


func _buy() -> void:
	if not is_visible_in_tree() or Game.paused or buy.disabled:
		return
	if PlasmaHarvest.buy_supplies(Game.sim,order):
		yard.last_result = ""
	yard.refresh()
	last_state.clear()
	refresh()


func _repair() -> void:
	if not is_visible_in_tree() or Game.paused or repair.disabled:
		return
	Game.sim.reseat(current)
	yard.refresh()
	refresh()


func _inspect() -> void:
	if not world.focus.is_empty():
		_reset()
	elif world.vessel.has_node(current):
		world.focus = current
		world.zoom = 1.
		world.elevation = .51
		world.yaw = 2.57 if world.vessel.get_node(current).position.z < -3. else .57
		world.frame()
		reset_camera.show()
		queue_redraw()
		inspect.text = "Full hull"


func _badge(b: Button, text: String, ink: Color) -> void:
	var badge := b.get_node_or_null("Status") as Label
	if badge == null:
		badge = Label.new()
		badge.name = "Status"
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		badge.add_theme_font_override("font",ThemeKit.CONSOLE)
		badge.add_theme_font_size_override("font_size",14)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(badge)
	badge.text = text
	badge.add_theme_color_override("font_color",ink)
	var chip := StyleBoxFlat.new()
	chip.bg_color = Color(ink,.14)
	chip.border_color = Color(ink,.56)
	chip.border_width_left = 3
	chip.content_margin_right = 6
	badge.add_theme_stylebox_override("normal",chip)
	badge.position = Vector2(b.size.x-99,roundf((b.size.y-21.)*.5))
	badge.size = Vector2(90,21)


func _status(id: String) -> Array:
	var ship: Dictionary = Game.sim.player
	if id in ship.sheared:
		return ["OFFLINE",GOLD]
	if id in ship.modules:
		return ["FITTED",ICE]
	if id in recipes and not PlasmaHarvest.unlocked(Game.sim,recipes[id]):
		return ["LOCKED",MUTED]
	if not Fit.can_fit(Game.defs,ship,id):
		return ["NO FIT",GOLD]
	if id in starter:
		return ["INCLUDED",MINT]
	return ["READY",MINT] if _available(id) else ["MATERIALS",MUTED]


func _controls() -> void:
	var sim = Game.sim
	var ship: Dictionary = sim.player
	var fitting := not original and category != PAINT
	var center := size.x*.5
	var y := left.y-58. if tall else size.y-126.
	var available := 0
	for group in GROUPS:
		if group == PAINT:
			continue
		var ready := 0
		for id in groups[group]:
			if _available(id):
				ready += 1
			if group == category:
				var status := _status(id)
				_badge(choices[id],status[0],status[1])
		available += ready
		_badge(headers[group],"%d READY" % ready if ready else "—",Color("17120b") if category == group else (MINT if ready else MUTED))
	recall.visible = not pinned.is_empty()
	if recall.visible:
		_place(recall,right+Vector2(0,35),180,31,false,false,GOLD)
		recall.text = "Recall  ·  "+pin_name
		recall.add_theme_font_size_override("font_size",15)
	_place(stats_view,right+Vector2(185,35),125,31,handling,false,ICE)
	stats_view.text = "Hull stats" if handling else "Handling"
	_mounts(ship,sim.defs.modules[current],not fitting)
	_place(next_ready,Vector2(center-204,17),150,42,false,false,MINT)
	_place(pin,Vector2(center-48,17),118,42,not pinned.is_empty())
	_place(inspect,Vector2(center+76,17),128,42,false,false,ICE)
	next_ready.text = "Next ready (%d)" % available
	next_ready.disabled = available == 0 or sim.works.active
	pin.text = "Unpin" if not pinned.is_empty() else "Pin stats"
	pin.disabled = pinned.is_empty() and not fitting
	inspect.disabled = not fitting or not world.vessel.has_node(current)
	inspect.text = "Inspect" if world.focus.is_empty() else "Full hull"
	order = PlasmaHarvest.supply_quote(sim,recipes[current]) if fitting and current in recipes else {}
	buy.visible = not order.is_empty()
	if buy.visible:
		_place(buy,Vector2(center-150,y),300,42,false,false,MINT)
		buy.text = "Buy missing  ·  %d scrip" % order.total if order.fits else "Not enough cargo space"
		buy.disabled = not order.fits or ship.scrip < order.total
		if order.fits:
			var balance := int(ship.scrip-order.total)
			buy.text = "Buy for %d  ·  %d left" % [order.total,balance] if balance >= 0 else "%d scrip  ·  Short by %d" % [order.total,-balance]
	repair.visible = fitting and current in ship.sheared
	if repair.visible:
		_place(repair,Vector2(center-150,y),300,42,false,false,MINT)
		repair.text = "Repair part  ·  4 scrip" if sim.in_city() else "Dock to repair"
		repair.disabled = ship.scrip < 4 or not sim.in_city()
	restore.text = "Resume" if original else "Restore"


func _expand(group: String) -> void:
	if group == PAINT:
		_preview_color(remembered.get(PAINT,Game.sim.player.get("paint","")))
	else:
		_choose(remembered.get(group,groups[group][0]))


func _choose(id: String) -> void:
	if id in starter:
		select_module(id)
	else:
		yard.choose("module", id)


func select_module(id: String) -> void:
	var inspecting := not world.focus.is_empty()
	if inspecting:
		_reset()
	current = id
	for group in groups:
		if id in groups[group]:
			category = group
			remembered[group] = id
			break
	paint = Game.sim.player.get("paint","")
	original = false
	last_state.clear()
	refresh()
	if inspecting and world.vessel.has_node(current):
		_inspect()


func _preview_color(color: String) -> void:
	if not world.focus.is_empty():
		_reset()
	category = PAINT
	remembered[PAINT] = color
	paint = color
	original = false
	last_state.clear()
	refresh()


func _restore() -> void:
	if original:
		_expand(category)
		return
	if not world.focus.is_empty():
		_reset()
	original = true
	paint = Game.sim.player.get("paint","")
	last_state.clear()
	refresh()


func _apply() -> void:
	if not is_inside_tree() or not visible or Game.paused or not Game.sim.player.alive:
		return
	refresh()
	if confirm.disabled:
		return
	if category == PAINT:
		if paint == "":
			Game.sim.player.erase("paint")
		else:
			Game.sim.player.paint = paint
	elif current in starter:
		Game.sim.install(current)
	else:
		yard._start()
	if visible:
		refresh()


func refresh() -> void:
	var sim = Game.sim
	var ship: Dictionary = sim.player
	var job: Dictionary = sim.works
	last_hp = ship.hp
	var state := [ship.modules.duplicate(), ship.sheared.duplicate(),ship.get("paint",""),
		ship.cargo.duplicate(), ship.scrip, sim.market.duplicate(), sim.quest_flags.duplicate(),
		yard.reason if job.active else yard.action.text, yard.action.disabled, yard.last_result,
		roundi(ship.hp),sim.in_city(),job.active,job.get("id","")]
	# A ticking countdown only changes the two time labels. Avoid rebuilding
	# every button style and every candidate fit ten times per second.
	var tick := int(job.get("progress",0.)*10.)
	if state == last_state:
		if job.active and tick != last_tick:
			last_tick = tick
			if not original and category != PAINT and current not in starter:
				confirm.text = yard.action.text.replace("    /    "," · ")
			queue_redraw()
		return
	last_tick = tick
	var changed := last_state.is_empty()
	var updated: bool = not changed and last_state[0] != state[0]
	last_state = state
	if updated:
		pinned = {}
		pin_name = ""
	var model := ship.duplicate()
	model.modules = ship.modules.duplicate()
	quote = Fit.stats(sim.defs,ship)
	var item: Dictionary = sim.defs.modules[current]
	var fitting := not original and category != PAINT
	displaced = ""
	if fitting and not current in model.modules:
		# Show an alternative in place of an occupied mount without offering a swap.
		if not item.slot in Fit.free_slots(sim.defs,ship):
			for mounted in model.modules:
				if sim.defs.modules[mounted].slot == item.slot:
					displaced = mounted
					model.modules.erase(mounted)
					break
		model.modules.append(current)
	# Repaired stats are a prediction. Keep the broken part off the live deck.
	var prediction := model.duplicate()
	if fitting and current in ship.sheared:
		prediction.sheared = ship.sheared.duplicate()
		prediction.sheared.erase(current)
	compare = Fit.stats(sim.defs,prediction)
	shapes = Silhouette.shapes_of(sim.defs, Fit.live_modules(model))
	world.preview(ship.class_id, shapes, paint, fitting and category == "Engines", Fit.live_modules(model))
	if not world.focus.is_empty() and not world.vessel.has_node(world.focus):
		_reset()
	confirm.disabled = true
	if original:
		confirm.text = "Current loadout"
	elif category == PAINT:
		confirm.disabled = ship.get("paint","") == paint
		confirm.text = "Applied" if confirm.disabled else "Apply paint"
	elif current in starter:
		var result := Fit.try_install(sim.defs,ship.duplicate(true),current)
		confirm.disabled = not result.ok or job.active
		confirm.text = "Install part" if result.ok else ("Fitted" if current in ship.modules else "Slot unavailable")
		if job.active:
			confirm.text = "Bay busy"
	else:
		confirm.disabled = yard.action.disabled
		confirm.text = "Find ore" if not yard.bill.need.is_empty() and not confirm.disabled else yard.action.text.replace("    /    "," · ")
	if changed or updated:
		_layout()
	else:
		_controls()
	confirm.add_theme_font_size_override("font_size", 16 if confirm.text.length() > 22 else 19)
	queue_redraw()


func _reset() -> void:
	world.focus = ""
	inspect.text = "Inspect"
	world.zoom = 1.
	world.yaw = .78
	world.elevation = .54
	world.frame()
	reset_camera.hide()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
		else:
			fingers.erase(event.index)
	elif event is InputEventScreenDrag and fingers.has(event.index):
		var old: Vector2 = fingers[event.index]
		fingers[event.index] = event.position
		if fingers.size() == 1:
			_orbit(event.position-old)
		elif fingers.size() == 2:
			var other: Vector2 = fingers.values()[1-fingers.keys().find(event.index)]
			_zoom(maxf(1.,old.distance_to(other))/maxf(1.,event.position.distance_to(other)))
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			drag = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(.91 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)
	elif event is InputEventMouseMotion and drag and event.device != InputEvent.DEVICE_ID_EMULATION:
		_orbit(event.relative)
	accept_event()


func _zoom(factor: float) -> void:
	world.zoom = clampf(world.zoom*factor,.65,1.34)
	if not reset_camera.visible:
		reset_camera.show()
		queue_redraw()
	world.frame()


func _orbit(motion: Vector2) -> void:
	world.yaw -= motion.x*.008
	world.elevation = clampf(world.elevation+motion.y*.005,.13,1.36)
	if not reset_camera.visible:
		reset_camera.show()
		queue_redraw()
	world.frame()


func _text(p: Vector2, label: String, px: int, ink: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT, title := false) -> void:
	var font := ThemeKit.DISPLAY if title else ThemeKit.CONSOLE
	while px > 13 and font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
		px -= 1
	draw_string(font,p.round(),label,align,width,px,ink)


func _line(p: Vector2, w: float, tint := LINE) -> void:
	draw_rect(Rect2(p,Vector2(w,1)),tint)


func _draw() -> void:
	if current == "" or Game.sim == null:
		return
	var sim = Game.sim
	var ship: Dictionary = sim.player
	var item: Dictionary = sim.defs.modules[current]
	var fitted := original or category == PAINT
	var mid := size.x*.5
	var center := HORIZONTAL_ALIGNMENT_CENTER
	var end := HORIZONTAL_ALIGNMENT_RIGHT
	# Keep the viewing corridor clear between the two instruments.
	for p in [left,right]:
		draw_rect(Rect2(p-Vector2(11,9),Vector2(WIDTH+22,690)),Color("03070bbf"))
		_line(p-Vector2(11,9),WIDTH+22,GOLD)
	_text(left+Vector2(0,28),"SHIPYARD",22,WHITE,185,0,true)
	_text(left+Vector2(178,27),"DOCKED" if sim.in_city() else "PREVIEW",16,GOLD,132,end)
	var job: Dictionary = sim.works
	var paid: bool = job.active and job.kind == "module" and job.id == current
	var label := "Current loadout" if original else str(item.name)
	if category == PAINT:
		label = ("Factory" if paint.is_empty() else paint) + "  /  Livery"
	_line(left+Vector2(0,512),WIDTH)
	_text(left+Vector2(0,537),label,22,GOLD,202)
	var tag := "PREVIEW"
	if not fitted:
		tag = "RESERVED" if paid else _status(current)[0]
	if not fitted and current in recipes and tag in ["READY","MATERIALS"] and displaced.is_empty():
		tag = "%s  /  %ss" % ["NEED" if tag=="MATERIALS" else "READY",String.num(yard.bill.seconds,1)] if yard.bill.seconds>0 else tag
	_text(left+Vector2(202,536),tag,15,ICE,108,end)
	var guide := ""
	if fitted:
		guide = "Resume to return to your preview" if original else "Cosmetic finish  /  Free"
	elif current in ship.sheared:
		guide = "Offline  /  Repair to restore its effects"
	elif current in ship.modules:
		guide = "Installed  /  Systems online"
	elif not displaced.is_empty():
		guide = "Preview only  /  Replaces " + sim.defs.modules[displaced].name
	elif not item.slot in ship.slots:
		guide = "Requires a %s slot on another hull" % item.slot
	elif current in starter:
		guide = "Included with this hull"
	elif not yard.last_result.is_empty():
		guide = yard.last_result
	if guide != "":
		_text(left+Vector2(0,580),guide,18,WHITE,WIDTH)
	else:
		_materials(ship,paid)
	_text(right+Vector2(1,28),str(ship.class_id).to_upper(),23,GOLD,172,0,true)
	_text(right+Vector2(174,27),"%d SCRIP" % ship.scrip,18,WHITE,136,end)
	var baseline := quote if pinned.is_empty() else pinned
	if pinned.is_empty():
		var title := "AFTER REPAIR" if repair.visible else ("FLIGHT" if handling else "HULL")
		_text(right+Vector2(0,56),title+"  /  CHANGE",16,ICE,180)
	_line(right+Vector2(0,68),WIDTH)
	var rows := [
		["Power reserve",baseline.power_spare,compare.power_spare],
		["Hull integrity",baseline.hp_max,compare.hp_max],
		["Gun damage",baseline.gun.damage,compare.gun.damage],
		["Screen",baseline.screen,compare.screen],
		["Thrust",baseline.thrust,compare.thrust],
		["Cargo capacity",baseline.cargo_cap,compare.cargo_cap],
		["Sensor range",baseline.sensor,compare.sensor],
		["Yaw  °/s",baseline.yaw_deg,compare.yaw_deg],
	]
	if handling:
		rows = [
			["Mass",baseline.mass,compare.mass],
			["Forward accel.",baseline.accel,compare.accel],
			["Lateral accel.",baseline.strafe_accel,compare.strafe_accel],
			["Yaw  °/s",baseline.yaw_deg,compare.yaw_deg],
			["Signature %",baseline.signature*100,compare.signature*100],
			["Power draw",baseline.power_draw,compare.power_draw],
			["Hit radius",baseline.hit_radius,compare.hit_radius],
			["Rearm cut %",baseline.rearm*100,compare.rearm*100],
		]
	elif (current in ["ready_rack","tender_bay"] and not fitted) or baseline.rearm != compare.rearm:
		rows.append(["Rearm cut %",baseline.rearm*100,compare.rearm*100])
	for i in rows.size():
		var row: Array = rows[i]
		var at := right+Vector2(0,90+i*(26 if rows.size()==8 else 23))
		var diff := snappedf(row[2]-row[1],.1)
		var lower_is_better: bool = row[0] in ["Mass","Power draw","Signature %","Hit radius"]
		var ink := MINT if (diff < 0 if lower_is_better else diff > 0) else GOLD
		if diff != 0:
			draw_rect(Rect2(at-Vector2(0,17),Vector2(WIDTH,22)),Color(ink,.1))
			draw_rect(Rect2(at-Vector2(0,17),Vector2(3,22)),ink)
		_text(at+Vector2(9,0),row[0],17,WHITE if diff != 0 else MUTED,151)
		_text(at+Vector2(152,0),String.num(row[2],1),18,WHITE,73,end)
		_text(at+Vector2(229,0),"%+.1f" % diff if diff else "—",17,ink if diff else LINE,74,end)
	_mount_header(ship)
	var frame := Rect2(right+Vector2(0,454),Vector2(WIDTH,119))
	Silhouette.drafting_grid(self,frame,24)
	Silhouette.preview(self,ship.class_id,shapes,1.,Vector2.ZERO,frame.grow(-9),"" if fitted else item.shape)
	var used := Fit.cargo_used(ship)
	var free := int(compare.cargo_cap)-used
	var changed_hold: bool = compare.cargo_cap != quote.cargo_cap
	var hold := "PREVIEW" if changed_hold else "HOLD"
	_text(right+Vector2(0,599),hold+"  /  %d FREE" % free,16,GOLD if free<0 else ICE,185)
	_text(right+Vector2(186,599),"%d / %d" % [used,compare.cargo_cap],18,WHITE,124,end)
	_meter(right+Vector2(0,607),WIDTH,used,compare.cargo_cap,ICE)
	if compare.cargo_cap > quote.cargo_cap:
		var gain: float = WIDTH*(1.-float(quote.cargo_cap)/compare.cargo_cap)
		draw_rect(Rect2(right+Vector2(WIDTH-gain,607),Vector2(gain,4)),MINT)
	if not reset_camera.visible:
		_text(Vector2(mid-200,84),"DRAG TO ORBIT   /   PINCH OR SCROLL TO ZOOM",15,WHITE,400,center)
	var top := left.y-66 if tall else size.y-134
	if job.active:
		var p := Vector2(mid-199,top)
		var name: String = sim.defs.modules[job.id].name if job.kind == "module" else str(job.id).capitalize()
		draw_rect(Rect2(p,Vector2(398,57)),Color("05101af2"))
		_text(p+Vector2(12,26),"BAY   /   "+name.to_upper(),17,ICE,255)
		_text(p+Vector2(261,26),"HOLD FULL" if job.waiting else "%.1f s left" % maxf(0,job.seconds-job.progress),17,WHITE,123,end)
		_meter(p+Vector2(12,39),374,job.progress,job.seconds,MINT)
	elif not buy.visible and not repair.visible:
		draw_rect(Rect2(mid-179,top+13,358,39),Color("05101ada"))
		_text(Vector2(mid-174,top+39),label.to_upper(),18,WHITE,348,center,true)


func _meter(p: Vector2, w: float, value: float, maximum: float, tint: Color) -> void:
	draw_rect(Rect2(p,Vector2(w,4)),Color("293945"))
	draw_rect(Rect2(p,Vector2(w*clampf(value/maxf(.01,maximum),0.,1.),4)),tint)


func _materials(ship: Dictionary, paid: bool) -> void:
	var i := 0
	var w := 149. if yard.bill.cost.size() > 3 else WIDTH
	for id in yard.bill.cost:
		var p := left+Vector2(161*(i%2) if w<WIDTH else 0,544+26*(floori(i*.5) if w<WIDTH else i))
		var need := int(yard.bill.cost[id])
		var have := need if paid else int(ship.cargo.get(id,0))
		var ink := MINT if have>=need else GOLD
		draw_texture_rect(SectorArt.texture(id),Rect2(p,Vector2(21,21)),false)
		if have < need:
			draw_rect(Rect2(p+Vector2(24,0),Vector2(w-24,21)),Color(GOLD,.13))
			if w == WIDTH:
				_text(p+Vector2(167,15),"NEED %d" % (need-have),15,GOLD,83,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(p+Vector2(25,15),Game.sim.resource_name(id),16,WHITE,w-70 if have>=need or w<WIDTH else 143)
		_text(p+Vector2(w-47,15),"%d/%d" % [have,need],16,ink,47,HORIZONTAL_ALIGNMENT_RIGHT)
		_meter(p+Vector2(25,18),w-25,have,need,ink)
		i += 1


func _mount_header(ship: Dictionary) -> void:
	_line(right+Vector2(0,289),WIDTH)
	_text(right+Vector2(0,313),"TAP HARDPOINT",17,ICE,190)
	_text(right+Vector2(184,313),"%d / %d FITTED" % [ship.modules.size(),ship.slots.size()],16,WHITE,126,HORIZONTAL_ALIGNMENT_RIGHT)


func _mounts(ship: Dictionary, item: Dictionary, fitted: bool) -> void:
	var slots: Array = ship.slots
	var ids: Array = ship.modules.duplicate()
	var pending: bool = not fitted and not current in ids
	for i in slots.size():
		var slot: String = slots[i]
		var index := ids.find_custom(func(id): return Game.defs.modules[id].slot == slot)
		var p := right+Vector2(158*(i%2),322+32*floori(i*.5))
		var target := ""
		var title := slot + "  /  Free"
		var ink := MUTED
		if index >= 0:
			var id: String = ids.pop_at(index)
			target = id if id in choices else ""
			title = Game.defs.modules[id].name
			ink = MINT
			if id in ship.sheared:
				title += "  /  OFF"
				ink = GOLD
			elif id == displaced:
				title += "  /  FULL"
				ink = GOLD
		elif pending and item.slot == slot:
			title = slot + "  /  Preview"
			ink = ICE
			pending = false
		if index < 0:
			for id in starter + recipes.keys():
				if Game.defs.modules[id].slot != slot or id in ship.modules:
					continue
				if target.is_empty():
					target = id
				if _available(id):
					target = id
					break
		var b := hardpoints[i]
		b.text = title
		b.set_meta("target",target)
		b.disabled = target.is_empty()
		_place(b,p,152,28,false,false,ink)
		b.add_theme_font_size_override("font_size",16)
		var background := b.get_theme_stylebox("normal") as StyleBoxFlat
		background.border_width_left = 3
		background.border_color = ink if not target.is_empty() else LINE
		background.bg_color = Color("081720").lerp(ink,.11)
