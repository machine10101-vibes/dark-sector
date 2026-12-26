extends "res://ui/instrument.gd"

## The Spindle. Picking a row only previews the order. The fixed action
## button submits the displayed item through the simulation's trading rules.
signal upgrades_requested
var upgrades: Button
enum { BUY, SELL, FORGE }
const STOCK := ["iron", "steel", "aluminum", "platinum", "titanium"]
const ROWS := 6
const TONES := [ICE, MINT, AMBER]
var tabs: Array[Button] = []
var slots: Array[Button] = []
var action: Button
var prev: Button
var next: Button
var mode := BUY
var page := 0
var selected := ""
var items: Array[String] = []
var recipes := {}
var capacity := 0
var used := 0
var delay := 0.
var receipt := ""
var quote := 0
var amount := 0


func _ready() -> void:
	upgrades = _button("Upgrades", upgrades_requested.emit)
	close = _button("Close", close_requested.emit)
	for title in ["Buy", "Sell", "Forge"]:
		var tab := _button(title, browse.bind(tabs.size()))
		var selected_style := StyleBoxFlat.new()
		var tint: Color = TONES[tabs.size()]
		selected_style.bg_color = Color(tint, .16)
		selected_style.border_color = tint
		selected_style.border_width_bottom = 3
		tab.toggle_mode = true
		tab.add_theme_stylebox_override("pressed", selected_style)
		tab.add_theme_stylebox_override("hover_pressed", selected_style)
		tab.add_theme_color_override("font_pressed_color", tint)
		tab.add_theme_color_override("font_hover_pressed_color", tint)
		tab.add_theme_color_override("font_color", DIM)
		tabs.append(tab)
	prev = _button("Prev", step.bind(-1))
	next = _button("Next", step.bind(1))
	for i in ROWS:
		var row := _button("", _select.bind(i))
		row.flat = true
		for state in ["normal", "hover", "pressed"]:
			row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		row.mouse_entered.connect(queue_redraw)
		row.mouse_exited.connect(queue_redraw)
		slots.append(row)
	action = _button("", _submit, true)


func open() -> void:
	recipes.clear()
	for recipe in Game.sim.defs.harvest.forge:
		recipes[recipe.id] = recipe
	var job: Dictionary = Game.sim.works
	if job.get("active") and job.get("kind") == "forge":
		browse(FORGE)
		selected = job.id
		refresh()
	else:
		browse(BUY)


func browse(tab: int) -> void:
	mode = tab
	page = 0
	selected = ""
	receipt = ""
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == tab)
	refresh()
	_select(0)


func step(direction: int) -> void:
	if items.size() > ROWS:
		page = posmod(page + direction, ceili(float(items.size()) / ROWS))
		_select(0)


func _select(i: int) -> void:
	var at := page * ROWS + i
	if at < items.size():
		receipt = ""
		selected = items[at]
		refresh()


func _row(i: int) -> Rect2:
	if tall:
		return Rect2(0, 150 + 60*i, WIDTH, 56)
	return Rect2(0, 96 + 54*i, 274, 50)


func sharpen(k: float) -> void:
	unit = k
	var h := 59 if tall else 38
	var y := 74 if tall else 48
	_place(upgrades, Rect2(364, 0, 118, h))
	_place(close, Rect2(488, 0, 88, h))
	for i in 3:
		_place(tabs[i], Rect2(i*128, y, 120, h))
	_place(prev, Rect2(391, y, 86, h))
	_place(next, Rect2(486, y, 90, h))
	for i in ROWS:
		_place(slots[i], _row(i))
	_place(action, Rect2(12, 735, 552, 63) if tall else Rect2(300, 360, 264, 45))
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Game.sim == null:
		return
	delay -= delta
	if delay <= 0:
		refresh()


func _count(id: String) -> int:
	return int(Game.sim.player.cargo.get(id, 0))


func _output(id: String) -> String:
	return recipes[id].out if mode == FORGE else id


func _making(id: String) -> bool:
	var job: Dictionary = Game.sim.works
	return job.active and job.kind == "forge" and job.id == id


func _block(id: String) -> String:
	var sim = Game.sim
	if not sim.in_city():
		return "Dock at the Spindle"
	if mode == BUY:
		if used >= capacity:
			return "Hold full"
		if sim.player.scrip < quote:
			return "Need %d more scrip" % (quote - sim.player.scrip)
	elif mode == FORGE:
		if sim.works.active:
			if not _making(id):
				return "Bay busy"
			if sim.works.waiting:
				return "Free cargo space"
			return "Forging   /   %.1f s left" % (sim.works.seconds - sim.works.progress)
		var space := capacity - used
		for mat in recipes[id].cost:
			var need := int(recipes[id].cost[mat])
			if _count(mat) < need:
				return "Missing materials"
			space += need
		if space < amount:
			return "Hold full"
	return ""


func refresh() -> void:
	var sim = Game.sim
	delay = .12
	used = Fit.cargo_used(sim.player)
	capacity = int(Fit.stats(sim.defs, sim.player).cargo_cap)
	items.clear()
	match mode:
		BUY: items.assign(STOCK)
		SELL:
			for id in sim.defs.harvest.prices:
				if _count(id) > 0 and PlasmaHarvest.price_of(sim, id) > 0:
					items.append(id)
		FORGE: items.assign(recipes.keys())
	page = mini(page, maxi(0, ceili(float(items.size()) / ROWS) - 1))
	prev.visible = items.size() > ROWS
	next.visible = prev.visible
	for i in ROWS:
		var at := page*ROWS + i
		slots[i].visible = at < items.size()
		if slots[i].visible:
			slots[i].accessibility_name = sim.resource_name(_output(items[at]))
	var index := items.find(selected)
	if index < page*ROWS or index >= (page+1)*ROWS:
		selected = ""
	action.visible = not selected.is_empty()
	action.disabled = true
	if action.visible:
		amount = _count(selected) if mode == SELL else 1
		if mode == FORGE:
			quote = 0
			amount = int(recipes[selected].get("yield", 1))
		else:
			quote = PlasmaHarvest.price_of(sim, selected) * (3 if mode == BUY else amount)
		var block := _block(selected)
		action.disabled = not block.is_empty()
		if action.disabled:
			action.text = block
		elif mode == BUY:
			action.text = "Buy 1   /   %d scrip" % quote
		elif mode == SELL:
			action.text = "Sell all %d   /   +%d scrip" % [amount, quote]
		else:
			action.text = "Forge %d %s" % [amount, sim.resource_name(_output(selected))]
	queue_redraw()


func _submit() -> void:
	if Game.paused or action.disabled or selected.is_empty():
		return
	var id := selected
	var price := quote
	var quantity := amount
	refresh()
	if selected != id or action.disabled or quote != price or quantity != amount:
		return
	var sim = Game.sim
	match mode:
		BUY: PlasmaHarvest.city_buy(sim, id)
		SELL:
			if PlasmaHarvest.city_sell(sim, id) == "":
				receipt = "Sold %d %s   /   +%d scrip" % [amount, sim.resource_name(id), quote]
				# A second tap must never sell the next stack.
				selected = ""
		FORGE: PlasmaHarvest.start_forge(sim, id)
	refresh()


func _draw() -> void:
	if Game.sim == null:
		return
	var sim = Game.sim
	var tone: Color = TONES[mode]
	draw_rect(Rect2(-16, -14, WIDTH+32, size.y+28), Color("05101efc"))
	var h := 36 if tall else 26
	_text(0, h, "The Spindle", 25 if tall else 21, PALE, 195, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(169, h, "%d SCRIP" % sim.player.scrip, 18 if tall else 16, AMBER, 111, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(266, h, "%d/%d" % [used, capacity], 19 if tall else 16, PALE, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(Rect2(290, h+6, 64, 4), float(used)/maxi(1, capacity), RED if used >= capacity else ICE, 8)
	if not prev.visible:
		var status := "DOCKED" if sim.in_city() else "%d m to city" % sim.player.pos.distance_to(sim.city_pos)
		_text(387, 112 if tall else 73, status, 21 if tall else 16,
			MINT if sim.in_city() else AMBER, 184, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in ROWS:
		if slots[i].visible:
			_draw_row(i, items[page*ROWS + i], tone)
	var box := Rect2(0, 517, WIDTH, 293) if tall else Rect2(288, 96, 288, 320)
	draw_rect(box, FILL)
	draw_rect(Rect2(box.position, Vector2(box.size.x, 2)), tone)
	if selected.is_empty():
		_draw_empty(box)
		return
	_draw_preview(box, tone)


func _draw_row(i: int, id: String, tone: Color) -> void:
	var sim = Game.sim
	var mat := _output(id)
	var frame := _row(i)
	var chosen := selected == id
	var y := frame.position.y
	var w := frame.size.x
	draw_rect(frame, Color("153853") if chosen or slots[i].is_hovered() else Color("0a1b2c"))
	if chosen:
		draw_rect(frame, Color(tone, .6), false, 1.)
		draw_rect(Rect2(0, y, 4, frame.size.y), tone)
	_art(SectorArt.texture(mat), Rect2(9, y+3, 46, frame.size.y-6), tone)
	var label: String = sim.resource_name(mat).capitalize()
	var line := "%d in hold" % _count(mat)
	var rate := PlasmaHarvest.price_of(sim, id)
	var value := "%d scrip" % (3 * rate)
	var tint := RED if mode == BUY and sim.player.scrip < 3 * rate else AMBER
	if mode == SELL:
		value = "+%d scrip" % (rate * _count(id))
		tint = MINT
	elif mode == FORGE:
		var recipe: Dictionary = recipes[id]
		line = "From " + sim.resource_name(recipe.cost.keys()[0]) if mat == "iron" else "Yield  ×%d" % int(recipe.get("yield", 1))
		value = "%.1f s" % recipe.seconds
		tint = DIM
		if _making(id):
			value = "%d%%" % int(100.*sim.works.progress/sim.works.seconds)
			tint = AMBER
		elif _block(id).is_empty():
			tint = MINT
	if tall:
		_text(68, y+36, label, 24, PALE, 199)
		_text(270, y+36, line, 21, DIM, 160)
	else:
		_text(62, y+22, label, 18, PALE, 148)
		_text(62, y+41, line, 15, DIM, 162)
	_text(w-146, y+(36 if tall else 32), value, 23 if tall else 17, tint, 134, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_empty(box: Rect2) -> void:
	var centre := box.get_center()
	_art(SectorArt.texture("wreck_plate"), Rect2(centre-Vector2(48, 99), Vector2(96, 84)), ICE)
	_paragraph(Rect2(box.position+Vector2(18, 145), Vector2(box.size.x-36, 88)), receipt if receipt != "" else "No cargo to sell", 23, MINT)
	_text(box.position.x+18, box.end.y-26, "Choose another stack" if items.size() else "Gather ore to trade here", 19, DIM, box.size.x-36)


func _draw_preview(box: Rect2, tone: Color) -> void:
	var sim = Game.sim
	var mat := _output(selected)
	var x := box.position.x
	var y := box.position.y
	var center := Vector2(x+99, y+114) if tall else Vector2(x+144, y+81)
	var radius := 80 if tall else 66
	var busy := mode == FORGE and _making(selected)
	draw_arc(center, radius, 0., TAU, 80, RULE, 2., true)
	for i in 32:
		var dir := Vector2.from_angle(TAU*i/32.)
		draw_line(center + dir*(radius-4), center + dir*(radius+2), tone if i%4 == 0 else RULE, 1.6, true)
	if busy:
		draw_arc(center, radius, -PI*.5, TAU*sim.works.progress/sim.works.seconds-PI*.5, 80, AMBER, 5., true)
	_art(SectorArt.texture(mat), Rect2(center-Vector2.ONE*(radius-5), Vector2.ONE*(radius-5)*2), tone)
	var left := 202. if tall else x+16
	var width := 358 if tall else 256
	var top := y+45 if tall else y+181
	var label: String = sim.resource_name(mat).capitalize()
	_text(left, top, label, 25 if tall else 20, PALE, width, HORIZONTAL_ALIGNMENT_LEFT, true)
	if mode == FORGE:
		if not busy:
			_text(left+118, top, "HAVE / NEED", 18 if tall else 14, AMBER, width-118, HORIZONTAL_ALIGNMENT_RIGHT)
		_draw_recipe(left, top, width, busy)
	else:
		var rate := PlasmaHarvest.price_of(sim, mat)
		var change := -quote if mode == BUY else quote
		var hold := _count(mat) + (1 if mode == BUY else -amount)
		var spacing := 45 if tall else 22
		_pair(left, top+spacing, width, "Unit price", "%d scrip" % (rate*3 if mode == BUY else rate), tone)
		_pair(left, top+2*spacing, width, "Stock after", str(hold), PALE)
		_pair(left, top+3*spacing, width, "Balance after", "%d scrip" % (sim.player.scrip+change), RED if sim.player.scrip+change < 0 else AMBER)


func _pair(x: float, y: float, width: float, label: String, value: String, tint: Color) -> void:
	var px := 22 if tall else 17
	_text(x, y, label, px, DIM, width*.56)
	_text(x+width*.56, y, value, px, tint, width*.44, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_recipe(x: float, top: float, width: float, busy: bool) -> void:
	var sim = Game.sim
	var recipe: Dictionary = recipes[selected]
	var i := 0
	for mat in recipe.cost:
		var need := int(recipe.cost[mat])
		var owned := _count(mat)
		var y := top + (1+i)*(46 if tall else 22)
		var side := 40 if tall else 22
		_art(SectorArt.texture(mat), Rect2(x, y-side*.77, side, side), AMBER)
		var count := "%d / %d" % [owned, need] if not busy else "Paid  %d" % need
		_pair(x+side+6, y, width-side-6, sim.resource_name(mat).capitalize(), count, MINT if busy or owned >= need else RED)
		i += 1
	if busy:
		_meter(Rect2(x, top+(155 if tall else 74), width, 5), sim.works.progress/sim.works.seconds, AMBER, 12)
