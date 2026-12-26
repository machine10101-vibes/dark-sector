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
var starter := []
var last_hp := 0.
var fingers := {}


func open(foundry, stage) -> void:
	yard = foundry
	theme = ThemeKit.build()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(world)
	world.build(stage)
	for group in GROUPS:
		groups[group] = []
		headers[group] = _button(group, _expand.bind(group))
	var ship: Dictionary = Game.sim.player
	starter = ship.yard.duplicate()
	for id in starter:
		_add(id)
	for recipe in Game.defs.harvest.recipes:
		recipes[recipe.module] = recipe
		_add(recipe.module)
	for color in [""] + LIVERY.keys():
		groups[PAINT].append(color)
		choices[color] = _button("Factory" if color == "" else color, _preview_color.bind(color))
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
	if id in ["hold_net","cargo_blister"]:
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
		_place(b, left+Vector2(0,line), WIDTH, 41, active, true)
		line += 44
		for id in groups[group]:
			var choice: Button = choices[id]
			choice.visible = active
			if active:
				var selected: bool = not original and (id == paint if group == PAINT else id == current)
				if group != PAINT:
					var item: Dictionary = Game.defs.modules[id]
					choice.text = item.name
					if id in Game.sim.player.modules:
						choice.text += "    /    Fitted"
					elif id in starter:
						choice.text += "    /    Included"
					elif not PlasmaHarvest.unlocked(Game.sim, recipes[id]):
						choice.text += "    /    Locked"
				var tint: Color = LIVERY.get(id, WHITE)
				_place(choice, left+Vector2(10,line), WIDTH-10., 35, false, true, GOLD if selected else tint)
				if selected:
					var box := choice.get_theme_stylebox("normal") as StyleBoxFlat
					box.bg_color = Color("423425f2")
					box.border_color = GOLD
					box.border_width_left = 4
				line += 37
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
	queue_redraw()


func _expand(group: String) -> void:
	if group == PAINT:
		_preview_color(Game.sim.player.get("paint",""))
	else:
		_choose(groups[group][0])


func _choose(id: String) -> void:
	if id in starter:
		select_module(id)
	else:
		yard.choose("module", id)


func select_module(id: String) -> void:
	current = id
	for group in groups:
		if id in groups[group]:
			category = group
			break
	paint = Game.sim.player.get("paint","")
	original = false
	last_state.clear()
	refresh()
	_layout()


func _preview_color(color: String) -> void:
	category = PAINT
	paint = color
	original = false
	last_state.clear()
	refresh()
	_layout()


func _restore() -> void:
	original = true
	paint = Game.sim.player.get("paint","")
	last_state.clear()
	refresh()
	_layout()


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
		ship.cargo.duplicate(), ship.scrip, yard.action.text, yard.action.disabled, yard.last_result,
		roundi(ship.hp),sim.in_city(),int(job.get("progress",0.)*10)]
	if state == last_state:
		return
	var updated: bool = not last_state.is_empty() and last_state[0] != state[0]
	last_state = state
	if updated:
		_layout()
	var model := ship.duplicate()
	model.modules = ship.modules.duplicate()
	quote = Fit.stats(sim.defs,ship)
	var item: Dictionary = sim.defs.modules[current]
	var fitting := not original and category != PAINT
	if fitting and not current in model.modules:
		# Show an alternative in place of an occupied mount without offering a swap.
		if not item.slot in Fit.free_slots(sim.defs,ship):
			for mounted in model.modules:
				if sim.defs.modules[mounted].slot == item.slot:
					model.modules.erase(mounted)
					break
		model.modules.append(current)
	compare = Fit.stats(sim.defs,model)
	shapes = Silhouette.shapes_of(sim.defs, Fit.live_modules(model))
	world.preview(ship.class_id, shapes, paint, fitting and category == "Engines")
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
	confirm.add_theme_font_size_override("font_size", 16 if confirm.text.length() > 22 else 19)
	queue_redraw()


func _reset() -> void:
	world.zoom = 1.
	world.yaw = .78
	world.elevation = .54
	world.frame()
	reset_camera.hide()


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
	reset_camera.show()
	world.frame()


func _orbit(motion: Vector2) -> void:
	world.yaw -= motion.x*.008
	world.elevation = clampf(world.elevation+motion.y*.005,.13,1.36)
	reset_camera.show()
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
	_line(left+Vector2(0,543),WIDTH)
	var label := "Installed configuration" if original else str(item.name)
	if category == PAINT:
		label = ("Factory" if paint.is_empty() else paint) + "  /  Livery"
	_text(left+Vector2(0,568),label,21,GOLD,205)
	_text(left+Vector2(199,567),"COSMETIC" if category == PAINT else ("FITTED" if original or current in ship.modules else "PERMANENT"),15,MUTED,111,end)
	if fitted:
		_text(left+Vector2(0,599),"Select a finish to preview" if original and category == PAINT else ("No cost" if category == PAINT else "Select a part to preview"),18,WHITE,WIDTH)
	elif current in starter:
		_text(left+Vector2(0,599),"Included with this hull",18,WHITE,WIDTH)
	elif not yard.last_result.is_empty():
		_text(left+Vector2(0,599),yard.last_result,17,GOLD,WIDTH)
	else:
		var n: int = yard.bill.cost.size()
		var i := 0
		for id in yard.bill.cost:
			var p := left + Vector2(i*WIDTH/n,576)
			var have := int(ship.cargo.get(id,0))
			var need := int(yard.bill.cost[id])
			draw_texture_rect(SectorArt.texture(id),Rect2(p+Vector2(0,4),Vector2(28,28)),false)
			_text(p+Vector2(30,15),sim.resource_name(id),15,WHITE,WIDTH/n-31)
			_text(p+Vector2(30,33),"%d / %d" % [have,need],16,MINT if have>=need else GOLD,WIDTH/n-31)
			i += 1
	if sim.works.active:
		_line(left+Vector2(0,616),WIDTH*clampf(sim.works.progress/sim.works.seconds,0.,1.),MINT)
	_text(right+Vector2(1,28),str(ship.class_id).to_upper(),23,GOLD,172,0,true)
	_text(right+Vector2(174,27),"%d SCRIP" % ship.scrip,18,WHITE,136,end)
	_text(right+Vector2(0,56),sim.defs.ships[ship.class_id].class_name,19,MUTED,WIDTH)
	_line(right+Vector2(0,70),WIDTH)
	var rows := [
		["Power reserve",quote.power_spare,compare.power_spare],
		["Hull integrity",quote.hp_max,compare.hp_max],
		["Gun damage",quote.gun.damage,compare.gun.damage],
		["Screen",quote.screen,compare.screen],
		["Thrust",quote.thrust,compare.thrust],
		["Cargo capacity",quote.cargo_cap,compare.cargo_cap],
		["Sensor range",quote.sensor,compare.sensor],
		["Yaw  °/s",quote.yaw_deg,compare.yaw_deg],
	]
	if current == "ready_rack" and not fitted:
		rows[6] = ["Rearm bonus", quote.rearm, compare.rearm]
	for i in rows.size():
		var row: Array = rows[i]
		var at := right+Vector2(0,94+i*27)
		var changed := not is_equal_approx(row[1],row[2])
		if changed:
			draw_rect(Rect2(at-Vector2(0,19),Vector2(WIDTH,25)),Color("2445528c"))
		_text(at+Vector2(6,0),row[0],18,WHITE if changed else MUTED,158)
		var val := String.num(row[1],1)
		if changed:
			val += "   →   " + String.num(row[2],1)
		_text(at-Vector2(6,0),val,18,(MINT if row[2]>row[1] else GOLD) if changed else WHITE,WIDTH,end)
	_line(right+Vector2(0,301),WIDTH)
	var occupied: int = ship.slots.size()-Fit.free_slots(sim.defs,ship).size()
	_text(right+Vector2(0,329),"FITTED PARTS",17,ICE,220)
	_text(right+Vector2(206,329),"%d / %d" % [occupied,ship.slots.size()],17,WHITE,104,end)
	for i in ship.slots.size():
		var p := right+Vector2(11+31*i,351)
		draw_circle(p,8,ICE if i < occupied else LINE,false,2.,true)
		if i < occupied:
			draw_circle(p,4,ICE)
	for i in ship.modules.size():
		var id: String = ship.modules[i]
		_text(right+Vector2(0,388+i*21),sim.defs.modules[id].name + ("  /  Damaged" if id in ship.sheared else ""),17,GOLD if id in ship.sheared else WHITE,WIDTH)
	if ship.modules.is_empty():
		_text(right+Vector2(0,390),"No modules installed",18,MUTED,WIDTH)
	var top := 414.+maxi(0,ship.modules.size()-2)*21
	var frame := Rect2(right+Vector2(0,top),Vector2(WIDTH,577-top))
	Silhouette.drafting_grid(self,frame,24)
	Silhouette.preview(self,ship.class_id,shapes,1.,Vector2.ZERO,frame.grow(-9),"" if fitted else item.shape)
	_text(right+Vector2(0,605),"CARGO HOLD",17,MUTED,175)
	_text(right+Vector2(180,605),"%d / %d" % [Fit.cargo_used(ship),quote.cargo_cap],18,WHITE,130,end)
	_text(Vector2(mid-200,39),"DRAG TO ORBIT",16,WHITE,400,center)
	if not tall:
		_text(Vector2(mid-204,size.y-79),label.to_upper(),18,WHITE,408,center,true)
