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
	page = clampi(page + direction, 0, _last())
	refresh()


func _last() -> int:
	return maxi(0, ceili(float(Game.sim.craft.size()) / per_page) - 1)


func _act(slot: int) -> void:
	var uid: String = actions[slot].get_meta("uid", "")
	var item: Dictionary = rows.get(uid, {})
	if item.is_empty() or actions[slot].disabled:
		return
	if item.state == "lost":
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
	summary = "%d DOCKED     /     %d OUT     /     %d LOST" % [docked, flying, rows.size() - docked - flying]
	page = mini(page, _last())
	prev.visible = _last() > 0
	next.visible = prev.visible
	prev.disabled = page <= 0
	next.disabled = page >= _last()
	var armed := not Wing.boats(sim).is_empty()
	var deployed := not Wing.flying(sim).is_empty()
	for i in orders.size():
		orders[i].visible = armed
		var active: bool = sim.wing.order == CommandStrip.ORDERS[i][1] and deployed
		_tint(orders[i], MINT if active else PALE)
	has_plan = false
	for i in actions.size():
		var button := actions[i]
		var index := page * per_page + i
		button.visible = i < per_page and index < sim.craft.size()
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
		button.disabled = unavailable or item.state == "returning" or (parked and float(item.get("rearm",0)) > 0)
		_tint(button, GOLD if lost else (ICE if parked else MINT))
	queue_redraw()


func _tint(button: Button, color: Color) -> void:
	if button.get_theme_color("font_color") != color:
		button.add_theme_color_override("font_color", color)


func _text(x: int, y: int, value: String, px: int, ink: Color, width: int, align := HORIZONTAL_ALIGNMENT_LEFT, display := false) -> void:
	draw_set_transform(Vector2.ZERO, 0., Vector2.ONE / unit)
	draw_string(ThemeKit.DISPLAY if display else ThemeKit.CONSOLE, (Vector2(x,y)*unit).round(), value, align, width * unit, roundi((px + (2 if tall and y > top else 0))*unit), ink)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if Game.sim == null:
		return
	draw_rect(Rect2(-16,-14,580,size.y + 28), Color("050f1dfc"))
	_text(0, 36 if tall else 28, "HANGAR", 22, PALE, 158, HORIZONTAL_ALIGNMENT_LEFT, true)
	_text(159, 34 if tall else 26, summary, 17, ICE, 298)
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
		_text(0, baseline, "Rebuild opens the shipyard plan." if has_plan else "Launch and recall ships individually.", 17, FAINT, 385)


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
	_text(130,y+29,item.name,22,PALE,188)
	_text(315,y+28,CommandStrip.state_word(Game.sim,item),16,color,100,HORIZONTAL_ALIGNMENT_RIGHT)
	if lost:
		_text(130,y+61,"Hull destroyed",18,FAINT,280)
	else:
		_meter(130, y+55, "Hull", item.hp, item.max_hp, ICE)
		_meter(280, y+55, "Charge", item.battery, item.max_battery, GOLD)


func _meter(x: int, y: int, label: String, value: float, maximum: float, color: Color) -> void:
	var level := clampf(value / maxf(1.,maximum),0,1)
	_text(x,y,label,16,FAINT,78)
	_text(x+68,y,"%d%%" % roundi(level*100),17,PALE,67,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(x,y+6,135,6),Color("254057"))
	draw_rect(Rect2(x,y+6,135*level,6),color if level > .25 else RED)
