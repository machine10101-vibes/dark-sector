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
const TEAMS := ["strike","guard","service","low"]
const TEAM_LABELS := ["Launch strike","Launch guard","Queue all","Recall low"]
const ROLES := {"fighter":"STRIKE","maul":"STRIKE","picket":"GUARD","mender":"GUARD",
	"survey_probe":"SURVEY","pathfinder":"SCOUT","harvest_drone":"HARVEST",
	"salvage_tender":"SALVAGE","prospector":"MINING","away_shuttle":"LANDER"}
var jobs := {}
var dispatch: Button
var dispatching := false
var managing := false
var advanced := false
var roster := []
var group := -1
var filters: Array[Button] = []
var more: Button
var save: Button
const SPECIAL := ["Bow arc","Intercept","Recall workers","Recall damaged","Apply preset"]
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
	dispatch = _button("Dispatch   ›",_toggle_dispatch)
	close = _button("Close", close_requested.emit)
	tactics = _button("Orders", _toggle_orders)
	wing_home = _button("Recall escorts only", _recall_wing)
	wing_home.tooltip_text = "Bring the combat wing home. Leave civilian missions running."
	for i in CONTROLS.size():
		var option := _button("", _issue.bind(i))
		settings.append(option)
		# A returning drone can change the action under a held finger.
		option.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	more = _button("Tactics",_more)
	save = _button("Save current tactics",_save_preset)
	for i in 3:
		filters.append(_button("",_filter.bind(i)))
	visibility_changed.connect(_reset_orders)
	for i in CommandStrip.ORDERS.size():
		var row: Array = CommandStrip.ORDERS[i]
		var button := _button(row[0], ordered.emit.bind("wing",row[1]))
		button.tooltip_text = "%s  [%s]" % [row[0],row[2]]
		orders.append(button)
	for i in 5:
		actions.append(_button("", _act.bind(i)))
		# A filtered row can change identity while a ship docks.
		actions[i].action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	prev = _button("Prev", step.bind(-1))
	next = _button("Next", step.bind(1))
	build = _button("Build ships", plan_requested.emit.bind("fighter"))


func _reset_orders() -> void:
	if not is_visible_in_tree():
		dispatching = false
		managing = false
		advanced = false
		group = -1


func _toggle_dispatch() -> void:
	advanced = false
	dispatching = not dispatching
	managing = dispatching
	refresh()


func _toggle_orders() -> void:
	dispatching = false
	advanced = false
	managing = not managing
	refresh()


func _more() -> void:
	if dispatching:
		dispatching = false
		refresh()
	elif managing:
		advanced = not advanced
		refresh()


func _filter(index: int) -> void:
	group = -1 if group==index else index
	page = 0
	refresh()


func _save_preset() -> void:
	if advanced and managing and not Game.paused and Game.sim.player.alive:
		Wing.save_preset(Game.sim.wing)
		Game.sim.sfx("order")
		refresh()


func _special(index: int) -> void:
	var sim = Game.sim
	if sim==null or not sim.player.alive or Game.paused:
		return
	match index:
		0: sim.wing.formation = "Bow arc"
		1: sim.wing.priority = "Intercept"
		2,3: Wing.recall_group(sim,index==3)
		4: Wing.apply_preset(sim.wing)
	if index not in [2,3]:
		sim.sfx("order")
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
	if dispatching:
		if not is_visible_in_tree():
			return
		if index==4:
			sim.wing.formation = "Diamond"
			sim.sfx("order")
		else:
			Wing.dispatch(sim,TEAMS[index])
		refresh()
		return
	if advanced:
		_special(index)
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
	dispatch.set_meta("frame",Rect2(0,0,135,key_h))
	close.set_meta("frame", Rect2(461,0,87,key_h))
	more.set_meta("frame",Rect2(302,0,151,key_h))
	save.set_meta("frame",Rect2(0,footer,256,key_h))
	for i in 3:
		filters[i].set_meta("frame",Rect2(144+i*104,0,99,key_h))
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
	return maxi(0, ceili(float(roster.size()) / per_page) - 1)


func _act(slot: int) -> void:
	var uid: String = actions[slot].get_meta("uid", "")
	var item: Dictionary = rows.get(uid, {})
	if item.is_empty() or actions[slot].disabled or Game.paused or not Game.sim.player.alive:
		return
	if item.state=="docked" and item.get("rearm",0.)>0. and not item.get("sortie",false):
		Wing.queue_launch(Game.sim,item)
		refresh()
	elif item.state in ["docked","returning"] and item.get("sortie",false):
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
	jobs.clear()
	rows.clear()
	roster.clear()
	for item in sim.craft:
		rows[str(item.uid)] = item
		var bucket := 0 if item.state=="docked" else (2 if item.state=="lost" else 1)
		if group<0 or group==bucket:
			roster.append(item)
		if item.state == "docked":
			docked += 1
		elif item.state != "lost":
			flying += 1
	totals = [docked,flying,rows.size()-docked-flying]
	summary = "%d DOCKED     /     %d OUT     /     %d LOST" % [docked, flying, rows.size() - docked - flying]
	dispatch.visible = not managing
	_style(dispatch,ICE,true)
	for i in 3:
		var filter_key := filters[i]
		filter_key.visible = not managing
		filter_key.text = "%d  %s" % [totals[i],["Docked","Out","Lost"][i]]
		filter_key.disabled = group!=i and totals[i]==0
		_style(filter_key,[ICE,MINT,RED][i],group==i)
	more.visible = managing
	more.text = "Orders" if advanced or dispatching else "Tactics  ›"
	_tint(more,GOLD)
	save.visible = advanced and managing
	_tint(save,MINT)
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
	wing_home.visible = managing and not advanced and not dispatching
	wing_home.disabled = not Wing.boats(sim).any(func(boat): return boat.state == "escort" or boat.get("sortie",false))
	_tint(wing_home,GOLD)
	var deployed := not Wing.flying(sim).is_empty()
	for i in orders.size():
		orders[i].visible = not managing and (armed or (i==4 and flying>0))
		if i==0:
			orders[i].disabled = not Wing.can_attack(sim)
		if i==3:
			orders[i].disabled = not sim.craft.any(func(c): return Wing.is_combat(c.def_id) and Wing.ready(c))
		var active: bool = sim.wing.order == CommandStrip.ORDERS[i][1] and deployed
		_style(orders[i], MINT if active else PALE,active)
	has_plan = false
	for i in actions.size():
		var button := actions[i]
		var index := page * per_page + i
		button.visible = not managing and i < per_page and index < roster.size()
		if not button.visible:
			continue
		var item: Dictionary = roster[index]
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
		if parked and Wing.is_combat(item.def_id) and item.get("rearm",0.)>0.:
			button.text = "Queue"
			button.disabled = false
		if item.state in ["returning","docked"] and item.get("sortie",false):
			button.text = "Stay in"
			button.disabled = false
		elif parked and CraftOrders.hold_blocked(sim,item.def_id):
			button.text = "Hold full"
			button.disabled = true
		elif parked and item.def_id in ["salvage_tender","prospector","harvest_drone"]:
			var job := CraftOrders.work_order(sim,item)
			jobs[item.uid] = job
			if job.has("block"):
				button.text = job.block
				button.disabled = true
		_tint(button, GOLD if lost else (ICE if parked else MINT))
	if dispatching:
		for i in TEAMS.size():
			var count := 0
			for ship in sim.craft:
				if Wing.eligible(ship,TEAMS[i]):
					count += 1
			settings[i].text = "%s   /   %d" % [TEAM_LABELS[i],count]
			settings[i].disabled = count==0
			_tint(settings[i],[GOLD,ICE,MINT,RED][i])
		settings[4].disabled = sim.wing.formation=="Diamond"
		settings[4].text = "In use" if settings[4].disabled else "Use diamond"
		_tint(settings[4],ICE)
	elif managing and advanced:
		for i in settings.size():
			settings[i].text = SPECIAL[i]
			settings[i].disabled = (i==4 and sim.wing.preset.is_empty()) or (i==0 and sim.wing.formation=="Bow arc") or (i==1 and sim.wing.priority=="Intercept")
			if i in [2,3]:
				settings[i].disabled = not sim.craft.any(func(boat): return Wing.recallable(boat,i==3))
			_tint(settings[i],GOLD if i in [2,3] else ICE)
	elif managing:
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


func _style(button: Button, ink: Color, selected: bool) -> void:
	# This panel also refreshes during flight. Cache the active style.
	var color := Color("061423") if selected else ink
	if button.get_meta("paint",Color.TRANSPARENT)==color and button.get_meta("accent",Color.TRANSPARENT)==ink:
		return
	button.set_meta("paint",color)
	button.set_meta("accent",ink)
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		box.corner_radius_top_left = 6
		box.corner_radius_bottom_right = 6
		box.set_border_width_all(1)
		box.border_color = ink if selected else Color(ink,.36)
		box.bg_color = ink if selected else Color("091d31").lerp(ink,.06 if state=="normal" else .14)
		if state=="disabled":
			box.bg_color = Color("0a1623")
			box.border_color = Color(FAINT,.15)
		button.add_theme_stylebox_override(state,box)
	for key in ["font_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(key,color)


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
	if managing:
		var title := "DISPATCH" if dispatching else ("TACTICS" if advanced else "ORDERS")
		_text(0,36 if tall else 28,title,21,ICE,149,HORIZONTAL_ALIGNMENT_LEFT,true)
		_text(150,36 if tall else 28,Game.sim.wing.order.to_upper()+"  /  %d OUT" % totals[1],15,MINT,145)
		if dispatching:
			_draw_dispatch()
		else:
			_draw_orders()
		return
	if not orders[0].visible:
		_text(0, 100 if tall else 74, "Build an armed ship to unlock wing commands.", 18, FAINT, 428)
	if roster.is_empty():
		_text(0, 218, "Tap the filter again to show all" if group>=0 else "No craft aboard", 22, PALE, 548, HORIZONTAL_ALIGNMENT_CENTER)
	for i in per_page:
		if actions[i].visible:
			_card(rows[actions[i].get_meta("uid")], top + spacing*i)
	var baseline := footer + (34 if tall else 26)
	if prev.visible:
		_text(87, baseline, "%d / %d" % [page + 1, _last() + 1], 18, PALE, 82, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var help := "Rebuild opens the plan." if has_plan else "Tap a count to filter."
		_text(0, baseline, "Tap again to clear filter" if group>=0 else help, 17, FAINT, 256)


func _draw_dispatch() -> void:
	var titles := ["Strike flight","Guard flight","Launch after service","Battery recall","Diamond formation"]
	var hints := ["Ready fighters and Mauls","Ready pickets and Menders","All unqueued escorts in service","Stop trips at 25% charge or less","Bow, flanks and stern"]
	for i in settings.size():
		var row := _row(i)
		var y := roundi(row.get_center().y)
		var ink: Color = [GOLD,ICE,MINT,RED,ICE][i]
		draw_rect(row,Color("0c2134"))
		draw_rect(Rect2(row.position,Vector2(4,row.size.y)),ink)
		_text(16,y-2,titles[i],19,PALE,236 if i==4 else 320)
		_text(16,y+19,hints[i],16,ink,236 if i==4 else 320)
		if i==4:
			_formation(Vector2(293,y),"Diamond",true)
	_text(0,footer+(35 if tall else 27),"Counts show eligible craft",16,FAINT,255)


func _draw_orders() -> void:
	var wing: Dictionary = Game.sim.wing
	var posture := {"Diamond":"Guard bow, flanks and stern.","Bow arc":"Fan across the bow.","Trail":"Follow in single file.", "Broadside":"Spread out on both flanks.", "Vee":"Flank the keel.", "Vanguard":"Cover the bow.", "Orbit":"Circle the keel."}
	var targets := {"Intercept":"First threat closing on the keel.","Keel guard":"First engage threats near the keel.", "Strip screens":"Highest remaining screen first.", "Nearest":"Closest enemy to each craft.", "Heavy first":"Largest enemy hull first.",
		"Finish off":"Least hull and screen left."}
	var retreat := "Repair, rearm and rejoin." if wing.retreat else "Stay out until low on power or ammo."
	var hints := [posture[wing.formation],targets[wing.priority],retreat,survey.hint,mining.hint]
	var titles := TITLES
	if advanced:
		var preset: Dictionary = wing.preset
		var saved := "Save your current settings below."
		if not preset.is_empty():
			saved = "%s  /  %s  /  %d%%" % [preset.formation,preset.priority,preset.retreat]
		titles = ["Formation   /   "+wing.formation,"Priority   /   "+wing.priority,"Civilian recall","Repair recall","Saved tactics"]
		hints = ["Spread across the bow.","Engage the threat closing soonest.","Stop jobs and bring workers home.","Keep damaged escorts aboard on return.",saved]
	for i in settings.size():
		var row := _row(i)
		var y := roundi(row.get_center().y)
		var ink := ICE if i<3 else MINT
		if advanced and i in [2,3]:
			ink = GOLD
		elif not advanced and i==4 and mining.get("risk",false):
			ink = RED
		draw_rect(row,Color("0b2134"))
		draw_rect(Rect2(row.position,Vector2(3,row.size.y)),ink)
		_text(16,y-2,titles[i],19,PALE,235 if i==0 else 325)
		if not advanced and i==2:
			var bar := Vector2(205,y-12)
			for j in 10:
				var start := bar+Vector2(j*13,0)
				draw_rect(Rect2(start,Vector2(10,9)),Color("20425a"))
				draw_rect(Rect2(start,Vector2(clampi(wing.retreat-j*10,0,10),9)),GOLD)
		_text(16,y+19,hints[i],16,ink if not settings[i].disabled else FAINT,237 if i==0 else 328)
		if i==0:
			_formation(Vector2(293,y),wing.formation)



func _formation(at: Vector2, formation: String, sample := false) -> void:
	var sim = Game.sim
	var escorts: Array = [] if sample else sim.craft.filter(func(c): return c.state=="escort" and Wing.is_combat(c.def_id))
	var count := 4 if escorts.is_empty() else escorts.size()
	var points := []
	var factor := .24
	for i in count:
		var support: bool = not escorts.is_empty() and escorts[i].def_id=="mender"
		var pos := Wing.offset_for(formation,i,count,sim.defs.ships[sim.player.class_id].radius,sim.time*.48,support)
		points.append(pos)
		factor = minf(factor,minf(34./maxf(1.,absf(pos.x)),20./maxf(1.,absf(pos.y))))
	draw_rect(Rect2(at-Vector2(39,25),Vector2(83,50)),Color("071424"))
	for j in range(-1,2):
		draw_line(at+Vector2(-39,j*16),at+Vector2(44,j*16),Color(ICE,.14))
		draw_line(at+Vector2(j*22,-25),at+Vector2(j*22,25),Color(ICE,.14))
	draw_arc(at,19.,0,TAU,36,Color(ICE,.31),1.,true)
	draw_colored_polygon([at+Vector2(7,0),at+Vector2(-5,-4),at+Vector2(-5,4)],GOLD)
	for i in count:
		var point: Vector2 = at+points[i]*factor
		var ink := ICE
		if not escorts.is_empty():
			ink = RED if escorts[i].hp<=escorts[i].max_hp*.35 else (MINT if escorts[i].def_id=="mender" else ICE)
		draw_line(at,point,Color(ICE,.3),1.,true)
		draw_circle(point,5.,Color(ink,.28),true,-1.,true)
		draw_colored_polygon([point+Vector2(4,0),point+Vector2(-3,-3),point+Vector2(-3,3)],ink)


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
			var completion := floori(100.*(1.-item.rearm/maxf(item.rearm,item.get("service_time",0.))))
			return "%d%% serviced   /   %.1f s to %s" % [completion,item.rearm,"launch" if item.get("sortie",false) else "ready"]
		if CraftOrders.hold_blocked(sim,item.def_id):
			return "Make cargo space before launch"
		if jobs.has(item.uid):
			return jobs[item.uid].hint
		return "%d m/s  /  %.0fs charge" % [item.speed,maxf(0.,item.max_battery-8.)/maxf(.01,item.drain)]
	if item.state == "returning":
		var eta := CraftOrders.return_eta(sim.player,item)
		var mode := "Rejoin" if item.get("sortie",false) else ("Repeat" if item.has("mission") else "Dock")
		return "%s  /  ETA %.1f s" % [mode,eta] if eta>=.05 else "Docking"
	if item.hp<=item.max_hp*.35:
		if item.battery<=item.max_battery*.25:
			return "Hull %d%%   /   Charge %d%%" % [ceili(100.*item.hp/item.max_hp),ceili(100.*item.battery/item.max_battery)]
		return "Hull critical  /  %d%%" % ceili(100.*item.hp/item.max_hp)
	if item.battery<=item.max_battery*.25:
		return "Low charge  /  %.1fs" % (maxf(0.,item.battery-8.)/maxf(.01,item.drain))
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
	var alert: bool = not lost and item.state!="docked" and (item.hp<=item.max_hp*.35 or item.battery<=item.max_battery*.25)
	if alert:
		color = RED
	var frame := Rect2(0,y,548,spacing-8)
	draw_rect(frame, Color("1c1927") if lost else Color("0b2134"))
	draw_rect(frame, Color(color,.24), false)
	draw_rect(Rect2(0,y,3,spacing-8), color)
	if alert:
		draw_rect(frame,Color(RED,.075))
	if item.state=="docked" and item.get("rearm",0.)>0.:
		draw_rect(Rect2(433,frame.end.y-9,103,4),Color("193952"))
		draw_rect(Rect2(433,frame.end.y-9,103*clampf(1.-item.rearm/maxf(item.rearm,item.get("service_time",0.)),0.,1.),4),GOLD)
	var art: Texture2D = portraits[item.def_id]
	var room := Rect2(7,y+2,115,spacing-31)
	var role_ink := GOLD if item.def_id in ["fighter","maul"] else (ICE if Wing.is_combat(item.def_id) else MINT)
	draw_rect(Rect2(9,frame.end.y-22,108,18),Color(role_ink,.12))
	_text(10,roundi(frame.end.y)-8,ROLES.get(item.def_id,"CREW"),14,role_ink,106,HORIZONTAL_ALIGNMENT_CENTER)
	y += 9 if tall else 0
	Silhouette.light(self, room, Color(color,.17))
	var extent := art.get_size()
	extent *= minf(room.size.x / extent.x, room.size.y / extent.y)
	draw_texture_rect(art, Rect2(room.get_center() - extent * .5,extent), false, Color(1,1,1,.55 if lost else 1.))
	var state := CommandStrip.state_word(Game.sim,item)
	if item.state=="docked":
		if item.get("rearm",0.)>0.:
			state = "QUEUED" if item.get("sortie",false) else "SERVICE"
			color = MINT if item.get("sortie",false) else GOLD
		elif jobs.get(item.uid,{}).has("block") or CraftOrders.hold_blocked(Game.sim,item.def_id):
			state = "WAITING"
			color = GOLD
	elif alert and item.state!="returning":
		state = "CRITICAL" if item.hp<=item.max_hp*.35 else "LOW POWER"
	_text(127,y+22,item.name,20,PALE,174)
	draw_rect(Rect2(304,y+5,116,22),Color(color,.13))
	_text(306,y+21,state,15,color,112,HORIZONTAL_ALIGNMENT_CENTER)
	_text(127,y+44,_telemetry(item),16,RED if alert else FAINT,292 if lost or item.state=="docked" else 204)
	if lost:
		var recipe := PlasmaHarvest._craft_recipe(Game.sim,item.get("blueprint",item.def_id))
		var line := "Hull destroyed"
		if not recipe.is_empty() and PlasmaHarvest.unlocked(Game.sim,recipe):
			var bill := PlasmaHarvest.plan(Game.sim,recipe)
			var parts := PackedStringArray()
			for id in bill.need:
				parts.append("%d %s" % [bill.need[id],Game.sim.resource_name(id)])
			line = "Ready to rebuild" if parts.is_empty() else "Need  " + " · ".join(parts)
		_text(127,y+68,line,16,GOLD,296)
		return
	if item.state!="docked":
		_text(329,y+44,"%d m" % roundi(item.pos.distance_to(Game.sim.player.pos)),16,ICE,90,HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(127,y+64,"Hull",item.hp,item.max_hp,RED if item.hp<=item.max_hp*.35 else ICE)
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
