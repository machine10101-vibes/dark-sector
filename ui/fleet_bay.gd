extends Control

## Keep the controls in fixed positions as craft launch, return or arrive from the yard.
signal close_requested
signal ordered(kind: String, value: String)
signal plan_requested(id: String)

const ICE := Color("73e6ff")
const GOLD := Color("ffbe6c")
const MINT := Color("80f2c6")
const RED := Color("ff907f")
const PALE := Color("edf7ff")
const FAINT := Color("a5c3d8")
var per_page := 3
var spacing := 90
var top := 96
var footer := 370
var tall := false
var page := 0
var rows := {}
var portraits := {}
var actions: Array[Button] = []
var orders: Array[Button] = []
var prev: Button
var next: Button
var build: Button
var close: Button
var tactics: Button
var wing_home: Button
var totals := [0,0,0]
var settings: Array[Button] = []
var managing := false
var survey := {}
var mining := {}
const CONTROLS := ["formation","priority","retreat","survey","mine"]
const TITLES := ["Escort formation","Target priority","Automatic retreat","Survey sweep","Mining run"]
var summary := ""
var has_plan := false
var unit := 1.


func _button(label: String, callback: Callable) -> Button:
	var button := ThemeKit.button(label)
	button.clip_text = true
	button.pressed.connect(callback)
	add_child(button)
	return button


func _ready() -> void:
	custom_minimum_size = Vector2(548,410)
	close = _button("Close", close_requested.emit)
	tactics = _button("Orders", _toggle_orders)
	wing_home = _button("Recall escorts only", _recall_wing)
	wing_home.tooltip_text = "Bring the combat wing home. Leave civilian missions running."
	for i in CONTROLS.size():
		var option := _button("", _issue.bind(i))
		settings.append(option)
		# A returning drone can change the action under a held finger.
		option.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	visibility_changed.connect(_reset_orders)
	for i in CommandStrip.ORDERS.size():
		var row: Array = CommandStrip.ORDERS[i]
		var button := _button(row[0], ordered.emit.bind("wing",row[1]))
		button.tooltip_text = "%s  [%s]" % [row[0],row[2]]
		orders.append(button)
	for i in 5:
		actions.append(_button("", _act.bind(i)))
	prev = _button("Prev", step.bind(-1))
	next = _button("Next", step.bind(1))
	build = _button("Build ships", plan_requested.emit.bind("fighter"))


func _reset_orders() -> void:
	if not is_visible_in_tree():
		managing = false


func _toggle_orders() -> void:
	managing = not managing
	refresh()


func _recall_wing() -> void:
	if not managing or Game.paused or Game.sim == null or not Game.sim.player.alive:
		return
	Wing.command(Game.sim,"wing_home")
	refresh()


func _issue(index: int) -> void:
	var sim = Game.sim
	if not managing or sim==null or not sim.player.alive or Game.paused or settings[index].disabled:
		return
	var kind: String = CONTROLS[index]
	match kind:
		"survey":
			if survey.action=="stop":
				CraftOrders.stop_mission(sim,kind)
			elif survey.action=="start":
				CraftOrders.sweep(sim)
		"mine":
			if mining.action=="stop":
				CraftOrders.stop_mission(sim,kind)
			else:
				CraftOrders.mine(sim,mining.action)
		_:
			Wing.command(sim,kind)
	refresh()


func _row(index: int) -> Rect2:
	var start := 66. if tall else 48.
	var height := (footer-start)/CONTROLS.size()
	return Rect2(0,start+index*height,548,height-5.)


func arrange(portrait: bool) -> void:
	var first := page * per_page
	tall = portrait
	per_page = 5 if tall else 3
	page = floori(float(first) / per_page)
	spacing = 108 if tall else 90
	top = 132 if tall else 96
	# Keep the pager stationary when switching pages. A small fleet only
	# needs enough rows for its ships and the empty-state message.
	var slots := clampi(Game.sim.craft.size(), 2, per_page) if tall else per_page
	footer = top + slots * spacing + 4
	custom_minimum_size.y = footer + (56 if tall else 40)
	var key_h := 56 if tall else 40
	close.set_meta("frame", Rect2(461,0,87,key_h))
	for i in orders.size():
		orders[i].set_meta("frame",Rect2(i * 111,66 if tall else 48,104,key_h))
	for i in actions.size():
		var h := 60 if tall else 46
		actions[i].set_meta("frame",Rect2(432,top + i*spacing + (spacing - 8 - h)*.5,106,h))
	prev.set_meta("frame",Rect2(0,footer,86,key_h))
	next.set_meta("frame",Rect2(170,footer,86,key_h))
	wing_home.set_meta("frame",Rect2(0,footer,256,key_h))
	tactics.set_meta("frame",Rect2(266,footer,120,key_h))
	for i in settings.size():
		var row := _row(i)
		var height := minf(row.size.y-8.,60. if tall else 48.)
		settings[i].set_meta("frame",Rect2(354,row.get_center().y-height*.5,186,height))
	build.set_meta("frame",Rect2(396,footer,152,key_h))
	refresh()


func sharpen(k: float) -> void:
	unit = k
	for button in get_children():
		var frame: Rect2 = button.get_meta("frame")
		button.add_theme_font_size_override("font_size", roundi((21 if tall else 18) * k))
		button.position = frame.position
		button.scale = Vector2.ONE / k
		button.size = (frame.size * k).round()
	queue_redraw()


func step(direction: int) -> void:
	if managing:
		return
	page = clampi(page + direction, 0, _last())
	refresh()


func _last() -> int:
	return maxi(0, ceili(float(Game.sim.craft.size()) / per_page) - 1)


func _act(slot: int) -> void:
	var uid: String = actions[slot].get_meta("uid", "")
	var item: Dictionary = rows.get(uid, {})
	if item.is_empty() or actions[slot].disabled or Game.paused or not Game.sim.player.alive:
		return
	if item.state in ["docked","returning"] and item.get("sortie",false):
		CraftOrders.recall(Game.sim,uid)
		refresh()
	elif item.state == "lost":
		plan_requested.emit(str(item.get("blueprint", item.def_id)))
	else:
		ordered.emit("boat", uid)


func refresh() -> void:
	var sim = Game.sim
	var docked := 0
	var flying := 0
	rows.clear()
	for item in sim.craft:
		rows[str(item.uid)] = item
		if item.state == "docked":
			docked += 1
		elif item.state != "lost":
			flying += 1
	totals = [docked,flying,rows.size()-docked-flying]
	summary = "%d DOCKED     /     %d OUT     /     %d LOST" % [docked, flying, rows.size() - docked - flying]
	page = mini(page, _last())
	tactics.text = "Roster" if managing else "Orders"
	_tint(tactics, MINT if managing else ICE)
	for option in settings:
		option.visible = managing
	prev.visible = not managing and _last() > 0
	next.visible = prev.visible
	prev.disabled = page <= 0
	next.disabled = page >= _last()
	var armed := Wing.boats(sim).any(func(boat): return boat.state != "lost")
	wing_home.visible = managing
	wing_home.disabled = not Wing.boats(sim).any(func(boat): return boat.state == "escort" or boat.get("sortie",false))
	_tint(wing_home,GOLD)
	var deployed := not Wing.flying(sim).is_empty()
	for i in orders.size():
		orders[i].visible = not managing and (armed or (i==4 and flying>0))
		var active: bool = sim.wing.order == CommandStrip.ORDERS[i][1] and deployed
		_tint(orders[i], MINT if active else PALE)
	has_plan = false
	for i in actions.size():
		var button := actions[i]
		var index := page * per_page + i
		button.visible = not managing and i < per_page and index < sim.craft.size()
		if not button.visible:
			continue
		var item: Dictionary = sim.craft[index]
		if not portraits.has(item.def_id):
			portraits[item.def_id] = Silhouette.portrait(item.def_id)
		if button.get_meta("uid", "") != str(item.uid):
			button.set_meta("uid", str(item.uid))
			button.tooltip_text = sim.defs.craft[item.def_id].job
		var lost: bool = item.state == "lost"
		var parked: bool = item.state == "docked"
		var unavailable := lost and PlasmaHarvest._craft_recipe(sim, item.get("blueprint",item.def_id)).is_empty()
		has_plan = has_plan or (lost and not unavailable)
		button.text = ("Lost" if unavailable else "Rebuild") if lost else ("Launch" if parked else "Recall")
		if item.state=="returning" and item.has("mission"):
			button.text = "Stop"
		button.disabled = unavailable or (item.state=="returning" and not item.has("mission")) or (parked and float(item.get("rearm",0)) > 0)
		if item.state in ["returning","docked"] and item.get("sortie",false):
			button.text = "Stay in"
			button.disabled = false
		elif parked and CraftOrders.hold_blocked(sim,item.def_id):
			button.text = "Hold full"
			button.disabled = true
		_tint(button, GOLD if lost else (ICE if parked else MINT))
	if managing:
		survey = CraftOrders.survey_status(sim)
		mining = CraftOrders.mining_status(sim)
		var retreat := "Off" if sim.wing.retreat==0 else "%d%% hull" % sim.wing.retreat
		var labels := [sim.wing.formation,sim.wing.priority,retreat,survey.label,mining.label]
		for i in settings.size():
			settings[i].text = labels[i]+("   ›" if i<3 else "")
			settings[i].disabled = (i==3 and survey.action=="") or (i==4 and mining.action=="")
			var ink := ICE if i<3 else MINT
			if i==4 and mining.get("risk",false):
				ink = RED
			_tint(settings[i],ink)
	queue_redraw()


func _tint(button: Button, color: Color) -> void:
	if button.get_theme_color("font_color") != color:
		button.add_theme_color_override("font_color", color)


func _text(x: int, y: int, value: String, px: int, ink: Color, width: int, align := HORIZONTAL_ALIGNMENT_LEFT, display := false) -> void:
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	var font := ThemeKit.DISPLAY if display else ThemeKit.CONSOLE
	var pixels := roundi((px + (2 if tall and y > top else 0))*unit)
	while pixels > 12*unit and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > width*unit:
		pixels -= 1
	draw_string(font,(Vector2(x,y)*unit).round(),value,align,width*unit,pixels,ink)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if Game.sim == null:
		return
	draw_rect(Rect2(-16,-14,580,size.y + 28), Color("050f1dfc"))
	_text(0, 36 if tall else 28, "HANGAR", 22, PALE, 158, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in 3:
		var col: Color = [ICE,MINT,RED][i] if totals[i] else FAINT
		var x := 148+i*103
		var y := 28 if tall else 20
		draw_rect(Rect2(x,y-17,96,34),Color(col,.09))
		draw_rect(Rect2(x,y+15,96,2),Color(col,.58))
		_text(x+2,y+6,"%d  %s" % [totals[i],["DOCKED","OUT","LOST"][i]],16,col,92,HORIZONTAL_ALIGNMENT_CENTER)
	if managing:
		_draw_orders()
		return
	if not orders[0].visible:
		_text(0, 100 if tall else 74, "Build an armed ship to unlock wing commands.", 18, FAINT, 548)
	if rows.is_empty():
		_text(0, 218, "No craft aboard", 22, PALE, 548, HORIZONTAL_ALIGNMENT_CENTER)
	for i in per_page:
		if actions[i].visible:
			_card(rows[actions[i].get_meta("uid")], top + spacing*i)
	var baseline := footer + (34 if tall else 26)
	if prev.visible:
		_text(87, baseline, "%d / %d" % [page + 1, _last() + 1], 18, PALE, 82, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(0, baseline, "Rebuild opens the plan." if has_plan else "Launch or recall a craft.", 17, FAINT, 256)


func _draw_orders() -> void:
	var wing: Dictionary = Game.sim.wing
	var posture := {"Trail":"Follow in single file.", "Broadside":"Spread out on both flanks.", "Vee":"Flank the keel.", "Vanguard":"Cover the bow.", "Orbit":"Circle the keel."}
	var targets := {"Keel guard":"First engage threats near the keel.", "Strip screens":"Highest remaining screen first.", "Nearest":"Closest enemy to each craft.", "Heavy first":"Largest enemy hull first.",
		"Finish off":"Least hull and screen left."}
	var retreat := "Repair, rearm and rejoin." if wing.retreat else "Stay out until low on power or ammo."
	var hints := [posture[wing.formation],targets[wing.priority],retreat,survey.hint,mining.hint]
	for i in settings.size():
		var row := _row(i)
		var y := roundi(row.get_center().y)
		var ink := ICE if i<3 else MINT
		if i==4 and mining.get("risk",false):
			ink = RED
		draw_rect(row,Color("0b2134"))
		draw_rect(Rect2(row.position,Vector2(3,row.size.y)),ink)
		_text(16,y-2,TITLES[i],19,PALE,325)
		_text(16,y+19,hints[i],16,ink if not settings[i].disabled else FAINT,237 if i==0 else 328)
		if i==0:
			_formation(Vector2(293,y),wing.formation)



func _formation(at: Vector2, formation: String) -> void:
	var scale := .13 if formation in ["Trail","Broadside"] else .166
	draw_rect(Rect2(at-Vector2(39,25),Vector2(83,50)),Color("071424"))
	for j in range(-1,2):
		draw_line(at+Vector2(-39,j*16),at+Vector2(44,j*16),Color(ICE,.14))
		draw_line(at+Vector2(j*22,-25),at+Vector2(j*22,25),Color(ICE,.14))
	draw_arc(at,19.,0,TAU,36,Color(ICE,.31),1.,true)
	draw_colored_polygon([at+Vector2(7,0),at+Vector2(-5,-4),at+Vector2(-5,4)],GOLD)
	for i in 4:
		var offset := Wing.offset_for(formation,i,4,20.,Game.sim.time*.48,false)
		var point := at+offset*scale
		draw_line(at,point,Color(ICE,.3),1.,true)
		draw_circle(point,5.,Color(ICE,.17),true,-1.,true)
		draw_colored_polygon([point+Vector2(4,0),point+Vector2(-3,-3),point+Vector2(-3,3)],ICE)


func _telemetry(item: Dictionary) -> String:
	var sim = Game.sim
	if item.state == "lost":
		var plan := PlasmaHarvest._craft_recipe(sim,item.get("blueprint",item.def_id))
		if plan.is_empty():
			return "No replacement blueprint"
		if not PlasmaHarvest.unlocked(sim,plan):
			return "Blueprint locked"
		var bill := PlasmaHarvest.plan(sim,plan)
		var needed := 0
		for count in bill.need.values():
			needed += int(count)
		return "Rebuild  /  %s  /  %.1f s" % ["Stock ready" if not needed else "%d units short" % needed, bill.seconds]
	if item.state == "docked":
		if item.get("rearm",0.)>0.:
			return "Relaunch queued" if item.get("sortie",false) else "Staying aboard"
		if CraftOrders.hold_blocked(sim,item.def_id):
			return "Make cargo space before launch"
		return "%d m/s  /  %d hull" % [item.speed,item.max_hp]
	if item.state == "returning":
		return "Rejoin after service" if item.get("sortie",false) else "Dock on return"
	if item.def_id == "maul":
		return "Torpedoes  %d / 2" % item.get("ammo",2)
	if item.get("beam","") != "":
		var target: Dictionary = rows.get(item.beam,{})
		return "Repairing " + str(target.get("name","mothership"))
	if item.get("target","") != "":
		return str(item.target).capitalize()
	return sim.wing.formation + "  /  " + sim.wing.priority


func _card(item: Dictionary, y: int) -> void:
	var lost: bool = item.state == "lost"
	var color := RED if lost else (ICE if item.state == "docked" else MINT)
	var frame := Rect2(0,y,548,spacing-8)
	draw_rect(frame, Color("1c1927") if lost else Color("0b2134"))
	draw_rect(frame, Color(color,.24), false)
	draw_rect(Rect2(0,y,3,spacing-8), color)
	var art: Texture2D = portraits[item.def_id]
	var room := Rect2(7,y+3,115,spacing-14)
	y += 9 if tall else 0
	Silhouette.light(self, room, Color(color,.17))
	var extent := art.get_size()
	extent *= minf(room.size.x / extent.x, room.size.y / extent.y)
	draw_texture_rect(art, Rect2(room.get_center() - extent * .5,extent), false, Color(1,1,1,.55 if lost else 1.))
	var state := CommandStrip.state_word(Game.sim,item)
	_text(127,y+22,item.name,20,PALE,174)
	draw_rect(Rect2(304,y+5,116,22),Color(color,.13))
	_text(306,y+21,state,15,color,112,HORIZONTAL_ALIGNMENT_CENTER)
	_text(127,y+44,_telemetry(item),16,FAINT,292 if lost or item.state=="docked" else 204)
	if lost:
		_text(127,y+68,"Hull destroyed",16,RED,284)
		return
	if item.state!="docked":
		_text(329,y+44,"%d m" % roundi(item.pos.distance_to(Game.sim.player.pos)),16,ICE,90,HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(127,y+64,"Hull",item.hp,item.max_hp,ICE)
	_meter(278,y+64,"Charge",item.battery,item.max_battery,GOLD)


func _meter(x: int, y: int, label: String, value: float, maximum: float, color: Color) -> void:
	var level := clampf(value / maxf(1.,maximum),0,1)
	var ink := color if level > .25 else RED
	_text(x,y,label,15,ink,55)
	_text(x+53,y,"%d / %d" % [ceili(value),maximum],16,ink,85,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 12:
		var start := Vector2(x+i*11.6,y+4)
		draw_rect(Rect2(start,Vector2(10,6)),Color("254057"))
		var fraction := clampf(level*12.-i,0.,1.)
		if fraction>0:
			draw_rect(Rect2(start,Vector2(10*fraction,6)),ink)
