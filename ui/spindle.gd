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
var quantity := 1
var memory := {}
var reserved := {}
var protected_id := ""
var protected_runs := 0
var supplies := {}
var pressed_quote := []
var pressed_supply := {}
var inspecting := false
var view := preload("res://ui/metal_view.gd").new()
var inspect: Button
var done: Button
var minus: Button
var plus: Button
var maximum: Button
var protect: Button
var restock: Button
var resume: Button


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
	minus = _button("−",_adjust.bind(-1))
	plus = _button("+",_adjust.bind(1))
	maximum = _button("Max",_adjust.bind(0))
	protect = _button("Keep",_protect)
	restock = _button("",_supply)
	resume = _button("",_resume)
	# Compact rows need enough separation even when the theme adds padding.
	for b in [minus,plus,maximum,protect,restock,resume]:
		for state in ["normal","hover","pressed","disabled"]:
			var style = b.get_theme_stylebox(state).duplicate()
			style.content_margin_top = 3
			style.content_margin_bottom = 3
			style.content_margin_left = 5
			style.content_margin_right = 5
			b.add_theme_stylebox_override(state,style)
	done = _button("‹   Return",_inspect)
	add_child(view)
	inspect = _button("",_inspect)
	inspect.accessibility_name = "Inspect metal in 3D"
	for state in ["normal","hover","pressed"]:
		inspect.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	# Automatic repricing between touch-down and release must never authorize a new order.
	action.button_down.connect(func(): pressed_quote = _snapshot())
	action.button_up.connect(_clear_press.call_deferred)
	restock.button_down.connect(func(): pressed_supply = supplies.duplicate(true))
	restock.button_up.connect(_clear_press.call_deferred)


func _clear_press() -> void:
	pressed_quote = []
	pressed_supply = {}


func _snapshot() -> Array:
	return [mode,selected,quote,quantity,amount]


func _resume() -> void:
	var job: Dictionary = Game.sim.works
	if job.active and job.kind=="forge":
		memory[FORGE] = job.id
		browse(FORGE)


func _inspect() -> void:
	if not inspecting and (selected.is_empty() or _output(selected) not in STOCK):
		return
	inspecting = not inspecting
	refresh()


func _limit() -> int:
	var sim = Game.sim
	if mode==SELL:
		return maxi(0,_count(selected)-int(reserved.get(selected,0)))
	if mode==BUY:
		var room := capacity-used-PlasmaHarvest.pending_output(sim)
		return maxi(0,mini(room,floori(float(sim.player.scrip)/maxi(1,PlasmaHarvest.price_of(sim,selected)*3))))
	var limit := capacity
	for id in recipes[selected].cost:
		limit = mini(limit,floori(float(_count(id))/recipes[selected].cost[id]))
	return limit


func _adjust(delta: int) -> void:
	if selected.is_empty() or inspecting or (mode==FORGE and Game.sim.works.active):
		return
	quantity = maxi(1,_limit()) if delta==0 else clampi(quantity+delta,1,maxi(1,_limit()))
	receipt = ""
	refresh()


func _protect() -> void:
	if mode!=FORGE or selected.is_empty() or Game.sim.works.active:
		return
	if protected_id==selected and protected_runs==quantity:
		_clear_reserve()
	else:
		protected_id = selected
		protected_runs = quantity
		reserved = PlasmaHarvest.forge_bill(recipes[selected],quantity)
	refresh()


func _clear_reserve() -> void:
	protected_id = ""
	protected_runs = 0
	reserved.clear()


func _supply() -> void:
	if not is_visible_in_tree() or Game.paused or mode!=FORGE or inspecting or restock.disabled:
		return
	var expected := pressed_supply if not pressed_supply.is_empty() else supplies
	if expected.get("id")==selected and expected.get("batches")==quantity and PlasmaHarvest.buy_forge_supplies(Game.sim,expected):
		receipt = "Inputs bought   /   −%d" % expected.total
	else:
		receipt = "Quote changed. Check again."
	refresh()


func open() -> void:
	recipes.clear()
	memory.clear()
	_clear_press()
	_clear_reserve()
	inspecting = false
	for recipe in Game.sim.defs.harvest.forge:
		recipes[recipe.id] = recipe
	var job: Dictionary = Game.sim.works
	if job.active and job.kind=="forge":
		_resume()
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
	var index := maxi(0,items.find(memory.get(tab,"")))
	page = floori(float(index)/ROWS)
	_select(index%ROWS)


func step(direction: int) -> void:
	if not inspecting and items.size() > ROWS:
		page = posmod(page + direction, ceili(float(items.size()) / ROWS))
		_select(0)


func _select(i: int) -> void:
	var at := page * ROWS + i
	if at < items.size():
		receipt = ""
		selected = items[at]
		memory[mode] = selected
		quantity = _limit() if mode==SELL else 1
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
	_place(done, Rect2(0,0,144,h))
	_place(inspect,Rect2(8,522,148,144) if tall else Rect2(292,100,99,96))
	_place(minus,Rect2(12,676,68,51) if tall else Rect2(300,280,48,36))
	_place(plus,Rect2(176,676,68,51) if tall else Rect2(433,280,48,36))
	_place(maximum,Rect2(252,676,102,51) if tall else Rect2(488,280,76,36))
	_place(protect,Rect2(362,676,202,51) if tall else Rect2(300,321,93,34))
	_place(restock,Rect2(385,623,179,48) if tall else Rect2(400,321,164,34))
	_place(resume,Rect2(362,676,202,51) if tall else Rect2(300,321,264,34))
	for b in [protect,restock,resume]:
		b.add_theme_font_size_override("font_size",roundi((19 if tall else 16)*unit))
	if Game.sim!=null and not recipes.is_empty():
		refresh()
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
	if not sim.player.alive:
		return "Ship offline"
	if not sim.in_city():
		return "Dock at the Spindle"
	if mode == BUY:
		if used+quantity+PlasmaHarvest.pending_output(sim)>capacity:
			return "Output space reserved" if used+quantity<=capacity else "Hold full"
		if sim.player.scrip < quote:
			return "Need %d more scrip" % (quote - sim.player.scrip)
	elif mode==SELL:
		if quantity<1 or quantity>_limit():
			return "Inputs protected" if _limit()==0 else "Reduce quantity"
	elif mode == FORGE:
		if sim.works.active:
			if not _making(id):
				return "Bay busy"
			if sim.works.waiting:
				return "Free cargo space"
			return "Forging   /   %.1f s left" % (sim.works.seconds - sim.works.progress)
		var space := capacity - used
		for mat in recipes[id].cost:
			var need := int(recipes[id].cost[mat])*(quantity if id==selected else 1)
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
	if selected in items:
		page = floori(float(items.find(selected))/ROWS)
	page = mini(page, maxi(0, ceili(float(items.size()) / ROWS) - 1))
	for button in tabs+[close,upgrades]:
		button.show()
	done.hide()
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
	if selected.is_empty():
		inspecting = false
	if inspecting:
		for button in get_children():
			if button is Button:
				button.visible = button==done or button==close
		var side := 524 if tall else 330
		view.display(_output(selected),Rect2((WIDTH-side)*.5,132 if tall else 51,side,side),true)
		queue_redraw()
		return
	inspect.visible = not selected.is_empty() and _output(selected) in STOCK
	if inspect.visible:
		view.display(_output(selected),Rect2(18,524,128,128) if tall else Rect2(298,99,88,88),false)
	else:
		view.hide()
	action.visible = not selected.is_empty()
	var forging := mode==FORGE
	var active: bool = sim.works.active
	var running: bool = active and sim.works.kind=="forge"
	resume.visible = running and (not forging or not _making(selected))
	if resume.visible:
		resume.text = "Forge   /   %s   ›" % sim.resource_name(recipes[sim.works.id].out)
	var controls := action.visible and not (forging and active)
	for b in [minus,plus,maximum]:
		b.visible = controls
	protect.visible = forging and controls
	supplies = PlasmaHarvest.forge_supplies(sim,selected,quantity) if protect.visible else {}
	restock.visible = not supplies.is_empty()
	if restock.visible:
		restock.text = "Buy inputs · %d" % supplies.total if supplies.fits else "Hold full"
		restock.disabled = not supplies.fits or sim.player.scrip<supplies.total
	if controls:
		var limit := _limit()
		minus.disabled = quantity<=1
		plus.disabled = quantity>=limit
		maximum.disabled = quantity==limit or limit==0
		protect.text = "Release" if protected_id==selected and protected_runs==quantity else "Protect inputs" if tall else "Protect"
	if not action.visible:
		action.disabled = true
	else:
		amount = quantity
		if mode == FORGE:
			quote = 0
			if _making(selected):
				quantity = PlasmaHarvest.paid_batches(sim)
			amount = int(recipes[selected].get("yield", 1))*quantity
		else:
			quote = PlasmaHarvest.price_of(sim, selected) * (3*amount if mode == BUY else amount)
		var block := _block(selected)
		action.disabled = not block.is_empty()
		if action.disabled:
			action.text = block
		elif mode == BUY:
			action.text = "Buy %d   /   %d scrip" % [amount,quote]
		elif mode == SELL:
			action.text = "Sell %d   /   +%d scrip" % [amount, quote]
		else:
			action.text = "Forge %d %s" % [amount, sim.resource_name(_output(selected))]
	queue_redraw()


func _submit() -> void:
	if not is_visible_in_tree() or inspecting or Game.paused or action.disabled or selected.is_empty():
		return
	var expected := pressed_quote if not pressed_quote.is_empty() else _snapshot()
	refresh()
	if expected!=_snapshot() or action.disabled:
		receipt = "Quote changed. Check again."
		queue_redraw()
		return
	var sim = Game.sim
	var id := selected
	match mode:
		BUY:
			if PlasmaHarvest.city_buy(sim,id,amount)=="":
				receipt = "Bought %d   /   −%d scrip" % [amount,quote]
				quantity = 1
		SELL:
			if PlasmaHarvest.city_sell(sim,id,amount)=="":
				receipt = "Sold %d %s   /   +%d scrip" % [amount,sim.resource_name(id),quote]
				# A repeated tap cannot sell the remaining or following stack.
				selected = ""
		FORGE:
			if PlasmaHarvest.start_forge(sim,id,quantity)=="":
				if protected_id==id:
					_clear_reserve()
				receipt = ""
	refresh()


func _draw() -> void:
	if Game.sim == null:
		return
	var sim = Game.sim
	var tone: Color = TONES[mode]
	draw_rect(Rect2(-16, -14, WIDTH+32, size.y+28), Color("05101efc"))
	var h := 36 if tall else 26
	if inspecting:
		_text(150,h,sim.resource_name(_output(selected)).to_upper(),25,ICE,320,HORIZONTAL_ALIGNMENT_CENTER,true)
		var center := view.get_rect().get_center()
		var radius := view.size.x*.49
		for ring in [1.,.84,.62]:
			draw_arc(center,radius*ring,0.,TAU,96,Color("153146"),1.,true)
		for i in 48:
			var dir := Vector2.from_angle(TAU*i/48.)
			draw_line(center+dir*(radius-8),center+dir*radius,ICE if i%6==0 else RULE,2.,true)
		_text(0,size.y-10,"DRAG TO ROTATE    /    3D INSPECTION",20 if tall else 16,DIM,WIDTH,HORIZONTAL_ALIGNMENT_CENTER)
		return
	_text(0,h,"SPINDLE",24 if tall else 21,PALE,151,HORIZONTAL_ALIGNMENT_LEFT,true)
	_text(128,h,"%d SCRIP" % sim.player.scrip,18 if tall else 16,AMBER,110,HORIZONTAL_ALIGNMENT_RIGHT)
	var room := capacity-used-PlasmaHarvest.pending_output(sim)
	_text(245,h,"%d FREE" % maxi(0,room),18 if tall else 16,RED if room<=0 else ICE,109,HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(Rect2(252,h+6,102,4),clampf(1.-float(room)/maxi(1,capacity),0.,1.),AMBER if room<=0 else ICE,10)
	if prev.visible:
		prev.text = "‹  Prev"
		next.text = "%d / %d  ›" % [page+1,ceili(float(items.size())/ROWS)]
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
	var line := "%d held" % _count(mat)
	var rate := PlasmaHarvest.price_of(sim, id)
	var value := "%d scrip" % (3 * rate)
	var tint := RED if mode == BUY and sim.player.scrip < 3 * rate else AMBER
	if mode == SELL:
		var keep := mini(_count(id),int(reserved.get(id,0)))
		value = "+%d" % (rate*(_count(id)-keep))
		line = "%d held  /  %d each" % [_count(id),rate]
		if keep:
			line = "%d held  /  %d kept" % [_count(id),keep]
		tint = MINT
	elif mode==BUY:
		var delta := 3*(rate-int(sim.defs.harvest.prices[id]))
		line += "   /   %s" % ("Base" if not delta else "%+d vs base" % delta)
		if delta and sim.player.scrip>=3*rate:
			tint = MINT if delta<0 else AMBER
	elif mode == FORGE:
		var recipe: Dictionary = recipes[id]
		line = "From " + sim.resource_name(recipe.cost.keys()[0]) if mat == "iron" else "Yield  ×%d" % int(recipe.get("yield", 1))
		value = "%.1f s" % recipe.seconds
		tint = DIM
		if _making(id):
			value = "%d%%" % roundi(100.*sim.works.progress/sim.works.seconds)
			tint = AMBER
		elif not sim.works.active:
			var missing := 0
			for key in recipe.cost:
				missing += maxi(0,int(recipe.cost[key])-_count(key))
			value = "Need %d" % missing if missing else "Ready"
			tint = AMBER if missing else MINT
	if tall:
		_text(68, y+36, label, 24, PALE, 169)
		_text(240, y+36, line, 18, DIM, 209)
	else:
		_text(62, y+22, label, 18, PALE, 148)
		_text(62, y+41, line, 15, DIM, 162)
	_text(w-120,y+(36 if tall else 32),value,21 if tall else 16,tint,108,HORIZONTAL_ALIGNMENT_RIGHT)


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
	var art := inspect.get_rect()
	var center := art.get_center()
	var side := art.size.y*.47
	draw_circle(center,side,Color("061524"))
	draw_arc(center,side,0.,TAU,64,Color(tone,.43),1.5,true)
	if inspect.visible:
		draw_rect(Rect2(center.x-22,art.end.y-16,44,17),Color("061524"))
		_text(art.position.x,art.end.y-3,"3D   ›",16 if tall else 13,tone,art.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_art(SectorArt.texture(mat),art.grow(-7),tone)
	var left := 166. if tall else 398.
	var width := 396. if tall else 166.
	var top := y+(31 if tall else 27)
	var label: String = sim.resource_name(mat).capitalize()
	_text(left,top,label,22 if tall else (16 if label.length()>11 else 19),PALE,width,HORIZONTAL_ALIGNMENT_LEFT,true)
	if mode==FORGE:
		_draw_recipe(left,top,width,_making(selected))
	else:
		var price := PlasmaHarvest.price_of(sim,mat)*(3 if mode==BUY else 1)
		var delta := amount if mode==BUY else -amount
		var funds: int = sim.player.scrip+(-quote if mode==BUY else quote)
		var stock := "%d   ›   %d" % [_count(mat),_count(mat)+delta]
		var free := capacity-used-PlasmaHarvest.pending_output(sim)-delta
		_text(left,top+(28 if tall else 25),"%d scrip each" % price,22 if tall else 18,tone,width)
		_text(left,top+(55 if tall else 48),"Stock   "+stock,21 if tall else 17,PALE,width)
		_pair(166 if tall else 301,top+(83 if tall else 92),396 if tall else 262,"Free after",str(free),AMBER if free<0 else PALE)
		_pair(166 if tall else 301,top+(111 if tall else 118),396 if tall else 262,"Balance after","%d scrip" % funds,RED if funds<0 else AMBER)
		if not tall:
			draw_line(Vector2(396,y+95),Vector2(564,y+95),RULE)
	if minus.visible:
		var cx := 82 if tall else 350
		_text(cx,minus.position.y+(34 if tall else 25),str(quantity),25 if tall else 21,PALE,92 if tall else 81,HORIZONTAL_ALIGNMENT_CENTER)
	if mode!=FORGE and not resume.visible:
		var help := receipt
		if help.is_empty() and mode==SELL:
			var kept := mini(_count(mat),int(reserved.get(mat,0)))
			help = "%d kept for forge" % kept if kept else "%d available" % _limit()
		if help.is_empty():
			help = "Max %d units" % _limit()
		_text(358 if tall else 300,708 if tall else 344,help,17 if tall else 16,MINT if receipt!="" else DIM,210 if tall else 264,HORIZONTAL_ALIGNMENT_CENTER)
	if mode!=FORGE and PlasmaHarvest.pending_output(sim)>0:
		_text(300 if not tall else 367,263 if not tall else 580,"%d slots for output" % PlasmaHarvest.pending_output(sim),16,AMBER,260 if not tall else 196,HORIZONTAL_ALIGNMENT_CENTER)


func _pair(x: float, y: float, width: float, label: String, value: String, tint: Color) -> void:
	var px := 21 if tall else 17
	_text(x,y,label,px,DIM,width*.55)
	_text(x+width*.55,y,value,px,tint,width*.45,HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_recipe(x: float, top: float, width: float, busy: bool) -> void:
	var sim = Game.sim
	var recipe: Dictionary = recipes[selected]
	var runs := quantity
	var clock := float(recipe.seconds)*runs
	_text(x,top+(25 if tall else 24),"%d × %d   /   %.1f s" % [runs,recipe.get("yield",1),clock],19 if tall else 17,AMBER,width)
	if not tall:
		_text(x,top+50,"Paid" if busy else "Have   /   Need",16,DIM,width)
	var index := 0
	for mat in recipe.cost:
		var needed := int(recipe.cost[mat])*runs
		var owned := _count(mat)
		var at := Vector2(166 if tall else 300,top+(54 if tall else 88)+index*(23 if tall else 25))
		var color := MINT if busy or owned>=needed else RED
		var line := "Paid %d" % needed if busy else "%d / %d" % [owned,needed]
		_art(SectorArt.texture(mat),Rect2(at-Vector2(0,16),Vector2(21,21)),AMBER)
		_text(at.x+26,at.y,sim.resource_name(mat),17,PALE,119 if tall else 140)
		_text(at.x+(142 if tall else 158),at.y,line,17,color,72 if tall else 102,HORIZONTAL_ALIGNMENT_RIGHT)
		index += 1
	if busy:
		_meter(Rect2(18 if tall else 301,699 if tall else 308,540 if tall else 262,9),sim.works.progress/sim.works.seconds,AMBER,16)
		_text(0 if tall else 300,687 if tall else 294,"%d output   /   %.0f%%" % [amount,100.*sim.works.progress/sim.works.seconds],19,MINT,WIDTH if tall else 264,HORIZONTAL_ALIGNMENT_CENTER)
	elif protect.visible and not restock.visible:
		var kept := protected_id==selected and protected_runs==quantity
		var hint := "Protected" if kept else ("Inputs bought" if receipt.begins_with("Inputs bought") else "Inputs ready")
		_text(368 if tall else 401,653 if tall else 343,hint,17,MINT,194 if tall else 160,HORIZONTAL_ALIGNMENT_CENTER)
